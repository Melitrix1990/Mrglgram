-- Mrglgram: Search
-- Suggests names while you type in the "Whisper someone new" box.
-- Addons can't look up every player, so the names come from your chats, friends, guild,
-- group, and people who have spoken in chat since you logged in.

local _, ns = ...

local ROWS, ROW, WIDTH = 6, 28, 270
local FRESH = 5      -- seconds before the list of names is made again
local MAX_SEEN = 300 -- names remembered from chat

local IsSecret = ns.IsSecret
local people, madeAt = {}, nil
local menu, box, pick
local marked = 0 -- the row chosen with the arrow keys

---------------------------------------------------------------------------
-- People who have spoken in chat (forgotten when you log out)
---------------------------------------------------------------------------

local seen, order = {}, {}

local listener = CreateFrame("Frame")
for _, event in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD" }) do
    listener:RegisterEvent(event)
end
listener:SetScript("OnEvent", function(_, _, _, sender)
    local key, name = ns.KeyFor(sender)
    if not key or seen[key] then return end
    seen[key] = name
    table.insert(order, key)
    if #order > MAX_SEEN then seen[table.remove(order, 1)] = nil end
end)

---------------------------------------------------------------------------
-- Gathering names
---------------------------------------------------------------------------

-- The first place a name is found decides its label, so the closest people come first.
local function Gather()
    local found = {}
    people = {}
    local function Add(name, label, class, offline)
        local key, clean = ns.KeyFor(name)
        if not key or found[key] then return end
        if IsSecret(class) or type(class) ~= "string" then class = nil end
        if IsSecret(offline) then offline = false end
        found[key] = true
        table.insert(people, { key = key, name = clean, target = clean, label = label, class = class,
            offline = offline and true or false, place = #people })
    end

    -- Your own name is never suggested.
    local first, surname = (UnitNameUnmodified or UnitName)("player")
    if not IsSecret(first, surname) and first then
        found[ns.KeyFor(surname and surname ~= "" and first .. " " .. surname or first) or ""] = true
    end

    for _, key in ipairs(ns.SortedChats(true)) do
        local chat = ns.Chat(key)
        if key ~= ns.LIVE and not chat.demo and not chat.friend then Add(chat.name, "Chat", chat.class) end
    end

    for i = 1, C_FriendList.GetNumFriends() or 0 do
        local info = C_FriendList.GetFriendInfoByIndex(i)
        if info then Add(info.name, "Friend", nil, not IsSecret(info.connected) and not info.connected) end
    end

    for i = 1, BNGetNumFriends() or 0 do
        local info = C_BattleNet.GetFriendAccountInfo(i)
        local tag = info and info.battleTag
        if not IsSecret(tag) and type(tag) == "string" and tag ~= "" then
            local game = info.gameAccountInfo
            local character = game and ns.CleanName(game.characterName)
            local offline = game and not IsSecret(game.isOnline) and game.isOnline == false
            table.insert(people, { key = tag:lower(), name = tag:match("^[^#]+"), target = tag, label = "Battle.net",
                also = character and character:lower(), offline = offline or false, place = #people })
        end
    end

    for _, group in ipairs({ { "party", 4 }, { "raid", 40 } }) do
        for i = 1, group[2] do
            local name, last = (UnitNameUnmodified or UnitName)(group[1] .. i)
            if not IsSecret(name, last) and name then
                Add(last and last ~= "" and name .. " " .. last or name, "Group")
            end
        end
    end

    if IsInGuild() then
        for i = 1, GetNumGuildMembers() or 0 do
            local name, _, _, _, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
            Add(name, "Guild", class, not IsSecret(online) and not online)
        end
    end

    for i = #order, 1, -1 do Add(seen[order[i]], "Seen in chat") end
    madeAt = GetTime()
end

---------------------------------------------------------------------------
-- Matching
---------------------------------------------------------------------------

-- True if the two words are the same apart from one wrong, missing or extra letter.
local function OneLetterOff(a, b)
    if math.abs(#a - #b) > 1 then return false end
    local i = 1
    while i <= #a and i <= #b and a:byte(i) == b:byte(i) do i = i + 1 end
    return a:sub(i + 1) == b:sub(i + 1) or a:sub(i) == b:sub(i + 1) or a:sub(i + 1) == b:sub(i)
end

local function StartsNearly(name, typed)
    for length = #typed - 1, #typed + 1 do
        if OneLetterOff(name:sub(1, length), typed) then return true end
    end
    return false
end

-- Lower is better, and nil means it doesn't match.
local function Score(name, typed)
    if name:sub(1, #typed) == typed then return 1 end
    if name:find(" " .. typed, 1, true) then return 2 end
    if #typed >= 2 and name:find(typed, 1, true) then return 3 end
    if #typed >= 4 then
        local surname = name:match(" (.+)$")
        if StartsNearly(name, typed) or surname and StartsNearly(surname, typed) then return 4 end
    end
end

local function Matches(typed)
    if not madeAt or GetTime() - madeAt > FRESH then Gather() end
    local list = {}
    for _, person in ipairs(people) do
        local score = Score(person.key, typed)
        local also = person.also and Score(person.also, typed)
        if also and (not score or also < score) then score = also end
        if score then
            person.score = score
            table.insert(list, person)
        end
    end
    table.sort(list, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        if a.offline ~= b.offline then return b.offline end
        return a.place < b.place
    end)
    return list
end

---------------------------------------------------------------------------
-- The list under the box
---------------------------------------------------------------------------

local function Mark(number)
    marked = number
    for i, row in ipairs(menu.rows) do ns.Paint(row.fill, i == marked and "soft" or "list") end
end

local function Choose(row)
    menu:Hide()
    pick(row.target)
end

local function Build()
    menu = CreateFrame("Frame", nil, box)
    menu:SetFrameStrata("DIALOG")
    menu:SetWidth(WIDTH)
    menu:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -4)
    menu:EnableMouse(true)
    ns.Box(menu, "list", "line")
    menu.none = ns.Text(menu, 12, "faint")
    menu.none:SetPoint("TOPLEFT", 12, -10)
    menu.none:SetWidth(WIDTH - 24)
    menu.none:SetText("No names like that in your chats, friends, guild or group. Type their full name and press Enter.")
    menu.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, menu)
        row:SetSize(WIDTH - 12, ROW)
        row:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ROW)
        ns.Box(row, "list")
        row.label = ns.Text(row, 11, "faint")
        row.label:SetPoint("RIGHT", -8, 0)
        row.name = ns.Text(row, 13)
        row.name:SetPoint("LEFT", 8, 0)
        row.name:SetWordWrap(false)
        row:SetScript("OnEnter", function() Mark(i) end)
        row:SetScript("OnClick", Choose)
        menu.rows[i] = row
    end
    menu:Hide()
end

local function Draw()
    local typed = (ns.CleanName(box:GetText()) or ""):lower()
    if typed == "" or not box:HasFocus() then
        menu:Hide()
        return
    end
    local list = Matches(typed)
    local count = math.min(#list, ROWS)
    for i, row in ipairs(menu.rows) do
        local person = list[i]
        row:SetShown(person ~= nil)
        if person then
            row.target = person.target
            row.label:SetText(person.offline and person.label .. ", offline" or person.label)
            row.name:SetWidth(WIDTH - 36 - row.label:GetStringWidth())
            row.name:SetText(person.name)
            ns.Paint(row.name, ns.NameColor(person))
        end
    end
    menu.none:SetShown(count == 0)
    menu:SetHeight(count == 0 and menu.none:GetStringHeight() + 20 or 12 + count * ROW)
    Mark(0)
    menu:Show()
end

local function Move(step)
    if not menu:IsShown() then return end
    local count = 0
    for _, row in ipairs(menu.rows) do if row:IsShown() then count = count + 1 end end
    if count > 0 then Mark((marked - 1 + step) % count + 1) end
end

-- Adds suggestions to a text box. "choose" is called with the name that was picked or typed.
function ns.AddSuggestions(input, choose)
    box, pick = input, choose
    Build()
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        Draw()
    end)
    box:SetScript("OnEditFocusGained", function()
        madeAt = nil
        if IsInGuild() then C_GuildInfo.GuildRoster() end -- asks the game for an up to date guild list
        Draw()
    end)
    box:SetScript("OnEditFocusLost", function()
        C_Timer.After(0.2, function() -- leaves time for a click on a name to count
            if not box:HasFocus() then menu:Hide() end
        end)
    end)
    if box.SetAltArrowKeyMode then box:SetAltArrowKeyMode(false) end
    box:SetScript("OnArrowPressed", function(_, key)
        if key == "DOWN" then Move(1) elseif key == "UP" then Move(marked == 0 and 0 or -1) end
    end)
    box:SetScript("OnTabPressed", function() Move(1) end)
    box:SetScript("OnEnterPressed", function(self)
        local row = menu:IsShown() and menu.rows[marked]
        if row then Choose(row) else choose(self:GetText()) end
    end)
end
