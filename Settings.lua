-- Mrglgram: Settings
-- The page where you change your theme, murloc, sound and other choices.

local _, ns = ...

local GAP = 8
local COLUMNS = 4
local page = { cards = {}, sounds = {}, toggles = {}, murlocs = {} }

-- The ones marked "pet" only matter while your murloc is showing.
local TOGGLES = {
    { key = "hide", text = "Hide whispers from the normal chat box" },
    { key = "popup", text = "Open this window when I get a whisper" },
    { key = "minimap", text = "Show a button on the minimap" },
    { key = "pet", text = "Show my murloc (it keeps growing while it's hidden)" },
    { key = "share", pet = true, text = "Show my murloc to other Mrglgram users, and show me theirs" },
    { key = "stickers", pet = true, text = "Add murloc stickers to messages with hug, lol, love, gz or gn" },
    { key = "outfits", pet = true, text = "Dress my murloc up for holidays and battles" },
}

local DOTS = { "bar", "pool", "mine", "pop", "ink" }

local function CreateCard(parent, number, theme)
    local card = CreateFrame("Button", nil, parent)
    ns.Box(card, "white", "line")
    card.name = ns.Text(card, 12)
    card.name:SetPoint("TOPLEFT", 8, -8)
    card.name:SetPoint("TOPRIGHT", -4, -8)
    card.name:SetWordWrap(false)
    card.name:SetText(theme.name)
    -- A few dots to show the theme's own colours
    card.dots = {}
    for i, color in ipairs(DOTS) do
        local dot = card:CreateTexture(nil, "ARTWORK")
        dot:SetTexture("Interface\\AddOns\\Mrglgram\\Media\\circle.tga")
        dot:SetSize(18, 18)
        dot:SetPoint("TOPLEFT", 8 + (i - 1) * 21, -28)
        ns.Paint(dot, theme.dots and theme.dots[i] or theme.colors[color])
        card.dots[i] = dot
    end
    card:SetScript("OnClick", function()
        ns.ApplyTheme(number)
        ns.Refresh()
        ns.DrawSettings()
    end)
    return card
end

-- Marks the chosen button, and keeps it marked after the mouse moves away.
local function Mark(button, chosen)
    button.color = chosen and "pop" or "white"
    ns.Paint(button.fill, button.color)
end

local function BuildMurlocChoices(child)
    local label = ns.Text(child, 13, "quiet")
    page.murlocLabel = label
    label:SetPoint("TOPLEFT", 0, -172)
    label:SetText("Your murloc")

    local name = ns.Input(child, "Name", true)
    name:SetPoint("TOPLEFT", 0, -198)
    name:SetSize(150, 32)
    name:SetMaxLetters(16)
    name:SetScript("OnEnterPressed", name.ClearFocus)
    name:SetScript("OnEditFocusLost", function(self)
        local text = self:GetText():gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if text ~= "" and text ~= ns.db.murloc.name then
            ns.db.murloc.name = text
            ns.MurlocChanged()
        end
        self:SetText(ns.db.murloc.name)
        ns.DrawMurloc()
    end)
    page.name = name

    for i, color in ipairs(ns.MURLOC_COLORS) do
        local button = ns.Button(child, "", 56, 60)
        button:SetPoint("TOPLEFT", 158 + (i - 1) * 61, -192)
        button.picture = button:CreateTexture(nil, "ARTWORK")
        button.picture:SetPoint("TOPLEFT", 3, -3)
        button.picture:SetPoint("BOTTOMRIGHT", -3, 7)
        button:SetScript("OnClick", function()
            ns.db.murloc.color = color
            ns.MurlocChanged()
            ns.DrawMurloc()
            ns.DrawSettings()
        end)
        page.murlocs[i] = button
    end
end

function ns.BuildSettings(frame)
    local area = ns.ScrollArea(frame)
    page.area = area
    area:SetPoint("TOPLEFT", 16, -50)
    area:SetPoint("BOTTOMRIGHT", -18, 12)
    local child = area.child

    local title = ns.Heading(child, 19)
    title:SetPoint("TOPLEFT")
    title:SetText("Settings")
    page.dark = ns.Button(child, "", 52, 26)
    page.dark:SetPoint("TOPRIGHT")
    page.dark:SetScript("OnClick", function()
        ns.db.dark = not ns.db.dark
        ns.ApplyTheme(ns.db.theme)
        ns.Refresh()
        ns.DrawSettings()
    end)
    local darkLabel = ns.Text(child, 13, "words")
    darkLabel:SetPoint("RIGHT", page.dark, "LEFT", -10, 0)
    darkLabel:SetText("Dark mode")
    page.intro = ns.Text(child, 13, "quiet")
    page.intro:SetPoint("TOPLEFT", 0, -26)
    page.intro:SetText("Theme")

    for i, theme in ipairs(ns.THEMES) do page.cards[i] = CreateCard(child, i, theme) end

    BuildMurlocChoices(child)

    page.soundLabel = ns.Text(child, 13, "quiet")
    page.soundLabel:SetText("Sound for new whispers")
    for i, sound in ipairs(ns.SOUNDS) do
        local button = ns.Button(child, sound.name, 92, 28)
        button:SetScript("OnClick", function()
            ns.db.sound = sound.id
            ns.PlaySound(true)
            ns.DrawSettings()
        end)
        page.sounds[i] = button
    end

    for i, toggle in ipairs(TOGGLES) do
        local button = ns.Button(child, "", 52, 26)
        button:SetScript("OnClick", function()
            ns.db[toggle.key] = not ns.db[toggle.key]
            ns.UpdateHiding()
            ns.MurlocChanged()
            ns.DrawLook()
            ns.Refresh()
            ns.DrawSettings()
        end)
        button.text = ns.Text(child, 13, "words")
        button.text:SetPoint("LEFT", button, "RIGHT", 10, 0)
        button.text:SetText(toggle.text)
        page.toggles[i] = button
    end

    return area
end

function ns.DrawSettings()
    local width = page.area:GetWidth()
    page.area.child:SetWidth(width)

    local cardWidth = math.floor((width - GAP * (COLUMNS - 1)) / COLUMNS)
    for i, card in ipairs(page.cards) do
        local column, row = (i - 1) % COLUMNS, math.floor((i - 1) / COLUMNS)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", column * (cardWidth + GAP), -48 - row * (54 + GAP))
        card:SetSize(cardWidth, 54)
        ns.Paint(card.fill, i == ns.db.theme and "soft" or "white")
        card.dots[#DOTS]:SetShown(not ns.IsDark()) -- too dark to see on a dark card
    end
    Mark(page.dark, ns.db.dark)
    page.dark.label:SetText(ns.db.dark and "On" or "Off")
    page.murlocLabel:SetShown(ns.db.pet)
    page.name:SetShown(ns.db.pet)
    if not page.name:HasFocus() then page.name:SetText(ns.db.murloc.name) end
    for i, button in ipairs(page.murlocs) do
        local color = ns.MURLOC_COLORS[i]
        button.picture:SetTexture(ns.MurlocPicture(ns.MurlocStage(), color, "awake"))
        button:SetShown(ns.db.pet)
        Mark(button, color == ns.db.murloc.color)
    end

    -- Everything below the murloc moves up when it's hidden.
    local y = ns.db.pet and -266 or -172
    page.soundLabel:SetPoint("TOPLEFT", 0, y)
    for i, button in ipairs(page.sounds) do
        button:SetPoint("TOPLEFT", (i - 1) * (92 + GAP), y - 20)
        Mark(button, ns.SOUNDS[i].id == ns.db.sound)
    end
    y = y - 54
    for i, button in ipairs(page.toggles) do
        local on = ns.db[TOGGLES[i].key]
        Mark(button, on)
        button.label:SetText(on and "On" or "Off")
        local shown = ns.db.pet or not TOGGLES[i].pet
        button:SetShown(shown)
        button.text:SetShown(shown)
        if shown then
            button:SetPoint("TOPLEFT", 0, y)
            y = y - 30
        end
    end
    page.area:SetContentHeight(-y)
    page.area:ScrollTo(page.area:GetVerticalScroll())
end
