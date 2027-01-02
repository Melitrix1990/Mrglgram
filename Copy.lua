-- Mrglgram: Copy
-- Finds web links in messages, and turns messages into plain text you can copy.
-- Addons can't copy for you or open your browser, so the text is put in a box instead.

local _, ns = ...

local LINK = "addon:Mrglgram:" -- marks a link as ours rather than the game's

-- Endings that make something a web address, even without "www." or "https://".
-- The ones marked false are also words, so "yes.it was" isn't a link but "site.it/page" is.
local ENDINGS = { com = true, net = true, org = true, gg = true, io = true, tv = true, uk = true, eu = true, wiki = true }
for ending in ("co de fr es it nl be me app dev info ly"):gmatch("%a+") do ENDINGS[ending] = false end

local function IsWeb(word)
    local lower = word:lower()
    if lower:match("^https?://[%w%-]+%.?[%w%-]") or lower:match("^www%.[%w%-]+%.%a") then return true end
    local site = lower:match("^[^/%?#:]+")
    local ending = site and site:match("^%w[%w%-%.]*%.(%a+)$")
    if not ending or ENDINGS[ending] == nil then return false end
    return ENDINGS[ending] or lower:sub(#site + 1, #site + 1) == "/"
end

local function MarkWord(word)
    local before, web, after = word:match("^([%(%[<\"']*)(.-)([%.,!%?;:%)%]>\"']*)$")
    if not web or web == "" then return nil end
    if after:sub(1, 1) == ")" and web:find("(", 1, true) then web, after = web .. ")", after:sub(2) end
    if not IsWeb(web) then return nil end
    local color = ns.db.dark and "ff8fd0ff" or "ff1b5fb0"
    return before .. "|c" .. color .. "|H" .. LINK .. web .. "|h" .. web .. "|h|r" .. after
end

-- Makes web addresses clickable. Item and quest links from the game are left alone.
function ns.MarkLinks(text)
    local parts, from = {}, 1
    while true do
        local first, last = text:find("|H.-|h.-|h", from)
        parts[#parts + 1] = text:sub(from, (first or 0) - 1):gsub("[^%s|]+", MarkWord)
        if not first then break end
        parts[#parts + 1] = text:sub(first, last)
        from = last + 1
    end
    return table.concat(parts)
end

-- A message without the game's hidden codes, so an item link is just its name.
function ns.PlainText(text)
    return (text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", "")
        :gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""))
end

-- Called when you click a link in a message. Returns true if it was a web link.
function ns.ClickLink(link)
    if link:sub(1, #LINK) ~= LINK then return false end
    ns.ShowCopy(link:sub(#LINK + 1), "Press Ctrl+C to copy the link, then paste it into your browser.")
    return true
end

function ns.CopyMessage(message)
    ns.ShowCopy(ns.PlainText(message.text), "Press Ctrl+C to copy the message.")
end

function ns.CopyChat(chat)
    local lines = {}
    for _, message in ipairs(chat.messages) do
        if message.kind ~= "note" then
            lines[#lines + 1] = date("%d %b %H:%M", message.time) .. " "
                .. (message.kind == "out" and "You" or chat.name) .. ": " .. ns.PlainText(message.text)
        end
    end
    ns.ShowCopy(table.concat(lines, "\n"), "Press Ctrl+C to copy the whole chat.", true)
end
