-- Mrglgram: Scenes
-- The places your murloc can live. Each one is a picture, plus a few things that move.

local ADDON, ns = ...

local FOLDER = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Scenes\\"

-- Every picture is measured in the same units: 234 across, with the left edge at 3 and
-- the bottom edge at 138. The small ones are 157 units tall and the big ones 295.
local LEFT, BOTTOM, ACROSS, TALL = 3, 138, 234, 295

-- "stage" is how grown up your murloc has to be. Each place can be upgraded twice.
ns.HOMES = {
    { id = "tide", name = "Tidepool", stage = 1, prices = { 0, 50, 100 },
        upgrades = { "seaweed and pebbles", "little fish and bubbles" } },
    { id = "beach", name = "Sunny beach", stage = 3, prices = { 150, 100, 150 },
        upgrades = { "a palm tree and parasol", "waves and a crab" } },
}

-- What moves once a place has both upgrades
local MOVING = {
    tide = {
        { file = "fishorange", x = 54, y = 34, size = 34, swim = 7 },
        { file = "fishyellow", x = 78, y = 52, size = 23, swim = 5 },
        { file = "fishpink", x = 196, y = 28, size = 31, swim = 9 },
        { file = "bubble", x = 184, size = 10, rise = 11 },
        { file = "bubble", x = 176, size = 7, rise = 8 },
        { file = "bubble", x = 30, size = 8, rise = 9 },
    },
    beach = {
        { file = "wave", x = 120, y = 86, size = 262, height = 15, sway = 7 },
        { file = "crab", x = 176, y = 124, size = 37, sway = 16 },
        { file = "gull", x = 102, y = 48, size = 24, swim = 4 },
    },
}

function ns.HomeInfo(id)
    for _, home in ipairs(ns.HOMES) do
        if home.id == id then return home end
    end
end

-- "level" counts from 1, which is the place without any upgrades.
function ns.HomePicture(id, level, big)
    return FOLDER .. id .. (level > 1 and 1 or 0) .. (ns.db.dark and "night" or "day") .. (big and "big" or "") .. ".png"
end

function ns.ScenePicture(name)
    return FOLDER .. name .. ".png"
end

-- The Forever theme shows the same places in calmer colours.
function ns.Calm(texture)
    if texture.SetDesaturation then texture:SetDesaturation(ns.IsForever() and 0.35 or 0) end
end

-- Makes a place with a border. "behind" is the colour around its rounded corners.
-- Anything put in scene.front is drawn inside it, in front of the picture.
function ns.CreateScene(parent, level, behind, big)
    local scene = CreateFrame("Frame", nil, parent)
    scene:SetFrameLevel(level)
    scene:SetClipsChildren(true) -- fish swim out of sight at the edges
    local view = CreateFrame("Frame", nil, scene)
    view:SetAllPoints()
    view:SetFrameLevel(level + 1)
    local back = view:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    scene.front = CreateFrame("Frame", nil, scene)
    scene.front:SetAllPoints()
    scene.front:SetFrameLevel(level + 2)

    local cover = CreateFrame("Frame", nil, scene)
    cover:SetAllPoints()
    cover:SetFrameLevel(level + (big and 8 or 3))
    for i, part in ipairs({ { "corners", behind }, { "outline", "line" } }) do
        local texture = ns.RoundTexture(cover, part[1], i)
        texture:SetAllPoints()
        ns.Paint(texture, part[2])
    end

    local things, moving = {}, {}

    -- Works out the scale: how many pixels one unit takes up, and which units can be seen.
    function scene:Measure()
        local width, height = math.max(1, self:GetWidth()), math.max(1, self:GetHeight())
        self.scale = big and math.max(width / ACROSS, height / TALL) or width / ACROSS
        self.across, self.up = width / self.scale, height / self.scale
        self.left = LEFT + (ACROSS - self.across) / 2
        if big then -- trims what doesn't fit, always keeping the ground in view
            local side = (1 - self.across / ACROSS) / 2
            back:SetTexCoord(side, 1 - side, 1 - self.up / TALL, 1)
        end
    end

    -- Puts something at a spot in the scene. "up" is how far it is above the bottom edge.
    function scene:Put(thing, x, up, point)
        thing:SetPoint(point or "CENTER", self, "BOTTOMLEFT", (x - self.left) * self.scale, up * self.scale)
    end

    function scene:Draw(id, upgrade)
        self:Measure()
        back:SetTexture(ns.HomePicture(id, upgrade, big))
        ns.Calm(back)
        moving = upgrade > 2 and MOVING[id] or {}
        for i, info in ipairs(moving) do
            if not things[i] then things[i] = view:CreateTexture(nil, "ARTWORK", nil, i) end
            things[i]:SetTexture(ns.ScenePicture(info.file))
            things[i]:SetSize(info.size * self.scale, (info.height or info.size) * self.scale)
            things[i]:SetAlpha(1)
            ns.Calm(things[i])
        end
        for i, thing in ipairs(things) do thing:SetShown(moving[i] ~= nil) end
        self:Move(GetTime())
    end

    function scene:Move(now)
        for i, info in ipairs(moving) do
            local x, up = info.x, BOTTOM - (info.y or 0)
            if info.swim then -- to the left, and back in from the right
                local trip = ACROSS + info.size * 2
                x = LEFT - info.size + (info.x - LEFT + info.size - now * info.swim) % trip
                up = up + 2 * math.sin(now * 1.3 + i)
            elseif info.rise then
                local trip = 110
                local risen = (now * info.rise + i * 40) % trip
                x = x + 3 * math.sin(now * 1.5 + i)
                up = 18 + risen
                things[i]:SetAlpha(math.min(1, 4 * (1 - risen / trip)))
            else
                x = x + info.sway * math.sin(now * 0.6)
            end
            self:Put(things[i], x, up)
        end
    end

    return scene
end
