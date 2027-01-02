-- Mrglgram: Guide
-- The picture guide on the start page: how your murloc grows, and what each stage brings.

local ADDON, ns = ...

local GAP = 8
local CARD_HEIGHT, TILE_HEIGHT = 138, 50

-- What's new at each stage, in the same order as ns.STAGES
local NEW = {
    "A home in the Tidepool",
    "Blows bubbles for you to pop",
    "Play button and Sunny beach",
    "Goes fishing with you",
    "A hermit crab moves in",
    "Gets a gold necklace",
}

local TIPS = {
    { picture = "shell", text = "You get 1 shell for every whisper that counts" },
    { picture = "fish", text = "Feed it 3 fish a day for 2 shells each" },
    { scene = "gift", text = "It brings you a present every 200 whispers" },
    { picture = "crown", text = "Spend shells on outfits and backgrounds" },
}

local guide

local function Centered(parent, size, color, y)
    local text = ns.Text(parent, size, color)
    text:SetPoint("TOPLEFT", 5, y)
    text:SetPoint("TOPRIGHT", -5, y)
    text:SetJustifyH("CENTER")
    return text
end

local function CreateCard(i)
    local card = CreateFrame("Frame", nil, guide)
    ns.Box(card, "theirs", "line")
    card.picture = card:CreateTexture(nil, "ARTWORK")
    card.picture:SetSize(68, 68)
    card.picture:SetPoint("TOP", 0, -5)
    card.name = Centered(card, 12, "words", -75)
    card.name:SetText(ns.STAGES[i].name)
    card.count = Centered(card, 10, "quiet", -91)
    card.new = Centered(card, 10, "words", -107)
    card.new:SetText(NEW[i])
    if i < #ns.STAGES then -- points to the next stage
        card.arrow = card:CreateTexture(nil, "OVERLAY", nil, 3)
        card.arrow:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Brand\\arrow.png")
        card.arrow:SetSize(16, 16)
        ns.Paint(card.arrow, "words")
    end
    return card
end

function ns.BuildGuide(parent)
    guide = CreateFrame("Frame", nil, parent)
    guide.title = ns.Heading(guide, 16)
    guide.title:SetPoint("TOPLEFT")
    guide.title:SetText("How your murloc grows")
    guide.album = ns.Button(guide, "Family album", 100, 24, "soft")
    guide.album:SetPoint("TOPRIGHT", 0, 3)
    guide.album:SetScript("OnClick", function() ns.OpenPage("album") end)
    guide.album.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
    guide.text = ns.Text(guide, 12, "quiet")
    guide.text:SetPoint("TOPLEFT", 0, -22)
    guide.text:SetText("Whispers you send and receive help it grow, up to 100 a day.")

    guide.bar = CreateFrame("Frame", nil, guide)
    guide.bar:SetPoint("TOPLEFT", 0, -62)
    guide.bar:SetPoint("TOPRIGHT", 0, -62)
    guide.bar:SetHeight(8)
    for _, part in ipairs({ { "back", "note" }, { "fill", "accent" } }) do
        local texture = guide.bar:CreateTexture(nil, part[1] == "back" and "BACKGROUND" or "ARTWORK")
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetPoint("TOPLEFT")
        texture:SetPoint("BOTTOMLEFT")
        ns.Paint(texture, part[2])
        guide.bar[part[1]] = texture
    end
    guide.now = ns.Text(guide, 12, "words")

    guide.cards, guide.tips = {}, {}
    for i in ipairs(ns.STAGES) do guide.cards[i] = CreateCard(i) end
    guide.gift = ns.Text(guide, 12, "quiet")
    guide.gift:SetText("You also get 25 shells each time it reaches a new stage.")
    for i, info in ipairs(TIPS) do
        local tip = CreateFrame("Frame", nil, guide)
        ns.Box(tip, "theirs", "line")
        local picture = tip:CreateTexture(nil, "ARTWORK")
        picture:SetTexture(info.scene and ns.ScenePicture(info.scene) or ns.ShopPicture(info.picture))
        picture:SetSize(30, 30)
        picture:SetPoint("LEFT", 9, 0)
        tip.text = ns.Text(tip, 11, "words")
        tip.text:SetPoint("LEFT", 46, 0)
        tip.text:SetText(info.text)
        guide.tips[i] = tip
    end
    return guide
end

-- Lays it out to fit the width. Returns how tall it is.
function ns.DrawGuide(width)
    guide:SetWidth(width)
    local stage, whispers = ns.MurlocStage(), ns.db.murloc.whispers
    local this, next = ns.STAGES[stage], ns.STAGES[stage + 1]
    guide.now:SetPoint("TOPLEFT", 0, -42)
    guide.now:SetWidth(width)
    local progress = 1
    if next then
        progress = math.max(0, math.min(1, (whispers - this.whispers) / (next.whispers - this.whispers)))
        guide.now:SetText(next.whispers - whispers .. " more whispers until it's a " .. next.name)
    else
        guide.now:SetText("Yours is fully grown, and it still brings you presents.")
    end
    guide.bar.back:SetWidth(width)
    guide.bar.fill:SetWidth(math.max(1, width * progress))

    local top, cardWidth = 80, math.floor((width - GAP * 2) / 3)
    for i, card in ipairs(guide.cards) do
        local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
        card:SetPoint("TOPLEFT", column * (cardWidth + GAP), -top - row * (CARD_HEIGHT + GAP))
        card:SetSize(cardWidth, CARD_HEIGHT)
        card.picture:SetTexture(ns.MurlocPicture(i, ns.db.murloc.color, i == stage and "happy" or "awake"))
        card.picture:SetAlpha(i <= stage and 1 or 0.6)
        ns.Paint(card.fill, i == stage and "note" or "theirs")
        card.count:SetText(i == stage and "Yours is here" or i == 1 and "The start" or ns.STAGES[i].whispers .. " whispers")
        ns.Paint(card.count, i == stage and "words" or "quiet")
        if card.arrow then
            card.arrow:SetPoint("CENTER", card, "TOPRIGHT", column < 2 and GAP / 2 or -10, column < 2 and -38 or -CARD_HEIGHT + 2)
            card.arrow:SetRotation(column < 2 and 0 or -math.pi / 2) -- the last one in a row points down
        end
    end
    top = top + 2 * (CARD_HEIGHT + GAP)
    guide.gift:SetPoint("TOPLEFT", 0, -top - 2)
    guide.gift:SetWidth(width)
    top = top + guide.gift:GetStringHeight() + 12

    local tipWidth = math.floor((width - GAP) / 2)
    for i, tip in ipairs(guide.tips) do
        tip:SetPoint("TOPLEFT", (i - 1) % 2 * (tipWidth + GAP), -top - math.floor((i - 1) / 2) * (TILE_HEIGHT + GAP))
        tip:SetSize(tipWidth, TILE_HEIGHT)
        tip.text:SetWidth(tipWidth - 54)
    end
    top = top + 2 * (TILE_HEIGHT + GAP)
    guide:SetHeight(top)
    return top
end
