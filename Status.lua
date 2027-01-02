-- Mrglgram: Status
-- Works out who is online and which zone they're in.
-- The game tells addons this about your group, friends, guild and Battle.net friends.
-- For anyone else we ask if they can be whispered, and look them up with /who for the zone.

local _, ns = ...

local GATHER_EVERY = 5   -- seconds between looks at your friends, guild and group
local LISTS_EVERY = 30   -- and at whole friends and guild lists, which can be long
local LISTS_SOONER = 10  -- or this soon, if the game says something in them changed
local GUILD_EVERY = 30   -- seconds between asking for a new guild list
local ASK_OPEN = 15      -- seconds between checks on the person whose chat is open
local ASK_OTHERS = 60    -- and on everyone else in the list
local KEEP_STATE = 150   -- an answer older than this is forgotten
local KEEP_ZONE = 300
local KEEP_AWAY = 300
local WHO_GAP = 6        -- the game ignores /who searches that come too quickly
local WHO_AGAIN = 60     -- seconds before looking up the same person again
local WHO_WAIT = 5

local IsSecret = ns.IsSecret

local index = {}  -- what the game's own lists say: [chat key] = { state, zone }
local known = {}  -- what we found out about everyone else: [chat key] = { online, at }
local zones = {}  -- zones from /who: [chat key] = { zone, at }
local away = {}   -- automatic "away" and "busy" replies: [chat key] = { state, at }
local asked, askedFor = {}, {}
local gatheredAt, guildAt, drawn

-- Calls one of the game's functions. Gives nothing if it's missing or doesn't work.
local function Ask(run, ...)
    if type(run) ~= "function" then return nil end
    local function Check(ok, ...)
        if ok then return ... end
    end
    return Check(pcall(run, ...))
end

local function Word(text)
    if IsSecret(text) or type(text) ~= "string" or text == "" then return nil end
    return text
end

-- True only for a plain "yes" that we're allowed to read.
local function Yes(value)
    return not IsSecret(value) and value and true or false
end

-- "Night Elf Mage", or as much of it as we know
local function Describe(race, class)
    race, class = Word(race), Word(class)
    return race and class and race .. " " .. class or class or race
end

local function Fresh(item, seconds)
    return item and GetTime() - item.at <= seconds
end

---------------------------------------------------------------------------
-- Group, friends and guild
---------------------------------------------------------------------------

-- Only people you have a chat with are kept. Lists can hold hundreds of others.
local lists = {} -- what was last found in the long lists: { { key, state, zone, who }, ... }
local listsAt, listsFor, listsChanged

-- Names are tidied up once each, as that makes new text every time.
local keys, keyCount = {}, 0
local function KeyFor(name)
    if IsSecret(name) or type(name) ~= "string" then return nil end
    if keys[name] == nil then
        if keyCount >= 2000 then keys, keyCount = {}, 0 end
        keys[name], keyCount = ns.KeyFor(name) or false, keyCount + 1
    end
    return keys[name] or nil
end

local function Keep(key, state, zone, who)
    if key and ns.chats[key] then lists[#lists + 1] = { key = key, state = state, zone = zone, who = who } end
end

-- Someone can be in more than one list, so "online" wins and a missing zone is filled in.
local function Put(key, state, zone)
    if not key or not ns.chats[key] then return end
    local old = index[key]
    if not old or old.state == "offline" and state ~= "offline" then
        index[key] = { state = state, zone = zone }
    elseif old.state ~= "offline" and state ~= "offline" then
        old.zone = old.zone or zone
        if old.state == "online" then old.state = state end
    end
end

local function State(online, isAway, isBusy)
    if not online then return "offline" end
    return isBusy and "busy" or isAway and "away" or "online"
end

local function GatherGroup()
    for _, group in ipairs({ { "party", 4 }, { "raid", 40 } }) do
        for i = 1, group[2] do
            local unit = group[1] .. i
            local first, surname = Ask(UnitNameUnmodified or UnitName, unit)
            local online = Ask(UnitIsConnected, unit)
            if Word(first) and not IsSecret(surname, online) and online ~= nil then
                local map = Ask(C_Map and C_Map.GetBestMapForUnit, unit)
                local info = not IsSecret(map) and map and Ask(C_Map.GetMapInfo, map)
                Put(KeyFor(Word(surname) and first .. " " .. surname or first), State(online),
                    online and info and Word(info.name) or nil)
            end
        end
    end
end

local function GatherFriends()
    local count = Ask(C_FriendList.GetNumFriends)
    for i = 1, not IsSecret(count) and count or 0 do
        local info = Ask(C_FriendList.GetFriendInfoByIndex, i)
        if info and not IsSecret(info.connected) then
            local state = State(info.connected, Yes(info.afk), Yes(info.dnd))
            Keep(KeyFor(info.name), state, state ~= "offline" and Word(info.area) or nil)
        end
    end
end

-- Covers both the friend's Battle.net chat and the character they're playing.
local function GatherBattleNet()
    local count = Ask(BNGetNumFriends)
    for i = 1, not IsSecret(count) and count or 0 do
        local info = Ask(C_BattleNet.GetFriendAccountInfo, i)
        local game = info and info.gameAccountInfo
        if game and not IsSecret(game.isOnline) then
            local state = State(game.isOnline, Yes(info.isAFK) or Yes(game.isGameAFK), Yes(info.isDND) or Yes(game.isGameBusy))
            local character = state ~= "offline" and Word(game.characterName)
            local zone = character and Word(game.areaName) or nil
            local tag = Word(info.battleTag)
            if tag then
                Keep("bn:" .. tag:lower(), state, zone, character and Describe(game.raceName, game.className) or nil)
            end
            if character then Keep(KeyFor(character), state, zone) end
        end
    end
end

local function GatherGuild()
    if not Yes(Ask(IsInGuild)) then return end
    if not guildAt or GetTime() - guildAt >= GUILD_EVERY then
        guildAt = GetTime()
        Ask(C_GuildInfo and C_GuildInfo.GuildRoster)
    end
    local count = Ask(GetNumGuildMembers)
    for i = 1, not IsSecret(count) and count or 0 do
        local name, _, _, _, _, zone, _, _, online, status = Ask(GetGuildRosterInfo, i)
        if not IsSecret(name, online, status) and name then
            local state = State(online, status == 1, status == 2)
            Keep(KeyFor(name), state, state ~= "offline" and Word(zone) or nil)
        end
    end
end

local function Gather()
    gatheredAt = GetTime()
    local chats = 0
    for _ in pairs(ns.chats) do chats = chats + 1 end
    local age = listsAt and GetTime() - listsAt or LISTS_EVERY
    if age >= (listsChanged and LISTS_SOONER or LISTS_EVERY) or chats ~= listsFor then
        listsAt, listsFor, listsChanged, lists = GetTime(), chats, false, {}
        GatherFriends()
        GatherBattleNet()
        GatherGuild()
    end
    index = {}
    GatherGroup()
    for _, found in ipairs(lists) do
        Put(found.key, found.state, found.zone)
        if found.who and index[found.key] then index[found.key].who = found.who end
    end
end

---------------------------------------------------------------------------
-- Everyone else
---------------------------------------------------------------------------

-- Called when something shows whether a person is there, such as a whisper from them.
function ns.Heard(key, online)
    known[key] = { online = online, at = GetTime() }
    if not online then zones[key], away[key] = nil, nil end
end

-- Their automatic reply said they're "away" or "busy". Nil means they're back.
function ns.HeardAway(key, state)
    away[key] = state and { state = state, at = GetTime() } or nil
end

-- Asks the game about one person at a time, starting with the chat that's open.
local function AskNext()
    local request = C_ChatInfo.RequestCanLocalWhisperTarget
    if type(request) ~= "function" then return end
    local function Due(key, wait)
        local chat = ns.chats[key]
        return chat and chat.guid and not chat.friend and not chat.demo and not index[key]
            and not (asked[key] and GetTime() - asked[key] < wait)
    end
    local key = ns.selected and Due(ns.selected, ASK_OPEN) and ns.selected
    if not key then
        for _, other in ipairs(ns.SortedChats()) do
            if Due(other, ASK_OTHERS) then key = other break end
        end
    end
    if not key then return end
    asked[key] = GetTime()
    askedFor[ns.chats[key].guid] = key
    pcall(request, ns.chats[key].guid)
end

local function Answer(guid, status)
    if IsSecret(guid, status) then return end
    local key = askedFor[guid]
    if not key then return end
    local kinds = Enum and Enum.ChatWhisperTargetStatus or {}
    -- The game also says "offline" about some people who are online, so that answer isn't used.
    -- If a whisper can't reach them, its "No player named" message tells us for certain.
    if status == (kinds.CanWhisper or 0) or status == (kinds.CanWhisperGuild or 1) then
        ns.Heard(key, true)
    end
end

---------------------------------------------------------------------------
-- Zones from /who
---------------------------------------------------------------------------

-- The game only allows a /who search right after you click or press something, so
-- ns.LookUp must only be called from there. The result is kept out of the normal chat box.
local LISTS = { "FriendsFrame", "LFGWhoListFrame" }
local WINDOWS = { "WhoFrame", "LFGWhoListFrame" }
local search, hushed, whoAt, wasToUi, ours
local lookedUp = {}

local function WhoIsOpen()
    for _, name in ipairs(WINDOWS) do
        local window = _G[name]
        if window and window.IsVisible and window:IsVisible() then return true end
    end
    return false
end

-- Puts everything back how it was before the search.
local function FinishSearch(which)
    if not search or which and which ~= search then return end
    search = nil
    for _, window in ipairs(hushed) do window:RegisterEvent("WHO_LIST_UPDATE") end
    Ask(C_FriendList.SetWhoToUi, WhoIsOpen() or wasToUi)
end

function ns.LookUp(key)
    local chat = key and ns.chats[key]
    if not chat or chat.friend or chat.demo or search then return end
    if type(C_FriendList.SendWho) ~= "function" or ns.IsLocked() or InCombatLockdown() or WhoIsOpen() then return end
    local state, zone = ns.Status(key)
    if state == "offline" or index[key] and zone then return end
    local now = GetTime()
    if whoAt and now - whoAt < WHO_GAP or lookedUp[key] and now - lookedUp[key] < WHO_AGAIN then return end

    lookedUp[key] = now
    search, hushed = { key = key }, {}
    wasToUi = Yes(Ask(C_FriendList.GetWhoToUi))
    for _, name in ipairs(LISTS) do
        local window = _G[name]
        if window and window.IsEventRegistered and window:IsEventRegistered("WHO_LIST_UPDATE") then
            window:UnregisterEvent("WHO_LIST_UPDATE")
            hushed[#hushed + 1] = window
        end
    end
    Ask(C_FriendList.SetWhoToUi, true)
    local origin = Enum and Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Social or 1
    local this = search
    ours = true
    local ok = pcall(C_FriendList.SendWho, 'n-"' .. chat.name:gsub('"', "") .. '"', origin)
    ours = false
    if not ok then FinishSearch(this) return end
    C_Timer.After(WHO_WAIT, function() FinishSearch(this) end)
end

local function ReadSearch()
    local this = search
    if not this then return end
    local count = Ask(C_FriendList.GetNumWhoResults)
    for i = 1, not IsSecret(count) and count or 0 do
        local info = Ask(C_FriendList.GetWhoInfo, i)
        if info and ns.KeyFor(info.fullName) == this.key then
            ns.Heard(this.key, true)
            local chat = ns.chats[this.key]
            if chat then chat.who = Describe(info.raceStr, info.classStr) or chat.who end
            local zone = Word(info.area)
            zones[this.key] = zone and { zone = zone, at = GetTime() } or nil
        end
    end
    C_Timer.After(0, function() FinishSearch(this) end) -- once the other windows have had their turn
end

if C_FriendList.SendWho then
    hooksecurefunc(C_FriendList, "SendWho", function()
        whoAt = GetTime()
        if not ours then FinishSearch() end -- you searched for someone yourself, so get out of the way
    end)
end

---------------------------------------------------------------------------
-- The answer
---------------------------------------------------------------------------

-- Gives "online", "away", "busy" or "offline", and their zone. Nil means we can't tell.
function ns.Status(key)
    local chat = ns.chats[key]
    if not chat then return nil end
    if chat.demo then return "online", "Westfall" end
    local state, zone
    if index[key] then
        state, zone = index[key].state, index[key].zone
    elseif Fresh(known[key], KEEP_STATE) then
        state = known[key].online and "online" or "offline"
    end
    if not state or state == "offline" then return state end
    if state == "online" and Fresh(away[key], KEEP_AWAY) then state = away[key].state end
    if not zone and Fresh(zones[key], KEEP_ZONE) then zone = zones[key].zone end
    return state, zone
end

local LABELS = { online = "Online", away = "Away", busy = "Busy", offline = "Offline" }

function ns.StatusText(key)
    local state, zone = ns.Status(key)
    if not state then return ns.IsLocked() and "" or "Not sure if they're online" end
    return zone and LABELS[state] .. ", in " .. zone or LABELS[state]
end

-- Their race and class, if the game has told us. A spec can only be seen by inspecting
-- someone nearby, so it isn't included.
function ns.WhoTheyAre(key)
    local chat = ns.chats[key]
    if not chat then return nil end
    if chat.demo then return "Murloc Mage" end
    if chat.friend then return index[key] and index[key].who or nil end -- the character they're on now
    if not chat.who and chat.guid then
        local class, _, race = Ask(GetPlayerInfoByGUID, chat.guid)
        if Word(race) then chat.who = Describe(race, class) end
    end
    return chat.who
end

-- The line under their name: "Night Elf Mage, online in Westfall"
function ns.AboutText(key)
    local who, status = ns.WhoTheyAre(key), ns.StatusText(key)
    if not who then return status end
    if status == "" then return who end
    return who .. ", " .. status:sub(1, 1):lower() .. status:sub(2):gsub("^(%a+), in ", "%1 in ")
end

-- True if clicking could find out more than we know.
function ns.CanLookUp(key)
    local chat = key and ns.chats[key]
    if not chat or chat.friend or chat.demo or ns.IsLocked() then return false end
    return ns.Status(key) ~= "offline" and not (index[key] and index[key].zone)
end

-- Redraws the window, but only when somebody's status has changed.
local function DrawIfChanged()
    local parts = {}
    for _, key in ipairs(ns.SortedChats()) do
        if key ~= ns.LIVE then parts[#parts + 1] = key .. "=" .. ns.AboutText(key) end
    end
    local now = table.concat(parts, "\n")
    if now ~= drawn then
        drawn = now
        ns.DrawStatus()
    end
end

local function Check()
    if not ns.chats or not MrglgramFrame or not MrglgramFrame:IsShown() then return end
    if ns.IsLocked() then
        index, gatheredAt, listsAt = {}, nil, nil -- the game hides most of this in dungeons
    else
        if not gatheredAt or GetTime() - gatheredAt >= GATHER_EVERY then Gather() end
        AskNext()
    end
    DrawIfChanged()
end
C_Timer.NewTicker(1, Check)

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
    if not ns.chats then return end
    if event == "WHO_LIST_UPDATE" then
        ReadSearch()
    elseif event == "CAN_LOCAL_WHISPER_TARGET_RESPONSE" then
        Answer(...)
    else -- a friend or guildmate came online, went offline or changed
        listsChanged = true
        return
    end
    if MrglgramFrame:IsShown() then DrawIfChanged() end
end)
frame:RegisterEvent("WHO_LIST_UPDATE")
for _, event in ipairs({ "CAN_LOCAL_WHISPER_TARGET_RESPONSE", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE",
    "FRIENDLIST_UPDATE", "GUILD_ROSTER_UPDATE" }) do
    pcall(frame.RegisterEvent, frame, event)
end
