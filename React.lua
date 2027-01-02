-- Mrglgram: React
-- Lets you react to a whisper with a little murloc face.
-- The reaction is sent quietly, so only people who use Mrglgram can see it.

local _, ns = ...

local PREFIX, VERSION = "Mrglgram", "1"
local SIZE, GAP = 36, 4
local LOOK_BACK = 80 -- only this many messages are searched
local TRY_AGAIN = 2

ns.REACTIONS = { "heart", "laugh", "wow", "sad", "grumpy", "party" }
local allowed = { none = true }
for _, id in ipairs(ns.REACTIONS) do allowed[id] = true end

local IsSecret = ns.IsSecret
-- The plain set is for the Forever theme, and for anyone who has hidden their murloc.
local function Picture(id)
    return ns.ShopPicture((id ~= "add" and ns.IsPlain() and "plain" or "react") .. id)
end

---------------------------------------------------------------------------
-- Finding the same message on both sides
---------------------------------------------------------------------------

-- Turns a message into a number, so the message itself never has to be sent again.
local function Number(text)
    local number = 7
    for i = 1, #text do number = (number * 31 + text:byte(i)) % 2147483647 end
    return number
end

-- How many newer messages have the same words, in case someone says "lol" twice.
local function CountNewer(messages, place)
    local count = 0
    for i = place + 1, #messages do
        if messages[i].kind == messages[place].kind and messages[i].text == messages[place].text then count = count + 1 end
    end
    return count
end

local function FindMine(messages, number, length, newer)
    local sameLength, lengths = nil, 0
    for i = #messages, math.max(1, #messages - LOOK_BACK + 1), -1 do
        local message = messages[i]
        if message.kind == "out" then
            if Number(message.text) == number then
                if newer == 0 then return message end
                newer = newer - 1
            end
            if #message.text == length then sameLength, lengths = message, lengths + 1 end
        end
    end
    -- The game's language filter can change the words but not the length.
    return lengths == 1 and sameLength or nil
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------

-- The character a Battle.net friend is playing in WoW.
local function FriendGame(chat)
    for i = 1, BNGetNumFriends() or 0 do
        local info = C_BattleNet.GetFriendAccountInfo(i)
        local game = info and info.gameAccountInfo
        if game and not IsSecret(info.battleTag, game.gameAccountID, game.characterName)
            and info.battleTag == chat.tag and game.characterName then return game.gameAccountID end
    end
end

local function Send(chat, text, again)
    if ns.IsLocked() then return end
    local ok, result
    if chat.friend then
        local id = FriendGame(chat)
        local send = C_BattleNet.SendGameData or BNSendGameData
        if id and send then pcall(send, id, PREFIX, text) end
        return
    end
    ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, "WHISPER", chat.name)
    -- 3 and 8 mean "too many at once", so wait a moment and try one more time.
    if ok and not again and not IsSecret(result) and (result == 3 or result == 8) then
        C_Timer.After(TRY_AGAIN, function() Send(chat, text, true) end)
    end
end

-- Choosing the same reaction again takes it away.
function ns.React(key, message, id)
    local chat = ns.chats[key]
    if not chat or message.kind ~= "in" or ns.IsLocked() then return end
    if message.react == id then id = nil end
    message.react = id
    for place, other in ipairs(chat.messages) do
        if other == message and not chat.demo and ns.Status(key) ~= "offline" then
            Send(chat, table.concat({ VERSION, "R", id or "none", Number(message.text), #message.text,
                CountNewer(chat.messages, place) }, "~"))
        end
    end
    ns.Refresh(key)
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------

local function Receive(key, text)
    local chat = key and ns.chats[key]
    if not chat then return end
    local version, id, number, length, newer = text:match("^(%d+)~R~(%a+)~(%d+)~(%d+)~(%d+)$")
    if version ~= VERSION or not allowed[id] then return end
    local message = FindMine(chat.messages, tonumber(number), tonumber(length), tonumber(newer))
    if not message then return end
    message.react = id ~= "none" and id or nil
    chat.reacted = message.react and not ns.IsReading(key) or nil
    ns.Refresh(key)
end

local function FriendKey(gameID)
    for i = 1, BNGetNumFriends() or 0 do
        local info = C_BattleNet.GetFriendAccountInfo(i)
        local game = info and info.gameAccountInfo
        if game and not IsSecret(info.battleTag, game.gameAccountID) and game.gameAccountID == gameID
            and type(info.battleTag) == "string" then return "bn:" .. info.battleTag:lower() end
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_ADDON")
pcall(frame.RegisterEvent, frame, "BN_CHAT_MSG_ADDON")
frame:SetScript("OnEvent", function(_, event, prefix, text, channel, sender)
    if IsSecret(prefix, text, channel, sender) or prefix ~= PREFIX or not ns.chats then return end
    if event == "BN_CHAT_MSG_ADDON" then
        Receive(FriendKey(sender), text)
    elseif channel == "WHISPER" then
        Receive((ns.KeyFor(sender)), text)
    end
end)

-- The pretend friend from "/mrgl test" likes everything you say.
function ns.DemoReact(key)
    local chat = ns.chats[key]
    for i = #(chat and chat.messages or {}), 1, -1 do
        if chat.messages[i].kind == "out" then
            chat.messages[i].react = "heart"
            ns.Refresh(key)
            return
        end
    end
end

---------------------------------------------------------------------------
-- Choosing one
---------------------------------------------------------------------------

local holder, picker

local function Build()
    -- Covers the screen while the faces are showing, so clicking anywhere else closes them.
    holder = CreateFrame("Button", nil, MrglgramFrame)
    holder:SetFrameStrata("DIALOG")
    holder:SetAllPoints(UIParent)
    holder:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    holder:SetScript("OnClick", holder.Hide)
    holder:SetScript("OnHide", holder.Hide)
    picker = CreateFrame("Frame", nil, holder)
    picker:SetWidth(#ns.REACTIONS * (SIZE + GAP) + 12)
    picker:SetClampedToScreen(true)
    picker:EnableMouse(true)
    ns.Box(picker, "list", "line")
    picker.hint = ns.Text(picker, 11, "faint")
    picker.hint:SetPoint("TOPLEFT", 10, -SIZE - 14)
    picker.hint:SetWidth(#ns.REACTIONS * (SIZE + GAP) - 8)
    picker.faces = {}
    for i, id in ipairs(ns.REACTIONS) do
        local face = CreateFrame("Button", nil, picker)
        face.react = id
        face:SetSize(SIZE, SIZE)
        face:SetPoint("TOPLEFT", 8 + (i - 1) * (SIZE + GAP), -7)
        ns.Box(face, "list")
        face.picture = face:CreateTexture(nil, "ARTWORK")
        face.picture:SetPoint("TOPLEFT", 3, -3)
        face.picture:SetPoint("BOTTOMRIGHT", -3, 3)
        face:SetScript("OnEnter", function(self) ns.Paint(self.fill, "pop") end)
        face:SetScript("OnLeave", function(self) ns.Paint(self.fill, self.color) end)
        face:SetScript("OnClick", function()
            holder:Hide()
            ns.React(picker.key, picker.message, id)
        end)
        picker.faces[i] = face
    end
end

local function Hint(key)
    local chat = ns.chats[key]
    if ns.IsLocked() then return "Addons can't send reactions in here." end
    if chat.demo then return "" end
    if ns.Status(key) == "offline" then return chat.name .. " is offline, so they won't see this." end
    if chat.friend then return "They'll only see it if they're playing WoW with Mrglgram." end
    return chat.murloc and "" or "They'll only see it if they have Mrglgram too."
end

local function Choose(anchor, key, message)
    if not holder then Build() end
    picker.key, picker.message = key, message
    local hint, locked = Hint(key), ns.IsLocked()
    picker.hint:SetText(hint)
    picker.hint:SetShown(hint ~= "")
    picker:SetHeight(SIZE + 14 + (hint ~= "" and picker.hint:GetStringHeight() + 10 or 0))
    for _, face in ipairs(picker.faces) do
        face.picture:SetTexture(Picture(face.react))
        face.color = message.react == face.react and "soft" or "list"
        ns.Paint(face.fill, face.color)
        face:SetEnabled(not locked)
        face:SetAlpha(locked and 0.4 or 1)
    end
    picker:ClearAllPoints()
    picker:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", -6, 4)
    holder:Show()
end

---------------------------------------------------------------------------
-- On the message
---------------------------------------------------------------------------

local function CreateSpot(bubble)
    local spot = CreateFrame("Button", nil, bubble)
    spot.back = spot:CreateTexture(nil, "ARTWORK", nil, 1)
    spot.back:SetTexture("Interface\\AddOns\\Mrglgram\\Media\\circle.tga")
    spot.back:SetAllPoints()
    ns.Paint(spot.back, "paper")
    spot.picture = spot:CreateTexture(nil, "ARTWORK", nil, 2)
    spot.picture:SetAllPoints()
    spot:SetScript("OnEnter", function(self)
        self:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tip)
        GameTooltip:Show()
    end)
    spot:SetScript("OnLeave", function(self)
        self:SetAlpha(self.rest)
        GameTooltip:Hide()
    end)
    spot:SetScript("OnClick", function(self)
        if self.message.kind ~= "in" then return end
        GameTooltip:Hide()
        Choose(self, self.key, self.message)
    end)
    return spot
end

-- Draws the reaction on a message, or a faint button for adding one to a whisper you got.
function ns.DrawReaction(bubble, key, message)
    local id, isTheirs = allowed[message.react] and message.react, message.kind == "in"
    if message.kind == "note" or not id and not isTheirs then
        if bubble.spot then bubble.spot:Hide() end
        return
    end
    bubble.spot = bubble.spot or CreateSpot(bubble)
    local spot = bubble.spot
    spot.key, spot.message = key, message
    spot.rest = id and 1 or 0.55
    spot.tip = not id and "React" or isTheirs and "Click to change your reaction"
        or ns.chats[key].name .. " reacted to this"
    spot:SetAlpha(spot.rest)
    spot.back:SetShown(id and true or false)
    spot.picture:SetTexture(Picture(id or "add"))
    ns.Paint(spot.picture, id and { 1, 1, 1 } or "quiet")
    spot:ClearAllPoints()
    if id then
        spot:SetSize(28, 28)
        spot:SetPoint("CENTER", bubble, isTheirs and "BOTTOMRIGHT" or "BOTTOMLEFT", isTheirs and 7 or -7, 10)
    else
        spot:SetSize(20, 20)
        spot:SetPoint("LEFT", bubble, "RIGHT", 6, 0)
    end
    spot:Show()
end
