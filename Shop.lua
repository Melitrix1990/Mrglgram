-- Mrglgram: Shop
-- Earn shells by whispering, then spend them on hats and pool decorations.

local ADDON, ns = ...

local FOLDER = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Shop\\"
local GAP = 8
local MAX_OUT = 2 -- decorations that fit beside your murloc

ns.SHOP = {
    { id = "leaf", name = "Leaf", price = 15, kind = "hat" },
    { id = "flower", name = "Flower", price = 25, kind = "hat" },
    { id = "bow", name = "Bow", price = 40, kind = "hat" },
    { id = "pirate", name = "Pirate hat", price = 75, kind = "hat" },
    { id = "wizard", name = "Wizard hat", price = 120, kind = "hat" },
    { id = "crown", name = "Crown", price = 250, kind = "hat" },
    { id = "star", name = "Starfish", price = 10, kind = "pool" },
    { id = "clam", name = "Clam", price = 25, kind = "pool" },
    { id = "chest", name = "Treasure chest", price = 60, kind = "pool" },
    { id = "castle", name = "Sandcastle", price = 90, kind = "pool" },
    { id = "jelly", name = "Jellyfish", price = 150, kind = "pool" },
    { id = "wreck", name = "Shipwreck", price = 300, kind = "pool" },
}

local page = { cards = {} }

function ns.ShopPicture(id)
    return FOLDER .. id .. ".png"
end

-- Each hat is drawn to fit each stage's head.
function ns.HatPicture(hat, stage)
    return FOLDER .. hat .. stage .. ".png"
end

function ns.IsHat(id)
    for _, item in ipairs(ns.SHOP) do
        if item.id == id then return item.kind == "hat" end
    end
    return false
end

local function FindOut(id)
    for i, other in ipairs(ns.db.out) do
        if other == id then return i end
    end
end

local function IsUsed(item)
    if item.kind == "hat" then return ns.db.murloc.hat == item.id end
    return FindOut(item.id) ~= nil
end

-- Puts something on or out, or takes it off again.
local function Toggle(item)
    if item.kind == "hat" then
        ns.db.murloc.hat = not IsUsed(item) and item.id or nil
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

local function Click(item)
    if not ns.db.owned[item.id] then
        if ns.db.shells < item.price then return end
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
    local card = ns.Button(parent, "", 100, 112)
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

function ns.BuildShop(frame)
    local area = ns.ScrollArea(frame)
    page.area = area
    area:SetPoint("TOPLEFT", 16, -50)
    area:SetPoint("BOTTOMRIGHT", -18, 12)
    local child = area.child

    local title = ns.Text(child, 19)
    title:SetPoint("TOPLEFT")
    title:SetText("Shop")
    local shell = child:CreateTexture(nil, "ARTWORK")
    shell:SetTexture(ns.ShopPicture("shell"))
    shell:SetSize(22, 22)
    shell:SetPoint("TOPRIGHT", -52, 0)
    page.shells = ns.Text(child, 16)
    page.shells:SetPoint("TOPLEFT", shell, "TOPRIGHT", 5, -3)

    page.intro = ns.Text(child, 13, "faint")
    page.intro:SetPoint("TOPLEFT", 0, -28)
    page.intro:SetText("You get a shell for every whisper you send or receive, up to 100 a day.")
    page.hats = ns.Text(child, 14)
    page.hats:SetPoint("TOPLEFT", 0, -54)
    page.pool = ns.Text(child, 14)
    page.pool:SetPoint("TOPLEFT", 0, -326)
    page.pool:SetText("Pool decorations (you can have two out at once)")

    for i, item in ipairs(ns.SHOP) do page.cards[i] = CreateCard(child, item) end
    return area
end

function ns.DrawShop()
    if not page.area then return end
    local width = page.area:GetWidth()
    page.area.child:SetWidth(width)
    page.shells:SetText(ns.db.shells)
    local holiday = ns.Holiday()
    page.hats:SetText(holiday and "Hats (your murloc is dressed up for " .. holiday.name .. " at the moment)" or "Hats")

    local cardWidth = math.floor((width - GAP * 2) / 3)
    for i, card in ipairs(page.cards) do
        local item = ns.SHOP[i]
        local place = (i - 1) % 6
        local top = item.kind == "hat" and -76 or -348
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", (place % 3) * (cardWidth + GAP), top - math.floor(place / 3) * (112 + GAP))
        card:SetSize(cardWidth, 112)

        local owned, used = ns.db.owned[item.id], IsUsed(item)
        local missing = item.price - ns.db.shells
        if used then
            card.price:SetText(item.kind == "hat" and "Take off" or "Put away")
        elseif owned then
            card.price:SetText(item.kind == "hat" and "Wear" or "Put out")
        elseif missing > 0 then
            card.price:SetText(item.price .. " shells")
        else
            card.price:SetText("Buy (" .. item.price .. " shells)")
        end
        card.spot:SetShown(ns.db.dark and true or false)
        card.picture:SetAlpha((owned or missing <= 0) and 1 or 0.4)
        card.color = used and "pop" or "white"
        ns.Paint(card.fill, card.color)
        ns.Paint(card.price, used and "ink" or "faint")
    end
    page.area:SetContentHeight(584)
    page.area:ScrollTo(page.area:GetVerticalScroll())
end
