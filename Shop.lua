-- Mrglgram: Shop
-- Earn shells by whispering, then spend them on backgrounds, things for your murloc to
-- wear or hold, and pool decorations.

local ADDON, ns = ...

local FOLDER = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Shop\\"
local GAP = 8
local MAX_OUT = 2 -- decorations that fit beside your murloc
local HOME_HEIGHT = 100 -- a background's card
local CARD_HEIGHT = 112
local FIRST = 198 -- where the parts below the backgrounds start

ns.SHOP = {
    { id = "leaf", name = "Leaf", price = 15, kind = "hat" },
    { id = "flower", name = "Flower", price = 25, kind = "hat" },
    { id = "bow", name = "Bow", price = 40, kind = "hat" },
    { id = "pirate", name = "Pirate hat", price = 75, kind = "hat" },
    { id = "wizard", name = "Wizard hat", price = 120, kind = "hat" },
    { id = "crown", name = "Crown", price = 250, kind = "hat" },
    { id = "round", name = "Round glasses", price = 40, kind = "glasses" },
    { id = "sunglasses", name = "Sunglasses", price = 80, kind = "glasses" },
    { id = "starglasses", name = "Star glasses", price = 140, kind = "glasses" },
    { id = "stripy", name = "Stripy scarf", price = 35, kind = "neck" },
    { id = "spotty", name = "Spotty scarf", price = 60, kind = "neck" },
    { id = "garland", name = "Flower garland", price = 100, kind = "neck" },
    { id = "balloon", name = "Balloon", price = 50, kind = "hand" },
    { id = "lollipop", name = "Lollipop", price = 70, kind = "hand" },
    { id = "pinwheel", name = "Pinwheel", price = 110, kind = "hand" },
    { id = "trident", name = "Toy trident", price = 200, kind = "hand" },
    { id = "weedcape", name = "Seaweed cape", price = 120, kind = "cape" },
    { id = "redcape", name = "Red cape", price = 180, kind = "cape" },
    { id = "starcape", name = "Starry cape", price = 350, kind = "cape" },
    { id = "strawnest", name = "Straw nest", price = 15, kind = "nest" },
    { id = "weednest", name = "Seaweed nest", price = 30, kind = "nest" },
    { id = "star", name = "Starfish", price = 10, kind = "pool" },
    { id = "clam", name = "Clam", price = 25, kind = "pool" },
    { id = "chest", name = "Treasure chest", price = 60, kind = "pool" },
    { id = "castle", name = "Sandcastle", price = 90, kind = "pool" },
    { id = "jelly", name = "Jellyfish", price = 150, kind = "pool" },
    { id = "wreck", name = "Shipwreck", price = 300, kind = "pool" },
}

-- The parts of the page, in order. "stage" is how big your murloc has to be.
local PARTS = {
    { kind = "nest", name = "Egg nests", on = "Use", off = "Put away" }, -- gone once the egg hatches
    { kind = "hat", name = "Hats", on = "Wear", off = "Take off" },
    { kind = "glasses", name = "Glasses", on = "Wear", off = "Take off", stage = 2 },
    { kind = "neck", name = "Scarves", on = "Wear", off = "Take off", stage = 3 },
    { kind = "hand", name = "Things to hold", on = "Hold", off = "Put down", stage = 3 },
    { kind = "cape", name = "Capes", on = "Wear", off = "Take off", stage = 3 },
    { kind = "pool", name = "Pool decorations (you can have two out at once)", on = "Put out", off = "Put away" },
}
local parts, kinds = {}, {}
for _, part in ipairs(PARTS) do parts[part.kind] = part end
for _, item in ipairs(ns.SHOP) do kinds[item.id] = item.kind end

local page = { cards = {}, homes = {}, titles = {} }

function ns.ShopPicture(id)
    return FOLDER .. id .. ".png"
end

-- Everything a murloc wears is drawn to fit each stage. Things it holds need another
-- picture for when it has its arms up.
function ns.WornPicture(id, stage, mood)
    local armsUp = mood == "happy" and stage >= 3 and (id == "dungeon" or kinds[id] == "hand")
    return FOLDER .. id .. stage .. (armsUp and "happy" or "") .. ".png"
end

function ns.IsKind(id, kind)
    return id ~= nil and kinds[id] == kind
end

local function FindOut(id)
    for i, other in ipairs(ns.db.out) do
        if other == id then return i end
    end
end

local function IsUsed(item)
    if item.kind == "hat" then return ns.db.murloc.hat == item.id end
    if item.kind == "pool" then return FindOut(item.id) ~= nil end
    return ns.db.murloc.wear[item.kind] == item.id
end

-- Puts something on or out, or takes it off again.
local function Toggle(item)
    if item.kind == "hat" then
        ns.db.murloc.hat = not IsUsed(item) and item.id or nil
        ns.MurlocChanged()
        return
    elseif item.kind ~= "pool" then
        ns.db.murloc.wear[item.kind] = not IsUsed(item) and item.id or nil
        ns.MurlocChanged()
        return
    end
    local spot = FindOut(item.id)
    if spot then
        table.remove(ns.db.out, spot)
    else
        table.insert(ns.db.out, item.id)
        if #ns.db.out > MAX_OUT then table.remove(ns.db.out, 1) end
    end
end

local function TooSmall(part)
    return part.stage ~= nil and ns.MurlocStage() < part.stage
end

local function Click(item)
    if not ns.db.owned[item.id] then
        if ns.db.shells < item.price or TooSmall(parts[item.kind]) then return end
        ns.db.shells = ns.db.shells - item.price
        ns.db.owned[item.id] = true
        if ns.db.sound ~= "off" then
            PlaySoundFile("Interface\\AddOns\\" .. ADDON .. "\\Media\\bubble.mp3", "Master")
        end
    end
    Toggle(item)
    ns.DrawMurloc()
    ns.DrawShop()
end

local function CreateCard(parent, item)
    local card = ns.Button(parent, "", 100, CARD_HEIGHT)
    card.spot = card:CreateTexture(nil, "ARTWORK", nil, 1) -- keeps dark pictures visible in dark mode
    card.spot:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\circle.tga")
    card.spot:SetSize(56, 56)
    card.spot:SetPoint("TOP", 0, -6)
    ns.Paint(card.spot, "spot")
    card.picture = card:CreateTexture(nil, "ARTWORK", nil, 2)
    card.picture:SetTexture(ns.ShopPicture(item.id))
    card.picture:SetSize(52, 52)
    card.picture:SetPoint("TOP", 0, -8)
    card.name = ns.Text(card, 12)
    card.name:SetPoint("TOP", 0, -64)
    card.name:SetText(item.name)
    card.price = ns.Text(card, 11, "faint")
    card.price:SetPoint("TOP", 0, -86)
    card:SetScript("OnClick", function() Click(item) end)
    return card
end

---------------------------------------------------------------------------
-- Backgrounds
---------------------------------------------------------------------------

-- What buying would get you next: the price, or nil if there's nothing left.
local function NextPrice(home)
    return home.prices[(ns.db.homes[home.id] or 0) + 1]
end

local function BuyHome(home)
    local price = NextPrice(home)
    if not price or ns.db.shells < price or ns.MurlocStage() < home.stage then return end
    local level = ns.db.homes[home.id]
    ns.db.shells = ns.db.shells - price
    ns.db.homes[home.id] = (level or 0) + 1
    if not level then ns.db.home = home.id end -- moves in straight away
    ns.PopSound()
    ns.DrawMurloc()
    ns.DrawShop()
end

local function CreateHomeCard(parent, home)
    local card = CreateFrame("Frame", nil, parent)
    ns.Box(card, "white", "line")
    card.picture = card:CreateTexture(nil, "ARTWORK")
    card.picture:SetSize(125, 84)
    card.picture:SetPoint("LEFT", 8, 0)
    card.name = ns.Text(card, 13)
    card.name:SetPoint("TOPLEFT", 141, -10)
    card.name:SetText(home.name)
    card.info = ns.Text(card, 11, "faint")
    card.info:SetPoint("TOPLEFT", 141, -28)
    card.info:SetPoint("TOPRIGHT", -6, -28)
    card.use = ns.Button(card, "Use", 48, 24)
    card.use:SetPoint("BOTTOMLEFT", 140, 8)
    card.use:SetScript("OnClick", function()
        ns.db.home = home.id
        ns.DrawMurloc()
        ns.DrawShop()
    end)
    card.buy = ns.Button(card, "", 66, 24, "soft")
    card.buy:SetScript("OnClick", function() BuyHome(home) end)
    for _, button in ipairs({ card.use, card.buy }) do
        button.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "")
    end
    return card
end

local function DrawHomes(width)
    local cardWidth = math.floor((width - GAP) / 2)
    for i, card in ipairs(page.homes) do
        local home = ns.HOMES[i]
        local level, price = ns.db.homes[home.id], NextPrice(home)
        local tooSmall = ns.MurlocStage() < home.stage
        card:SetPoint("TOPLEFT", (i - 1) % 2 * (cardWidth + GAP), -76 - math.floor((i - 1) / 2) * (HOME_HEIGHT + GAP))
        card:SetSize(cardWidth, HOME_HEIGHT)
        card.picture:SetTexture(ns.HomePicture(home.id, level or 1))
        card.picture:SetAlpha((level or not tooSmall and ns.db.shells >= price) and 1 or 0.5)
        ns.Calm(card.picture)
        if not level then
            card.info:SetText(tooSmall and "Once your murloc is a " .. ns.STAGES[home.stage].name or "You can upgrade it twice")
        elseif price then
            card.info:SetText("Next: " .. home.upgrades[level])
        else
            card.info:SetText("It has every upgrade")
        end
        local using = ns.db.home == home.id
        card.use:SetShown(level ~= nil)
        card.use.label:SetText(using and "In use" or "Use")
        card.use.color = using and "pop" or "button"
        ns.Paint(card.use.fill, card.use.color)
        card.buy:SetShown(price ~= nil)
        if price then card.buy.label:SetText(price .. " shells") end
        card.buy:SetPoint("BOTTOMLEFT", level and 192 or 140, 8)
        card.buy:SetAlpha((price and ns.db.shells >= price and not tooSmall) and 1 or 0.5)
    end
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

function ns.BuildShop(frame)
    local area = ns.ScrollArea(frame)
    page.area = area
    area:SetPoint("TOPLEFT", 16, -50)
    area:SetPoint("BOTTOMRIGHT", -18, 12)
    local child = area.child

    local title = ns.Heading(child, 19)
    title:SetPoint("TOPLEFT")
    title:SetText("Shop")
    local shell = child:CreateTexture(nil, "ARTWORK")
    shell:SetTexture(ns.ShopPicture("shell"))
    shell:SetSize(22, 22)
    shell:SetPoint("TOPRIGHT", -52, 0)
    page.shells = ns.Text(child, 16, "words")
    page.shells:SetPoint("TOPLEFT", shell, "TOPRIGHT", 5, -3)

    page.intro = ns.Text(child, 13, "quiet")
    page.intro:SetPoint("TOPLEFT", 0, -28)
    page.intro:SetText("You get a shell for every whisper you send or receive, up to 100 a day.")
    local homes = ns.Text(child, 14, "words")
    homes:SetPoint("TOPLEFT", 0, -54)
    homes:SetText("Backgrounds")
    for _, part in ipairs(PARTS) do
        page.titles[part.kind] = ns.Text(child, 14, "words")
        page.titles[part.kind]:SetWordWrap(false)
    end

    for i, home in ipairs(ns.HOMES) do page.homes[i] = CreateHomeCard(child, home) end
    for i, item in ipairs(ns.SHOP) do
        page.cards[i] = CreateCard(child, item)
        page.cards[i].item = item
    end
    return area
end

-- Why something you chose isn't showing at the moment, if there's a reason.
local function DressedUpFor(kind)
    local holiday = ns.Holiday()
    if ns.MurlocHat() == "dungeon" then return (kind == "hat" or kind == "hand") and "battle" or nil end
    return holiday and (kind == "hat" or kind == "neck") and holiday.name or nil
end

local function DrawCard(card, part)
    local item, tooSmall = card.item, TooSmall(part)
    local owned, used = ns.db.owned[item.id], IsUsed(item)
    local missing = item.price - ns.db.shells
    if used then
        card.price:SetText(part.off)
    elseif owned then
        card.price:SetText(part.on)
    elseif missing > 0 or tooSmall then
        card.price:SetText(item.price .. " shells")
    else
        card.price:SetText("Buy (" .. item.price .. " shells)")
    end
    card.spot:SetShown(ns.IsDark() and true or false)
    card.picture:SetAlpha((owned or missing <= 0 and not tooSmall) and 1 or 0.4)
    card.color = used and "pop" or "white"
    ns.Paint(card.fill, card.color)
    ns.Paint(card.price, used and "ink" or "faint")
end

function ns.DrawShop()
    if not page.area then return end
    local width = page.area:GetWidth()
    page.area.child:SetWidth(width)
    page.shells:SetText(ns.db.shells)
    DrawHomes(width)

    local cardWidth, top = math.floor((width - GAP * 2) / 3), FIRST
    for _, part in ipairs(PARTS) do
        local shown = part.kind ~= "nest" or ns.MurlocStage() == 1
        local title, reason = page.titles[part.kind], DressedUpFor(part.kind)
        title:SetShown(shown)
        title:SetPoint("TOPLEFT", 0, -top)
        title:SetWidth(width)
        if TooSmall(part) then
            title:SetText(part.name .. " (once your murloc is a " .. ns.STAGES[part.stage].name .. ")")
        elseif reason then
            title:SetText(part.name .. " (your murloc is dressed up for " .. reason .. " at the moment)")
        else
            title:SetText(part.name)
        end
        local place = 0
        for _, card in ipairs(page.cards) do
            if card.item.kind == part.kind then
                card:SetShown(shown)
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", place % 3 * (cardWidth + GAP), -top - 22 - math.floor(place / 3) * (CARD_HEIGHT + GAP))
                card:SetSize(cardWidth, CARD_HEIGHT)
                DrawCard(card, part)
                place = place + 1
            end
        end
        if shown then top = top + 22 + math.ceil(place / 3) * (CARD_HEIGHT + GAP) + 10 end
    end
    page.area:SetContentHeight(top - GAP - 6)
    page.area:ScrollTo(page.area:GetVerticalScroll())
end
