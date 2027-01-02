-- Mrglgram: Presents
-- Your murloc brings a present every so often. The first ones hold keepsakes for the
-- shelf, a different one each time. After that they hold shells.

local _, ns = ...

local EVERY = 200 -- whispers for each present
local SHELLS = 25 -- what's inside once you have every keepsake

ns.KEEPSAKES = {
    { id = "marble", name = "Sea glass marble" },
    { id = "sock", name = "Lost sock" },
    { id = "bottle", name = "Message in a bottle" },
    { id = "key", name = "Old key" },
    { id = "button", name = "Big button" },
    { id = "feather", name = "Gull feather" },
    { id = "pearl", name = "Pink pearl" },
    { id = "spoon", name = "Bent spoon" },
    { id = "coin", name = "Lucky coin" },
    { id = "anchor", name = "Tiny anchor" },
    { id = "compass", name = "Compass" },
    { id = "eyepatch", name = "Eyepatch" },
    { id = "mug", name = "Chipped mug" },
    { id = "duck", name = "Rubber duck" },
    { id = "whistle", name = "Tin whistle" },
    { id = "sand", name = "Jar of sand" },
    { id = "bell", name = "Ship's bell" },
    { id = "watch", name = "Stopped watch" },
    { id = "boat", name = "Paper boat" },
    { id = "dice", name = "Wooden dice" },
    { id = "pebble", name = "Stripy pebble" },
    { id = "snail", name = "Glass snail" },
    { id = "teacup", name = "Tiny teacup" },
    { id = "candle", name = "Candle stub" },
    { id = "hook", name = "Fishing lure" },
}

function ns.KeepsakePicture(id)
    return ns.ShopPicture("keep" .. id)
end

-- Counts the whispers from murlocs in the album too, so a new egg doesn't hold up presents.
local function AllWhispers()
    return ns.db.before + ns.db.murloc.whispers
end

function ns.PresentsWaiting()
    return math.max(0, math.floor(AllWhispers() / EVERY) - ns.db.opened)
end

function ns.KeepsakeCount()
    local count = 0
    for _, item in ipairs(ns.KEEPSAKES) do
        if ns.db.keepsakes[item.id] then count = count + 1 end
    end
    return count
end

-- Opens one present. Returns what was inside: its name and its picture.
function ns.OpenPresent()
    if ns.PresentsWaiting() == 0 then return nil end
    ns.db.opened = ns.db.opened + 1
    local missing = {}
    for _, item in ipairs(ns.KEEPSAKES) do
        if not ns.db.keepsakes[item.id] then missing[#missing + 1] = item end
    end
    if #missing == 0 then
        ns.db.shells = ns.db.shells + SHELLS
        return SHELLS .. " shells", ns.ShopPicture("shell")
    end
    local found = missing[math.random(#missing)]
    ns.db.keepsakes[found.id] = true
    return found.name, ns.KeepsakePicture(found.id)
end

-- What it says above the shelf, and how close the next present is, from 0 to 1
function ns.PresentText()
    if ns.PresentsWaiting() > 0 then return "There's a present next to your murloc. Click it to open it.", 1 end
    local since = AllWhispers() % EVERY
    local left = EVERY - since
    return "Next " .. (ns.KeepsakeCount() == #ns.KEEPSAKES and "present, with " .. SHELLS .. " shells inside," or "present")
        .. " in " .. left .. (left == 1 and " whisper" or " whispers"), since / EVERY
end
