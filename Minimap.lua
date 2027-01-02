-- Mrglgram: Minimap
-- The button on the edge of the minimap.

local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local START_ANGLE = 200 -- degrees around the minimap, until you drag it

local button

local function Place()
    local angle = math.rad(ns.db.minimapAngle or START_ANGLE)
    local x, y = math.cos(angle), math.sin(angle)
    local width, height = Minimap:GetWidth() / 2 + 6, Minimap:GetHeight() / 2 + 6
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then -- some addons make it square
        local stretch = 1 / math.max(math.abs(x), math.abs(y))
        x, y = x * stretch, y * stretch
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * width, y * height)
end

local function FollowMouse()
    local mouseX, mouseY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local x, y = Minimap:GetCenter()
    ns.db.minimapAngle = math.deg(math.atan2(mouseY / scale - y, mouseX / scale - x))
    Place()
end

local function Build()
    button = CreateFrame("Button", "MrglgramMinimapButton", Minimap)
    button:SetSize(34, 34)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")

    button.art = button:CreateTexture(nil, "ARTWORK")
    button.art:SetAllPoints()
    button.dot = button:CreateTexture(nil, "OVERLAY")
    button.dot:SetTexture(MEDIA .. "circle.tga")
    button.dot:SetSize(12, 12)
    button.dot:SetPoint("TOPRIGHT", 1, 1)
    ns.Paint(button.dot, "badge")

    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then ns.OpenSettings() return end
        ns.Toggle()
        if MrglgramFrame:IsShown() then ns.LookUp(ns.selected) end
    end)
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowMouse) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        local unread = ns.TotalUnread()
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Mrglgram")
        if unread > 0 then GameTooltip:AddLine("Unread whispers: " .. unread, 1, 1, 1) end
        GameTooltip:AddLine("Left click to open it, right click for settings.", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Shows or hides the button, along with the dot for unread whispers.
function ns.DrawMinimapButton()
    if not Minimap then return end
    if not button then
        if not ns.db.minimap then return end
        Build()
        Place()
        C_Timer.After(2, Place) -- again once other addons have changed the minimap's size or shape
    end
    button.art:SetTexture(MEDIA .. (ns.IsPlain() and "Brand\\mailround.png" or "Brand\\round.png"))
    button:SetShown(ns.db.minimap)
    button.dot:SetShown(ns.TotalUnread() > 0)
end
