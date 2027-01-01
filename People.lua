-- Mrglgram: People
-- The menu you get by right clicking someone's name: invite, add friend, ignore and so on.
-- It's our own menu, because opening the game's one from an addon can break the
-- game's other right click menus.

local _, ns = ...

local WIDTH, ROW = 190, 26

local holder, menu, copy

-- Asks the game something. Gives nil if it can't answer, or the answer is hidden from addons.
local function Ask(run, ...)
    if type(run) ~= "function" then return nil end
    local ok, answer = pcall(run, ...)
    if not ok or ns.IsSecret(answer) then return nil end
    return answer
end

---------------------------------------------------------------------------
-- What the game knows about someone
---------------------------------------------------------------------------

local function IsIgnored(chat)
    if Ask(C_FriendList.IsIgnored, chat.name) then return true end
    for i = 1, Ask(C_FriendList.GetNumIgnores) or 0 do
        local name = Ask(C_FriendList.GetIgnoreName, i)
        if name and ns.KeyFor(name) == ns.KeyFor(chat.name) then return true end
    end
    return false
end

local function IsFriend(chat)
    if chat.guid and Ask(C_FriendList.IsFriend, chat.guid) then return true end
    return Ask(C_FriendList.GetFriendInfo, chat.name) ~= nil
end

-- The character a Battle.net friend is playing, if they're in a game you can group with.
local function FriendCharacter(chat)
    local id = ns.FriendID(chat)
    local info = id and Ask(C_BattleNet.GetAccountInfoByID, id)
    local character = info and info.gameAccountInfo
    if not character or ns.IsSecret(character.playerGuid, character.gameAccountID) then return nil end
    if not character.playerGuid or not character.gameAccountID then return nil end
    if CanGroupWithAccount and not Ask(CanGroupWithAccount, id) then return nil end
    return character
end

-- Gives the button's text, and what it does (nothing if you can't invite them).
local function Invite(chat)
    local character = chat.friend and FriendCharacter(chat)
    local guid = chat.guid
    if chat.friend then guid = character and character.playerGuid end
    local kind = guid and Ask(GetDisplayedInviteType, guid)
    local label = kind == "REQUEST_INVITE" and "Ask to join their group"
        or kind == "SUGGEST_INVITE" and "Suggest an invite" or "Invite to party"
    if chat.friend and not character then return label end
    if guid and Ask(C_PartyInfo.IsGUIDInGroup, guid) then return "Already in your group" end
    return label, function()
        if character then
            local send = kind == "REQUEST_INVITE" and BNRequestInviteFriend or C_BattleNet.InviteFriend
            send(character.gameAccountID)
        else
            local send = kind == "REQUEST_INVITE" and C_PartyInfo.RequestInviteFromUnit or C_PartyInfo.InviteUnit
            send(chat.name)
        end
    end
end

-- Opens the game's own report window, which asks you for the reason.
local function Report(key, chat)
    if not (ReportFrame and ReportInfo and PlayerLocation and C_ReportSystem) then return nil end
    local line, place, kind = ns.lastLine[key], nil, nil
    if line and Ask(C_ChatInfo.IsValidChatLine, line) then
        place, kind = Ask(PlayerLocation.CreateFromChatLineID, PlayerLocation, line), "Chat"
    elseif chat.guid then
        place, kind = Ask(PlayerLocation.CreateFromGUID, PlayerLocation, chat.guid), "Friend"
    end
    if not place or not Enum.ReportType[kind] or not Ask(C_ReportSystem.CanReportPlayer, place) then return nil end
    return function()
        ReportFrame:InitiateReport(ReportInfo:CreateReportInfoFromType(Enum.ReportType[kind]), chat.name, place, false)
    end
end

local function SetIgnored(key, chat, ignore)
    if ignore then C_FriendList.AddIgnore(chat.name) else C_FriendList.DelIgnore(chat.name) end
    C_Timer.After(1.5, function() -- the game takes a moment, so check that it worked
        if IsIgnored(chat) ~= ignore then
            ns.AddMessage(key, "note", "The game didn't change your ignore list. You can do it from the Social window instead.")
        elseif ignore then
            ns.AddMessage(key, "note", "You're now ignoring " .. chat.name .. ".")
        else
            ns.AddMessage(key, "note", "You've stopped ignoring " .. chat.name .. ".")
        end
    end)
end

---------------------------------------------------------------------------
-- The menu
---------------------------------------------------------------------------

local function PlaceAtMouse(frame)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

-- A small box with text you can copy, since addons can't copy it for you.
local function ShowCopy(text, hint)
    menu:Hide()
    copy.hint:SetText(hint)
    copy.box:SetText(text)
    copy:SetHeight(copy.hint:GetStringHeight() + 62)
    PlaceAtMouse(copy)
    copy:Show()
    holder:Show()
    copy.box:SetFocus()
    copy.box:HighlightText()
end

local function Panel(width)
    local panel = CreateFrame("Frame", nil, holder)
    panel:SetWidth(width)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    ns.Box(panel, "paper", "line")
    panel:Hide()
    return panel
end

local function Build()
    -- Covers the screen while the menu is open, so clicking anywhere else closes it.
    holder = CreateFrame("Button", nil, MrglgramFrame)
    holder:SetFrameStrata("DIALOG")
    holder:SetAllPoints(UIParent)
    holder:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    holder:SetScript("OnClick", holder.Hide)
    holder:SetScript("OnHide", holder.Hide) -- so it stays closed if the window is opened again
    holder:Hide()

    menu = Panel(WIDTH)
    menu.title = ns.Text(menu, 14)
    menu.title:SetPoint("TOPLEFT", 14, -12)
    menu.title:SetPoint("TOPRIGHT", -14, -12)
    menu.title:SetWordWrap(false)
    menu.note = ns.Text(menu, 11, "faint")
    menu.note:SetWidth(WIDTH - 28)
    menu.rows = {}

    copy = Panel(260)
    copy.hint = ns.Text(copy, 12)
    copy.hint:SetPoint("TOPLEFT", 14, -12)
    copy.hint:SetWidth(232)
    copy.box = ns.Input(copy, "")
    copy.box:SetPoint("BOTTOMLEFT", 12, 12)
    copy.box:SetPoint("BOTTOMRIGHT", -12, 12)
    copy.box:SetHeight(30)
    copy.box:SetScript("OnEscapePressed", function() holder:Hide() end)
    copy.box:SetScript("OnEnterPressed", function() holder:Hide() end)
end

local function Row(i)
    local row = menu.rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, menu)
    row:SetSize(WIDTH - 12, ROW)
    row:SetPoint("TOPLEFT", 6, -34 - (i - 1) * ROW)
    ns.Box(row, "paper")
    row.label = ns.Text(row, 13)
    row.label:SetPoint("LEFT", 8, 0)
    row:SetScript("OnEnter", function(self) ns.Paint(self.fill, "soft") end)
    row:SetScript("OnLeave", function(self) ns.Paint(self.fill, "paper") end)
    row:SetScript("OnClick", function(self)
        if self.confirm and not self.sure then -- ask once, the same as deleting a chat
            self.sure = true
            self.label:SetText("Click again to ignore")
            return
        end
        holder:Hide()
        self.run()
    end)
    menu.rows[i] = row
    return row
end

function ns.PersonMenu(key)
    local chat = ns.Chat(key)
    if not chat or key == ns.LIVE then return end -- dungeon whispers have hidden names
    if not holder then Build() end

    local count = 0
    local function Add(label, run, confirm)
        count = count + 1
        local row = Row(count)
        row.run, row.confirm, row.sure = run, confirm, false
        row.label:SetText(label)
        ns.Paint(row.fill, "paper")
        local works = run ~= nil and not chat.demo
        row:SetEnabled(works)
        row:SetAlpha(works and 1 or 0.45)
        row:Show()
    end

    local note
    Add(Invite(chat))
    if chat.friend then
        if not FriendCharacter(chat) then note = "They aren't on a character you can invite right now." end
    else
        if not IsFriend(chat) then Add("Add friend", function() C_FriendList.AddFriend(chat.name) end) end
        if Ask(IsInGuild) and Ask(CanGuildInvite) then
            Add("Invite to guild", function()
                ShowCopy("/ginvite " .. chat.name, "Addons can't send guild invites. Press Ctrl+C to copy this, then paste it into the normal chat box.")
            end)
        end
        Add("Copy name", function() ShowCopy(chat.name, "Press Ctrl+C to copy the name.") end)
        if IsIgnored(chat) then
            Add("Stop ignoring", function() SetIgnored(key, chat, false) end)
        else
            Add("Ignore", function() SetIgnored(key, chat, true) end, true)
        end
        local report = Report(key, chat)
        if report then Add("Report", report) end
    end
    if chat.demo then note = "These don't work on the test whisper, because it isn't a real player." end
    for i = count + 1, #menu.rows do menu.rows[i]:Hide() end

    local height = 42 + count * ROW
    menu.title:SetText(chat.name)
    menu.note:SetShown(note ~= nil)
    if note then
        menu.note:SetText(note)
        menu.note:SetPoint("TOPLEFT", 14, -36 - count * ROW)
        height = height + menu.note:GetStringHeight() + 6
    end
    menu:SetHeight(height)
    copy:Hide()
    PlaceAtMouse(menu)
    menu:Show()
    holder:Show()
end
