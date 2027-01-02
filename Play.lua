-- Mrglgram: Play
-- Three little games with your murloc, and the shelf for its keepsakes. They open where
-- the chat normally is. Nothing here earns shells.

local ADDON, ns = ...

local TOP = 98           -- room for the title, buttons and text above the scene
local PLAY_STAGE, FISH_STAGE = 3, 4
local GROUND = 10        -- where its feet are, measured up from the bottom of the scene
local BALL_SIZE = 26
local BUBBLES = 12
local BITE_SECONDS = 1.4 -- how long you have to click once the float dips

local GAMES = {
    { id = "ball", name = "Ball", width = 54, stage = PLAY_STAGE },
    { id = "bubbles", name = "Bubbles", width = 74, stage = PLAY_STAGE },
    { id = "fishing", name = "Fishing", width = 70, stage = FISH_STAGE },
    { id = "shelf", name = "Keepsakes", width = 90, stage = PLAY_STAGE },
}

-- "chance" is out of the total of them all
local CATCHES = {
    { id = "orange", name = "an orange fish", chance = 28 },
    { id = "blue", name = "a blue fish", chance = 24 },
    { id = "puffer", name = "a pufferfish", chance = 12 },
    { id = "gold", name = "a golden fish", chance = 4 },
    { id = "weed", name = "some seaweed", chance = 14 },
    { id = "boot", name = "an old boot", chance = 10 },
    { id = "can", name = "an empty tin", chance = 8 },
}

-- Where the end of the fishing rod is on the murloc's picture, for each stage
local ROD_TIP = { [4] = { 0.916, 0.571 }, [5] = { 0.935, 0.614 }, [6] = { 0.953, 0.658 } }

local play, scene, game
local games = {}
local me, guest -- the two murlocs: { body, size, x, feet, hop }

local function Random(from, to)
    return from + math.random() * (to - from)
end

local lastPop = 0
local function PopSound()
    if ns.db.sound == "off" or GetTime() - lastPop < 0.25 then return end
    lastPop = GetTime()
    PlaySoundFile("Interface\\AddOns\\" .. ADDON .. "\\Media\\bubble.mp3", "Master")
end
ns.PopSound = PopSound

local function Status(text)
    play.status:SetText(text)
end

---------------------------------------------------------------------------
-- The murlocs
---------------------------------------------------------------------------

local function CreateMurloc(behind)
    return { body = ns.CreateBody(scene.front, 1, behind), size = 84, x = 90, feet = GROUND, hop = -10 }
end

-- Dresses both murlocs. A friend's murloc joins in while you're chatting with them.
local function DressMurlocs()
    local fish = game == "fishing" -- it needs its hands for the rod
    ns.DressBody(me.body, ns.MurlocStage(), ns.db.murloc.color, "happy", fish and ns.UsualHat() or ns.MurlocHat(),
        ns.db.murloc.wear, fish)
    local card = ns.GuestCard()
    guest.here = card ~= nil
    ns.HideBody(guest.body)
    if card then
        guest.body:Show()
        ns.DressBody(guest.body, card.stage, card.color, "happy", card.hat, card.wear)
    end
end

local function PoseMurloc(murloc, now, tilt)
    local hop = (now - murloc.hop) / 0.45
    local jump = hop >= 0 and hop < 1 and 16 * math.sin(hop * math.pi) or 0
    ns.PoseBody(murloc.body, murloc.size * scene.scale, 0.012 * math.sin(now * 2.2 + murloc.x), tilt or 0)
    for _, part in ipairs(murloc.body.parts) do
        scene:Put(part, murloc.x, murloc.feet + jump - murloc.size * 0.053, "BOTTOM")
    end
end

-- Walks a murloc towards a spot, rocking a little as it goes.
local function Walk(murloc, x, elapsed, now)
    local away = x - murloc.x
    local step = math.max(-60 * elapsed, math.min(60 * elapsed, away))
    murloc.x = murloc.x + step
    PoseMurloc(murloc, now, math.abs(away) > 2 and 0.07 * math.sin(now * 14) or 0)
end

---------------------------------------------------------------------------
-- Ball
---------------------------------------------------------------------------

local ball = { x = 120, up = 110, across = 0, speed = 0, spin = 0, score = 0 }
games.ball = ball

local function BallText()
    if ball.score == 0 then return "Click the ball to hit it up, and don't let it land." end
    return ball.score .. " in a row. Your best is " .. ns.db.best .. "."
end

function ball:Start()
    me.size, me.x, me.feet = 84, 84, GROUND
    guest.size, guest.x, guest.feet = 74, 168, GROUND
    self.x, self.up, self.across, self.speed, self.score, self.flying = 120, 120, 0, 0, 0, false
    Status(BallText())
end

local function HitBall()
    if not ball.flying then ball.score = 0 end
    ball.flying = true
    ball.score = ball.score + 1
    ns.db.best = math.max(ns.db.best, ball.score)
    ball.gravity = 150 * (1 + math.min(ball.score, 40) * 0.02) -- falls faster the longer you last
    ball.speed = math.sqrt(2 * ball.gravity * 62) -- always goes up about as high
    ball.across = Random(-48, 48)
    local near = guest.here and math.abs(guest.x - ball.x) < math.abs(me.x - ball.x) and guest or me
    near.hop = GetTime()
    PopSound()
    Status(BallText())
end

function ball:Update(elapsed, now)
    local radius = BALL_SIZE / 2
    if self.flying then
        self.speed = self.speed - self.gravity * elapsed
        self.up = self.up + self.speed * elapsed
        self.x = self.x + self.across * elapsed
        local left, right = scene.left + radius, scene.left + scene.across - radius
        if self.x < left then self.x, self.across = left, math.abs(self.across) end
        if self.x > right then self.x, self.across = right, -math.abs(self.across) end
        if self.up > scene.up - radius then self.up, self.speed = scene.up - radius, math.min(0, self.speed) end
        self.spin = self.spin - self.across * elapsed * 0.05
        if self.up <= GROUND + radius then
            self.up, self.flying = GROUND + radius, false
            Status("It landed. You got " .. self.score .. " in a row, and your best is " .. ns.db.best .. ". Click the ball to go again.")
        end
    end
    scene:Put(play.ball, self.x, self.up)
    play.ball.art:SetRotation(self.spin)
    local middle = scene.left + scene.across / 2
    if guest.here then -- they look after half each
        Walk(me, self.x < middle and math.max(scene.left + 34, self.x) or middle - 36, elapsed, now)
        Walk(guest, self.x >= middle and math.min(scene.left + scene.across - 34, self.x) or middle + 48, elapsed, now)
    else
        Walk(me, math.max(scene.left + 34, math.min(scene.left + scene.across - 34, self.x)), elapsed, now)
    end
end

---------------------------------------------------------------------------
-- Bubbles
---------------------------------------------------------------------------

local bubbles = { popped = 0, next = 0 }
games.bubbles = bubbles

-- A bubble you can pop. It goes wherever its owner puts it. Also used in the murloc's corner.
function ns.CreatePopBubble(parent, onPop)
    local bubble = CreateFrame("Button", nil, parent)
    bubble.art = bubble:CreateTexture(nil, "ARTWORK")
    bubble.art:SetAllPoints()
    bubble.art:SetTexture(ns.ScenePicture("bubble"))
    bubble:Hide()
    bubble:SetScript("OnMouseDown", function(self)
        if self.popped then return end
        self.popped = GetTime()
        PopSound()
        if onPop then onPop() end
    end)
    -- Sets its size. A popped one swells and fades, then goes away.
    function bubble:Swell(size, now, fade)
        local popping = self.popped and (now - self.popped) / 0.16 or 0
        if popping >= 1 then
            self:Hide()
            return
        end
        self:SetSize(size * (1 + popping * 0.5), size * (1 + popping * 0.5))
        self:SetAlpha((1 - popping) * (fade or 1))
    end
    return bubble
end

function bubbles:Start()
    me.size, me.x, me.feet = 92, 78, GROUND
    guest.size, guest.x, guest.feet = 78, 180, GROUND
    self.popped, self.next = 0, 0
    Status("Click the bubbles to pop them.")
end

local function Blow(now)
    for _, bubble in ipairs(play.bubbles) do
        if not bubble:IsShown() then
            local from = guest.here and math.random(2) == 2 and guest or me
            bubble.x = from.x + (from == me and 22 or -18)
            bubble.up = from.feet + from.size * 0.42
            bubble.born, bubble.popped = now, nil
            bubble.size, bubble.rise = Random(15, 34), Random(16, 28)
            bubble.drift = Random(-9, 9) + (from == me and 7 or -7)
            bubble:Show()
            return
        end
    end
end

function bubbles:Update(elapsed, now)
    if now >= self.next then
        self.next = now + Random(0.5, 1.1)
        Blow(now)
    end
    for _, bubble in ipairs(play.bubbles) do
        if bubble:IsShown() then
            if not bubble.popped then
                bubble.up = bubble.up + bubble.rise * elapsed
                bubble.x = bubble.x + (bubble.drift + 7 * math.sin(now * 2 + bubble.rise)) * elapsed
            end
            scene:Put(bubble, bubble.x, bubble.up)
            bubble:Swell(bubble.size * math.min(1, 0.3 + (now - bubble.born) * 1.2) * scene.scale, now)
            if bubble.up > scene.up + bubble.size then bubble:Hide() end
        end
    end
    PoseMurloc(me, now, 0.03 * math.sin(now * 3))
    if guest.here then PoseMurloc(guest, now, -0.03 * math.sin(now * 3)) end
end

---------------------------------------------------------------------------
-- Fishing
---------------------------------------------------------------------------

local WATER = 36 -- how high the float sits
local fishing = { state = "ready", since = 0 }
games.fishing = fishing

local function RodTip()
    local tip = ROD_TIP[math.max(FISH_STAGE, ns.MurlocStage())]
    return me.x + (tip[1] - 0.5) * me.size, me.feet - me.size * 0.053 + tip[2] * me.size
end

local function SetFishing(state, text)
    fishing.state, fishing.since = state, GetTime()
    Status(text)
end

local function PickCatch()
    local total = 0
    for _, item in ipairs(CATCHES) do total = total + item.chance end
    local roll = math.random(total)
    for _, item in ipairs(CATCHES) do
        roll = roll - item.chance
        if roll <= 0 then return item end
    end
end

function fishing:Start()
    me.size, me.x, me.feet = 78, 66, 49
    guest.size, guest.x, guest.feet = 62, 24, 49
    play.rod:SetTexture(ns.ScenePicture("rod" .. math.max(FISH_STAGE, ns.MurlocStage())))
    SetFishing("ready", "Click the water to cast, then click again when the float dips.")
end

local function ClickWater()
    local now = GetTime()
    if fishing.state == "waiting" then
        SetFishing("ready", "That was a bit early. Click the water to cast again.")
    elseif fishing.state == "biting" then
        local item = PickCatch()
        ns.db.caught = ns.db.caught + 1
        play.catch:SetTexture(ns.ShopPicture("catch" .. item.id))
        me.hop, guest.hop = now, now + 0.15
        PopSound()
        SetFishing("caught", "You caught " .. item.name .. ". Click the water to cast again.")
    elseif fishing.state == "ready" or fishing.state == "caught" and now - fishing.since > 0.6 then
        fishing.x, fishing.wait = Random(142, 200), Random(2, 7)
        SetFishing("casting", "Wait for the float to dip.")
    end
end

function fishing:Update(_, now)
    local state, age = self.state, now - self.since
    if state == "casting" and age > 0.6 then
        SetFishing("waiting", "Wait for the float to dip.")
    elseif state == "waiting" and age > self.wait then
        SetFishing("biting", "Something's biting, click now.")
        PopSound()
    elseif state == "biting" and age > BITE_SECONDS then
        SetFishing("ready", "It got away. Click the water to try again.")
    end
    state, age = self.state, now - self.since

    PoseMurloc(me, now)
    ns.PoseBody(play.rod, me.size * scene.scale, 0, 0)
    scene:Put(play.rod, me.x, me.feet - me.size * 0.053, "BOTTOM")
    if guest.here then PoseMurloc(guest, now) end

    local tipX, tipUp = RodTip()
    local x, up = tipX + 3, tipUp - 22 -- hanging from the rod
    if state == "casting" then
        local way = math.min(1, age / 0.6)
        x = x + (self.x - x) * way
        up = up + (WATER - up) * way + 34 * math.sin(way * math.pi)
    elseif state == "waiting" then
        x, up = self.x, WATER + 1.2 * math.sin(now * 2.5)
    elseif state == "biting" then
        x, up = self.x + 1.5 * math.sin(now * 30), WATER - 6
    end
    scene:Put(play.float, x, up)
    play.splash:SetShown(state == "biting")
    if state == "biting" then scene:Put(play.splash, self.x, WATER + 5) end
    if play.line then
        local function At(px, py) return (px - scene.left) * scene.scale, py * scene.scale end
        local fromX, fromY = At(tipX, tipUp)
        local toX, toY = At(x, up + 7)
        play.line:SetStartPoint("BOTTOMLEFT", scene.front, fromX, fromY)
        play.line:SetEndPoint("BOTTOMLEFT", scene.front, toX, toY)
    end

    play.catch:SetShown(state == "caught" and age < 2.6)
    if state == "caught" then -- flies over to your murloc and stays above its head
        local way = math.min(1, age / 0.5)
        scene:Put(play.catch, self.x + (me.x - self.x) * way,
            WATER + (me.feet + me.size + 14 - WATER) * way + 24 * math.sin(way * math.pi))
    end
end

---------------------------------------------------------------------------
-- The shelf
---------------------------------------------------------------------------

local function BuildShelf()
    local shelf = CreateFrame("Frame", nil, play)
    shelf:SetPoint("TOPLEFT", 0, -TOP)
    shelf:SetPoint("BOTTOMRIGHT")
    ns.Box(shelf, "theirs", "line")

    -- The strip at the top: where keepsakes come from, and how soon the next one is
    shelf.gift = shelf:CreateTexture(nil, "ARTWORK")
    shelf.gift:SetTexture(ns.ScenePicture("gift"))
    shelf.gift:SetSize(38, 38)
    shelf.gift:SetPoint("TOPLEFT", 12, -9)
    shelf.text = ns.Text(shelf, 12, "words")
    shelf.text:SetPoint("TOPLEFT", 60, -12)
    shelf.text:SetPoint("TOPRIGHT", -14, -12)
    shelf.bar = {}
    for _, part in ipairs({ { "back", "note" }, { "fill", "accent" } }) do
        local texture = shelf:CreateTexture(nil, part[1] == "back" and "BORDER" or "ARTWORK")
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetPoint("TOPLEFT", 60, -44)
        texture:SetHeight(7)
        ns.Paint(texture, part[2])
        shelf.bar[part[1]] = texture
    end

    shelf.planks, shelf.items = {}, {}
    for i = 1, 5 do
        local plank = shelf:CreateTexture(nil, "ARTWORK")
        plank:SetTexture("Interface\\Buttons\\WHITE8X8")
        ns.Paint(plank, { 0.68, 0.44, 0.24 })
        shelf.planks[i] = plank
    end
    for i, item in ipairs(ns.KEEPSAKES) do
        local spot = CreateFrame("Frame", nil, shelf)
        spot.picture = spot:CreateTexture(nil, "ARTWORK", nil, 2)
        spot.picture:SetTexture(ns.KeepsakePicture(item.id))
        spot.picture:SetPoint("BOTTOM")
        spot.label = ns.Text(spot, 10, "words")
        spot.label:SetPoint("TOP", spot, "BOTTOM", 0, -8)
        spot.label:SetJustifyH("CENTER")
        spot:EnableMouse(true)
        spot:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(ns.db.keepsakes[item.id] and item.name or "Not found yet. It will be in one of your presents.")
            GameTooltip:Show()
        end)
        spot:SetScript("OnLeave", function() GameTooltip:Hide() end)
        shelf.items[i] = spot
    end
    return shelf
end

-- Keepsakes you've found are in color with their name. The rest are faint and gray.
local function DrawShelf()
    local shelf = play.shelf
    local top = 58
    local width, height = (shelf:GetWidth() - 24) / 5, (shelf:GetHeight() - top - 10) / 5
    local names = height >= 62 and width >= 60 and 28 or 0
    local size = math.max(1, math.min(width - 8, height - names - 9))
    for i, plank in ipairs(shelf.planks) do
        plank:SetPoint("TOPLEFT", 12, -top - i * height + names + 5)
        plank:SetPoint("TOPRIGHT", -12, -top - i * height + names + 5)
        plank:SetHeight(5)
    end
    for i, spot in ipairs(shelf.items) do
        local column, row = (i - 1) % 5, math.floor((i - 1) / 5)
        local item = ns.KEEPSAKES[i]
        local have = ns.db.keepsakes[item.id] == true
        spot:SetSize(size, size)
        spot:SetPoint("BOTTOM", shelf, "TOPLEFT", 12 + (column + 0.5) * width, -top - (row + 1) * height + names + 4)
        spot.picture:SetSize(size, size)
        spot.picture:SetDesaturation(have and 0 or 1)
        spot.picture:SetAlpha(have and 1 or 0.3)
        spot.label:SetShown(names > 0)
        spot.label:SetWidth(width - 4)
        spot.label:SetText(have and item.name or "?")
        ns.Paint(spot.label, have and "words" or "quiet")
    end
    local text, progress = ns.PresentText()
    shelf.text:SetText(text)
    local room = math.max(1, shelf:GetWidth() - 74)
    shelf.bar.back:SetWidth(room)
    shelf.bar.fill:SetWidth(math.max(1, room * progress))
    Status("Your murloc finds these for you. You have " .. ns.KeepsakeCount() .. " of " .. #ns.KEEPSAKES .. " so far.")
end

---------------------------------------------------------------------------
-- Putting it together
---------------------------------------------------------------------------

-- Fits the scene into the space there is, and redraws everything in it.
function ns.DrawPlay()
    if not play or not play:IsShown() then return end
    for i, info in ipairs(GAMES) do
        local tab = play.tabs[i]
        tab.color = info.id == game and "pop" or "button"
        ns.Paint(tab.fill, tab.color)
        tab:SetAlpha(ns.MurlocStage() >= info.stage and 1 or 0.5)
    end
    play.shelf:SetShown(game == "shelf")
    scene:SetShown(game ~= "shelf")
    if game == "shelf" then
        DrawShelf()
        return
    end

    local width, height = play:GetWidth(), play:GetHeight() - TOP
    width = math.min(width, height * 1.3)
    scene:SetSize(width, math.min(height, width * 1.25))
    if game == "fishing" then
        scene:Draw("pier", 1)
    else
        scene:Draw(ns.db.home, ns.db.homes[ns.db.home])
    end
    DressMurlocs()
    play.ball:SetShown(game == "ball")
    play.ball:SetSize(BALL_SIZE * scene.scale, BALL_SIZE * scene.scale)
    if game ~= "bubbles" then
        for _, bubble in ipairs(play.bubbles) do bubble:Hide() end
    end
    local fish = game == "fishing"
    play.water:SetShown(fish)
    play.rod:SetShown(fish)
    play.float:SetShown(fish)
    if play.line then play.line:SetShown(fish) end
    if not fish then
        play.splash:Hide()
        play.catch:Hide()
    end
    play.float:SetSize(20 * scene.scale, 20 * scene.scale)
    play.splash:SetSize(30 * scene.scale, 30 * scene.scale)
    play.catch:SetSize(34 * scene.scale, 34 * scene.scale)
    games[game]:Update(0, GetTime())
end

local function Choose(id)
    for _, info in ipairs(GAMES) do
        if info.id == id and ns.MurlocStage() < info.stage then
            Status("Your murloc can go fishing once it's a " .. ns.STAGES[info.stage].name .. ".")
            return
        end
    end
    game = id
    if games[id] then
        scene:Measure()
        games[id]:Start()
    end
    ns.DrawPlay()
end

function ns.CanPlay()
    return ns.db.pet and ns.MurlocStage() >= PLAY_STAGE
end

-- Opens the play area, on the game you chose last.
function ns.StartPlay()
    play:Show()
    Choose(game or "ball")
end

function ns.StopPlay()
    play:Hide()
end

function ns.BuildPlay(parent)
    play = CreateFrame("Frame", nil, parent)
    play:Hide()
    local title = ns.Heading(play, 19)
    title:SetPoint("TOPLEFT", 2, -5)
    title:SetText("Play")
    local back = ns.Button(play, "Back to chat", 104, 26, "soft")
    back:SetPoint("TOPRIGHT", 0, -1)
    back:SetScript("OnClick", function() ns.Open(ns.selected) end)

    play.tabs = {}
    local x = 0
    for i, info in ipairs(GAMES) do
        local tab = ns.Button(play, info.name, info.width, 26)
        tab:SetPoint("TOPLEFT", x, -34)
        tab:SetScript("OnClick", function() Choose(info.id) end)
        play.tabs[i] = tab
        x = x + info.width + 6
    end
    play.status = ns.Text(play, 12, "words")
    play.status:SetPoint("TOPLEFT", 2, -66)
    play.status:SetPoint("TOPRIGHT", -2, -66)

    scene = ns.CreateScene(play, play:GetFrameLevel() + 1, "paper", true)
    scene:SetPoint("TOP", 0, -TOP)
    scene:SetSize(300, 300)
    me, guest = CreateMurloc(), CreateMurloc(true)
    play.shelf = BuildShelf()

    local front = scene.front
    play.rod = front:CreateTexture(nil, "ARTWORK", nil, 6)
    play.rod.parts = { play.rod }
    for _, name in ipairs({ "float", "splash", "catch" }) do
        play[name] = front:CreateTexture(nil, "OVERLAY", nil, name == "catch" and 3 or 1)
    end
    play.float:SetTexture(ns.ScenePicture("float"))
    play.splash:SetTexture(ns.ScenePicture("splash"))
    if front.CreateLine then
        play.line = front:CreateLine(nil, "OVERLAY")
        play.line:SetThickness(1.5)
        play.line:SetColorTexture(0.2, 0.13, 0.25, 1)
    end

    -- OnMouseDown, so a moving thing counts as hit the moment you press
    play.water = CreateFrame("Button", nil, front)
    play.water:SetAllPoints()
    play.water:SetScript("OnMouseDown", ClickWater)
    play.ball = CreateFrame("Button", nil, front)
    play.ball.art = play.ball:CreateTexture(nil, "ARTWORK")
    play.ball.art:SetAllPoints()
    play.ball.art:SetTexture(ns.ScenePicture("ball"))
    play.ball:SetScript("OnMouseDown", HitBall)
    play.bubbles = {}
    for i = 1, BUBBLES do
        play.bubbles[i] = ns.CreatePopBubble(front, function()
            bubbles.popped = bubbles.popped + 1
            Status("You've popped " .. bubbles.popped .. (bubbles.popped == 1 and " bubble." or " bubbles."))
        end)
    end

    play:SetScript("OnUpdate", function(_, elapsed)
        if game == "shelf" then return end
        local now = GetTime()
        scene:Move(now)
        games[game]:Update(math.min(elapsed, 0.05), now)
    end)
    return play
end
