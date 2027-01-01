-- Mrglgram: Menus
-- When you choose Whisper in one of the game's menus (chat, guild, who list, friends),
-- the chat opens in Mrglgram instead of the normal chat box.

local _, ns = ...

-- The normal chat box the game has just opened for this whisper, if there is one.
local function GameBox()
    local find = ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow
    local box = find and find()
    if not box then return nil end
    local kind = box:GetAttribute("chatType")
    if ns.IsSecret(kind) or (kind ~= "WHISPER" and kind ~= "BN_WHISPER") then return nil end
    return box
end

-- Puts the normal chat box back to how it was, and closes it.
-- Gives back any message that was already in it.
local function CloseGameBox(box)
    local text = box:GetText()
    local usual = box:GetAttribute("stickyType")
    if ns.IsSecret(usual) or not usual or usual == "WHISPER" or usual == "BN_WHISPER" then usual = "SAY" end
    box:SetAttribute("chatType", usual)
    box:SetAttribute("tellTarget", nil)
    box:SetText("")
    local close = ChatFrameUtil and ChatFrameUtil.DeactivateChat or ChatEdit_DeactivateChat
    if close then close(box) else box:ClearFocus() end
    if ns.IsSecret(text) or type(text) ~= "string" or text:sub(1, 1) == "/" then return "" end
    return text
end

-- "start" finds or makes the chat. If it can't, the normal chat box is left alone.
local function MoveHere(start)
    if not ns.chats or ns.IsLocked() then return end -- addons can't send whispers in dungeons
    C_Timer.After(0, function() -- lets the game finish opening its own box first
        if ns.IsLocked() then return end
        local chat, key = start()
        if not chat then return end
        local box = GameBox()
        ns.WriteTo(key, box and CloseGameBox(box) or "")
    end)
end

local function Whisper(name)
    if ns.IsSecret(name) or type(name) ~= "string" or name == "" then return end
    MoveHere(function() return ns.GetChat(name) end)
end

-- Battle.net names are codes that only mean something to the game, so look for the same code.
local function FriendWhisper(name)
    if ns.IsSecret(name) or type(name) ~= "string" then return end
    MoveHere(function()
        for i = 1, BNGetNumFriends() or 0 do
            local info = C_BattleNet.GetFriendAccountInfo(i)
            if info and not ns.IsSecret(info.accountName, info.bnetAccountID) and info.accountName == name then
                return ns.GetFriendChat(info.bnetAccountID)
            end
        end
    end)
end

-- Listens for a game function, under its new name or its older one.
local function Listen(newName, oldName, run)
    if ChatFrameUtil and ChatFrameUtil[newName] then
        hooksecurefunc(ChatFrameUtil, newName, run)
    elseif _G[oldName] then
        hooksecurefunc(oldName, run)
    end
end
Listen(ChatFrameUtil and ChatFrameUtil.SendTellWithMessage and "SendTellWithMessage" or "SendTell", "ChatFrame_SendTell", Whisper)
Listen("SendBNetTell", "ChatFrame_SendBNetTell", FriendWhisper)
