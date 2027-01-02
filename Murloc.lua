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
local foundStart, nextBubble = -10, 0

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

-- A murloc is a pile of pictures, all exactly the same size. From the back: cape, body,
-- scarf, glasses, hat, and what it's holding. "wear" is what was chosen for each of those,
-- and busy means its hands are full.
local LAYERS = { cape = 0, neck = 2, glasses = 3, hat = 4, hand = 5 }

function ns.DressBody(body, stage, color, mood, hat, wear, busy)
    wear = wear or {}
    body:SetTexture(ns.MurlocPicture(stage, color, mood))
    local ids = { hat = hat }
    if stage == 1 then
        ids.hand = wear.nest -- in front of the egg
    else
        ids.glasses = wear.glasses
    end
    if stage >= 3 then
        ids.cape = wear.cape
        if not hat or hat == "dungeon" or ns.IsKind(hat, "hat") then -- holiday outfits have their own scarf
            ids.neck = wear.neck or wear.cape and wear.cape .. "clasp"
        end
        if hat ~= "dungeon" and not busy then ids.hand = wear.hand end
    end
    for layer in pairs(LAYERS) do
        local id = ids[layer]
        body[layer]:SetShown(id ~= nil)
        if id then body[layer]:SetTexture(ns.WornPicture(id, stage, mood)) end
    end
end

function ns.HideBody(body)
    for _, part in ipairs(body.parts) do part:Hide() end
end

function ns.PoseBody(body, size, stretch, tilt)
    for _, part in ipairs(body.parts) do
        part:SetSize(size * (1 - stretch), size * (1 + stretch))
        part:SetRotation(tilt)
    end
end

-- "behind" puts it behind another murloc in the same place.
function ns.CreateBody(frame, size, behind)
    local from = behind and -7 or 0
    local body = frame:CreateTexture(nil, "ARTWORK", nil, from + 1)
    body.size, body.parts = size, { body }
    for layer, level in pairs(LAYERS) do
        body[layer] = frame:CreateTexture(nil, "ARTWORK", nil, from + level)
        body[layer]:Hide()
        table.insert(body.parts, body[layer])
    end
    return body
end

local function PlaceBody(body, x)
    for _, part in ipairs(body.parts) do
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

-- Blows a bubble in its corner. You can click it to pop it.
local function BlowBubble(delay)
    if ns.MurlocStage() < 2 then return end -- not from inside the egg
    for i, bubble in ipairs(pen.bubbles) do
        if not bubble:IsShown() then
            bubble.born, bubble.popped = GetTime() + delay, nil
            bubble.x = pen.middle + 14 + i * 9
            bubble:SetSize(1, 1)
            bubble:SetPoint("CENTER", pen, "TOP", bubble.x, -76)
            bubble:Show()
            return
        end
    end
end

local function MoveBubbles(now)
    -- A Tadpole blows one every now and then, as it can't play the other games yet.
    if now > nextBubble then
        nextBubble = now + 7
        if ns.MurlocStage() == 2 and now - lastWhisper < SLEEP_SECONDS then BlowBubble(0) end
    end
    for i, bubble in ipairs(pen.bubbles) do
        if bubble:IsShown() then
            local life = math.max(0, now - bubble.born) / 4.5
            bubble:Swell((11 + i * 4) * math.min(1, 0.1 + life * 5), now, math.min(1, 5 * (1 - life)))
            if not bubble.popped then
                bubble:SetPoint("CENTER", pen, "TOP", bubble.x + 5 * math.sin(now * 2 + i), -76 + life * 62)
            end
            if life >= 1 then bubble:Hide() end
        end
    end
end

-- Opens the present sitting next to your murloc, and holds up what was inside.
local function Unwrap()
    local name, picture = ns.OpenPresent()
    if not name then return end
    GameTooltip:Hide()
    pen.found:SetTexture(picture)
    foundStart = GetTime()
    ns.CheerMurloc()
    ns.PopSound()
    Say({ name })
    ns.DrawPlay()
    ns.DrawShop()
end

-- Clicking your murloc pets it.
local function Pet()
    ns.CheerMurloc()
    heartStart = GetTime()
    Gurgle()
    Say(WORDS[ns.MurlocStage()])
    BlowBubble(0)
    BlowBubble(0.5)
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
-- Runs while the window is open. 30 times a second looks smooth and is less work than every frame.
local lastMove = 0
local function Move()
    local now = GetTime()
    if now - lastMove < 1 / 30 then return end
    lastMove = now
    pen.scene:Move(now)
    ns.MoveCrab(now)
    MoveBubbles(now)
    local stretch, tilt = 0.012 * math.sin(now * 2.2), 0 -- gentle breathing
    local age = now - wiggleStart
    if age < WIGGLE_SECONDS then
        local strength = 1 - age / WIGGLE_SECONDS
        stretch = 0.10 * strength * math.sin(age * 17)
        tilt = 0.13 * strength * math.sin(age * 13)
    end
    ns.PoseBody(pen.picture, pen.picture.size, stretch, tilt)
    ns.PoseBody(pen.guest, pen.guest.size, stretch, -tilt)

    local fall = (now - fishStart) / DROP_SECONDS
    pen.fish:SetShown(fall >= 0 and fall < 1)
    if fall >= 0 and fall < 1 then
        local size = fall < 0.8 and 34 or 34 * (1 - fall) / 0.2 + 1 -- shrinks as it is swallowed
        pen.fish:SetSize(size, size)
        pen.fish:SetPoint("CENTER", pen, "TOP", pen.middle, 4 - 78 * fall * fall)
    end

    local shown = (now - foundStart) / 2.4
    pen.found:SetShown(shown >= 0 and shown < 1)
    if shown >= 0 and shown < 1 then
        pen.found:SetPoint("CENTER", pen, "TOP", pen.middle, -52 + 22 * math.min(1, shown * 5))
        pen.found:SetAlpha(math.min(1, 6 * (1 - shown)))
    end
    if pen.gift:IsShown() then -- gives a little shake every few seconds
        local shake = now % 4
        pen.gift.art:SetRotation(shake < 0.6 and 0.14 * math.sin(shake * 21) or 0)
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

    local before, presents = ns.MurlocStage(), ns.PresentsWaiting()
    murloc.today = murloc.today + 1
    murloc.whispers = murloc.whispers + 1
    ns.db.shells = ns.db.shells + 1
    if ns.db.pet and ns.PresentsWaiting() > presents then
        ns.Print(murloc.name .. " has brought you a present. It's in the corner of the window.")
    end
    local stage = ns.MurlocStage()
    if stage > before then
        ns.db.shells = ns.db.shells + GROWTH_GIFT
        ns.MurlocChanged()
        if not ns.db.pet then return end -- hidden, so it grows quietly
        ns.Print(murloc.name .. " has grown into a " .. ns.STAGES[stage].name .. ", and you got " .. GROWTH_GIFT .. " shells.")
        if stage == 5 and #ns.Album() == 0 then
            ns.Print("a hermit crab has moved in with " .. murloc.name .. ".")
        end
        if stage == #ns.STAGES then
            ns.Print("it's fully grown now. If you'd ever like to raise another, there's a family album on the start page.")
        end
        Gurgle()
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

-- The murloc of the friend you're chatting with, if it's visiting.
function ns.GuestCard()
    local chat = ns.selected and ns.Chat(ns.selected)
    return ns.db.share and chat and chat.murloc or nil, chat and chat.name
end

function ns.DrawMurloc()
    if not pen or not MrglgramFrame:IsShown() then return end -- opening the window draws it
    pen:SetShown(ns.db.pet)
    if not ns.db.pet then return end
    local murloc, stage = ns.db.murloc, ns.MurlocStage()
    local mood = "awake"
    if GetTime() < happyUntil then
        mood = "happy"
    elseif GetTime() - lastWhisper > SLEEP_SECONDS then
        mood = "asleep"
    end
    ns.DressBody(pen.picture, stage, murloc.color, mood, ns.MurlocHat(), murloc.wear)

    -- A friend's murloc visits while their chat is open.
    local guest, owner = ns.GuestCard()
    pen.guestCard, pen.guestOwner = guest, owner
    ns.HideBody(pen.guest)
    if guest then
        pen.guest:Show()
        ns.DressBody(pen.guest, guest.stage, guest.color, mood == "asleep" and "awake" or mood,
            guest.hat, guest.wear)
    end
    PlaceBody(pen.picture, guest and -33 or 0)
    PlaceBody(pen.guest, 47)
    pen.middle = guest and -33 or 0

    local present = ns.PresentsWaiting() > 0
    for i, texture in ipairs(pen.decorations) do
        local id = ns.db.out[i]
        -- a guest stands on the right, and a present goes on the left
        texture:SetShown(id ~= nil and not (guest and i == 2) and not (present and i == 1))
        if id then texture:SetTexture(ns.ShopPicture(id)) end
    end
    pen.gift:SetShown(present)
    ns.DrawCrab(mood, guest, present)
    pen.scene:Draw(ns.db.home, ns.db.homes[ns.db.home])
    pen.shells:SetText(ns.db.shells)
    pen.purse:SetWidth(pen.shells:GetStringWidth() + 29)
    pen.play:SetShown(ns.CanPlay())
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
    ns.DrawPlay() -- the same murloc, if you're playing with it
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
    pen:SetHeight(184)
    pen:SetFrameLevel(parent:GetFrameLevel() + 6) -- leaves room behind it for the scene
    pen.scene = ns.CreateScene(pen, parent:GetFrameLevel() + 1, "pool")
    pen.scene:SetPoint("TOPLEFT")
    pen.scene:SetPoint("TOPRIGHT")
    pen.scene:SetHeight(122)

    pen.picture = ns.CreateBody(pen, PICTURE_SIZE)
    pen.guest = ns.CreateBody(pen, 94, true)
    pen.middle = 0

    pen.decorations = {}
    for i, x in ipairs({ -68, 68 }) do
        local texture = pen:CreateTexture(nil, "BACKGROUND")
        texture:SetSize(42, 42)
        texture:SetPoint("BOTTOM", pen, "TOP", x, -117)
        pen.decorations[i] = texture
    end

    pen.crab = ns.BuildCrab(pen)
    pen.purse = CreateFrame("Frame", nil, pen) -- how many shells you have
    pen.purse:SetPoint("TOPLEFT", 5, -5)
    pen.purse:SetSize(50, 20)
    ns.Box(pen.purse, "white", "line")
    local shell = pen.purse:CreateTexture(nil, "ARTWORK")
    shell:SetTexture(ns.ShopPicture("shell"))
    shell:SetSize(13, 13)
    shell:SetPoint("LEFT", 6, 0)
    pen.shells = ns.Text(pen.purse, 11)
    pen.shells:SetPoint("LEFT", 21, 0)

    pen.found = pen:CreateTexture(nil, "OVERLAY", nil, 4)
    pen.found:SetSize(40, 40)
    pen.found:Hide()
    pen.gift = CreateFrame("Button", nil, pen)
    pen.gift:SetSize(36, 36)
    pen.gift:SetPoint("BOTTOM", pen, "TOP", -68, -117)
    pen.gift.art = pen.gift:CreateTexture(nil, "ARTWORK")
    pen.gift.art:SetAllPoints()
    pen.gift.art:SetTexture(ns.ScenePicture("gift"))
    pen.gift:SetScript("OnClick", Unwrap)
    pen.gift:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("A present from " .. ns.db.murloc.name)
        GameTooltip:AddLine("Click to open it", 1, 1, 1)
        GameTooltip:Show()
    end)
    pen.gift:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pen.bubbles = {}
    for i = 1, 3 do pen.bubbles[i] = ns.CreatePopBubble(pen) end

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
    pen.feed:SetPoint("TOPRIGHT", 0, -131)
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

    pen.play = ns.Button(pen, "Play", 46, 20)
    pen.play.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "")
    pen.play:SetPoint("TOPLEFT", 0, -131)
    pen.play:SetScript("OnClick", function() ns.OpenPage("play") end)

    pen.speech = CreateFrame("Frame", nil, pen)
    pen.speech:SetPoint("BOTTOM", pen, "TOP", 0, -8)
    pen.speech:SetFrameLevel(pen:GetFrameLevel() + 30)
    ns.Box(pen.speech, "white", "line")
    pen.speech.text = ns.Text(pen.speech, 12)
    pen.speech.text:SetPoint("CENTER")
    pen.speech:Hide()

    pen.name = CenteredText(14, "ink", -127)
    pen.stage = CenteredText(11, "faint", -144)
    pen.next = CenteredText(10, "faint", -170)

    pen.bar = CreateFrame("Frame", nil, pen)
    pen.bar:SetPoint("TOPLEFT", 24, -160)
    pen.bar:SetPoint("TOPRIGHT", -24, -160)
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
        if ns.MurlocHat() == "dungeon" then
            GameTooltip:AddLine("Dressed for battle", 1, 1, 1)
        elseif holiday then
            GameTooltip:AddLine("Dressed up for " .. holiday.name, 1, 1, 1)
        end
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
