-- Mrglgram: Themes
-- Each colour is { red, green, blue }, from 0 to 1. Copy a block to make a new theme.

local _, ns = ...

ns.THEMES = {
    {
        name = "Bubblegum reef",
        colors = {
            ink = { 0.26, 0.13, 0.31 },
            bar = { 0.97, 0.51, 0.71 },
            soft = { 1.00, 0.71, 0.83 },
            paper = { 1.00, 0.97, 0.98 },
            pool = { 0.71, 0.92, 0.90 },
            mine = { 0.78, 0.95, 0.92 },
            pop = { 1.00, 0.88, 0.44 },
            faint = { 0.48, 0.38, 0.51 },
            white = { 1.00, 1.00, 1.00 },
        },
    },
    {
        name = "Mango shore",
        colors = {
            ink = { 0.34, 0.15, 0.23 },
            bar = { 1.00, 0.67, 0.32 },
            soft = { 1.00, 0.83, 0.57 },
            paper = { 1.00, 0.98, 0.95 },
            pool = { 1.00, 0.85, 0.72 },
            mine = { 1.00, 0.86, 0.80 },
            pop = { 0.65, 0.93, 0.88 },
            faint = { 0.54, 0.40, 0.44 },
            white = { 1.00, 1.00, 1.00 },
        },
    },
    {
        name = "Moonlit pool",
        colors = {
            ink = { 0.17, 0.14, 0.38 },
            bar = { 0.65, 0.58, 0.96 },
            soft = { 0.82, 0.78, 1.00 },
            paper = { 0.98, 0.97, 1.00 },
            pool = { 0.75, 0.72, 0.95 },
            mine = { 0.88, 0.85, 1.00 },
            pop = { 1.00, 0.91, 0.58 },
            faint = { 0.37, 0.35, 0.52 },
            white = { 1.00, 1.00, 1.00 },
        },
    },
    {
        name = "Kelp garden",
        colors = {
            ink = { 0.12, 0.25, 0.21 },
            bar = { 0.51, 0.79, 0.49 },
            soft = { 0.74, 0.91, 0.66 },
            paper = { 0.98, 0.99, 0.96 },
            pool = { 0.78, 0.92, 0.80 },
            mine = { 0.85, 0.95, 0.77 },
            pop = { 1.00, 0.82, 0.49 },
            faint = { 0.38, 0.47, 0.43 },
            white = { 1.00, 1.00, 1.00 },
        },
    },
    {
        name = "Frosty fjord",
        colors = {
            ink = { 0.12, 0.21, 0.38 },
            bar = { 0.51, 0.77, 0.95 },
            soft = { 0.76, 0.90, 1.00 },
            paper = { 0.97, 0.99, 1.00 },
            pool = { 0.80, 0.91, 0.98 },
            mine = { 0.83, 0.93, 1.00 },
            pop = { 1.00, 0.70, 0.78 },
            faint = { 0.37, 0.44, 0.57 },
            white = { 1.00, 1.00, 1.00 },
        },
    },
    {
        name = "Classic messenger",
        colors = {
            ink = { 0.11, 0.23, 0.37 },
            bar = { 0.47, 0.73, 0.93 },
            soft = { 0.85, 0.94, 1.00 },
            paper = { 0.97, 0.98, 1.00 },
            pool = { 0.76, 0.90, 0.99 },
            mine = { 0.85, 0.95, 0.77 },
            pop = { 1.00, 0.84, 0.37 },
            faint = { 0.37, 0.45, 0.56 },
            white = { 1.00, 1.00, 1.00 },
        },
    },
    {
        -- Made to sit beside the game's own windows: dark stone, gold edges and parchment.
        -- It names every colour itself, because its buttons are dark but its pages are pale.
        name = "Forever",
        forever = true,
        colors = {
            ink = { 0.95, 0.85, 0.55 },       -- gold writing on stone
            faint = { 0.73, 0.66, 0.53 },
            bar = { 0.23, 0.20, 0.18 },
            pool = { 0.17, 0.16, 0.15 },
            white = { 0.11, 0.10, 0.09 },
            list = { 0.15, 0.13, 0.12 },
            row = { 0.29, 0.23, 0.13 },
            button = { 0.36, 0.11, 0.09 },
            soft = { 0.42, 0.13, 0.11 },
            pop = { 0.55, 0.18, 0.14 },
            paper = { 0.90, 0.84, 0.68 },     -- parchment
            words = { 0.21, 0.16, 0.10 },     -- brown writing on parchment
            quiet = { 0.40, 0.33, 0.22 },
            theirs = { 0.95, 0.91, 0.78 },
            mine = { 0.82, 0.73, 0.54 },
            note = { 0.87, 0.77, 0.55 },
            line = { 0.61, 0.48, 0.20 },
            accent = { 0.79, 0.63, 0.29 },
            badge = { 0.85, 0.68, 0.32 },
            badgeText = { 0.11, 0.10, 0.09 },
            spot = { 0.80, 0.72, 0.53 },
        },
        night = { -- what changes in dark mode
            paper = { 0.13, 0.11, 0.10 },
            words = { 0.92, 0.87, 0.76 },
            quiet = { 0.68, 0.61, 0.49 },
            theirs = { 0.20, 0.18, 0.16 },
            mine = { 0.29, 0.23, 0.14 },
            note = { 0.25, 0.20, 0.13 },
            pool = { 0.10, 0.09, 0.08 },
            bar = { 0.17, 0.15, 0.14 },
            white = { 0.07, 0.06, 0.06 },
            list = { 0.10, 0.09, 0.08 },
        },
        dots = { { 0.79, 0.63, 0.29 }, { 0.90, 0.84, 0.68 }, { 0.62, 0.47, 0.27 }, { 0.48, 0.44, 0.41 }, { 0.42, 0.13, 0.11 } },
    },
}

function ns.IsForever()
    return ns.THEMES[ns.db.theme].forever == true
end

-- True when the murloc pictures on buttons and reactions are swapped for plain ones.
function ns.IsPlain()
    return ns.IsForever() or not ns.db.pet
end

-- True when the list and buttons are dark, so they need pale writing.
function ns.IsDark()
    return ns.db.dark or ns.IsForever()
end

---------------------------------------------------------------------------
-- Dark mode
---------------------------------------------------------------------------

-- A blend of two colours. 0 is all of the first and 1 is all of the second.
local function Mix(a, b, amount)
    local mixed = {}
    for i = 1, 3 do mixed[i] = a[i] + (b[i] - a[i]) * amount end
    return mixed
end

-- A darker, stronger version of a pale colour.
local function Deepen(color, power, brightness)
    local deep = {}
    for i = 1, 3 do deep[i] = color[i] ^ power * brightness end
    return deep
end

local function PlainColors(theme, dark)
    local colors = {}
    for name, color in pairs(theme.colors) do colors[name] = color end
    if dark then
        for name, color in pairs(theme.night) do colors[name] = color end
    end
    return colors
end

-- Every colour the window uses for a theme. The dark ones are worked out from the
-- theme above, so a new theme gets its dark mode without any extra work.
local function CuteColors(theme, dark)
    local colors = {}
    for name, color in pairs(theme) do colors[name] = color end
    colors.line = theme.ink       -- outlines
    colors.accent = theme.bar     -- the growth bar
    colors.badge = theme.pop      -- unread counts
    colors.badgeText = theme.ink
    colors.spot = theme.white     -- behind the pictures in the shop
    if not dark then return colors end

    local night = Mix(theme.ink, { 0, 0, 0 }, 0.22)
    colors.paper = night
    colors.pool = Mix(night, Deepen(theme.pool, 4, 0.55), 0.5)
    colors.white = Mix(night, theme.bar, 0.15)
    colors.mine = Mix(night, Deepen(theme.mine, 4, 0.6), 0.75)
    colors.bar = Deepen(theme.bar, 2, 0.7)
    colors.soft = Mix(night, Deepen(theme.bar, 2, 0.7), 0.7)
    colors.pop = Mix(night, theme.bar, 0.42)
    colors.ink = Mix({ 1, 1, 1 }, theme.soft, 0.12)
    colors.faint = Mix(colors.ink, night, 0.22)
    colors.spot = Mix(night, theme.soft, 0.6)
    colors.line = Mix(night, theme.bar, 0.75)
    return colors
end

-- These colours have their own names so the Forever theme can change them.
-- In the other themes they are the same as the ones on the right.
local SAME = {
    words = "ink", quiet = "faint", -- writing on the page itself, not on a button or in the list
    theirs = "white", note = "pop", -- message boxes
    button = "white", row = "white", list = "paper",
}

function ns.ThemeColors(number, dark)
    local theme = ns.THEMES[number]
    if theme.forever then return PlainColors(theme, dark) end
    local colors = CuteColors(theme.colors, dark)
    for name, other in pairs(SAME) do colors[name] = colors[other] end
    return colors
end
