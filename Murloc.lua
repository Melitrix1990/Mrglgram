-- Mrglgram: Murloc
-- Your own murloc. It lives under your list of chats and grows as you whisper.

local ADDON, ns = ...

local FOLDER = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Murlocs\\"
local DAILY_LIMIT = 100  -- whispers a day that count, so growing can't be rushed
local HAPPY_SECONDS = 6
local SLEEP_SECONDS = 600 -- nods off after this long without a whisper
local WIGGLE_SECONDS = 1.1
local PICTURE_SIZE = 120
local GROWTH_GIFT = 25 -- shells for reaching a new stage
local FISH_A_DAY = 3
local FISH_SHELLS = 2 -- shells you get for each fish it eats
local DROP_SECONDS = 0.6 -- how long a fish takes to fall

ns.STAGES = {
    { name = "Egg", whispers = 0 },
    { name = "Tadpole", whispers = 25 },
    { name = "Puddle pal", whispers = 150 },
    { name = "Reef buddy", whispers = 500 },
    { name = "Tide champion", whispers = 1500 },
    { name = "Tide royalty", whispers = 5000 },
}
ns.MURLOC_COLORS = { "blue", "pink", "lime", "violet", "orange", "teal" }

-- What it says when you pet it, for each stage
local EGG = { "*wobbles*", "*tap tap*", "*quiet gurgle*" }
local TADPOLE = { "Blub!", "Blub blub!", "*splish splash*" }
local MURLOC = { "Mrgl!", "Mrglglgl!", "Mrgl mrgl", "Mmmrrrggglll!", "Rrrgl mrgl?" }
local EATING = { "*munch munch*", "Mrgl nom", "*crunch*" }
local FULL = { "*burp*", "*pats tummy*" }
local WORDS = { EGG, TADPOLE, MURLOC, MURLOC, MURLOC, MURLOC }

local pen
local happyUntil, lastWhisper = 0, 0
local wiggleStart, heartStart, lastGurgle, sayCount = -10, -10, -10, 0
local fishStart = -10

---------------------------------------------------------------------------
-- Growing
---------------------------------------------------------------------------

function ns.MurlocStage()
    local stage = 1
    for i, info in ipairs(ns.STAGES) do
        if ns.db.murloc.whispers >= info.whispers then stage = i end
    end
    return stage
end

-- mood is "awake", "happy" or "asleep"
function ns.MurlocPicture(stage, color, mood)
    return FOLDER .. color .. stage .. mood .. ".png"
end

-- A murloc is two pictures: the body, and a hat of exactly the same size on top.
local function Dress(body, stage, color, mood, hat)
    body:SetTexture(ns.MurlocPicture(stage, color, mood))
    body.hat:SetShown(hat ~= nil)
    if hat then body.hat:SetTexture(ns.HatPicture(hat, stage)) end
end

local function Pose(body, size, stretch, tilt)
    for _, part in ipairs({ body, body.hat }) do
        part:SetSize(size * (1 - stretch), size * (1 + stretch))
        part:SetRotation(tilt)
    end
end

local function CreateBody(size)
    local body = pen:CreateTexture(nil, "ARTWORK", nil, 1)
    body.hat = pen:CreateTexture(nil, "ARTWORK", nil, 2)
    body.size = size
    return body
end

local function PlaceBody(body, x)
    for _, part in ipairs({ body, body.hat }) do
        part:ClearAllPoints()
        part:SetPoint("BOTTOM", pen, "TOP", x, -PICTURE_SIZE)
    end
end

local function Gurgle()
    if ns.db.sound == "off" or GetTime() - lastGurgle < 1.2 then return end
    lastGurgle = GetTime()
    PlaySoundFile("Interface\\AddOns\\" .. ADDON .. "\\Media\\gurgle.mp3", "Master")
end

function ns.CheerMurloc()
    happyUntil = GetTime() + HAPPY_SECONDS
    lastWhisper = GetTime()
    wiggleStart = GetTime()
    ns.DrawMurloc()
    C_Timer.After(HAPPY_SECONDS + 0.1, ns.DrawMurloc)
end

-- Shows one of these in a little speech bubble, a different one each time.
local function Say(words)
    sayCount = sayCount + 1
    pen.speech.text:SetText(words[sayCount % #words + 1])
    pen.speech:SetSize(math.ceil(pen.speech.text:GetStringWidth()) + 24, 26)
    pen.speech:Show()
    local mine = sayCount
    C_Timer.After(2.2, function()
        if mine == sayCount then pen.speech:Hide() end
    end)
end

-- Clicking your murloc pets it.
local function Pet()
    ns.CheerMurloc()
    heartStart = GetTime()
    Gurgle()
    Say(WORDS[ns.MurlocStage()])
end

local function FishToday()
    local murloc = ns.db.murloc
    return murloc.fishDay == date("%Y-%m-%d") and murloc.fish or 0
end

local function Feed()
    if GetTime() - fishStart < DROP_SECONDS + 0.5 then return end -- still chewing
    local eaten = FishToday()
    if eaten >= FISH_A_DAY then
        Say(FULL)
        return
    end
    ns.db.murloc.fishDay = date("%Y-%m-%d")
    ns.db.murloc.fish = eaten + 1
    ns.db.shells = ns.db.shells + FISH_SHELLS
    fishStart = GetTime()
    C_Timer.After(DROP_SECONDS, function()
        ns.CheerMurloc()
        Gurgle()
        Say(EATING)
    end)
end

-- Runs every frame while the murloc is on screen. Its feet always stay on the ground.
local function Move()
    local now = GetTime()
    local stretch, tilt = 0.012 * math.sin(now * 2.2), 0 -- gentle breathing
    local age = now - wiggleStart
    if age < WIGGLE_SECONDS then
        local strength = 1 - age / WIGGLE_SECONDS
        stretch = 0.10 * strength * math.sin(age * 17)
        tilt = 0.13 * strength * math.sin(age * 13)
    end
    Pose(pen.picture, pen.picture.size, stretch, tilt)
    Pose(pen.guest, pen.guest.size, stretch, -tilt)

    local fall = (now - fishStart) / DROP_SECONDS
    pen.fish:SetShown(fall >= 0 and fall < 1)
    if fall >= 0 and fall < 1 then
        local size = fall < 0.8 and 34 or 34 * (1 - fall) / 0.2 + 1 -- shrinks as it is swallowed
        pen.fish:SetSize(size, size)
        pen.fish:SetPoint("CENTER", pen, "TOP", pen.middle, 4 - 78 * fall * fall)
    end

    for i, heart in ipairs(pen.hearts) do
        local life = (now - heartStart - (i - 1) * 0.15) / 1.1
        heart:SetShown(life > 0 and life < 1)
        if life > 0 and life < 1 then
            heart:SetPoint("CENTER", pen, "TOP", pen.middle + heart.x + 4 * math.sin(life * 7 + i), -62 + life * 46)
            heart:SetAlpha(math.min(1, 2 * (1 - life)))
        end
    end
end

-- Counts one whisper, sent or received.
function ns.GrowMurloc()
    local murloc = ns.db.murloc
    local today = date("%Y-%m-%d")
    if murloc.day ~= today then
        murloc.day = today
        murloc.today = 0
    end
    if murloc.today >= DAILY_LIMIT then return end

    local before = ns.MurlocStage()
    murloc.today = murloc.today + 1
    murloc.whispers = murloc.whispers + 1
    ns.db.shells = ns.db.shells + 1
    local stage = ns.MurlocStage()
    if stage > before then
        ns.db.shells = ns.db.shells + GROWTH_GIFT
        ns.MurlocChanged()
        ns.Print(murloc.name .. " has grown into a " .. ns.STAGES[stage].name .. ", and you got " .. GROWTH_GIFT .. " shells.")
        Gurgle()
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

function ns.DrawMurloc()
    if not pen then return end
    local murloc, stage = ns.db.murloc, ns.MurlocStage()
    local mood = "awake"
    if GetTime() < happyUntil then
        mood = "happy"
    elseif GetTime() - lastWhisper > SLEEP_SECONDS then
        mood = "asleep"
    end
    Dress(pen.picture, stage, murloc.color, mood, ns.MurlocHat())

    -- A friend's murloc visits while their chat is open.
    local chat = ns.selected and ns.Chat(ns.selected)
    local guest = ns.db.share and chat and chat.murloc or nil
    pen.guestCard, pen.guestOwner = guest, chat and chat.name
    pen.guest:SetShown(guest ~= nil)
    pen.guest.hat:Hide()
    if guest then
        Dress(pen.guest, guest.stage, guest.color, mood == "asleep" and "awake" or mood, guest.hat)
    end
    PlaceBody(pen.picture, guest and -33 or 0)
    PlaceBody(pen.guest, 47)
    pen.middle = guest and -33 or 0

    for i, texture in ipairs(pen.decorations) do
        local id = ns.db.out[i]
        texture:SetShown(id ~= nil and not (guest and i == 2)) -- a guest stands on the right
        if id then texture:SetTexture(ns.ShopPicture(id)) end
    end
    pen.shells:SetText(ns.db.shells)
    local full = FishToday() >= FISH_A_DAY
    pen.feed.label:SetText(full and "Full" or "Feed")
    pen.feed:SetAlpha(full and 0.6 or 1)
    pen.name:SetText(murloc.name)
    pen.stage:SetText(ns.STAGES[stage].name)

    local this, next = ns.STAGES[stage], ns.STAGES[stage + 1]
    local progress = 1
    if next then
        progress = (murloc.whispers - this.whispers) / (next.whispers - this.whispers)
        pen.next:SetText((next.whispers - murloc.whispers) .. " whispers until " .. next.name)
    else
        pen.next:SetText("Fully grown")
    end
    pen.fill:SetWidth(math.max(1, pen.bar:GetWidth() * progress))
end

local function CenteredText(size, color, y)
    local text = ns.Text(pen, size, color)
    text:SetPoint("TOPLEFT", 0, y)
    text:SetPoint("TOPRIGHT", 0, y)
    text:SetJustifyH("CENTER")
    text:SetWordWrap(false)
    return text
end

function ns.BuildMurloc(parent)
    lastWhisper = GetTime()
    pen = CreateFrame("Button", nil, parent)
    pen:SetHeight(172)

    pen.picture = CreateBody(PICTURE_SIZE)
    pen.guest = CreateBody(94)
    pen.middle = 0

    pen.decorations = {}
    for i, x in ipairs({ -68, 68 }) do
        local texture = pen:CreateTexture(nil, "BACKGROUND")
        texture:SetSize(42, 42)
        texture:SetPoint("BOTTOM", pen, "TOP", x, -117)
        pen.decorations[i] = texture
    end

    local shell = pen:CreateTexture(nil, "ARTWORK")
    shell:SetTexture(ns.ShopPicture("shell"))
    shell:SetSize(15, 15)
    shell:SetPoint("TOPLEFT", 4, -136)
    pen.shells = ns.Text(pen, 11)
    pen.shells:SetPoint("TOPLEFT", shell, "TOPRIGHT", 3, -2)

    pen.hearts = {}
    for i, x in ipairs({ -42, 38, -22, 50 }) do
        local heart = pen:CreateTexture(nil, "OVERLAY")
        heart:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\heart.tga")
        heart:SetSize(i % 2 == 1 and 20 or 15, i % 2 == 1 and 20 or 15)
        heart.x = x
        heart:Hide()
        pen.hearts[i] = heart
    end

    pen.fish = pen:CreateTexture(nil, "OVERLAY")
    pen.fish:SetTexture(ns.ShopPicture("fish"))
    pen.fish:Hide()

    pen.feed = ns.Button(pen, "Feed", 46, 20)
    pen.feed.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "")
    pen.feed:SetPoint("TOPRIGHT", -2, -126)
    pen.feed:SetScript("OnClick", Feed)
    pen.feed:SetScript("OnEnter", function(self)
        ns.Paint(self.fill, "pop")
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Feed " .. ns.db.murloc.name)
        GameTooltip:AddLine("It can eat " .. FISH_A_DAY .. " fish a day, and you get " .. FISH_SHELLS
            .. " shells for each one.", 1, 1, 1, true)
        GameTooltip:AddLine("Eaten today: " .. FishToday() .. " of " .. FISH_A_DAY, 1, 1, 1)
        GameTooltip:Show()
    end)
    pen.feed:SetScript("OnLeave", function(self)
        ns.Paint(self.fill, self.color)
        GameTooltip:Hide()
    end)

    pen.speech = CreateFrame("Frame", nil, pen)
    pen.speech:SetPoint("BOTTOM", pen, "TOP", 0, -8)
    pen.speech:SetFrameLevel(pen:GetFrameLevel() + 30)
    ns.Box(pen.speech, "white", "line")
    pen.speech.text = ns.Text(pen.speech, 12)
    pen.speech.text:SetPoint("CENTER")
    pen.speech:Hide()

    pen.name = CenteredText(14, "ink", -119)
    pen.stage = CenteredText(11, "faint", -136)
    pen.next = CenteredText(10, "faint", -160)

    pen.bar = CreateFrame("Frame", nil, pen)
    pen.bar:SetPoint("TOPLEFT", 24, -151)
    pen.bar:SetPoint("TOPRIGHT", -24, -151)
    pen.bar:SetHeight(6)
    local back = pen.bar:CreateTexture(nil, "BACKGROUND")
    back:SetTexture("Interface\\Buttons\\WHITE8X8")
    back:SetAllPoints()
    ns.Paint(back, "white")
    pen.fill = pen.bar:CreateTexture(nil, "ARTWORK")
    pen.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    pen.fill:SetPoint("TOPLEFT")
    pen.fill:SetPoint("BOTTOMLEFT")
    ns.Paint(pen.fill, "accent")

    pen:SetScript("OnClick", Pet)
    pen:SetScript("OnUpdate", Move)
    pen:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.db.murloc.name)
        GameTooltip:AddLine("Click to pet it", 1, 1, 1)
        local holiday = ns.Holiday()
        if holiday then GameTooltip:AddLine("Dressed up for " .. holiday.name, 1, 1, 1) end
        if pen.guestCard then
            GameTooltip:AddLine(pen.guestOwner .. "'s " .. ns.STAGES[pen.guestCard.stage].name .. ", "
                .. pen.guestCard.name .. ", is visiting", 1, 0.7, 0.85, true)
        end
        GameTooltip:AddLine("It grows as you send and receive whispers. Up to " .. DAILY_LIMIT .. " a day are counted.", 1, 1, 1, true)
        GameTooltip:AddLine("You can change its name and colour in Settings.", 1, 1, 1)
        GameTooltip:Show()
    end)
    pen:SetScript("OnLeave", function() GameTooltip:Hide() end)

    C_Timer.NewTicker(30, ns.DrawMurloc) -- notices when it's time for a nap
    return pen
end
