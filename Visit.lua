-- Mrglgram: Visit
-- Lets two Mrglgram users see each other's murlocs. When you whisper someone, their
-- Mrglgram quietly receives your murloc's name, colour, stage and hat, and sends theirs back.
-- People without Mrglgram never see anything. It can be switched off in Settings.

local _, ns = ...

local PREFIX = "Mrglgram"
local VERSION = "1"
local HELLO_AGAIN = 1800 -- seconds before saying hello to the same person again
local ANSWER_AGAIN = 20  -- seconds between answers to the same person

local KINDS = { "glasses", "neck", "hand", "cape", "nest" } -- only add to the end of this

local greeted, answered = {}, {}

-- kind is "H" (hello, please show me yours) or "C" (here's mine)
local function SendCard(kind, target)
    local murloc = ns.db.murloc
    local name = murloc.name:gsub("~", "")
    local card = table.concat({ VERSION, kind, name, murloc.color, ns.MurlocStage(), ns.UsualHat() or "" }, "~")
    C_ChatInfo.SendAddonMessage(PREFIX, card, "WHISPER", target)

    -- Accessories go separately, because version 1.0.0 wouldn't understand a longer card.
    if not next(murloc.wear) then return end
    local parts = { VERSION, "W" }
    for _, kind in ipairs(KINDS) do parts[#parts + 1] = murloc.wear[kind] or "" end
    C_ChatInfo.SendAddonMessage(PREFIX, table.concat(parts, "~"), "WHISPER", target)
end

-- What a friend's murloc has on. Only things from the shop get through.
local function ReadWear(text)
    local version, list = text:match("^(%d+)~W~([%a~]*)$")
    if version ~= VERSION then return nil end
    local wear, i = {}, 0
    for id in (list .. "~"):gmatch("(%a*)~") do
        i = i + 1
        if KINDS[i] and ns.IsKind(id, KINDS[i]) then wear[KINDS[i]] = id end
    end
    return wear
end

-- Never trust what arrives: only known colours, stages and hats get through.
local function ReadCard(text)
    local version, kind, name, color, stage, hat = text:match("^(%d+)~(%u)~([^~]*)~(%a+)~(%d)~(%a*)$")
    if version ~= VERSION or (kind ~= "H" and kind ~= "C") then return nil end
    stage = tonumber(stage)
    if not ns.STAGES[stage] then return nil end
    local known = false
    for _, other in ipairs(ns.MURLOC_COLORS) do known = known or other == color end
    if not known then return nil end
    name = name:gsub("[|%c]", "")
    if name == "" or #name > 64 then name = "Murloc" end
    return kind, { name = name, color = color, stage = stage, hat = ns.CanWear(hat) and hat or nil }
end

-- Called after one of your whispers has arrived, so we know the other person is online.
function ns.SayHello(key, target)
    if not ns.db.share or not ns.db.pet or ns.IsLocked() then return end
    if greeted[key] and GetTime() - greeted[key] < HELLO_AGAIN then return end
    greeted[key] = GetTime()
    SendCard("H", target)
end

-- Your murloc looks different now, so show friends again next time you whisper them.
function ns.MurlocChanged()
    greeted = {}
end

local function Receive(text, sender)
    if not ns.db.share then return end
    local wear = ReadWear(text)
    if wear then
        local from = ns.KeyFor(sender)
        local chat = from and ns.chats[from]
        if chat and chat.murloc then
            chat.murloc.wear = wear
            ns.DrawMurloc()
            ns.Refresh(from)
        end
        return
    end
    local kind, card = ReadCard(text)
    local key = kind and ns.KeyFor(sender)
    if not key then return end

    local now = GetTime()
    if kind == "H" and ns.db.pet and not ns.IsLocked() and not (answered[key] and now - answered[key] < ANSWER_AGAIN) then
        answered[key] = now
        SendCard("C", sender)
    end

    -- The hello can arrive just before the whisper that started the chat.
    local chat = ns.GetChat(sender)
    local isNew = not chat.murloc
    chat.murloc = card
    if isNew and ns.db.pet then
        ns.AddMessage(key, "note", chat.name .. "'s murloc " .. card.name .. " came to visit")
    end
    ns.DrawMurloc()
    ns.Refresh(key)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
    if ns.IsSecret(prefix, text, channel, sender) then return end
    if prefix == PREFIX and channel == "WHISPER" and ns.db and ns.chats then Receive(text, sender) end
end)
C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
