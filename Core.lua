-- Mrglgram: Core
-- Listens for whispers, remembers them, and sends your replies.
-- Everything you can see on screen lives in Window.lua.

local ADDON, ns = ...

local MAX_MESSAGES = 200 -- kept for each person
local MAX_CHATS = 100    -- kept for each of your characters
local CONFIRM_SECONDS = 6
local BESTIE_WHISPERS = 10 -- you need to have sent someone this many first

ns.waiting = {} -- whispers sent, but not yet confirmed by the game
ns.bnIDs = {}   -- Battle.net friends: the game gives each a new number every session

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

-- In dungeons and raids the game hides chat from addons by making it "secret".
-- Even comparing a secret value causes an error, so always check this first.
function ns.IsSecret(...)
    if not issecretvalue then return false end
    for i = 1, select("#", ...) do
        if issecretvalue((select(i, ...))) then return true end
    end
    return false
end
local IsSecret = ns.IsSecret

-- True while the game is blocking addons from using chat.
function ns.IsLocked()
    local check = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not check then return false end
    local ok, locked = pcall(check)
    if not ok then return false end
    if IsSecret(locked) then return true end
    return locked and true or false
end

function ns.Print(text)
    print("|cffff7db0Mrglgram:|r " .. text)
end

local function Trim(text)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Forever names are "First Surname". The game sometimes joins them with a hyphen,
-- or adds a server code such as "-CAMWOWEU4Realm7". This gives one tidy spelling.
function ns.CleanName(name)
    if IsSecret(name) or type(name) ~= "string" then return nil end
    name = Trim(name):gsub("%s+", " ")
    if name == "" then return nil end

    local person = name:match("^(%S+ %S+)%-.+$")
    if person then return person end

    local base, tail = name:match("^(.+)%-([^%-]+)$")
    if base and (tail:find("%d") or tail:lower():find("^camwow")) then
        name = base
    end
    if not name:find(" ", 1, true) then
        local first, surname = name:match("^(.+)%-([^%-]+)$")
        if first then name = first .. " " .. surname end
    end
    return name
end

-- The label a chat is stored under, so capital letters never make a second chat.
function ns.KeyFor(name)
    local clean = ns.CleanName(name)
    return clean and clean:lower(), clean
end

---------------------------------------------------------------------------
-- Chats
---------------------------------------------------------------------------

local function Changed(key, isNew)
    if ns.Refresh then ns.Refresh(key, isNew) end
end

-- While the game blocks addons (dungeons and raids), whispers are collected in one
-- temporary chat called ns.live. It is never saved.
ns.LIVE = "*live"
function ns.Chat(key)
    if key == ns.LIVE then return ns.live end
    return ns.chats[key]
end

local function RemoveOldestChat()
    local count, oldestKey, oldestTime = 0, nil, nil
    local besties = ns.Besties() -- these are never removed
    for key, chat in pairs(ns.chats) do
        count = count + 1
        if key ~= ns.selected and not besties[key] and (not oldestTime or chat.last < oldestTime) then
            oldestKey, oldestTime = key, chat.last
        end
    end
    if count > MAX_CHATS and oldestKey then ns.chats[oldestKey] = nil end
end

-- Finds the chat stored under this key, or starts one.
local function ChatFor(key, name)
    local chat = ns.chats[key]
    if not chat then
        chat = { name = name, messages = {}, unread = 0, last = time() }
        ns.chats[key] = chat
        RemoveOldestChat()
    end
    return chat, key
end

function ns.GetChat(name)
    local key, clean = ns.KeyFor(name)
    if not key then return nil end
    return ChatFor(key, clean)
end

-- Battle.net friends are stored by BattleTag, because their number keeps changing.
function ns.GetFriendChat(id)
    local ok, info = pcall(C_BattleNet.GetAccountInfoByID, id)
    local tag = ok and info and info.battleTag
    if IsSecret(tag) or type(tag) ~= "string" or tag == "" then tag = nil end
    local key = tag and "bn:" .. tag:lower() or "bn:#" .. id
    local chat = ChatFor(key, tag and tag:match("^[^#]+") or "Battle.net friend")
    chat.friend = true
    chat.tag = tag
    ns.bnIDs[key] = id
    return chat, key
end

-- Finds the number the game is using for this BattleTag right now.
local function FindFriend(tag)
    if not (tag and BNGetNumFriends and C_BattleNet) then return nil end
    for i = 1, BNGetNumFriends() do
        local info = C_BattleNet.GetFriendAccountInfo(i)
        if info and not IsSecret(info.battleTag, info.bnetAccountID)
            and type(info.battleTag) == "string" and info.battleTag:lower() == tag:lower() then
            return info.bnetAccountID
        end
    end
end

-- The number the game is using for a friend you have a chat with.
function ns.FriendID(chat)
    return FindFriend(chat.tag)
end

-- Starts a chat from a typed name: "First Surname", or a BattleTag such as "Name#1234".
function ns.StartChat(name)
    name = Trim(name)
    if not name:find("#", 1, true) then return ns.GetChat(name) end
    local id = FindFriend(name)
    if id then return ns.GetFriendChat(id) end
    ns.Print(name .. " isn't on your Battle.net friends list.")
end

-- kind is "in" (from them), "out" (from you) or "note" (from Mrglgram).
-- "when" is only given for whispers saved late, after a dungeon.
function ns.AddMessage(key, kind, text, when)
    local chat = ns.chats[key]
    if not chat then return end
    chat.last = when or time()
    chat.closed = nil -- a closed chat comes back to the list
    chat.reacted = nil
    table.insert(chat.messages, { kind = kind, text = text, time = chat.last })
    while #chat.messages > MAX_MESSAGES do table.remove(chat.messages, 1) end
    if kind == "out" and not chat.demo then chat.sent = (chat.sent or 0) + 1 end
    if kind ~= "note" then
        if not chat.demo then ns.GrowMurloc() end
        ns.CheerMurloc()
    end
    if kind == "in" and not when then ns.PlaySound() end
    if kind == "in" and not (ns.IsReading and ns.IsReading(key)) then
        chat.unread = chat.unread + 1
    end
    Changed(key, kind == "in" and not when)
end

-- The three people you have whispered most, as { [key] = true }.
function ns.Besties()
    local keys, besties = {}, {}
    for key, chat in pairs(ns.chats) do
        if (chat.sent or 0) >= BESTIE_WHISPERS then keys[#keys + 1] = key end
    end
    table.sort(keys, function(a, b)
        local x, y = ns.chats[a].sent, ns.chats[b].sent
        if x == y then return a < b end
        return x > y
    end)
    for i = 1, math.min(3, #keys) do besties[keys[i]] = true end
    return besties
end

-- Takes a chat off the list and keeps its messages. It comes back when either of you
-- whispers again, or when you open it from the box at the top.
function ns.CloseChat(key)
    local chat = ns.chats[key]
    if not chat then return end
    ns.MarkRead(key)
    chat.closed = true
    if ns.selected == key then
        ns.ShowHome()
    else
        Changed()
    end
end

function ns.DeleteChat(key)
    ns.chats[key] = nil
    ns.ForgetDraft(key)
    if ns.selected == key then ns.selected = nil end
    Changed()
end

function ns.MarkRead(key)
    local chat = ns.Chat(key)
    if chat then chat.unread, chat.reacted = 0, nil end
end

function ns.TotalUnread()
    local total = 0
    for _, chat in pairs(ns.chats) do total = total + chat.unread end
    if ns.live then total = total + ns.live.unread end
    return total
end

-- Chat keys, newest first. Closed chats are left out unless you ask for all of them.
function ns.SortedChats(all)
    local keys = {}
    for key, chat in pairs(ns.chats) do
        if all or not chat.closed then keys[#keys + 1] = key end
    end
    table.sort(keys, function(a, b)
        local x, y = ns.chats[a].last, ns.chats[b].last
        if x == y then return a < b end
        return x > y
    end)
    if ns.live then table.insert(keys, 1, ns.LIVE) end
    return keys
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------

local function TakeWaiting(key)
    for i, item in ipairs(ns.waiting) do
        if item.key == key then return table.remove(ns.waiting, i) end
    end
end

-- Returns true if the whisper was handed to the game.
function ns.Send(key, text)
    local chat = ns.chats[key]
    text = Trim(text or "")
    if not chat or text == "" then return false end

    if chat.demo then -- the pretend friend from "/mrgl test": nothing is really sent
        ns.AddMessage(key, "out", text)
        C_Timer.After(1, function() ns.AddMessage(key, "in", "mrgl mrgl!") end)
        C_Timer.After(2, function() ns.DemoReact(key) end)
        return true
    end
    if ns.IsLocked() then return false end

    local friendID
    if chat.friend then
        friendID = ns.bnIDs[key] or FindFriend(chat.tag)
        if not friendID then
            ns.AddMessage(key, "note", chat.name .. " isn't on your Battle.net friends list.")
            return false
        end
    end

    local item = { key = key, text = text }
    table.insert(ns.waiting, item)
    if friendID then
        local send = C_BattleNet.SendWhisper or BNSendWhisper
        send(friendID, text)
    else
        local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
        send(text, "WHISPER", nil, chat.name)
    end

    -- The game confirms each whisper. If it stays quiet, say so.
    C_Timer.After(CONFIRM_SECONDS, function()
        for i, other in ipairs(ns.waiting) do
            if other == item then
                table.remove(ns.waiting, i)
                ns.AddMessage(item.key, "note", "This might not have been delivered: " .. text)
                return
            end
        end
    end)
    return true
end

---------------------------------------------------------------------------
-- Listening
---------------------------------------------------------------------------

-- Remembers who someone is for the right click menu, and their class for the colour of their name.
local function LearnClass(chat, guid)
    if IsSecret(guid) or type(guid) ~= "string" or guid == "" then return end
    chat.guid = guid
    if chat.class then return end
    if not GetPlayerInfoByGUID then return end
    local ok, _, class = pcall(GetPlayerInfoByGUID, guid)
    if ok and not IsSecret(class) and type(class) == "string" then chat.class = class end
end

ns.lastLine = {} -- the game's number for the last whisper from each person, used for reports

local events = {}

-- In dungeons and raids we may show a whisper, but not read it: we can't tell who it is
-- from or save it. So we show it live, remember the game's line number for it, and
-- fetch the real text afterwards (see CatchUp below).
local held = {}

local function Hold(kind, isFriend, text, name, ...)
    local line, friendID = select(9, ...), select(11, ...)
    if not IsSecret(line) and type(line) == "number" then
        if IsSecret(friendID) then friendID = nil end
        held[#held + 1] = { kind = kind, line = line, time = time(), isFriend = isFriend, id = friendID, tries = 0 }
    end

    ns.live = ns.live or { name = "Dungeon whispers", messages = {}, unread = 0 }
    table.insert(ns.live.messages, { kind = kind, name = name, text = text })
    while #ns.live.messages > 30 do table.remove(ns.live.messages, 1) end
    if kind == "in" then
        ns.PlaySound()
        if not ns.IsReading(ns.LIVE) then ns.live.unread = ns.live.unread + 1 end
    end
    Changed(ns.LIVE, kind == "in")

    -- If the normal chat box isn't showing whispers right now, pass it on there too.
    if ns.hiding then
        local format = kind == "in" and "[%s] whispers: %s" or "To [%s]: %s"
        DEFAULT_CHAT_FRAME:AddMessage(string.format(format, name, text), 1, 0.5, 1)
    end
end

-- Finds a Battle.net friend by the name the game shows for them.
local function FindFriendByName(name)
    for i = 1, BNGetNumFriends() do
        local info = C_BattleNet.GetFriendAccountInfo(i)
        if info and not IsSecret(info.accountName, info.bnetAccountID) and info.accountName == name then
            return info.bnetAccountID
        end
    end
end

-- Tries to move one held whisper into the right person's chat.
-- Returns true when finished with it, plus the chat's key if it worked.
local function FileHeld(item)
    item.tries = item.tries + 1
    local text = C_ChatInfo.GetChatLineText(item.line)
    local name = C_ChatInfo.GetChatLineSenderName(item.line)
    if IsSecret(text, name) or type(text) ~= "string" or type(name) ~= "string" or text == "" then
        return item.tries >= 30
    end
    local _, key
    if item.isFriend then
        local id = item.id or FindFriendByName(name)
        if id then _, key = ns.GetFriendChat(id) end
    else
        _, key = ns.GetChat(name)
    end
    if not key then return true end
    if item.kind == "in" then ns.lastFrom = key end
    ns.AddMessage(key, item.kind, text, item.time)
    return true, key
end

-- Once the game allows it again, saves everything that arrived in the dungeon.
local function CatchUp()
    if not ns.live or ns.IsLocked() then return end
    local waiting, lastKey, missed = {}, nil, 0
    for _, item in ipairs(held) do
        local ok, done, key = pcall(FileHeld, item)
        if ok and not done then
            waiting[#waiting + 1] = item
        elseif key and ok then
            lastKey = key
        elseif item.kind == "in" then
            missed = missed + 1
        end
    end
    held = waiting
    if missed > 0 then
        ns.Print("couldn't save " .. missed .. " of the whispers from that dungeon, but you can still read them in the normal chat box.")
    end
    if #held == 0 then
        ns.live = nil
        ns.CloseLive(lastKey)
    end
end

function events.CHAT_MSG_WHISPER(text, sender, ...)
    local chat, key
    if not IsSecret(text, sender) then chat, key = ns.GetChat(sender) end
    if not chat then
        Hold("in", false, text, sender, ...)
        return
    end
    LearnClass(chat, (select(10, ...)))
    local line = select(9, ...)
    if not IsSecret(line) then ns.lastLine[key] = line end
    ns.lastFrom = key
    ns.Heard(key, true)
    ns.HeardAway(key, nil)
    ns.AddMessage(key, "in", text)
end

function events.CHAT_MSG_WHISPER_INFORM(text, target, ...)
    local key
    if not IsSecret(text, target) then key = ns.KeyFor(target) end
    if not key then
        Hold("out", false, text, target, ...)
        return
    end

    -- If you typed the name a little differently, move that empty chat to the real name.
    if not TakeWaiting(key) then
        for i, item in ipairs(ns.waiting) do
            local old = ns.chats[item.key]
            if item.text == text and old and #old.messages == 0 then
                table.remove(ns.waiting, i)
                ns.chats[item.key] = nil
                if ns.selected == item.key then ns.selected = key end
                break
            end
        end
    end

    local chat = ns.GetChat(target)
    LearnClass(chat, (select(10, ...)))
    ns.Heard(key, true)
    ns.AddMessage(key, "out", text)
    ns.SayHello(key, target)
end

-- Battle.net names are hidden from addons, so these go by the friend's number instead.
local function FriendID(text, ...)
    local id = select(11, ...)
    if IsSecret(text, id) or type(id) ~= "number" or id == 0 then return nil end
    return id
end

function events.CHAT_MSG_BN_WHISPER(text, sender, ...)
    local id = FriendID(text, ...)
    if not id then
        Hold("in", true, text, sender, ...)
        return
    end
    local _, key = ns.GetFriendChat(id)
    ns.lastFrom = key
    ns.AddMessage(key, "in", text)
end

function events.CHAT_MSG_BN_WHISPER_INFORM(text, target, ...)
    local id = FriendID(text, ...)
    if not id then
        Hold("out", true, text, target, ...)
        return
    end
    local _, key = ns.GetFriendChat(id)
    TakeWaiting(key)
    ns.AddMessage(key, "out", text)
end

function events.CHAT_MSG_BN_WHISPER_PLAYER_OFFLINE(text, _, ...)
    local id = FriendID(text, ...)
    if not id then return end
    local chat, key = ns.GetFriendChat(id)
    TakeWaiting(key)
    ns.AddMessage(key, "note", chat.name .. " is offline.")
end

local function AutoReply(label, state)
    return function(text, sender)
        if IsSecret(text, sender) then return end
        local key = ns.KeyFor(sender)
        if not key or not ns.chats[key] then return end
        ns.HeardAway(key, state)
        ns.AddMessage(key, "note", label .. text)
    end
end
events.CHAT_MSG_AFK = AutoReply("Away: ", "away")
events.CHAT_MSG_DND = AutoReply("Busy: ", "busy")

-- Turns the game's "No player named '%s'..." text into a search pattern.
local notFound
function events.CHAT_MSG_SYSTEM(text)
    if #ns.waiting == 0 or IsSecret(text) or type(text) ~= "string" then return end
    if not notFound and type(ERR_CHAT_PLAYER_NOT_FOUND_S) == "string" then
        notFound = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S
            :gsub("%%s", "\1"):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("\1", "(.+)") .. "$"
    end
    local key = notFound and ns.KeyFor(text:match(notFound))
    if key and TakeWaiting(key) then
        ns.Heard(key, false)
        ns.AddMessage(key, "note", ns.chats[key].name .. " isn't online, or the name is spelled differently.")
    end
end

---------------------------------------------------------------------------
-- Keeping whispers out of the normal chat box
---------------------------------------------------------------------------

local WHISPERS = {
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
}
local paused = {} -- what we switched off, so exactly that can be switched back on

local function PauseWhispers(frame)
    if not frame then return end
    for _, event in ipairs(WHISPERS) do
        if frame:IsEventRegistered(event) then
            frame:UnregisterEvent(event)
            paused[frame] = paused[frame] or {}
            paused[frame][event] = true
        end
    end
end

-- The reply key (usually R) opens Mrglgram instead of the normal chat box.
local replyButton = CreateFrame("Button", "MrglgramReplyButton", UIParent)
replyButton:RegisterForClicks("AnyUp")
replyButton:SetScript("OnClick", function() ns.Reply() end)
local replyOn = false

local function UpdateReplyKey(on)
    if on == replyOn or InCombatLockdown() then return end
    replyOn = on
    ClearOverrideBindings(replyButton)
    if not on then return end
    for _, key in ipairs({ GetBindingKey("REPLY") }) do
        SetOverrideBindingClick(replyButton, false, key, "MrglgramReplyButton")
    end
end

-- Whispers go back to the normal chat box whenever the game blocks addon chat.
function ns.UpdateHiding(aboutToLock)
    ns.hiding = ns.db.hide and not aboutToLock and not ns.IsLocked()
    if ns.hiding then
        for _, name in ipairs(CHAT_FRAMES or {}) do PauseWhispers(_G[name]) end
        PauseWhispers(FloatingChatFrameManager) -- this one opens a new tab for each whisper
    else
        for frame, list in pairs(paused) do
            for event in pairs(list) do frame:RegisterEvent(event) end
        end
        paused = {}
    end
    UpdateReplyKey(ns.hiding)
end
events.PLAYER_ENTERING_WORLD = function() ns.UpdateHiding() end
-- Fires just before the game starts blocking addons, and just after it stops.
-- kind 0 is ordinary combat, which doesn't affect chat. state 0 means it stopped.
function events.ADDON_RESTRICTION_STATE_CHANGED(kind, state)
    if kind ~= 0 then ns.UpdateHiding(state ~= 0) end
end
-- The game switches whispers back on when chat windows change, so wait for it to finish.
events.UPDATE_CHAT_WINDOWS = function() C_Timer.After(0, function() ns.UpdateHiding() end) end

---------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------

local FOLDER = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.SOUNDS = {
    { id = "bubble", name = "Bubbles", file = FOLDER .. "bubble.mp3" },
    { id = "gurgle", name = "Gurgle", file = FOLDER .. "gurgle.mp3" },
    { id = "chime", name = "Chime", kit = 3081 }, -- the game's own whisper sound
    { id = "off", name = "Off" },
}

local lastSound = 0
function ns.PlaySound(now)
    if not now and GetTime() - lastSound < 1 then return end
    lastSound = GetTime()
    for _, sound in ipairs(ns.SOUNDS) do
        if sound.id == ns.db.sound then
            -- "Master" means you hear it even with sound effects turned off.
            if sound.file then PlaySoundFile(sound.file, "Master") end
            if sound.kit then PlaySound(sound.kit, "Master") end
        end
    end
end

---------------------------------------------------------------------------
-- Starting up
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, ...)
    if event ~= "ADDON_LOADED" then
        events[event](...)
        return
    end
    if ... ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")

    MrglgramDB = MrglgramDB or {}
    MrglgramCharDB = MrglgramCharDB or {}
    ns.db = MrglgramDB
    if not ns.db.version then -- new, or coming from version 0.1
        ns.db.version = 2
        ns.db.hide = true
        ns.db.sound = "bubble"
        ns.db.theme = 1
    end
    ns.db.murloc = ns.db.murloc or { name = "Gurglebee", color = "blue", whispers = 0 }
    ns.db.murloc.wear = ns.db.murloc.wear or {} -- what it has on, apart from its hat
    ns.db.shells = ns.db.shells or ns.db.murloc.whispers -- shells for whispers already sent
    ns.db.owned = ns.db.owned or {}
    ns.db.out = ns.db.out or {}
    ns.db.home = ns.db.home or "tide" -- where your murloc lives
    ns.db.homes = ns.db.homes or { tide = 1 } -- the places you own, and 1 to 3 for their upgrades
    ns.db.keepsakes = ns.db.keepsakes or {}
    ns.db.opened = ns.db.opened or 0 -- presents
    ns.db.album = ns.db.album or {} -- murlocs you raised before this one
    ns.db.before = ns.db.before or 0 -- and all the whispers that went into them
    ns.db.best = ns.db.best or 0 -- ball hits in a row
    ns.db.caught = ns.db.caught or 0
    for _, choice in ipairs({ "pet", "share", "stickers", "outfits", "minimap" }) do
        if ns.db[choice] == nil then ns.db[choice] = true end
    end
    MrglgramCharDB.chats = MrglgramCharDB.chats or {}
    ns.chats = MrglgramCharDB.chats
    for key, chat in pairs(ns.chats) do
        if chat.friend and not chat.tag then ns.chats[key] = nil end -- can't be found again
        if not chat.sent then -- from before version 0.5
            chat.sent = 0
            for _, message in ipairs(chat.messages) do
                if message.kind == "out" and not chat.demo then chat.sent = chat.sent + 1 end
            end
        end
    end

    ns.BuildWindow()
    ns.UpdateHiding()
    C_Timer.NewTicker(1, function()
        ns.UpdateHiding()
        CatchUp()
    end)
    for name in pairs(events) do self:RegisterEvent(name) end
    ns.Refresh()
end)

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------

function ns.Demo()
    local chat, key = ns.GetChat("Pebblefin Tidewhistle")
    chat.demo = true
    chat.class = "SHAMAN"
    chat.murloc = { name = "Splashy", color = "pink", stage = 4, hat = "flower" }
    ns.AddMessage(key, "in", "mrgl! are you still in Westfall?")
    C_Timer.After(1.5, function()
        ns.AddMessage(key, "in", "this is just a test btw, nobody will see it if you reply")
    end)
    return chat, key
end

local commands = {
    [""] = function() ns.Toggle() end,
    test = function() ns.Demo() end,
    settings = function() ns.OpenSettings() end,
    shop = function() ns.OpenPage("shop") end,
    play = function() ns.OpenPage("play") end,
    album = function() ns.OpenPage("album") end,
    reset = function() ns.ResetPosition() end,
}

SLASH_MRGLGRAM1 = "/mrgl"
SLASH_MRGLGRAM2 = "/mrglgram"
SlashCmdList.MRGLGRAM = function(input)
    local run = commands[Trim(input or ""):lower()]
    if run then return run() end
    ns.Print("these are the commands you can use:")
    print("  /mrgl - open or close the window")
    print("  /mrgl test - get a test whisper")
    print("  /mrgl settings - change your theme, murloc and sounds")
    print("  /mrgl shop - buy outfits, decorations and backgrounds")
    print("  /mrgl play - play with your murloc")
    print("  /mrgl album - see the murlocs you've raised")
    print("  /mrgl reset - put the window back where it started")
end
