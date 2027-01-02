-- Mrglgram: Stickers
-- Shows a murloc under a message that says hug, lol, love, gz or gn.
-- Nothing extra is sent. Each player's Mrglgram looks for the words itself.

local _, ns = ...

local SIZE, HEIGHT = 112, 94

-- %f[%a] and %f[%A] mean the start and end of a word, so "gn" isn't found inside "gnoll".
local STICKERS = {
    { id = "hug", words = { "%f[%a]hugs?%f[%A]" } },
    { id = "lol", words = { "%f[%a]lol%f[%A]", "%f[%a]lmao%f[%A]", "%f[%a]haha%a*" } },
    { id = "gz", words = { "%f[%a]gz%f[%A]", "%f[%a]grats%f[%A]", "%f[%a]congrats%f[%A]" } },
    { id = "gn", words = { "%f[%a]gn%f[%A]", "%f[%a]good ?night%f[%A]" } },
    { id = "love", words = { "%f[%a]love%f[%A]", "%f[%a]ily%f[%A]", "<3" } },
}

function ns.StickerFor(message)
    if not ns.db.stickers or not ns.db.pet or message.kind == "note" then return nil end
    -- Leave out item and quest links, so a [Love Potion] isn't a sticker.
    local text = message.text:gsub("|H.-|h.-|h", ""):lower()
    for _, sticker in ipairs(STICKERS) do
        for _, word in ipairs(sticker.words) do
            if text:find(word) then return sticker.id end
        end
    end
end

-- People without Mrglgram get a murloc too, always in the same colour.
local function MurlocFor(chat)
    if ns.db.share and chat.murloc then return chat.murloc end
    local sum = 0
    for i = 1, #chat.name do sum = sum + chat.name:byte(i) * i end
    return { stage = 4, color = ns.MURLOC_COLORS[sum % #ns.MURLOC_COLORS + 1] }
end

-- Draws the sticker under a message, or hides it if id is nil. Returns the room it needs.
function ns.DrawSticker(bubble, id, isMine, chat)
    if not id then
        for _, part in ipairs(bubble.sticker or {}) do part:Hide() end
        return 0
    end
    if not bubble.sticker then
        local body, extra = ns.CreateBody(bubble, SIZE), bubble:CreateTexture(nil, "ARTWORK", nil, 6)
        bubble.sticker = { extra = extra }
        for _, part in ipairs(body.parts) do table.insert(bubble.sticker, part) end
        table.insert(bubble.sticker, extra)
        for _, part in ipairs(bubble.sticker) do part:SetSize(SIZE, SIZE) end
    end

    local murloc = not isMine and MurlocFor(chat)
        or { stage = ns.MurlocStage(), color = ns.db.murloc.color, hat = ns.MurlocHat(),
            wear = ns.db.murloc.wear }
    local stage = math.max(3, murloc.stage) -- eggs and tadpoles have no arms to hug with
    local body, extra = bubble.sticker[1], bubble.sticker.extra
    ns.DressBody(body, stage, murloc.color, id == "gn" and "asleep" or "happy", murloc.hat, murloc.wear, true)
    extra:SetTexture(ns.ShopPicture("sticker" .. id))
    body:Show()
    extra:Show()
    for _, part in ipairs(bubble.sticker) do
        part:ClearAllPoints()
        if isMine then
            part:SetPoint("TOPRIGHT", bubble, "BOTTOMRIGHT", 4, 0)
        else
            part:SetPoint("TOPLEFT", bubble, "BOTTOMLEFT", -4, 0)
        end
    end
    return HEIGHT
end
