-- Mrglgram: Window
-- Draws the floating bubble, the list of people and the chat.
-- Themes are in Themes.lua, and the settings page is in Settings.lua.

local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local WIDTH, HEIGHT, LIST_WIDTH = 620, 570, 196
local MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT = 560, 420, 1100, 900
local SHOWN_MESSAGES = 80 -- older ones stay saved, but aren't drawn

-- Filled in by ns.ApplyTheme, using the list in Themes.lua.
local COLORS = {}
local AVATARS = {
    { 0.12, 0.65, 0.93 }, { 1.00, 0.35, 0.65 }, { 0.42, 0.72, 0.12 },
    { 0.59, 0.34, 0.96 }, { 0.95, 0.50, 0.12 }, { 0.07, 0.70, 0.62 },
}

local ui = {}
local drafts = {}

---------------------------------------------------------------------------
-- Building blocks
---------------------------------------------------------------------------

-- Colours something by theme colour name ("ink", "bar"...) and remembers it, so it
-- changes along with the theme. It also takes an exact { red, green, blue } colour.
local painted = {}
local function Paint(object, color)
    painted[object] = type(color) == "string" and color or nil
    local rgb = COLORS[color] or color
    if object.SetTextColor then
        object:SetTextColor(rgb[1], rgb[2], rgb[3])
    else
        object:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
    end
end

-- The Forever theme uses squarer shapes, and the game's own lettering for titles.
local SQUARE = { round = "squareround", inner = "squareinner", outline = "squareoutline", corners = "squarecorners" }
local shapes, headings = {}, {}

local function DrawShape(texture)
    local file = shapes[texture]
    texture:SetTexture(MEDIA .. (ns.IsForever() and SQUARE[file] or file) .. ".tga")
    if texture.SetTextureSliceMargins then texture:SetTextureSliceMargins(12, 12, 12, 12) end
end

local function DrawHeading(text)
    local font = ns.IsForever() and QuestTitleFont and QuestTitleFont:GetFont()
    text:SetFont(font or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", headings[text], "")
end

function ns.ApplyTheme(number)
    ns.db.theme = ns.THEMES[number] and number or 1
    for name, color in pairs(ns.ThemeColors(ns.db.theme, ns.db.dark)) do COLORS[name] = color end
    for object, name in pairs(painted) do Paint(object, name) end
    for texture in pairs(shapes) do DrawShape(texture) end
    for text in pairs(headings) do DrawHeading(text) end
    ns.DrawLook()
end

-- A rounded shape that can stretch to any size. The pictures have a see-through edge and
-- pixel snapping is off, so the game smooths every side the same way.
local function RoundTexture(parent, file, level)
    local texture = parent:CreateTexture(nil, "BACKGROUND", nil, level)
    shapes[texture] = file
    DrawShape(texture)
    if texture.SetSnapToPixelGrid then
        texture:SetSnapToPixelGrid(false)
        texture:SetTexelSnappingBias(0)
    end
    return texture
end

-- The outline is one picture drawn over the fill, so it is equally thick all round.
local function Box(frame, fill, border)
    frame.fill = RoundTexture(frame, border and "inner" or "round", 1)
    frame.fill:SetAllPoints()
    Paint(frame.fill, fill)
    if border then
        frame.edge = RoundTexture(frame, "outline", 2)
        frame.edge:SetAllPoints()
        Paint(frame.edge, border)
    end
end

local function Text(parent, size, color)
    local text = parent:CreateFontString(nil, "ARTWORK")
    text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
    text:SetShadowOffset(0, 0)
    Paint(text, color or "ink")
    text:SetJustifyH("LEFT")
    return text
end

-- Titles of pages. Only for our own words, as this lettering may lack letters found in names.
local function Heading(parent, size, color)
    local text = Text(parent, size, color or "words")
    headings[text] = size
    DrawHeading(text)
    return text
end

local function Button(parent, label, width, height, color)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    Box(button, color or "button", "line")
    button.label = Text(button, 13)
    button.label:SetPoint("CENTER")
    button.label:SetText(label)
    button.color = color or "button"
    button:SetScript("OnEnter", function(self) Paint(self.fill, "pop") end)
    button:SetScript("OnLeave", function(self) Paint(self.fill, self.color) end)
    return button
end

-- "onPage" is for boxes on the page itself, rather than in the list on the left.
local function Input(parent, hint, onPage)
    local box = CreateFrame("EditBox", nil, parent)
    Box(box, onPage and "theirs" or "white", "line")
    box:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 13, "")
    Paint(box, onPage and "words" or "ink")
    box:SetShadowOffset(0, 0)
    box:SetTextInsets(10, 10, 0, 0)
    box:SetAutoFocus(false)
    box.hint = Text(box, 13, onPage and "quiet" or "faint")
    box.hint:SetPoint("LEFT", 11, 0)
    box.hint:SetText(hint)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    return box
end

-- A plain area you scroll with the mouse wheel.
-- Its edges fade into "color" when there is more to see that way.
local function ScrollArea(parent, color)
    local area = CreateFrame("ScrollFrame", nil, parent)
    area.child = CreateFrame("Frame", nil, area)
    area.child:SetSize(1, 1)
    area:SetScrollChild(area.child)
    area.range = 0
    local cover = CreateFrame("Frame", nil, parent)
    cover:SetAllPoints(area)
    cover:SetFrameLevel(area:GetFrameLevel() + 10)
    local function Fade(file, point, other)
        local fade = cover:CreateTexture(nil, "OVERLAY")
        fade:SetTexture(MEDIA .. file .. ".tga")
        fade:SetPoint(point)
        fade:SetPoint(other)
        fade:SetHeight(18)
        Paint(fade, color or "paper")
        fade:Hide()
        return fade
    end
    local top, bottom = Fade("fadetop", "TOPLEFT", "TOPRIGHT"), Fade("fadebottom", "BOTTOMLEFT", "BOTTOMRIGHT")
    area.cover = cover
    function area:ScrollTo(value)
        value = math.max(0, math.min(self.range, value))
        self:SetVerticalScroll(value)
        top:SetShown(value > 1)
        bottom:SetShown(value < self.range - 1)
    end
    function area:SetContentHeight(height)
        self.child:SetHeight(math.max(1, height))
        self.range = math.max(0, height - self:GetHeight())
    end
    area:EnableMouseWheel(true)
    area:SetScript("OnMouseWheel", function(self, delta)
        self:ScrollTo(self:GetVerticalScroll() - delta * 44)
    end)
    return area
end

local function MakeMovable(frame, handle, saveAs)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() frame:StartMoving() end)
    handle:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        frame:SetUserPlaced(false) -- we save the spot ourselves
        local point, _, relative, x, y = frame:GetPoint()
        ns.db[saveAs] = { point, relative, x, y }
    end)
end

local function Place(frame, saved, point, x, y)
    frame:ClearAllPoints()
    if saved then
        frame:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        frame:SetPoint(point, UIParent, point, x, y)
    end
end

local function NameColor(chat)
    local class = chat.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[chat.class]
    if not class then return "ink" end
    if ns.IsDark() then -- a little paler, so the darker class colours can be read
        return { 0.4 + class.r * 0.6, 0.4 + class.g * 0.6, 0.4 + class.b * 0.6 }
    end
    -- Darkened, because class colours are hard to read on a pale background.
    return { class.r * 0.55, class.g * 0.55, class.b * 0.55 }
end

local function Title(chat)
    return chat.friend and chat.name .. " (Battle.net)" or chat.name
end

local function AvatarColor(name)
    local sum = 0
    for i = 1, #name do sum = sum + name:byte(i) * i end
    local color = AVATARS[sum % #AVATARS + 1]
    if not ns.IsForever() then return color end
    return { 0.08 + color[1] * 0.35, 0.08 + color[2] * 0.35, 0.08 + color[3] * 0.35 } -- darker, to suit the stone
end

-- The first letter, including accented ones that take more than one byte.
local function Initial(name)
    return (name:match("^[%z\1-\127\194-\244][\128-\191]*") or "?"):upper()
end

-- Shared with Settings.lua
ns.Paint, ns.Box, ns.Text, ns.Heading = Paint, Box, Text, Heading
ns.Button, ns.Input, ns.ScrollArea = Button, Input, ScrollArea
ns.NameColor, ns.RoundTexture = NameColor, RoundTexture

---------------------------------------------------------------------------
-- List of people
---------------------------------------------------------------------------

-- The dot that shows if someone is online. Nil means we can't tell, so there's no dot.
local DOTS = {
    online = { 0.20, 0.72, 0.36 }, away = { 0.96, 0.70, 0.16 },
    busy = { 0.90, 0.30, 0.34 }, offline = { 0.62, 0.60, 0.66 },
}

local function CreateDot(parent, size, color)
    local dot = {}
    for i, part in ipairs({ { "ring", size }, { "fill", size - 4 } }) do
        local circle = parent:CreateTexture(nil, "OVERLAY", nil, 2 + i)
        circle:SetTexture(MEDIA .. "circle.tga")
        circle:SetSize(part[2], part[2])
        dot[part[1]] = circle
    end
    dot.fill:SetPoint("CENTER", dot.ring)
    Paint(dot.ring, color)
    return dot
end

local function DrawDot(dot, state)
    dot.ring:SetShown(state ~= nil)
    dot.fill:SetShown(state ~= nil)
    if state then Paint(dot.fill, DOTS[state]) end
end

local function CreateRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(LIST_WIDTH - 12, 46)
    Box(row, "row", "line")

    row.avatar = row:CreateTexture(nil, "ARTWORK")
    row.avatar:SetTexture(MEDIA .. "circle.tga")
    row.avatar:SetSize(32, 32)
    row.avatar:SetPoint("LEFT", 7, 0)
    row.initial = Text(row, 15, { 1, 1, 1 })
    row.face = row:CreateTexture(nil, "OVERLAY")
    row.face:SetSize(44, 44)
    row.face:SetPoint("BOTTOM", row.avatar, "BOTTOM", 0, 1)
    row.initial:SetDrawLayer("OVERLAY")
    row.initial:SetPoint("CENTER", row.avatar)

    row.name = Text(row, 13)
    row.name:SetPoint("TOPLEFT", 46, -8)
    row.name:SetPoint("TOPRIGHT", -30, -8)
    row.name:SetWordWrap(false)
    row.preview = Text(row, 11, "faint")
    row.preview:SetPoint("TOPLEFT", 46, -25)
    row.preview:SetPoint("TOPRIGHT", -30, -25)
    row.preview:SetWordWrap(false)

    row.dot = row:CreateTexture(nil, "ARTWORK")
    row.dot:SetTexture(MEDIA .. "circle.tga")
    row.dot:SetSize(20, 20)
    row.dot:SetPoint("RIGHT", -6, 0)
    Paint(row.dot, "badge")
    row.count = Text(row, 11, "badgeText")
    row.count:SetDrawLayer("OVERLAY")
    row.count:SetPoint("CENTER", row.dot)

    row.heart = row:CreateTexture(nil, "OVERLAY", nil, 2)
    row.heart:SetTexture(MEDIA .. "heart.tga")
    row.heart:SetSize(17, 17)
    row.heart:SetPoint("BOTTOMRIGHT", row.avatar, "BOTTOMRIGHT", 5, -4)

    row.online = CreateDot(row, 13, "white")
    row.online.ring:SetPoint("TOPRIGHT", row.avatar, "TOPRIGHT", 3, 2)

    row:SetScript("OnEnter", function(self)
        if self.key == ns.LIVE then return end
        local chat = ns.Chat(self.key)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(chat.name)
        GameTooltip:AddLine(ns.StatusText(self.key), 1, 1, 1, true)
        if self.heart:IsShown() then
            GameTooltip:AddLine("One of your besties. You've sent them " .. chat.sent .. " whispers, and the three people you whisper most get a heart.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then
            ns.PersonMenu(self.key)
        else
            ns.Select(self.key)
            ns.LookUp(self.key)
        end
    end)
    return row
end

local function DrawList()
    local rows, keys, besties = ui.rows, ns.SortedChats(), ns.Besties()
    for i, key in ipairs(keys) do
        local chat = ns.Chat(key)
        local row = rows[i]
        if not row then
            row = CreateRow(ui.list.child)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 50)
            rows[i] = row
        end
        row.key = key
        local selected = key == ns.selected
        row.edge:SetShown(selected)
        row.fill:SetAlpha(selected and 1 or 0.55)
        local guest = ns.db.share and not ns.IsPlain() and chat.murloc
        row.avatar:SetTexture(MEDIA .. (ns.IsForever() and "squareround.tga" or "circle.tga"))
        row.face:SetShown(guest and true or false)
        if guest then
            row.face:SetTexture(ns.MurlocPicture(guest.stage, guest.color, "awake"))
            Paint(row.avatar, "soft")
            row.initial:SetText("")
        else
            Paint(row.avatar, AvatarColor(chat.name))
            row.initial:SetText(Initial(chat.name))
        end
        row.heart:SetShown(besties[key] == true)
        DrawDot(row.online, (ns.Status(key)))
        row.name:SetText(Title(chat))
        Paint(row.name, NameColor(chat))
        if key == ns.LIVE then
            row.preview:SetText("Saved when you leave")
        elseif chat.reacted then
            row.preview:SetText("Reacted to your whisper")
        else
            local last = chat.messages[#chat.messages]
            row.preview:SetText(last and ((last.kind == "out" and "You: " or "") .. last.text) or "No messages yet")
        end
        row.dot:SetShown(chat.unread > 0)
        row.count:SetText(chat.unread > 0 and (chat.unread > 9 and "9+" or chat.unread) or "")
        row:Show()
    end
    for i = #keys + 1, #rows do rows[i]:Hide() end
    ui.list:SetContentHeight(#keys * 50)
    ui.list:ScrollTo(ui.list:GetVerticalScroll())
end

---------------------------------------------------------------------------
-- Messages
---------------------------------------------------------------------------

local function CreateBubble(parent)
    local bubble = CreateFrame("Frame", nil, parent)
    Box(bubble, "theirs", "line")
    bubble.text = Text(bubble, 13, "words")
    bubble.text:SetPoint("TOPLEFT", 11, -7)
    bubble.text:SetNonSpaceWrap(true)
    bubble.time = Text(bubble, 10, "quiet")
    -- Lets you click item and quest links inside a message.
    bubble:SetHyperlinksEnabled(true)
    bubble:SetScript("OnHyperlinkClick", function(_, link, text, button)
        if button == "RightButton" or ns.ClickLink(link) then return end
        SetItemRef(link, text, button)
    end)
    bubble:EnableMouse(true)
    bubble:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then ns.CopyMessage(self.message) end
    end)
    bubble:SetScript("OnEnter", function(self) self.time:SetText("Right click to copy") end)
    bubble:SetScript("OnLeave", function(self) self.time:SetText(self.when) end)
    return bubble
end

-- Shows whispers we aren't allowed to read or measure. Each part is anchored to the one
-- below it, so the game can lay them out for us, with the newest at the bottom.
local function DrawLive()
    local messages = ns.live and ns.live.messages or {}
    for i = 1, 12 do
        local item, message = ui.liveItems[i], messages[#messages - i + 1]
        if not item then
            item = CreateFrame("Frame", nil, ui.live)
            item:SetAllPoints()
            item.text = Text(item, 13, "words")
            item.name = Text(item, 11, "quiet")
            item.name:SetPoint("BOTTOMLEFT", item.text, "TOPLEFT", 0, 3)
            item.fill, item.edge = RoundTexture(item, "inner", 1), RoundTexture(item, "outline", 2)
            Paint(item.edge, "line")
            for _, shape in ipairs({ item.fill, item.edge }) do
                shape:SetPoint("TOPLEFT", item.name, "TOPLEFT", -12, 9)
                shape:SetPoint("BOTTOMRIGHT", item.text, "BOTTOMRIGHT", 12, -9)
            end
            if i == 1 then
                item.text:SetPoint("BOTTOMLEFT", 12, 10)
            else
                item.text:SetPoint("BOTTOMLEFT", ui.liveItems[i - 1].name, "TOPLEFT", 0, 24)
            end
            ui.liveItems[i] = item
        end
        item:SetShown(message ~= nil)
        if message then
            item.text:SetWidth(ui.live:GetWidth() - 26)
            item.text:SetText(message.text)
            item.name:SetText(message.kind == "out" and string.format("You to %s", message.name) or message.name)
            Paint(item.fill, message.kind == "out" and "mine" or "theirs")
        end
    end
end

local function DrawMessages(keepPlace)
    local isLive = ns.selected == ns.LIVE
    ui.live:SetShown(isLive)
    ui.messages:SetShown(not isLive)
    ui.messages.cover:SetShown(not isLive)
    if isLive then
        DrawLive()
        return
    end
    local chat = ns.selected and ns.Chat(ns.selected)
    local area, bubbles = ui.messages, ui.bubbles
    local wasAtBottom = area:GetVerticalScroll() >= area.range - 4
    local width = area:GetWidth()
    area.child:SetWidth(width)

    local used, y, lastDay, lastSticker = 0, 6, nil, nil
    local messages = chat and chat.messages or {}
    for i = math.max(1, #messages - SHOWN_MESSAGES + 1), #messages do
        local message = messages[i]
        used = used + 1
        local bubble = bubbles[used]
        if not bubble then
            bubble = CreateBubble(area.child)
            bubbles[used] = bubble
        end

        local isNote = message.kind == "note"
        local limit = math.floor(width * 0.74)
        bubble.text:SetWidth(0)
        bubble.message = message
        bubble.text:SetText(ns.MarkLinks(message.text))
        local textWidth = math.min(limit, math.ceil(bubble.text:GetStringWidth()) + 2)
        bubble.text:SetWidth(textWidth)
        local height = math.ceil(bubble.text:GetStringHeight()) + 14
        bubble:SetSize(textWidth + 22, height)

        local day = date("%d %b", message.time)
        bubble.when = (day ~= lastDay and day .. ", " or "") .. date("%H:%M", message.time)
        bubble.time:SetText(bubble.when)
        lastDay = day

        bubble:ClearAllPoints()
        bubble.time:ClearAllPoints()
        if message.kind == "out" then
            bubble:SetPoint("TOPRIGHT", -2, -y)
            bubble.time:SetPoint("TOPRIGHT", bubble, "BOTTOMRIGHT", -6, -2)
            Paint(bubble.fill, "mine")
        elseif isNote then
            bubble:SetPoint("TOP", 0, -y)
            bubble.time:SetPoint("TOP", bubble, "BOTTOM", 0, -2)
            Paint(bubble.fill, "note")
        else
            bubble:SetPoint("TOPLEFT", 2, -y)
            bubble.time:SetPoint("TOPLEFT", bubble, "BOTTOMLEFT", 6, -2)
            Paint(bubble.fill, "theirs")
        end
        bubble:Show()
        ns.DrawReaction(bubble, ns.selected, message)
        -- The same sticker isn't shown twice in a row for one person.
        local sticker = ns.StickerFor(message)
        local this = sticker and message.kind .. sticker
        y = y + height + 20 + ns.DrawSticker(bubble, this ~= lastSticker and sticker or nil, message.kind == "out", chat)
        lastSticker = this
    end
    for i = used + 1, #bubbles do bubbles[i]:Hide() end

    area:SetContentHeight(y)
    if keepPlace and not wasAtBottom then
        area:ScrollTo(area:GetVerticalScroll())
    else
        area:ScrollTo(area.range)
    end
end

-- The start page, shown the first time you open Mrglgram, when no chat is open, and when
-- you click the house. With the murloc hidden there's no guide, just the buttons.
local function DrawHome()
    local home, pet = ui.home, ns.db.pet
    local width = ui.right:GetWidth()
    home.area.child:SetWidth(width)
    home.title:SetText(ui.firstTime and "Welcome to Mrglgram" or "Mrglgram")
    home.text:SetText(ns.SortedChats()[1] and "Your chats are on the left. To whisper someone else, type their name in the box above them."
        or "Whispers you get will show up here. You can also start a chat by typing someone's name on the left, or a BattleTag like Name#1234 for a Battle.net friend.")
    for _, part in ipairs({ home.picture, home.title, home.text, home.choose, home.test }) do part:ClearAllPoints() end
    home.guide:SetShown(pet)
    home.text:SetJustifyH(pet and "LEFT" or "CENTER")
    local bottom
    if pet then
        home.picture:SetSize(58, 58)
        home.picture:SetPoint("TOPLEFT", 0, -2)
        home.title:SetPoint("TOPLEFT", 68, -4)
        home.text:SetPoint("TOPLEFT", 68, -29)
        home.text:SetWidth(width - 70)
        bottom = math.max(64, 29 + home.text:GetStringHeight()) + 10
        local half = math.floor((width - 8) / 2)
        home.choose:SetPoint("TOPLEFT", 0, -bottom)
        home.test:SetPoint("TOPLEFT", half + 8, -bottom)
        home.choose:SetSize(half, 28)
        home.test:SetSize(half, 28)
        home.guide:SetPoint("TOPLEFT", 0, -bottom - 44)
        bottom = bottom + 44 + ns.DrawGuide(width)
    else
        home.picture:SetSize(124, 124)
        home.picture:SetPoint("TOP", 0, -22)
        home.title:SetPoint("TOP", 0, -160)
        home.text:SetPoint("TOP", 0, -192)
        home.text:SetWidth(math.min(340, width - 20))
        bottom = 192 + home.text:GetStringHeight() + 16
        home.choose:SetPoint("TOP", 0, -bottom)
        home.test:SetPoint("TOP", 0, -bottom - 40)
        home.choose:SetSize(210, 32)
        home.test:SetSize(210, 32)
        bottom = bottom + 76
    end
    home.area:SetContentHeight(bottom)
    home.area:ScrollTo(home.area:GetVerticalScroll())
end

local function DrawHeader()
    local chat = ns.selected and ns.Chat(ns.selected)
    local locked = ns.IsLocked()
    ui.name:SetText(chat and Title(chat) or "")
    local bestie = ns.selected and ns.Besties()[ns.selected] or false
    ui.heart:SetShown(bestie)
    if bestie then
        ui.heart:SetPoint("TOPLEFT", 10 + math.min(ui.name:GetStringWidth(), ui.name:GetWidth()), -6)
    end
    local canType = chat ~= nil and ns.selected ~= ns.LIVE
    ui.who:SetShown(canType)
    if canType then ui.who:SetWidth(math.min(ui.name:GetStringWidth(), ui.name:GetWidth()) + 4) end
    ui.close:SetShown(canType)
    local state = canType and ns.Status(ns.selected) or nil
    DrawDot(ui.online, state)
    ui.status:SetShown(canType)
    if canType then
        ui.status.text:SetText(ns.AboutText(ns.selected))
        ui.status.text:SetPoint("LEFT", state and 17 or 2, 0)
    end
    ui.input:SetShown(canType)
    ui.send:SetShown(canType)
    ui.notice:SetShown(locked and chat ~= nil)
    ui.home:SetShown(chat == nil)
    if not chat then DrawHome() end
    local canSend = chat and (chat.demo or not locked)
    ui.send:SetEnabled(canSend and true or false)
    ui.send:SetAlpha(canSend and 1 or 0.5)
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

function ns.ForgetDraft(key)
    drafts[key] = nil
    if ns.selected == key then ui.input:SetText("") end
end

local function DrawPage()
    if ui.page == "settings" then ns.DrawSettings() end
    if ui.page == "shop" then ns.DrawShop() end
    if ui.page == "album" then ns.DrawAlbum() end
end

-- Called when someone comes online, leaves or changes zone.
function ns.DrawStatus()
    if not ui.frame or not ui.frame:IsShown() or ui.page then return end
    DrawHeader()
    DrawList()
end

function ns.IsReading(key)
    return ui.frame and ui.frame:IsShown() and not ui.page and not ui.playing and ns.selected == key
end

-- Called once the dungeon whispers have been moved into their proper chats.
function ns.CloseLive(key)
    if ns.selected == ns.LIVE then ns.selected = nil end
    if key and not ns.selected and ui.frame:IsShown() and not ui.page and not ui.playing then
        ns.Select(key)
    else
        ns.Refresh()
    end
end

-- Shows the "settings" or "shop" page, or the chats if name is nil.
function ns.ShowPage(name)
    ui.page, ui.playing = name, false
    ns.StopPlay()
    for other, area in pairs(ui.pages) do
        area:SetShown(other == name)
        area.cover:SetShown(other == name)
        local tab = ui.tabs[other] -- the album doesn't have one
        if tab then tab.label:SetText(other == name and "Chats" or other == "shop" and "Shop" or "Settings") end
    end
    ui.side:SetShown(name == nil)
    ui.right:SetShown(name == nil)
    DrawPage()
end

function ns.Select(key)
    ui.firstTime = false
    ns.ShowPage(nil)
    if ns.selected ~= key then
        if ns.selected then drafts[ns.selected] = ui.input:GetText() end
        ns.selected = key
        ui.input:SetText(drafts[key] or "")
    end
    local chat = ns.Chat(key)
    if chat then chat.closed = nil end
    ns.MarkRead(key)
    DrawHeader()
    DrawMessages()
    DrawList()
    ns.DrawMurloc() -- a friend's murloc may be visiting
    ns.DrawBadge()
end

function ns.Refresh(key, isNew)
    if not ui.frame then return end
    if isNew and not ui.frame:IsShown() then
        ui.bounce:Stop()
        ui.bounce:Play()
        if ns.db.popup and not InCombatLockdown() then
            ns.Open(key)
            return
        end
    end
    if ui.frame:IsShown() then
        DrawHeader()
        DrawList()
        if not key or key == ns.selected then DrawMessages(true) end
        DrawPage()
    end
    ns.DrawBadge()
end

-- Closes the chat you're in and goes to the landing page.
function ns.ShowHome()
    if ns.selected then drafts[ns.selected] = ui.input:GetText() end
    ns.selected = nil
    ui.home.area:ScrollTo(0)
    ns.ShowPage(nil)
    DrawMessages()
    ns.DrawMurloc()
    ns.Refresh()
end

function ns.Open(key)
    ui.frame:Show()
    if not ns.db.welcomed then -- the very first time
        ns.db.welcomed = true
        ui.firstTime = true
        if not key then
            ns.ShowHome()
            return
        end
    end
    ns.ShowPage(nil)
    if not key and ns.live and ns.live.unread > 0 then key = ns.LIVE end
    local chosen = key and ns.Chat(key)
    key = key or ns.selected
    local keys = ns.SortedChats()
    if not chosen and (not key or not ns.Chat(key) or ns.Chat(key).unread == 0) then
        for _, other in ipairs(keys) do -- go to the newest unread chat first
            if ns.Chat(other).unread > 0 then key = other break end
        end
    end
    if not key or not ns.Chat(key) then key = keys[1] end
    if key then
        ns.Select(key)
    else
        ns.Refresh()
    end
end

function ns.Toggle()
    if ui.frame:IsShown() then
        ui.frame:Hide()
    else
        ns.Open()
    end
end

-- Playing takes the place of the chat. Your list of chats stays where it is.
function ns.OpenPlay()
    if not ns.CanPlay() then
        ns.Print(ns.db.pet and "your murloc is a bit small to play. Once it's a Puddle pal you'll see a Play button."
            or "your murloc is hidden. You can bring it back in Settings.")
        return
    end
    ui.frame:Show()
    ns.ShowPage(nil)
    ui.playing = true
    ui.right:Hide()
    ns.StartPlay()
end

function ns.OpenPage(name)
    if name == "shop" and not ns.db.pet then
        ns.Print("your murloc is hidden, so the shop is closed. You can bring it back in Settings.")
        name = "settings"
    end
    if name == "play" then return ns.OpenPlay() end
    if name == "album" then
        if not ns.db.pet then
            ns.Print("your murloc is hidden. You can bring it back in Settings.")
            name = "settings"
        else
            ns.OpenAlbum()
        end
    end
    ui.frame:Show()
    ns.ShowPage(name)
end

function ns.OpenSettings()
    ns.OpenPage("settings")
end

-- Opens the chat with whoever whispered you last, ready to type.
function ns.Reply()
    if ns.IsLocked() then ns.Open(ns.live and ns.LIVE) return end
    ns.Open(ns.lastFrom)
    if ns.lastFrom and ns.Chat(ns.lastFrom) then
        ns.Select(ns.lastFrom)
        ui.input:SetFocus()
    end
end

-- Opens a chat ready to type, adding anything you had already written.
function ns.WriteTo(key, text)
    ns.Open(key)
    ns.Select(key)
    if text ~= "" then ui.input:SetText(text) end
    ui.input:SetFocus()
end

function ns.ResetPosition()
    ns.db.size = nil
    ui.frame:SetSize(WIDTH, HEIGHT)
    ns.db.windowSpot, ns.db.bubbleSpot = nil, nil
    Place(ui.frame, nil, "CENTER", 0, 40)
    Place(ui.bubble, nil, "LEFT", 40, 0)
end

local function SendInput()
    local text = ui.input:GetText()
    if text:match("^%s*$") then ui.input:ClearFocus() return end
    if ns.selected and ns.Send(ns.selected, text) then
        ns.LookUp(ns.selected)
        ui.input:SetText("")
        drafts[ns.selected] = nil
        ui.input:ClearFocus() -- so your movement keys work again straight away
        ui.messages:ScrollTo(ui.messages.range)
    else
        DrawHeader() -- blocked: your text stays in the box
    end
end

---------------------------------------------------------------------------
-- Creating it all
---------------------------------------------------------------------------

-- Draws everything that depends on the theme's style, or on whether the murloc is showing.
function ns.DrawLook()
    if not ui.grip then return end -- the window isn't finished yet
    local forever, plain, pet = ns.IsForever(), ns.IsPlain(), ns.db.pet
    ui.bubble.art:SetTexture(MEDIA .. (plain and "Brand\\mailround.png" or "Brand\\phone.png"))
    ui.logo.art:SetTexture(MEDIA .. (plain and "Brand\\mail.png" or "Brand\\round.png"))
    ui.home.picture:SetTexture(MEDIA .. (plain and "Brand\\mail.png" or "Brand\\app.png"))
    ui.home.choose.label:SetText(pet and "Choose a theme and murloc" or "Choose a theme")
    ui.tabs.shop:SetShown(pet)
    ui.list:SetPoint("BOTTOMRIGHT", -6, pet and 194 or 6) -- the list gets the murloc's space
    -- In the Forever theme the title bar and list reach the edges of the window.
    for _, panel in ipairs({ { ui.bar, -6, 6, 6, -4 }, { ui.side, -6, 2, 4, -6 } }) do
        local frame, left, top, right, bottom = panel[1], panel[2], panel[3], panel[4], panel[5]
        if not forever then left, top, right, bottom = 0, 0, 0, 0 end
        for _, shape in ipairs({ frame.fill, frame.edge }) do
            shape:SetPoint("TOPLEFT", left, top)
            shape:SetPoint("BOTTOMRIGHT", right, bottom)
        end
        frame.edge:SetShown(forever)
    end
    ns.DrawMurloc()
    ns.DrawMinimapButton()
end

local function BuildBubble()
    local bubble = CreateFrame("Button", "MrglgramBubble", UIParent)
    bubble:SetSize(68, 68)
    bubble:SetFrameStrata("MEDIUM")
    Place(bubble, ns.db.bubbleSpot, "LEFT", 40, 0)
    MakeMovable(bubble, bubble, "bubbleSpot")

    bubble.art = bubble:CreateTexture(nil, "ARTWORK")
    bubble.art:SetAllPoints()

    bubble.badge = bubble:CreateTexture(nil, "OVERLAY", nil, 1)
    bubble.badge:SetTexture(MEDIA .. "circle.tga")
    bubble.badge:SetSize(24, 24)
    bubble.badge:SetPoint("TOPLEFT", -3, 1)
    Paint(bubble.badge, "badge")
    bubble.count = Text(bubble, 13, "badgeText")
    bubble.count:SetDrawLayer("OVERLAY", 2)
    bubble.count:SetPoint("CENTER", bubble.badge)

    ui.bounce = bubble:CreateAnimationGroup()
    for i, height in ipairs({ 14, -14, 8, -8 }) do
        local hop = ui.bounce:CreateAnimation("Translation")
        hop:SetOffset(0, height)
        hop:SetDuration(0.13)
        hop:SetOrder(i)
    end

    bubble:SetScript("OnClick", function()
        ns.Toggle()
        if ui.frame:IsShown() then ns.LookUp(ns.selected) end
    end)
    bubble:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Mrglgram")
        GameTooltip:AddLine("Click to open it, or drag it somewhere else.", 1, 1, 1)
        GameTooltip:Show()
    end)
    bubble:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ui.bubble = bubble
end

function ns.DrawBadge()
    local unread = ns.TotalUnread()
    ns.DrawMinimapButton()
    ui.bubble.badge:SetShown(unread > 0)
    ui.bubble.count:SetText(unread > 0 and (unread > 99 and "99+" or unread) or "")
end

function ns.BuildWindow()
    ns.ApplyTheme(ns.db.theme)
    BuildBubble()

    local frame = CreateFrame("Frame", "MrglgramFrame", UIParent)
    ui.frame = frame
    frame:Hide()
    local size = ns.db.size or { WIDTH, HEIGHT }
    frame:SetSize(math.max(MIN_WIDTH, size[1]), math.max(MIN_HEIGHT, size[2]))
    frame:SetResizable(true)
    frame:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    Box(frame, "paper", "line")
    Place(frame, ns.db.windowSpot, "CENTER", 0, 40)
    table.insert(UISpecialFrames, "MrglgramFrame") -- Escape closes it

    -- Title bar
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT", 6, -6)
    bar:SetPoint("TOPRIGHT", -6, -6)
    bar:SetHeight(34)
    Box(bar, "bar", "line")
    ui.bar = bar
    MakeMovable(frame, bar, "windowSpot")
    local title = Heading(bar, 17, "ink")
    title:SetPoint("LEFT", 42, 0)
    title:SetText("Mrglgram")
    local logo = CreateFrame("Button", nil, bar)
    logo:SetSize(30, 30)
    logo:SetPoint("LEFT", 6, 0)
    logo.art = logo:CreateTexture(nil, "ARTWORK")
    logo.art:SetAllPoints()
    logo:SetScript("OnClick", ns.ShowHome)
    logo:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Go to the start page")
        GameTooltip:Show()
    end)
    logo:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ui.logo = logo
    local close = Button(bar, "x", 24, 24)
    close:SetPoint("RIGHT", -6, 0)
    close:SetScript("OnClick", function() frame:Hide() end)
    local house = Button(bar, "", 24, 24)
    house:SetPoint("RIGHT", -36, 0)
    house.picture = house:CreateTexture(nil, "ARTWORK")
    house.picture:SetTexture(MEDIA .. "Brand\\home.png")
    house.picture:SetSize(15, 15)
    house.picture:SetPoint("CENTER")
    Paint(house.picture, "ink")
    house:SetScript("OnClick", ns.ShowHome)
    house:SetScript("OnEnter", function(self)
        Paint(self.fill, "pop")
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText("Go to the start page")
        GameTooltip:Show()
    end)
    house:SetScript("OnLeave", function(self)
        Paint(self.fill, self.color)
        GameTooltip:Hide()
    end)
    ui.house = house
    ui.pages, ui.tabs = {}, {}
    for name, place in pairs({ settings = { "Settings", 78, -66 }, shop = { "Shop", 62, -150 } }) do
        local tab = Button(bar, place[1], place[2], 24)
        tab:SetPoint("RIGHT", place[3], 0)
        tab:SetScript("OnClick", function()
            if ui.page == name then ns.Open(ns.selected) else ns.ShowPage(name) end
        end)
        ui.tabs[name] = tab
    end

    -- People, on the left
    local side = CreateFrame("Frame", nil, frame)
    side:SetPoint("TOPLEFT", 6, -44)
    side:SetPoint("BOTTOMLEFT", 6, 6)
    side:SetWidth(LIST_WIDTH)
    Box(side, "pool", "line")
    ui.side = side
    ui.new = Input(side, "Whisper someone new")
    ui.new:SetPoint("TOPLEFT", 6, -6)
    ui.new:SetPoint("TOPRIGHT", -6, -6)
    ui.new:SetHeight(30)
    ui.new:SetMaxLetters(60)
    ns.AddSuggestions(ui.new, function(name)
        local chat, key = ns.StartChat(name)
        ui.new:SetText("")
        ui.new:ClearFocus()
        if chat then
            ns.Select(key)
            ns.LookUp(key)
            ui.input:SetFocus()
        end
    end)
    ui.list = ScrollArea(side, "pool")
    ui.list:SetPoint("TOPLEFT", 6, -42)
    ui.list:SetPoint("BOTTOMRIGHT", -6, 194)
    ui.list.child:SetWidth(LIST_WIDTH - 12)
    ui.rows = {}
    local murloc = ns.BuildMurloc(side)
    murloc:SetPoint("BOTTOMLEFT", 6, 4)
    murloc:SetPoint("BOTTOMRIGHT", -6, 4)
    ns.DrawMurloc()

    -- Chat, on the right
    local right = CreateFrame("Frame", nil, frame)
    right:SetPoint("TOPLEFT", side, "TOPRIGHT", 10, 0)
    right:SetPoint("BOTTOMRIGHT", -18, 12)
    ui.right = right
    ui.name = Text(right, 17, "words")
    ui.name:SetPoint("TOPLEFT", 2, -6)
    ui.name:SetPoint("TOPRIGHT", -110, -6)
    ui.name:SetWordWrap(false)
    ui.who = CreateFrame("Button", nil, right) -- lies over the name, so it can be clicked
    ui.who:SetPoint("TOPLEFT", 0, -2)
    ui.who:SetHeight(28)
    ui.who:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    ui.who:SetScript("OnClick", function()
        GameTooltip:Hide()
        ns.PersonMenu(ns.selected)
    end)
    ui.who:SetScript("OnEnter", function(self)
        Paint(ui.name, "quiet")
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText("Click to invite, ignore and more")
        GameTooltip:Show()
    end)
    ui.who:SetScript("OnLeave", function()
        Paint(ui.name, "words")
        GameTooltip:Hide()
    end)
    ui.status = CreateFrame("Button", nil, right) -- under the name: online or offline, and their zone
    ui.status:SetPoint("TOPLEFT", 0, -28)
    ui.status:SetPoint("TOPRIGHT", 0, -28)
    ui.status:SetHeight(18)
    ui.status.text = Text(ui.status, 12, "quiet")
    ui.status.text:SetPoint("LEFT", 2, 0)
    ui.status.text:SetPoint("RIGHT")
    ui.status.text:SetWordWrap(false)
    ui.online = CreateDot(ui.status, 13, "theirs")
    ui.online.ring:SetPoint("LEFT", 1, 0)
    ui.status:SetScript("OnClick", function() ns.LookUp(ns.selected) end)
    ui.status:SetScript("OnEnter", function(self)
        if not ns.CanLookUp(ns.selected) then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText("Click to check their zone")
        GameTooltip:Show()
    end)
    ui.status:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ui.heart = right:CreateTexture(nil, "ARTWORK")
    ui.heart:SetTexture(MEDIA .. "heart.tga")
    ui.heart:SetSize(20, 20)
    ui.close = Button(right, "Close chat", 98, 26, "soft")
    ui.close:SetPoint("TOPRIGHT", 0, -1)
    ui.close:SetScript("OnClick", function()
        GameTooltip:Hide()
        ns.CloseChat(ns.selected)
    end)
    ui.close:SetScript("OnEnter", function(self)
        Paint(self.fill, "pop")
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText("Takes this chat off your list and keeps the messages.\nTo delete them, right click the name.")
        GameTooltip:Show()
    end)
    ui.close:SetScript("OnLeave", function(self)
        Paint(self.fill, self.color)
        GameTooltip:Hide()
    end)

    ui.input = Input(right, "Type a message", true)
    ui.input:SetPoint("BOTTOMLEFT")
    ui.input:SetPoint("BOTTOMRIGHT", -78, 0)
    ui.input:SetHeight(34)
    if ui.input.SetMaxBytes then ui.input:SetMaxBytes(256) else ui.input:SetMaxLetters(255) end
    ui.input:SetScript("OnEnterPressed", SendInput)
    ui.input:SetScript("OnEditFocusGained", function(self) self.typing = true end)
    ui.input:SetScript("OnEditFocusLost", function(self) self.typing = false end)
    ui.send = Button(right, "Send", 70, 34, "soft")
    ui.send:SetPoint("BOTTOMRIGHT")
    ui.send:SetScript("OnClick", SendInput)

    ui.notice = Text(right, 12, "words")
    ui.notice:SetPoint("BOTTOMLEFT", 4, 40)
    ui.notice:SetPoint("BOTTOMRIGHT", -4, 40)
    ui.notice:SetText("Addons can't send whispers in here. You can still reply with /r in the normal chat box.")

    ui.messages = ScrollArea(right)
    ui.messages:SetPoint("TOPLEFT", 0, -50)
    ui.messages:SetPoint("BOTTOMRIGHT", 0, 72)
    ui.bubbles = {}
    ui.live = CreateFrame("Frame", nil, right)
    ui.live:SetPoint("TOPLEFT", 0, -34)
    ui.live:SetPoint("BOTTOMRIGHT", 0, 72)
    ui.live:SetClipsChildren(true)
    ui.live:Hide()
    ui.liveItems = {}
    ui.home = CreateFrame("Frame", nil, right)
    ui.home:SetAllPoints()
    ui.home.area = ScrollArea(ui.home)
    ui.home.area:SetAllPoints()
    local page = ui.home.area.child
    ui.home.picture = page:CreateTexture(nil, "ARTWORK")
    ui.home.title = Heading(page, 20)
    ui.home.text = Text(page, 12, "words")
    ui.home.choose = Button(page, "Choose a theme and murloc", 210, 32, "bar")
    ui.home.choose:SetScript("OnClick", ns.OpenSettings)
    ui.home.test = Button(page, "Get a test whisper", 210, 32, "soft")
    ui.home.test:SetScript("OnClick", function()
        local _, key = ns.Demo()
        ns.Select(key)
    end)
    for _, button in ipairs({ ui.home.choose, ui.home.test }) do
        button.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
    end
    ui.home.guide = ns.BuildGuide(page)

    local play = ns.BuildPlay(frame)
    play:SetPoint("TOPLEFT", side, "TOPRIGHT", 10, 0)
    play:SetPoint("BOTTOMRIGHT", -18, 12)

    ui.pages.settings = ns.BuildSettings(frame)
    ui.pages.shop = ns.BuildShop(frame)
    ui.pages.album = ns.BuildAlbum(frame)
    for _, area in pairs(ui.pages) do
        area:Hide()
        area.cover:Hide()
    end

    -- The corner you drag to change the size
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(frame:GetFrameLevel() + 20)
    local lines = grip:CreateTexture(nil, "ARTWORK")
    lines:SetTexture(MEDIA .. "grip.tga")
    lines:SetAllPoints()
    Paint(lines, "line")
    grip:SetScript("OnEnter", function() Paint(lines, "accent") end)
    grip:SetScript("OnLeave", function() Paint(lines, "line") end)
    grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        frame:SetUserPlaced(false)
        ns.db.size = { frame:GetWidth(), frame:GetHeight() }
        local point, _, relative, x, y = frame:GetPoint()
        ns.db.windowSpot = { point, relative, x, y }
    end)
    ui.grip = grip
    frame:SetScript("OnSizeChanged", function()
        if not ui.frame:IsShown() then return end
        DrawList()
        DrawMessages(true)
        DrawPage()
        ns.DrawPlay()
        if ui.home:IsShown() then DrawHome() end
    end)

    ns.DrawLook()

    -- Shift-clicking an item while typing here adds its link.
    local function InsertLink(link)
        if ui.input.typing and not ns.IsSecret(link) and type(link) == "string" then
            ui.input:Insert(link)
        end
    end
    if ChatFrameUtil and ChatFrameUtil.InsertLink then
        hooksecurefunc(ChatFrameUtil, "InsertLink", InsertLink)
    elseif ChatEdit_InsertLink then
        hooksecurefunc("ChatEdit_InsertLink", InsertLink)
    end

    frame:SetScript("OnShow", function() ns.DrawMurloc() end) -- it isn't drawn while the window is closed

    -- Keeps the "addon chat is paused" notice up to date.
    C_Timer.NewTicker(2, function()
        if ui.frame:IsShown() then DrawHeader() end
    end)
end
