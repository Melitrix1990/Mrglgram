-- Mrglgram: Album
-- Once your murloc is fully grown you can start again with a new egg. The old one is kept
-- here, with its name, colour and outfit.

local _, ns = ...

local GAP, CARD_HEIGHT, PICTURE = 8, 176, 112
local NAMES = { "Gurglebee", "Splish", "Pebble", "Bloop", "Minnow", "Kelpie", "Wobble", "Dribble" }

local page
local asking = false -- true while it's checking you really want a new egg

---------------------------------------------------------------------------
-- Starting again
---------------------------------------------------------------------------

-- Every murloc you've raised before this one, oldest first.
function ns.Album()
    return ns.db.album
end

local function NewName()
    local free, taken = {}, { [ns.db.murloc.name] = true }
    for _, old in ipairs(ns.db.album) do taken[old.name] = true end
    for _, name in ipairs(NAMES) do
        if not taken[name] then free[#free + 1] = name end
    end
    if #free == 0 then free = NAMES end
    return free[math.random(#free)]
end

local function NewColor()
    local others = {}
    for _, color in ipairs(ns.MURLOC_COLORS) do
        if color ~= ns.db.murloc.color then others[#others + 1] = color end
    end
    return others[math.random(#others)]
end

-- Moves your murloc into the album and gives you an egg. Returns true if it did.
-- Shells, keepsakes, backgrounds and everything from the shop stay yours.
function ns.StartAgain()
    local murloc = ns.db.murloc
    if murloc.whispers < ns.STAGES[#ns.STAGES].whispers then return false end
    table.insert(ns.db.album, { name = murloc.name, color = murloc.color, hat = murloc.hat, wear = murloc.wear,
        whispers = murloc.whispers, added = time() })
    local name, color = NewName(), NewColor()
    ns.db.before = ns.db.before + murloc.whispers -- so presents carry on where they were
    murloc.whispers, murloc.hat, murloc.wear = 0, nil, {}
    murloc.name, murloc.color = name, color
    ns.MurlocChanged()
    ns.Print("your new egg is called " .. name .. ". You can change its name and colour in Settings.")
    return true
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local function Ask(value)
    asking = value
    ns.DrawAlbum()
end

local function CreateCard()
    local card = CreateFrame("Frame", nil, page.area.child)
    ns.Box(card, "theirs", "line")
    card.body = ns.CreateBody(card, PICTURE)
    for _, part in ipairs(card.body.parts) do
        part:SetSize(PICTURE, PICTURE)
        part:SetPoint("TOP", 0, -4)
    end
    for i, name in ipairs({ "name", "count", "added" }) do
        local text = ns.Text(card, i == 1 and 13 or 11, i == 1 and "words" or "quiet")
        text:SetPoint("TOPLEFT", 6, -104 - i * 16)
        text:SetPoint("TOPRIGHT", -6, -104 - i * 16)
        text:SetJustifyH("CENTER")
        text:SetWordWrap(false)
        card[name] = text
    end
    return card
end

function ns.BuildAlbum(frame)
    local area = ns.ScrollArea(frame)
    page = { area = area, cards = {} }
    area:SetPoint("TOPLEFT", 16, -50)
    area:SetPoint("BOTTOMRIGHT", -18, 12)
    local child = area.child
    local title = ns.Heading(child, 19)
    title:SetPoint("TOPLEFT")
    title:SetText("Family album")
    page.back = ns.Button(child, "Back", 64, 26, "soft")
    page.back:SetPoint("TOPRIGHT", 0, -1)
    page.back:SetScript("OnClick", ns.ShowHome)
    page.text = ns.Text(child, 13, "quiet")
    page.text:SetPoint("TOPLEFT", 0, -34)

    page.start = ns.Button(child, "Start again with a new egg", 210, 30, "bar")
    page.start:SetScript("OnClick", function() Ask(true) end)
    -- "Keep" takes the place of the first button, so clicking twice by mistake does nothing.
    page.keep = ns.Button(child, "", 210, 30, "button")
    page.keep:SetScript("OnClick", function() Ask(false) end)
    page.yes = ns.Button(child, "Yes, start again", 130, 30, "soft")
    page.yes:SetScript("OnClick", function()
        asking = false
        if ns.StartAgain() then ns.PopSound() end
        ns.DrawMurloc()
        ns.DrawAlbum()
    end)
    for _, button in ipairs({ page.start, page.keep, page.yes }) do
        button.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
    end
    return area
end

-- Called whenever the page is opened, so it never opens halfway through asking.
function ns.OpenAlbum()
    asking = false
    page.area:ScrollTo(0)
end

function ns.DrawAlbum()
    if not page then return end
    local width = page.area:GetWidth()
    page.area.child:SetWidth(width)
    page.text:SetWidth(width)

    local murloc, album = ns.db.murloc, ns.Album()
    local grown = ns.MurlocStage() == #ns.STAGES
    asking = asking and grown
    if asking then
        page.text:SetText(murloc.name .. " will move into this album for good, and you'll get a new egg to raise. "
            .. "You keep your shells, keepsakes, backgrounds and everything from the shop.")
    elseif grown then
        page.text:SetText(murloc.name .. " is fully grown. You can keep it as it is, or move it in here and raise a new egg.")
    elseif #album == 0 then
        page.text:SetText("This is where your grown-up murlocs will live. Once yours is a " .. ns.STAGES[#ns.STAGES].name
            .. ", you can move it in here and raise a new egg.")
    else
        page.text:SetText("These are the murlocs you've raised. " .. murloc.name .. " can join them once it's a "
            .. ns.STAGES[#ns.STAGES].name .. ".")
    end
    local top = 34 + page.text:GetStringHeight() + 12
    page.start:SetShown(grown and not asking)
    page.keep:SetShown(asking)
    page.yes:SetShown(asking)
    page.start:SetPoint("TOPLEFT", 0, -top)
    page.keep:SetPoint("TOPLEFT", 0, -top)
    page.keep.label:SetText("Keep my murloc")
    page.yes:SetPoint("TOPLEFT", 218, -top)
    if grown then top = top + 44 end

    local cardWidth = math.floor((width - GAP * 2) / 3)
    for i = 1, math.max(#album, #page.cards) do
        local old = album[#album - i + 1] -- newest first
        page.cards[i] = page.cards[i] or CreateCard()
        local card = page.cards[i]
        card:SetShown(old ~= nil)
        if old then
            card:SetPoint("TOPLEFT", (i - 1) % 3 * (cardWidth + GAP), -top - math.floor((i - 1) / 3) * (CARD_HEIGHT + GAP))
            card:SetSize(cardWidth, CARD_HEIGHT)
            ns.DressBody(card.body, #ns.STAGES, old.color, "happy", old.hat, old.wear)
            card.name:SetText(old.name)
            card.count:SetText(old.whispers .. " whispers")
            card.added:SetText("Joined " .. date("%d %b %Y", old.added):gsub("^0", ""))
        end
    end
    page.area:SetContentHeight(top + math.ceil(#album / 3) * (CARD_HEIGHT + GAP))
    page.area:ScrollTo(page.area:GetVerticalScroll())
end
