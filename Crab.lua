-- Mrglgram: Crab
-- The hermit crab that moves in once your murloc is a Tide champion. It wanders about the
-- bottom of the scene, and finds itself a new home every week.

local _, ns = ...

local STAGE = 5 -- Tide champion
local SIZE, GROUND = 39, -120 -- its feet, from the top of the murloc's corner
local SPEED = 11 -- how far it walks in a second
local BEHIND = 46 -- closer to the middle than this, it's behind your murloc
local WEEK = 7 * 24 * 60 * 60

-- Its homes, and how the tooltip describes them
local HOMES = {
    { id = "spiral", name = "a spiral shell" },
    { id = "tall", name = "a tall shell" },
    { id = "cup", name = "a teacup" },
    { id = "barrel", name = "a barrel" },
}

local crab, corner
local x, target, last = 66, 66, 0
local restUntil, poseUntil, pose = 0, 0, nil
local asleep = false

-- It stays with you if you start again with a new egg.
function ns.HasCrab()
    return ns.MurlocStage() >= STAGE or #ns.Album() > 0
end

local function Home()
    return HOMES[math.floor(time() / WEEK) % #HOMES + 1]
end

local function Show(name)
    local home = Home().id
    if crab.home == home and crab.pose == name then return end
    crab.home, crab.pose = home, name
    crab.file = ns.ScenePicture("hermit" .. home .. name)
    crab.art:SetTexture(crab.file)
end

-- In front of the decorations, but behind your murloc as it walks past.
local function Layer()
    local level = corner:GetFrameLevel() + (math.abs(x) > BEHIND and 1 or -1)
    if crab:GetFrameLevel() ~= level then crab:SetFrameLevel(level) end
end

-- Picks somewhere new to stand. The left side is left free when there's a present there.
local function Wander(present)
    local spots = present and { 52, 70 } or { -68, -52, 52, 70 }
    for i = #spots, 1, -1 do
        if spots[i] == target then table.remove(spots, i) end
    end
    target = spots[math.random(#spots)]
end

-- Called with the rest of the murloc's corner, while the window is open.
function ns.MoveCrab(now)
    if not crab:IsShown() then return end
    local passed = math.max(0, math.min(now - last, 0.1))
    last = now
    if now < poseUntil then
        Show(pose)
        return
    end
    if x ~= target then
        local step = SPEED * passed
        if math.abs(target - x) <= step then
            x = target
            restUntil = now + 5 + math.random(8)
        else
            x = x + (target > x and step or -step)
        end
        crab:SetPoint("BOTTOM", corner, "TOP", x, GROUND)
        if target > x then crab.art:SetTexCoord(1, 0, 0, 1) else crab.art:SetTexCoord(0, 1, 0, 1) end
        Layer()
        Show(now % 0.5 < 0.25 and "step" or "out")
    elseif asleep then
        Show("sleep")
    else
        Show("out")
        if now > restUntil then Wander(crab.present) end
    end
end

-- Called whenever the murloc is drawn. It goes off somewhere while a friend's murloc visits.
function ns.DrawCrab(mood, guest, present)
    asleep = mood == "asleep"
    crab:SetShown(ns.HasCrab() and not guest)
    ns.Calm(crab.art)
    if present and not crab.present and target < 0 then Wander(true) end
    crab.present = present
    ns.MoveCrab(GetTime())
end

local function Hello()
    pose = pose == "wave" and "hide" or "wave"
    poseUntil = GetTime() + (pose == "wave" and 1.8 or 3)
    Show(pose)
end

function ns.BuildCrab(pen)
    corner = pen
    crab = CreateFrame("Button", nil, pen)
    crab:SetSize(SIZE, SIZE)
    crab:SetPoint("BOTTOM", pen, "TOP", x, GROUND)
    Layer()
    crab.art = crab:CreateTexture(nil, "BACKGROUND", nil, 2)
    crab.art:SetAllPoints()
    crab:SetScript("OnClick", Hello)
    crab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Hermit crab")
        GameTooltip:AddLine("Living in " .. Home().name .. " this week", 1, 1, 1)
        GameTooltip:AddLine("Click to say hello", 1, 1, 1)
        GameTooltip:Show()
    end)
    crab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    crab:Hide()
    return crab
end
