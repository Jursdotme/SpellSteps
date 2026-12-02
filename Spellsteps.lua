local _, addon = ...
local L = addon.L
local _, class = UnitClass("player")
local function ClassMenus()
    if class == "SHAMAN" then
        return {
            { name = "Earth", spells = { 8075, 2484, 8143, 5730 } },
            { name = "Fire",  spells = { 3599, 8190, 8227, 8181 } },
            { name = "Water", spells = { 5394, 5675, 8166, 8170 } },
            { name = "Air",   spells = { 8512, 8177, 8835, 10595 } },
        }
    elseif class == "PALADIN" then
        return {
            { name = "Auras", spells = { 465, 7294, 19746, 19891, 19888, 19876 } },
            { name = "Blessings", spells = { 19740, 19742, 20217, 1038, 1044, 1022 } },
            { name = "Seals", spells = { 21084, 20162, 20164, 20165, 20166, 20375 } },
        }
    elseif class == "MAGE" then
        if UnitFactionGroup("player") == "Horde" then
            return {
                { name = "Teleport", spells = { 3567, 3563, 3566, 1297659 } },
                { name = "Portal", spells = { 11417, 11418, 11420 } },
            }
        end
        return {
            { name = "Teleport", spells = { 3561, 3562, 3565, 1297659 } },
            { name = "Portal", spells = { 10059, 11416, 11419 } },
        }
    elseif class == "WARLOCK" then
        return {
            { name = "Summon", spells = { 688, 697, 712, 691, 713 } },
            { name = "Curses", spells = { 702, 1714, 1490, 704, 18223 } },
        }
    elseif class == "ROGUE" then
        local poisons = {
            { 8928, 8927, 8926, 6950, 6949, 6947 }, -- Instant
            { 3776, 3775 }, -- Crippling
            { 9186, 6951, 5237 }, -- Mind-numbing
            { 20844, 8985, 8984, 2893, 2892 }, -- Deadly
            { 10922, 10921, 10920, 10918 }, -- Wound
        }
        return {
            { name = "Main Hand", items = poisons, weapon = 16 },
            { name = "Off Hand", items = poisons, weapon = 17 },
        }
    end
end

local families = ClassMenus()
if not families then
    return
end

local slotCount = 0
for _, family in ipairs(families) do
    family.opener = "SpellstepsOpen" .. family.name:gsub(" ", "")
    family.label = L[family.name:gsub(" ", "")]
    family.title = class == "SHAMAN" and L[family.name .. "Totems"] or family.label
    family.count = #(family.spells or family.items)
    slotCount = math.max(slotCount, family.count)
end

local controller = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
local buttons = {}
local refreshPending
local RefreshSpells
local SyncMacros

local LSM = LibStub("LibSharedMedia-3.0")
local glowLib = LibStub("LibCustomGlow-1.0", true)
local glowStarts = {
    proc = "ProcGlow_Start", button = "ButtonGlow_Start", pixel = "PixelGlow_Start", autocast = "AutoCastGlow_Start",
}
local glowStops = {
    proc = "ProcGlow_Stop", button = "ButtonGlow_Stop", pixel = "PixelGlow_Stop", autocast = "AutoCastGlow_Stop",
}
LSM:Register("border", "Solid", [[Interface\Buttons\WHITE8X8]])
local fontPath = STANDARD_TEXT_FONT or [[Fonts\FRIZQT__.TTF]]
local unpackValues = table.unpack or unpack

addon.families = families
addon.controller = controller
addon.slotCount = slotCount
addon.fontPath = fontPath
addon.refreshCallbacks = {}

local anchorFraction = {
    TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 },
    LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
    BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}
addon.anchors = {
    "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT",
}

local defaults = {
    showPopup = true, style = "list", strata = "DIALOG", anchor = "CENTER", x = 0, y = -145,
    iconSize = 32, spacing = 4, padding = 10, iconZoom = 0,
    iconEdgeTexture = "Solid", iconBorderColor = { 1, 1, 1, 1 }, iconBorderSize = 0,
    showGlow = false, glowType = "proc", glowUseClass = true, glowColor = { 1, 1, 1, 1 },
    bgTexture = "Solid", bgColor = { 0.045, 0.055, 0.075, 0.95 },
    edgeTexture = "Solid", borderColor = { 0.32, 0.40, 0.50, 1 }, borderSize = 1,
    showTitle = true, titleSize = 14, titleColor = { 1, 0.82, 0, 1 },
    showHint = true, hintSize = 10, hintColor = { 0.5, 0.52, 0.56, 1 },
}
local ranges = {
    iconSize = { 16, 64 }, spacing = { 0, 24 }, padding = { 0, 32 }, borderSize = { 0, 24 }, iconZoom = { 0, 40 },
    iconBorderSize = { 0, 8 },
    titleSize = { 8, 28 }, hintSize = { 8, 24 }, x = { -2000, 2000 }, y = { -1200, 1200 },
}
local colorKeys = { "bgColor", "borderColor", "titleColor", "hintColor", "iconBorderColor", "glowColor" }
local legacyBackgrounds = {
    midnight = { 0.045, 0.055, 0.075 }, ocean = { 0.03, 0.12, 0.19 },
    forest = { 0.04, 0.13, 0.09 }, ember = { 0.18, 0.075, 0.035 },
}
addon.defaults, addon.ranges = defaults, ranges

local function CopyColor(color)
    return type(color) == "table" and { color[1], color[2], color[3], color[4] } or color
end

local function ValidColor(color)
    if type(color) ~= "table" then
        return false
    end
    for index = 1, 4 do
        if type(color[index]) ~= "number" or color[index] < 0 or color[index] > 1 then
            return false
        end
    end
    return true
end

function addon.NormalizeOptions(options)
    -- Earlier builds used a single window scale and a handful of preset background colors.
    local legacyColor = legacyBackgrounds[options.background]
    if legacyColor and options.bgColor == nil then
        local opacity = type(options.opacity) == "number" and options.opacity or defaults.bgColor[4]
        options.bgColor = { legacyColor[1], legacyColor[2], legacyColor[3], opacity }
    end
    if type(options.scale) == "number" and options.iconSize == nil then
        options.iconSize = math.floor(defaults.iconSize * options.scale + 0.5)
    end
    options.scale, options.background, options.opacity = nil, nil, nil
    options.backgroundTexture, options.borderTexture = nil, nil

    for key, value in pairs(defaults) do
        if options[key] == nil then
            options[key] = CopyColor(value)
        end
    end
    if options.style ~= "list" and options.style ~= "bar" and options.style ~= "overlay" then
        options.style = "list"
    end
    local validStrata = { LOW = true, MEDIUM = true, HIGH = true, DIALOG = true }
    if not glowStarts[options.glowType] then
        options.glowType = defaults.glowType
    end
    if not validStrata[options.strata] then
        options.strata = defaults.strata
    end
    for key, range in pairs(ranges) do
        local value = type(options[key]) == "number" and options[key] or defaults[key]
        options[key] = math.max(range[1], math.min(range[2], math.floor(value + 0.5)))
    end
    for _, key in ipairs(colorKeys) do
        if not ValidColor(options[key]) then
            options[key] = CopyColor(defaults[key])
        end
    end
    for _, key in ipairs({ "bgTexture", "edgeTexture", "iconEdgeTexture" }) do
        if type(options[key]) ~= "string" then
            options[key] = defaults[key]
        end
    end
    for _, key in ipairs({ "showPopup", "showTitle", "showHint", "showGlow", "glowUseClass" }) do
        options[key] = not not options[key]
    end
    options.locked = nil
    if not anchorFraction[options.anchor] then options.anchor = defaults.anchor end
    -- LibDBIcon keeps its state in this table; older versions stored showMinimap/minimapAngle.
    if type(options.minimap) ~= "table" then
        options.minimap = {
            hide = options.showMinimap == false,
            minimapPos = type(options.minimapAngle) == "number" and options.minimapAngle or 215,
            showInCompartment = true,
        }
    end
    options.minimap.hide = not not options.minimap.hide
    options.showMinimap, options.minimapAngle = nil, nil
    if options.showBorder ~= nil then
        options.showBorder = not not options.showBorder
    end
    if type(options.x) ~= "number" then options.x = defaults.x end
    if type(options.y) ~= "number" then options.y = defaults.y end
end

-- Media names can disappear with a SharedMedia pack, so fall back at draw time and keep the saved choice.
local function FetchMedia(kind, name, fallback)
    local path = LSM:Fetch(kind, name, true) or LSM:Fetch(kind, fallback, true)
    return path ~= "" and path or nil
end

local function CreateView(parent)
    local view = { rows = {} }
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    view.frame = frame
    view.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    view.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    view.hint:SetText(L.Cancel)

    for index = 1, slotCount do
        local row = CreateFrame("Frame", nil, frame)
        local icon = row:CreateTexture(nil, "ARTWORK")
        local border = row:CreateTexture(nil, "OVERLAY")
        border:SetTexture("Interface/Buttons/UI-Quickslot2")
        local number = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        number:SetText(index)
        local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        local edge = CreateFrame("Frame", nil, row, "BackdropTemplate")
        edge:SetFrameLevel(row:GetFrameLevel() + 2)
        view.rows[index] = {
            frame = row, icon = icon, label = label, border = border, number = number, edge = edge,
        }
    end

    -- Starts or stops a LibCustomGlow effect on a row; the signature avoids restarting unchanged animations.
    function view:SetProc(row, glowType, color)
        local signature = glowType and (glowType .. table.concat(color, ","))
        if row.procSignature == signature then
            return
        end
        if row.procType then
            local stop = glowLib and glowStops[row.procType] and glowLib[glowStops[row.procType]]
            if stop then stop(row.frame) end
            row.procType = nil
        end
        row.procSignature = signature
        local start = glowType and glowLib and glowStarts[glowType] and glowLib[glowStarts[glowType]]
        if start then
            if glowType == "proc" then
                start(row.frame, { color = color })
            else
                start(row.frame, color)
            end
            row.procType = glowType
        end
    end

    -- Draws the popup for one family. Overlay passes the native button rectangles in rects.
    function view:Render(options, familyIndex, style, rects, previewGlow)
        local family = families[familyIndex]
        local count = family.count
        local overlay = style == "overlay"
        local list = style == "list"
        if not family.slots then
            return 0, 0
        end
        local glowing = options.showGlow and (overlay or previewGlow)

        local size = options.iconSize
        local showIconBorder = options.showBorder
        if showIconBorder == nil then
            showIconBorder = style == "bar"
        end
        local labelSize = math.max(10, math.min(18, math.floor(size * 0.4)))
        local labelWidth = 0
        for index = 1, slotCount do
            self.rows[index].frame:SetShown(index <= count)
            if not (glowing and index <= count) then
                self:SetProc(self.rows[index], nil)
            end
        end
        local function ApplyGlow()
            if not glowing then
                return
            end
            local color = options.glowColor
            local classColor = options.glowUseClass and _G.RAID_CLASS_COLORS
                and _G.RAID_CLASS_COLORS[select(2, UnitClass("player"))]
            if classColor then
                color = { classColor.r, classColor.g, classColor.b, 1 }
            end
            for index = 1, count do
                self:SetProc(self.rows[index], options.glowType, color)
            end
        end
        for index = 1, count do
            local row, spell = self.rows[index], family.slots[index]
            row.icon:SetTexture(spell.icon or 134400)
            local inset = options.iconZoom / 200
            row.icon:SetTexCoord(inset, 1 - inset, inset, 1 - inset)
            row.icon:SetDesaturated(not spell.known)
            row.label:SetFont(fontPath, labelSize, "")
            row.label:SetWidth(0)
            row.label:SetText(spell.label)
            row.label:SetShown(list)
            if spell.known then
                row.label:SetTextColor(1, 1, 1)
            else
                row.label:SetTextColor(0.58, 0.61, 0.66)
            end
            labelWidth = math.max(labelWidth, row.label:GetStringWidth())
            row.border:SetShown(not overlay and showIconBorder)
            local edgeSize = options.iconBorderSize
            row.edge:ClearAllPoints()
            row.edge:SetPoint("TOPLEFT", row.icon, "TOPLEFT")
            row.edge:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT")
            row.edge:SetBackdrop(edgeSize > 0 and {
                edgeFile = FetchMedia("border", options.iconEdgeTexture, defaults.iconEdgeTexture),
                edgeSize = edgeSize,
            } or nil)
            if edgeSize > 0 then
                row.edge:SetBackdropBorderColor(unpackValues(options.iconBorderColor))
            end
            row.edge:SetShown(edgeSize > 0)
            -- Overlay rows must let clicks fall through to the native buttons.
            row.frame:EnableMouse(not overlay)
            row.frame:SetScript("OnEnter", function(target)
                GameTooltip:SetOwner(target, "ANCHOR_RIGHT")
                GameTooltip:SetText(spell.label)
                GameTooltip:Show()
            end)
            row.frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
            row.frame:ClearAllPoints()
            row.icon:ClearAllPoints()
            row.number:ClearAllPoints()
            row.border:ClearAllPoints()
            row.label:ClearAllPoints()
        end

        local frame = self.frame
        if overlay then
            -- Sample coordinates so the display never anchors to a protected bar.
            frame:SetBackdrop(nil)
            frame:ClearAllPoints()
            frame:SetAllPoints(UIParent)
            self.title:Hide()
            self.hint:Hide()
            for index = 1, count do
                local row, bounds = self.rows[index], rects[index]
                row.frame:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", bounds[1], bounds[2])
                row.frame:SetSize(bounds[3], bounds[4])
                row.icon:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 1, -1)
                row.icon:SetPoint("BOTTOMRIGHT", row.frame, "BOTTOMRIGHT", -1, 1)
                row.number:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", -3, -3)
            end
            ApplyGlow()
            return 0, 0
        end

        local spacing, edge = options.spacing, options.borderSize
        local inset = options.padding + edge
        local backdropInset = math.floor(edge / 4)
        frame:SetBackdrop({
            bgFile = FetchMedia("background", options.bgTexture, defaults.bgTexture),
            edgeFile = edge > 0 and FetchMedia("border", options.edgeTexture, defaults.edgeTexture) or nil,
            edgeSize = edge > 0 and edge or nil,
            tile = true,
            tileSize = 32,
            insets = { left = backdropInset, right = backdropInset, top = backdropInset, bottom = backdropInset },
        })
        frame:SetBackdropColor(unpackValues(options.bgColor))
        frame:SetBackdropBorderColor(unpackValues(options.borderColor))

        local headerHeight, headerWidth = 0, 0
        self.title:SetFont(fontPath, options.titleSize, "")
        self.title:SetTextColor(unpackValues(options.titleColor))
        self.title:SetText(family.title)
        self.title:SetShown(options.showTitle)
        self.hint:SetFont(fontPath, options.hintSize, "")
        self.hint:SetTextColor(unpackValues(options.hintColor))
        self.hint:SetShown(options.showHint)
        if options.showTitle then
            headerHeight = math.ceil(options.titleSize * 1.25)
            headerWidth = self.title:GetStringWidth()
        end
        if options.showHint then
            headerHeight = math.max(headerHeight, math.ceil(options.hintSize * 1.25))
            headerWidth = headerWidth + self.hint:GetStringWidth() + (options.showTitle and 16 or 0)
        end
        local top = inset + headerHeight + (headerHeight > 0 and 6 or 0)
        self.title:ClearAllPoints()
        self.hint:ClearAllPoints()
        self.title:SetPoint("LEFT", frame, "TOPLEFT", inset, -(inset + headerHeight / 2))
        self.hint:SetPoint("RIGHT", frame, "TOPRIGHT", -inset, -(inset + headerHeight / 2))

        local contentWidth, contentHeight
        if list then
            contentWidth = size + 8 + math.max(labelWidth, 80)
            contentHeight = count * size + (count - 1) * spacing
        else
            contentWidth = count * size + (count - 1) * spacing
            contentHeight = size
        end
        local width = 2 * inset + math.max(contentWidth, headerWidth, 24)
        local height = top + contentHeight + inset
        frame:SetSize(width, height)

        local offsetX = list and 0 or math.floor((width - 2 * inset - contentWidth) / 2)
        for index = 1, count do
            local row = self.rows[index]
            local step = (index - 1) * (size + spacing)
            if list then
                row.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -(top + step))
                row.frame:SetSize(width - 2 * inset, size)
                row.label:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
                row.label:SetWidth(width - 2 * inset - size - 8)
            else
                row.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", inset + offsetX + step, -top)
                row.frame:SetSize(size, size)
            end
            row.icon:SetPoint("TOPLEFT", row.frame, "TOPLEFT")
            row.icon:SetSize(size, size)
            row.border:SetPoint("CENTER", row.icon)
            row.border:SetSize(size * 1.55, size * 1.55)
            row.number:SetPoint("TOPRIGHT", row.icon, "TOPRIGHT", -2, -2)
        end
        ApplyGlow()
        return width, height
    end

    return view
end
addon.CreateView = CreateView

local panelView = CreateView(UIParent)
local panel = panelView.frame
panel:SetPoint("CENTER", UIParent, "CENTER", 0, -145)
panel:SetFrameStrata("DIALOG")
panel:SetClampedToScreen(true)
panel:Hide()

-- Position is stored as an anchor point plus an offset from the same point of the screen.
local function ApplyPosition()
    local options = SpellstepsOptions
    panel:ClearAllPoints()
    panel:SetPoint(options.anchor, UIParent, options.anchor, options.x, options.y)
end

-- The window size is only current after a render, and the popup is usually hidden here.
local function PanelSize()
    local options = SpellstepsOptions
    if not panel:IsShown() and options.style ~= "overlay" and families[1].slots and not InCombatLockdown() then
        panelView:Render(options, 1, options.style)
    end
    return panel:GetWidth(), panel:GetHeight()
end

-- Changing the anchor keeps the popup where it is on screen.
function addon.SetAnchor(anchor)
    local options = SpellstepsOptions
    if not anchorFraction[anchor] then
        return
    end
    local width, height = PanelSize()
    local oldX, oldY = anchorFraction[options.anchor][1], anchorFraction[options.anchor][2]
    local newX, newY = anchorFraction[anchor][1], anchorFraction[anchor][2]
    options.x = options.x + (newX - oldX) * (width - UIParent:GetWidth())
    options.y = options.y + (newY - oldY) * (height - UIParent:GetHeight())
    options.anchor = anchor
    addon.Changed()
end

function addon.Nudge(dx, dy)
    SpellstepsOptions.x = SpellstepsOptions.x + dx
    SpellstepsOptions.y = SpellstepsOptions.y + dy
    addon.Changed()
end

function addon.CenterPopup(horizontal, vertical)
    local options = SpellstepsOptions
    local width, height = PanelSize()
    local fx, fy = anchorFraction[options.anchor][1], anchorFraction[options.anchor][2]
    if horizontal then
        options.x = (UIParent:GetWidth() - width) * (0.5 - fx)
    end
    if vertical then
        options.y = (UIParent:GetHeight() - height) * (0.5 - fy)
    end
    addon.Changed()
end

function addon.ResetPosition()
    local options = SpellstepsOptions
    options.anchor, options.x, options.y = defaults.anchor, defaults.x, defaults.y
    addon.Changed()
end

function addon.ResetOptions(keys)
    for _, key in ipairs(keys) do
        SpellstepsOptions[key] = CopyColor(defaults[key])
    end
    addon.Changed()
end

addon.PanelSize = PanelSize

local function OverlayRects(count)
    local rects = {}
    for index = 1, count do
        local native = _G["ActionButton" .. index]
        local left, bottom, width, height
        if native and native:IsVisible() then
            left, bottom, width, height = native:GetRect()
        end
        if not left or not width or width <= 0 or height <= 0 then
            return nil
        end
        local scale = native:GetEffectiveScale() / panel:GetEffectiveScale()
        rects[index] = { left * scale, bottom * scale, width * scale, height * scale }
    end
    return rects
end

function controller:UpdateMenu(familyIndex)
    local options = SpellstepsOptions
    if familyIndex == 0 or not options or not options.showPopup or not families[familyIndex].slots then
        panel:Hide()
        return
    end

    local style = options.style
    local rects
    if style == "overlay" then
        rects = OverlayRects(families[familyIndex].count)
        if not rects then
            style = "bar"
        end
    end
    panel:SetFrameStrata(options.strata)
    panelView:Render(options, familyIndex, style, rects)
    if style ~= "overlay" then
        ApplyPosition()
    end
    panel:Show()
end

-- Notifies the settings window so its preview follows live option changes.
function addon.Changed()
    controller:UpdateMenu(controller:GetAttribute("family"))
    for _, callback in ipairs(addon.refreshCallbacks) do
        callback()
    end
end

controller:SetAttribute("family", 0)
controller:SetAttribute("ResetMenu", [[
    self:SetAttribute("family", 0)
    self:ClearBindings()
    self:CallMethod("UpdateMenu", 0)
]])

local cancel = CreateFrame("Button", "SpellstepsCancel", UIParent, "SecureHandlerClickTemplate")
cancel:RegisterForClicks("AnyUp")
cancel:SetFrameRef("controller", controller)
cancel:SetAttribute("_onclick", [[
    self:GetFrameRef("controller"):RunAttribute("ResetMenu")
]])

local nativeActionBars = {
    "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
    "MultiBarLeftButton", "MultiBarRightButton",
    "MultiBar5Button", "MultiBar6Button", "MultiBar7Button",
}

local function ClearOpenerPressedState(family)
    local openerCommand = "/click " .. families[family].opener .. " LeftButton 0"
    for _, prefix in ipairs(nativeActionBars) do
        for slot = 1, 12 do
            local button = _G[prefix .. slot]
            if button and button.action and button:GetButtonState() == "PUSHED" then
                local actionType, macroID = GetActionInfo(button.action)
                if actionType == "macro" and macroID then
                    local body = GetMacroBody(macroID)
                    local firstLine = body and body:match("^[^\r\n]+")
                    if firstLine == openerCommand then
                        button:SetButtonState("NORMAL")
                    end
                end
            end
        end
    end
end

function controller:ShowFamily(family)
    -- The temporary keybind can consume the native action button's key-up.
    ClearOpenerPressedState(family)
    self:UpdateMenu(family)
end

controller:SetAttribute("OpenMenu", [[
    local family = ...
    self:ClearBindings()
    self:SetAttribute("family", family)
    for slot = 1, self:GetAttribute("count" .. family) do
        self:SetBindingClick(true, tostring(slot), "SpellstepsSlot" .. slot)
    end
    self:SetBindingClick(true, "ESCAPE", "SpellstepsCancel")
    self:CallMethod("ShowFamily", family)
]])

for index, family in ipairs(families) do
    controller:SetAttribute("count" .. index, family.count)
    local opener = CreateFrame("Button", family.opener, UIParent, "SecureHandlerClickTemplate")
    opener:RegisterForClicks("AnyUp")
    opener:SetFrameRef("controller", controller)
    opener:SetAttribute("family", index)
    opener:SetAttribute("_onclick", [[
        if not down then
            self:GetFrameRef("controller"):RunAttribute("OpenMenu", self:GetAttribute("family"))
        end
    ]])
end

local routeClick = [[
    local family = control:GetAttribute("family")
    if not down or family == 0 then
        return false
    end

    local spell = self:GetAttribute("family" .. family)
    self:SetAttribute("spell", spell)
    local item = self:GetAttribute("item" .. family)
    self:SetAttribute("item", item)
    self:SetAttribute("target-slot", self:GetAttribute("weapon" .. family))
    self:SetAttribute("type", spell and "spell" or item and "item" or nil)
    control:RunAttribute("ResetMenu")
]]

for index = 1, slotCount do
    local button = CreateFrame("Button", "SpellstepsSlot" .. index, UIParent, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyDown")
    button:SetAttribute("useOnKeyDown", true)
    button:SetAttribute("slot", index)
    controller:WrapScript(button, "OnClick", routeClick)
    buttons[index] = button
end

RefreshSpells = function()
    if InCombatLockdown() then
        refreshPending = true
        return
    end
    refreshPending = false

    local knownNames = {}
    if class ~= "ROGUE" then
        local bank = Enum.SpellBookSpellBank.Player
        for index = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local line = C_SpellBook.GetSpellBookSkillLineInfo(index)
            if line then
                for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                    local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
                    if item and item.itemType == Enum.SpellBookItemType.Spell and item.name then
                        knownNames[item.name] = true
                    end
                end
            end
        end
    end

    for familyIndex, family in ipairs(families) do
        family.slots = {}
        local settings = SpellstepsSlots[familyIndex] or {}
        for slot = 1, family.count do
            local choice = settings[slot] or {}
            local button = buttons[slot]
            if family.weapon then
                local ranks = family.items[slot]
                local itemID = choice.itemID
                if not itemID then
                    for _, rank in ipairs(ranks) do
                        if C_Item.GetItemCount(rank) > 0 then
                            itemID = rank
                            break
                        end
                    end
                end
                itemID = itemID or ranks[#ranks]
                local known = C_Item.GetItemCount(itemID) > 0
                family.slots[slot] = {
                    icon = choice.iconID or C_Item.GetItemIconByID(itemID),
                    label = C_Item.GetItemNameByID(itemID) or L.Poison,
                    known = known,
                }
                button:SetAttribute("item" .. familyIndex, known and ("item:" .. itemID) or nil)
                button:SetAttribute("weapon" .. familyIndex, family.weapon)
            else
                local spell = C_Spell.GetSpellInfo(choice.spellID or family.spells[slot])
                local name = spell and spell.name
                local known = name and knownNames[name]
                family.slots[slot] = {
                    icon = choice.iconID or (spell and spell.iconID),
                    label = name or L.Unavailable,
                    known = known,
                }
                button:SetAttribute("family" .. familyIndex, known and name or nil)
            end
        end
    end

    controller:UpdateMenu(controller:GetAttribute("family"))
    for _, callback in ipairs(addon.refreshCallbacks) do
        callback()
    end
end

local macroTag = "# Spellsteps"
local function WriteMacro(name, icon, commands, create)
    local index = GetMacroIndexByName(name)
    local body = commands .. "\n" .. macroTag
    if #body > 255 then
        return false
    end
    icon = icon or 134400
    if index > 0 then
        local _, currentIcon, currentBody = GetMacroInfo(index)
        if not currentBody or currentBody:sub(-(#macroTag + 1)) ~= "\n" .. macroTag then
            return false
        end
        if currentIcon == icon and currentBody == body then
            return true
        end
        return not not EditMacro(index, nil, icon, body)
    end
    if not create then
        return true
    end
    local _, count = GetNumMacros()
    if count >= (MAX_CHARACTER_MACROS or 18) then
        return false
    end
    return not not CreateMacro(name, icon, body, true)
end

SyncMacros = function(createOpeners)
    local skipped = 0
    for _, family in ipairs(families) do
        local name = family.name
        local commands = "/click " .. family.opener .. " LeftButton 0"
        if not WriteMacro(name, family.slots[1].icon, commands, createOpeners) then
            skipped = skipped + 1
        end
    end
    if skipped > 0 and createOpeners then
        print("Spellsteps | " .. L.MacrosSkipped:format(skipped))
    elseif createOpeners then
        print("Spellsteps | " .. L.MacrosReady)
    end
end

function addon.GenerateMacros()
    if InCombatLockdown() then
        print("Spellsteps | " .. L.GenerateAfterCombat)
        return
    end
    SyncMacros(true)
end
local GenerateMacros = addon.GenerateMacros

-- A nil value clears the field; a slot without any custom field is removed entirely.
function addon.SetSlot(familyIndex, index, field, value)
    if InCombatLockdown() then
        print("Spellsteps | " .. L.ChangeSlots)
        return false
    end
    SpellstepsSlots[familyIndex] = SpellstepsSlots[familyIndex] or {}
    local slot = SpellstepsSlots[familyIndex][index] or {}
    slot[field] = value
    SpellstepsSlots[familyIndex][index] = next(slot) ~= nil and slot or nil
    RefreshSpells()
    SyncMacros(false)
    return true
end

function addon.ResetSlot(familyIndex, index)
    if InCombatLockdown() then
        print("Spellsteps | " .. L.ChangeSlots)
        return false
    end
    if SpellstepsSlots[familyIndex] then
        SpellstepsSlots[familyIndex][index] = nil
    end
    RefreshSpells()
    SyncMacros(false)
    return true
end

function addon.AcceptCursor(familyIndex, index)
    local cursorType, itemID, _, spellID, baseSpellID = GetCursorInfo()
    local definition = families[familyIndex]
    local field, id
    if definition.weapon and cursorType == "item" then
        for _, ranks in ipairs(definition.items) do
            for _, poisonID in ipairs(ranks) do
                if poisonID == itemID then
                    field, id = "itemID", itemID
                end
            end
        end
    elseif not definition.weapon and cursorType == "spell" then
        field, id = "spellID", baseSpellID or spellID
    end
    if not id then
        return false
    end
    if not addon.SetSlot(familyIndex, index, field, id) then
        return false
    end
    ClearCursor()
    return true
end

SLASH_SPELLSTEPS1 = "/spellsteps"
SlashCmdList.SPELLSTEPS = function(input)
    local command = input:match("^%s*(.-)%s*$"):lower()
    if command == "" then
        addon.OpenConfig()
        return
    end
    local family, index, iconID = command:match("^icon%s+(%d+)%s+(%d+)%s+(%d+)$")
    if command ~= "macros" and not family then
        print("Spellsteps | " .. L.MacroHelp)
        print("Spellsteps | " .. L.IconHelp)
        return
    end
    if InCombatLockdown() then
        print("Spellsteps | " .. L.ChangeSettings)
        return
    end

    if family then
        family, index, iconID = tonumber(family), tonumber(index), tonumber(iconID)
        if not families[family] or index < 1 or index > families[family].count then
            print("Spellsteps | " .. L.InvalidSlot)
            return
        end
        addon.SetSlot(family, index, "iconID", iconID ~= 0 and iconID or nil)
        print("Spellsteps | " .. L.IconUpdated)
    else
        GenerateMacros()
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("SPELLS_CHANGED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
if class == "ROGUE" then
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        SpellstepsSlots = SpellstepsSlots or {}
        SpellstepsOptions = SpellstepsOptions or {}
        addon.NormalizeOptions(SpellstepsOptions)
        addon.SetupMinimap()
        RefreshSpells()
        SyncMacros(false)
    elseif SpellstepsSlots and (event ~= "PLAYER_REGEN_ENABLED" or refreshPending) then
        RefreshSpells()
        if not refreshPending then
            SyncMacros(false)
        end
    end
end)
