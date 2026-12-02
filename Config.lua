local _, addon = ...
local families = addon.families
if not families then
    return
end

local L = addon.L
local LSM = LibStub("LibSharedMedia-3.0")
local ldb = LibStub("LibDataBroker-1.1")
local dbIcon = LibStub("LibDBIcon-1.0")
local WHITE = "Interface/Buttons/WHITE8X8"
local unpackValues = table.unpack or unpack

local PANEL = { 0.07, 0.08, 0.10, 0.98 }
local FIELD = { 0.12, 0.14, 0.18, 1 }
local EDGE = { 0.28, 0.32, 0.40, 1 }
local ACCENT = { 0.20, 0.45, 0.78, 1 }
local GOLD = { 1, 0.82, 0, 1 }

local refreshers = {}
local refreshing = false
local slotFamily = 1
local Refresh

local function Skin(frame, color, edge)
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    frame:SetBackdropColor(unpackValues(color))
    frame:SetBackdropBorderColor(unpackValues(edge or EDGE))
end

local function Track(callback)
    refreshers[#refreshers + 1] = callback
end

local function Text(parent, text, x, y, template, color, point)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    fs:SetPoint(point or "TOPLEFT", parent, point or "TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    if color then
        fs:SetTextColor(unpackValues(color))
    end
    fs:SetText(text)
    return fs
end

local function SetMouse(widget, enabled)
    widget:EnableMouse(enabled)
    for _, child in ipairs({ widget:GetChildren() }) do
        SetMouse(child, enabled)
    end
end

-- Mouse input is per frame, so child controls must be switched too.
local function SetDisabled(widget, disabled)
    widget:SetAlpha(disabled and 0.4 or 1)
    SetMouse(widget, not disabled)
end

local function Button(parent, text, width, height, onClick)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height or 24)
    Skin(button, FIELD)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.label:SetPoint("CENTER")
    button.label:SetText(text)
    button.label:SetWidth(width - 8)
    button.label:SetWordWrap(false)
    button:SetScript("OnEnter", function(self)
        if not self.selected then
            self:SetBackdropColor(0.2, 0.23, 0.3, 1)
        end
    end)
    button:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpackValues(self.selected and ACCENT or FIELD))
    end)
    button:SetScript("OnClick", onClick)
    function button:SetSelected(selected)
        self.selected = selected
        self:SetBackdropColor(unpackValues(selected and ACCENT or FIELD))
    end
    return button
end

local function Check(parent, label, x, y, get, set)
    local box = CreateFrame("Button", nil, parent, "BackdropTemplate")
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    box:SetSize(20, 20)
    Skin(box, FIELD)
    local mark = box:CreateTexture(nil, "OVERLAY")
    mark:SetColorTexture(unpackValues(ACCENT))
    mark:SetPoint("TOPLEFT", 4, -4)
    mark:SetPoint("BOTTOMRIGHT", -4, 4)
    local text = Text(box, label, 28, -3, "GameFontHighlight")
    box:SetHitRectInsets(0, -(text:GetStringWidth() + 32), 0, 0)
    box:SetScript("OnClick", function()
        set(not get(SpellstepsOptions))
        addon.Changed()
    end)
    Track(function(options)
        mark:SetShown(not not get(options))
    end)
    return box
end

local function Slider(parent, key, label, y, width)
    local range = addon.ranges[key]
    width = width or 420
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    frame:SetSize(width, 36)
    Text(frame, label, 0, 0, "GameFontHighlight")
    local value = CreateFrame("EditBox", nil, frame, "BackdropTemplate")
    value:SetSize(54, 18)
    value:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 2)
    Skin(value, FIELD)
    value:SetAutoFocus(false)
    value:SetMaxLetters(6)
    value:SetFontObject("GameFontNormal")
    value:SetJustifyH("CENTER")
    value:SetTextInsets(4, 4, 0, 0)

    local slider = CreateFrame("Slider", nil, frame)
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -20)
    slider:SetSize(width, 14)
    slider:SetMinMaxValues(range[1], range[2])
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(unpackValues(FIELD))
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(4)
    slider:SetThumbTexture(WHITE)
    local thumb = slider:GetThumbTexture()
    thumb:SetSize(10, 14)
    thumb:SetVertexColor(unpackValues(ACCENT))
    slider:SetScript("OnValueChanged", function(_, newValue)
        newValue = math.floor(newValue + 0.5)
        value:SetText(newValue)
        if not refreshing and SpellstepsOptions[key] ~= newValue then
            SpellstepsOptions[key] = newValue
            addon.Changed()
        end
    end)
    -- Typed values are clamped to the slider range; invalid text reverts to the current value.
    local function Commit()
        local typed = tonumber(value:GetText())
        if typed then
            slider:SetValue(math.max(range[1], math.min(range[2], math.floor(typed + 0.5))))
        end
        value:SetText(SpellstepsOptions[key])
    end
    value:SetScript("OnEnterPressed", function(self)
        Commit()
        self:ClearFocus()
    end)
    value:SetScript("OnEditFocusLost", Commit)
    value:SetScript("OnEscapePressed", function(self)
        self:SetText(SpellstepsOptions[key])
        self:ClearFocus()
    end)
    Track(function(options)
        slider:SetValue(options[key])
        value:SetText(options[key])
    end)
    return frame
end

local function Choice(parent, key, label, choices, y, width)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    frame:SetSize(420, 46)
    Text(frame, label, 0, 0, "GameFontHighlight")
    local buttons = {}
    for index, choice in ipairs(choices) do
        local button = Button(frame, choice.label, width, 24, function()
            SpellstepsOptions[key] = choice.value
            addon.Changed()
        end)
        button:SetPoint("TOPLEFT", frame, "TOPLEFT", (index - 1) * (width + 6), -18)
        buttons[choice.value] = button
    end
    Track(function(options)
        for value, button in pairs(buttons) do
            button:SetSelected(value == options[key])
        end
    end)
    return frame
end

local function Swatch(parent, key, label, y)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    frame:SetSize(420, 24)
    Text(frame, label, 0, -4, "GameFontHighlight")
    local swatch = CreateFrame("Button", nil, frame, "BackdropTemplate")
    swatch:SetSize(56, 22)
    swatch:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    Skin(swatch, { 1, 1, 1, 1 })
    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    swatch:SetScript("OnClick", function()
        local color = SpellstepsOptions[key]
        local original = { color[1], color[2], color[3], color[4] }
        local function apply()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            SpellstepsOptions[key] = { r, g, b, ColorPickerFrame:GetColorAlpha() }
            addon.Changed()
        end
        ColorPickerFrame:SetupColorPickerAndShow({
            r = original[1], g = original[2], b = original[3], opacity = original[4],
            hasOpacity = true, swatchFunc = apply, opacityFunc = apply,
            cancelFunc = function()
                SpellstepsOptions[key] = original
                addon.Changed()
            end,
        })
    end)
    Track(function(options)
        local color = options[key]
        fill:SetColorTexture(color[1], color[2], color[3], math.max(color[4], 0.25))
    end)
    return frame
end

-- One shared dropdown lists every LibSharedMedia entry of the requested kind.
local picker = CreateFrame("Frame", "SpellstepsMediaPicker", UIParent, "BackdropTemplate")
local catcher = CreateFrame("Button", nil, UIParent)
local pickerRows = {}
local ROW = 24
do
    picker:SetSize(280, 264)
    picker:SetFrameStrata("FULLSCREEN_DIALOG")
    picker:SetFrameLevel(20)
    Skin(picker, PANEL)
    picker:Hide()
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:SetFrameLevel(10)
    catcher:Hide()
    catcher:SetScript("OnClick", function()
        picker:Hide()
    end)
    picker:SetScript("OnShow", function() catcher:Show() end)
    picker:SetScript("OnHide", function() catcher:Hide() end)

    picker.scroll = CreateFrame("ScrollFrame", nil, picker)
    picker.scroll:SetPoint("TOPLEFT", 4, -4)
    picker.scroll:SetPoint("BOTTOMRIGHT", -4, 4)
    picker.content = CreateFrame("Frame", nil, picker.scroll)
    picker.content:SetSize(272, 10)
    picker.scroll:SetScrollChild(picker.content)
    picker.scroll:EnableMouseWheel(true)
    picker.scroll:SetScript("OnMouseWheel", function(self, delta)
        local limit = math.max(0, picker.content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(limit, self:GetVerticalScroll() - delta * ROW * 2)))
    end)
end

local function PickerRow(index)
    local row = pickerRows[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, picker.content)
    row:SetSize(272, ROW)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW)
    row.highlight = row:CreateTexture(nil, "BACKGROUND")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(unpackValues(ACCENT))
    row:SetHighlightTexture(WHITE)
    row:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.12)
    row.preview = CreateFrame("Frame", nil, row, "BackdropTemplate")
    row.preview:SetSize(64, ROW - 6)
    row.preview:SetPoint("LEFT", 6, 0)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetPoint("LEFT", row.preview, "RIGHT", 8, 0)
    row.name:SetPoint("RIGHT", -6, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    pickerRows[index] = row
    return row
end

local function OpenPicker(anchor, kind, key)
    if picker:IsShown() and picker.owner == anchor then
        picker:Hide()
        return
    end
    picker.owner = anchor
    local names = LSM:List(kind)
    local selected = SpellstepsOptions[key]
    local selectedIndex = 1
    for index, name in ipairs(names) do
        local row = PickerRow(index)
        local path = LSM:Fetch(kind, name, true)
        if kind == "background" then
            row.preview:SetBackdrop({ bgFile = path, edgeFile = WHITE, edgeSize = 1 })
            row.preview:SetBackdropBorderColor(unpackValues(EDGE))
        else
            row.preview:SetBackdrop({ edgeFile = path, edgeSize = 6 })
            row.preview:SetBackdropBorderColor(1, 1, 1, 1)
        end
        row.name:SetText(name)
        row.highlight:SetShown(name == selected)
        if name == selected then
            selectedIndex = index
        end
        row:SetScript("OnClick", function()
            SpellstepsOptions[key] = name
            picker:Hide()
            addon.Changed()
        end)
        row:Show()
    end
    for index = #names + 1, #pickerRows do
        pickerRows[index]:Hide()
    end
    picker.content:SetHeight(math.max(1, #names * ROW))
    picker.scroll:SetVerticalScroll(math.max(0, (selectedIndex - 3) * ROW))
    picker:ClearAllPoints()
    picker:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    picker:Show()
end

local function Picker(parent, key, kind, label, y)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    frame:SetSize(420, 46)
    Text(frame, label, 0, 0, "GameFontHighlight")
    local button = Button(frame, "", 280, 24, function(self)
        OpenPicker(self, kind, key)
    end)
    button:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -18)
    button.label:SetJustifyH("LEFT")
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", 8, 0)
    button.label:SetWidth(240)
    local arrow = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetText("v")
    Track(function(options)
        button.label:SetText(options[key])
    end)
    return frame
end

-- Window shell
local window = CreateFrame("Frame", "SpellstepsConfig", UIParent, "BackdropTemplate")
window:SetSize(780, 560)
window:SetPoint("CENTER")
window:SetFrameStrata("HIGH")
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)
Skin(window, PANEL)
window:Hide()
tinsert(UISpecialFrames, "SpellstepsConfig")

local titleBar = Text(window, "Spellsteps", 16, -14, "GameFontNormalLarge", GOLD)
titleBar:SetFont(addon.fontPath, 18, "")
local closeX = Button(window, "X", 24, 24, function() window:Hide() end)
closeX:SetPoint("TOPRIGHT", -10, -10)

local tabs, tabFrames = {}, {}
local tabDefinitions = {
    { key = "layout", label = L.Layout },
    { key = "position", label = L.Position },
    { key = "appearance", label = L.Appearance },
    { key = "header", label = L.HeaderTab },
    { key = "slots", label = L.Slots },
}

local function SelectTab(key)
    for _, definition in ipairs(tabDefinitions) do
        tabFrames[definition.key]:SetShown(definition.key == key)
        tabs[definition.key]:SetSelected(definition.key == key)
    end
end

for index, definition in ipairs(tabDefinitions) do
    local button = Button(window, definition.label, 86, 26, function()
        SelectTab(definition.key)
    end)
    button:SetPoint("TOPLEFT", window, "TOPLEFT", 16 + (index - 1) * 90, -48)
    tabs[definition.key] = button
    local frame = CreateFrame("Frame", nil, window)
    frame:SetPoint("TOPLEFT", window, "TOPLEFT", 16, -92)
    frame:SetSize(440, 400)
    tabFrames[definition.key] = frame
end

local divider = window:CreateTexture(nil, "ARTWORK")
divider:SetColorTexture(unpackValues(EDGE))
divider:SetPoint("TOPLEFT", window, "TOPLEFT", 468, -48)
divider:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 468, 56)
divider:SetWidth(1)

-- Layout tab
do
    local tab = tabFrames.layout
    Choice(tab, "style", L.AbilityPopup, {
        { value = "list", label = L.List },
        { value = "bar", label = L.ActionBar },
        { value = "overlay", label = L.Overlay },
    }, 0, 136)
    Check(tab, L.ShowPopup, 0, -54,
        function(options) return options.showPopup end,
        function(value) SpellstepsOptions.showPopup = value end)
    local note = Text(tab, L.OverlayNote, 0, -194, "GameFontHighlightSmall", { 0.7, 0.72, 0.76, 1 })
    Choice(tab, "strata", L.Layer, {
        { value = "LOW", label = L.LayerLow },
        { value = "MEDIUM", label = L.LayerMedium },
        { value = "HIGH", label = L.LayerHigh },
        { value = "DIALOG", label = L.LayerDialog },
    }, -88, 100)
    note:SetWidth(420)
    Check(tab, L.ShowMinimap, 0, -240,
        function(options) return not options.minimap.hide end,
        function(value) SpellstepsOptions.minimap.hide = not value end)
    local compartment = Check(tab, L.ShowAddonsMenu, 0, -270,
        function(options) return options.minimap.showInCompartment end,
        function(value)
            if value then
                dbIcon:AddButtonToCompartment("Spellsteps")
            else
                dbIcon:RemoveButtonFromCompartment("Spellsteps")
            end
            SpellstepsOptions.minimap.showInCompartment = value or nil
        end)
    SetDisabled(compartment, not dbIcon:IsButtonCompartmentAvailable())
    Track(function(options)
        note:SetShown(options.style == "overlay")
    end)
end

-- Position tab: anchor, offsets, nudging and sizing.
do
    local tab = tabFrames.position
    Text(tab, L.Anchor, 0, 0, "GameFontHighlight")
    local anchorButtons = {}
    for index, anchor in ipairs(addon.anchors) do
        local column, row = (index - 1) % 3, math.floor((index - 1) / 3)
        local button = Button(tab, "", 30, 26, function()
            addon.SetAnchor(anchor)
        end)
        button:SetPoint("TOPLEFT", tab, "TOPLEFT", column * 34, -22 - row * 30)
        anchorButtons[anchor] = button
    end
    Track(function(options)
        for anchor, button in pairs(anchorButtons) do
            button:SetSelected(anchor == options.anchor)
        end
    end)

    Text(tab, L.Nudge, 200, 0, "GameFontHighlight")
    local function Nudge(label, x, y, dx, dy)
        local button = Button(tab, label, 30, 26, function()
            local step = IsShiftKeyDown() and 10 or 1
            addon.Nudge(dx * step, dy * step)
        end)
        button:SetPoint("TOPLEFT", tab, "TOPLEFT", x, y)
        return button
    end
    local nudges = {
        Nudge("^", 234, -22, 0, 1),
        Nudge("<", 200, -52, -1, 0),
        Nudge(">", 268, -52, 1, 0),
        Nudge("v", 234, -82, 0, -1),
    }
    local hint = Text(tab, L.NudgeHint, 310, -22, "GameFontHighlightSmall", { 0.7, 0.72, 0.76, 1 })
    hint:SetWidth(130)
    hint:SetWordWrap(true)
    local overlayNote = Text(tab, L.NotInOverlay, 310, -22, "GameFontHighlightSmall", { 0.7, 0.72, 0.76, 1 })
    overlayNote:SetWidth(130)
    overlayNote:Hide()
    local centerH = Button(tab, L.CenterHorizontally, 140, 24, function() addon.CenterPopup(true, false) end)
    centerH:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, -122)
    local centerV = Button(tab, L.CenterVertically, 140, 24, function() addon.CenterPopup(false, true) end)
    centerV:SetPoint("TOPLEFT", tab, "TOPLEFT", 150, -122)
    local reset = Button(tab, L.ResetPosition, 140, 24, addon.ResetPosition)
    reset:SetPoint("TOPLEFT", tab, "TOPLEFT", 300, -122)

    local sizing = {
        Slider(tab, "x", L.OffsetX, -162),
        Slider(tab, "y", L.OffsetY, -204),
        Slider(tab, "iconSize", L.IconSize, -256),
        Slider(tab, "spacing", L.Spacing, -298),
        Slider(tab, "padding", L.Padding, -340),
    }
    local positioning = { centerH, centerV, reset }
    Track(function(options)
        local overlay = options.style == "overlay"
        hint:SetShown(not overlay)
        overlayNote:SetShown(overlay)
        for _, widget in ipairs(sizing) do
            SetDisabled(widget, overlay)
        end
        for _, widget in ipairs(positioning) do
            SetDisabled(widget, overlay)
        end
        for _, widget in ipairs(nudges) do
            SetDisabled(widget, overlay)
        end
        for _, button in pairs(anchorButtons) do
            SetDisabled(button, overlay)
        end
    end)

    -- Arrow keys nudge only while the tab is visible; every other key passes through.
    tab:EnableKeyboard(true)
    tab:SetScript("OnKeyDown", function(self, key)
        local dx, dy = 0, 0
        if key == "LEFT" then dx = -1
        elseif key == "RIGHT" then dx = 1
        elseif key == "UP" then dy = 1
        elseif key == "DOWN" then dy = -1 end
        if dx == 0 and dy == 0 then
            self:SetPropagateKeyboardInput(true)
            return
        end
        self:SetPropagateKeyboardInput(false)
        local step = IsShiftKeyDown() and 10 or 1
        addon.Nudge(dx * step, dy * step)
    end)
end

-- Appearance tab: window, icon and glow sections in one scrolling column.
do
    local scroll = CreateFrame("ScrollFrame", nil, tabFrames.appearance)
    scroll:SetAllPoints()
    local tab = CreateFrame("Frame", nil, scroll)
    local contentHeight = 712
    tab:SetSize(420, contentHeight)
    scroll:SetScrollChild(tab)
    scroll:EnableMouseWheel(true)

    local track = scroll:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(unpackValues(FIELD))
    track:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 0, 0)
    track:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 0, 0)
    track:SetWidth(4)
    local thumb = scroll:CreateTexture(nil, "ARTWORK")
    thumb:SetColorTexture(unpackValues(ACCENT))
    thumb:SetWidth(4)
    local function UpdateThumb()
        local viewHeight = scroll:GetHeight()
        local limit = math.max(1, contentHeight - viewHeight)
        local size = math.max(24, viewHeight * viewHeight / contentHeight)
        thumb:SetHeight(size)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 0, -(viewHeight - size) * scroll:GetVerticalScroll() / limit)
    end
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local limit = math.max(0, contentHeight - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(limit, self:GetVerticalScroll() - delta * 40)))
        UpdateThumb()
    end)
    scroll:SetScript("OnShow", function(self)
        self:SetVerticalScroll(0)
        UpdateThumb()
    end)

    -- A section header with its own reset button and an optional dim hint explaining why controls are inactive.
    local function Section(title, y, keys, hint)
        local header = CreateFrame("Frame", nil, tab)
        header:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, y)
        header:SetSize(420, 24)
        local label = Text(header, title, 0, -2, "GameFontNormal", GOLD)
        local note = Text(header, hint, label:GetStringWidth() + 12, -4, "GameFontHighlightSmall",
            { 0.7, 0.72, 0.76, 1 })
        note:Hide()
        local reset = Button(header, L.Reset, 64, 20, function()
            addon.ResetOptions(keys)
        end)
        reset:SetPoint("TOPRIGHT", header, "TOPRIGHT", 0, 0)
        local rule = header:CreateTexture(nil, "ARTWORK")
        rule:SetColorTexture(unpackValues(EDGE))
        rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
        rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
        rule:SetHeight(1)
        return note
    end

    local windowNote = Section(L.SectionWindow, 0,
        { "bgTexture", "bgColor", "edgeTexture", "borderColor", "borderSize" }, L.NotInOverlay)
    local windowControls = {
        Picker(tab, "bgTexture", "background", L.BackgroundTexture, -32),
        Swatch(tab, "bgColor", L.BackgroundColor, -84),
        Picker(tab, "edgeTexture", "border", L.BorderTexture, -128),
        Swatch(tab, "borderColor", L.BorderColor, -180),
        Slider(tab, "borderSize", L.BorderSize, -224),
    }

    Section(L.IconsTab, -276,
        { "showBorder", "iconZoom", "iconEdgeTexture", "iconBorderColor", "iconBorderSize" }, "")
    local frameCheck = Check(tab, L.IconFrame, 0, -308,
        function(options)
            if options.showBorder == nil then
                return options.style == "bar"
            end
            return options.showBorder
        end,
        function(value) SpellstepsOptions.showBorder = value end)
    local frameNote = Text(tab, L.NotInOverlay, 240, -311, "GameFontHighlightSmall", { 0.7, 0.72, 0.76, 1 })
    Slider(tab, "iconZoom", L.IconZoom, -342)
    Picker(tab, "iconEdgeTexture", "border", L.IconBorderTexture, -386)
    Swatch(tab, "iconBorderColor", L.IconBorderColor, -438)
    Slider(tab, "iconBorderSize", L.IconBorderSize, -482)

    local glowNote = Section(L.SectionGlow, -534,
        { "showGlow", "glowType", "glowUseClass", "glowColor" }, L.OverlayOnly)
    Check(tab, L.ShowGlow, 0, -566,
        function(options) return options.showGlow end,
        function(value) SpellstepsOptions.showGlow = value end)
    Choice(tab, "glowType", L.GlowType, {
        { value = "proc", label = L.GlowProc },
        { value = "button", label = L.GlowButton },
        { value = "pixel", label = L.GlowPixel },
        { value = "autocast", label = L.GlowAutocast },
    }, -596, 100)
    Check(tab, L.GlowClassColor, 0, -648,
        function(options) return options.glowUseClass end,
        function(value) SpellstepsOptions.glowUseClass = value end)
    local glowColor = Swatch(tab, "glowColor", L.GlowColor, -678)

    Track(function(options)
        local overlay = options.style == "overlay"
        for _, control in ipairs(windowControls) do
            SetDisabled(control, overlay)
        end
        windowNote:SetShown(overlay)
        SetDisabled(frameCheck, overlay)
        frameNote:SetShown(overlay)
        glowNote:SetShown(not overlay)
        SetDisabled(glowColor, options.glowUseClass)
    end)
end

-- Header tab
do
    local tab = tabFrames.header
    local controls = {
        Check(tab, L.ShowTitle, 0, 0,
            function(options) return options.showTitle end,
            function(value) SpellstepsOptions.showTitle = value end),
        Slider(tab, "titleSize", L.TitleSize, -34),
        Swatch(tab, "titleColor", L.TitleColor, -80),
        Check(tab, L.ShowHint, 0, -136,
            function(options) return options.showHint end,
            function(value) SpellstepsOptions.showHint = value end),
        Slider(tab, "hintSize", L.HintSize, -170),
        Swatch(tab, "hintColor", L.HintColor, -216),
    }
    local overlayNote = Text(tab, L.NotInOverlay, 0, -262, "GameFontHighlightSmall", { 0.7, 0.72, 0.76, 1 })
    overlayNote:Hide()
    Track(function(options)
        overlayNote:SetShown(options.style == "overlay")
        for _, control in ipairs(controls) do
            SetDisabled(control, options.style == "overlay")
        end
    end)
end

-- Slots tab
local slotRows = {}
local slotHint
do
    local tab = tabFrames.slots
    slotHint = Text(tab, "", 0, 0, "GameFontHighlightSmall", { 0.7, 0.72, 0.76, 1 })
    slotHint:SetWidth(430)
    slotHint:SetHeight(34)
    slotHint:SetJustifyV("TOP")
    Text(tab, L.IconID, 262, -42, "GameFontNormalSmall", GOLD)
    for index = 1, addon.slotCount do
        local row = CreateFrame("Frame", nil, tab)
        row:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, -60 - (index - 1) * 44)
        row:SetSize(440, 40)

        local icon = CreateFrame("Button", nil, row, "BackdropTemplate")
        icon:SetSize(38, 38)
        icon:SetPoint("LEFT")
        Skin(icon, FIELD)
        icon.texture = icon:CreateTexture(nil, "ARTWORK")
        icon.texture:SetPoint("TOPLEFT", 1, -1)
        icon.texture:SetPoint("BOTTOMRIGHT", -1, 1)
        icon.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon:SetHighlightTexture(WHITE)
        icon:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.2)
        local function Accept()
            if GetCursorInfo() then
                addon.AcceptCursor(slotFamily, index)
            end
        end
        icon:SetScript("OnReceiveDrag", Accept)
        icon:SetScript("OnClick", Accept)

        row.name = Text(row, "", 48, 0, "GameFontHighlight")
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", icon, "RIGHT", 10, 0)
        row.name:SetWidth(190)
        row.name:SetWordWrap(false)

        local box = CreateFrame("EditBox", nil, row, "BackdropTemplate")
        box:SetSize(84, 24)
        box:SetPoint("LEFT", row, "LEFT", 262, 0)
        Skin(box, FIELD)
        box:SetAutoFocus(false)
        box:SetNumeric(true)
        box:SetMaxLetters(9)
        box:SetFontObject("GameFontHighlightSmall")
        box:SetTextInsets(6, 6, 0, 0)
        box:SetScript("OnEnterPressed", function(self)
            local value = tonumber(self:GetText())
            self:ClearFocus()
            addon.SetSlot(slotFamily, index, "iconID", value and value > 0 and value or nil)
            Refresh()
        end)
        box:SetScript("OnEscapePressed", function(self)
            self:ClearFocus()
            Refresh()
        end)
        row.box = box

        local reset = Button(row, L.Reset, 80, 24, function()
            addon.ResetSlot(slotFamily, index)
            Refresh()
        end)
        reset:SetPoint("LEFT", row, "LEFT", 356, 0)

        row.icon = icon
        slotRows[index] = row
    end
    Track(function()
        local family = families[slotFamily]
        slotHint:SetText(family.weapon and L.SlotsHintPoison or L.SlotsHint)
        local saved = SpellstepsSlots and SpellstepsSlots[slotFamily] or {}
        for index, row in ipairs(slotRows) do
            local spell = family.slots and family.slots[index]
            row:SetShown(index <= family.count and spell ~= nil)
            if spell then
                row.icon.texture:SetTexture(spell.icon or 134400)
                row.icon.texture:SetDesaturated(not spell.known)
                row.name:SetText(spell.label)
                row.name:SetTextColor(spell.known and 1 or 0.58, spell.known and 1 or 0.61, spell.known and 1 or 0.66)
                local custom = saved[index] and saved[index].iconID
                row.box:SetText(custom and tostring(custom) or "")
            end
        end
    end)
end

-- Live preview
local previewTitle = Text(window, L.PreviewTitle, 488, -52, "GameFontNormal", GOLD)
local familyButtons = {}
for index, family in ipairs(families) do
    local button = Button(window, family.label, 134, 24, function()
        slotFamily = index
        Refresh()
    end)
    button:SetPoint("TOPLEFT", window, "TOPLEFT", 488 + ((index - 1) % 2) * 140, -74 - math.floor((index - 1) / 2) * 28)
    familyButtons[index] = button
end

local previewTop = -74 - math.ceil(#families / 2) * 28 - 6
local previewBox = CreateFrame("Frame", nil, window, "BackdropTemplate")
previewBox:SetPoint("TOPLEFT", window, "TOPLEFT", 488, previewTop)
previewBox:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -16, 62)
Skin(previewBox, { 0.16, 0.18, 0.22, 1 })
previewBox:SetClipsChildren(true)
local preview = addon.CreateView(previewBox)
preview.frame:SetPoint("CENTER", previewBox, "CENTER")

local function RenderPreview()
    local options = SpellstepsOptions
    local family = families[slotFamily]
    if not options or not family.slots then
        preview.frame:Hide()
        return
    end
    local style = options.style == "overlay" and "bar" or options.style
    preview.frame:SetScale(1)
    local width, height = preview:Render(options, slotFamily, style, nil, true)
    local availableWidth, availableHeight = previewBox:GetWidth() - 20, previewBox:GetHeight() - 20
    if width > 0 and height > 0 then
        preview.frame:SetScale(math.min(1, availableWidth / width, availableHeight / height))
    end
    preview.frame:Show()
end

Track(function()
    for index, button in ipairs(familyButtons) do
        button:SetSelected(index == slotFamily)
    end
end)

Refresh = function()
    if not SpellstepsOptions then
        return
    end
    refreshing = true
    for _, callback in ipairs(refreshers) do
        callback(SpellstepsOptions)
    end
    refreshing = false
    RenderPreview()
end

-- Footer
local generate = Button(window, L.GenerateMacros, 200, 28, function()
    addon.GenerateMacros()
end)
generate:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 16, 16)
local close = Button(window, L.Close, 100, 28, function() window:Hide() end)
close:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -16, 16)

window:SetScript("OnShow", function()
    Refresh()
end)
window:SetScript("OnHide", function()
    picker:Hide()
end)

addon.refreshCallbacks[#addon.refreshCallbacks + 1] = function()
    if window:IsShown() then
        Refresh()
    end
end

SelectTab("layout")

function addon.OpenConfig()
    if window:IsShown() then
        window:Hide()
    else
        window:Show()
    end
end

local canvas = CreateFrame("Frame")
Text(canvas, "Spellsteps", 16, -16, "GameFontNormalLarge", GOLD)
local open = Button(canvas, L.OpenSettings, 220, 28, function()
    if SettingsPanel and SettingsPanel:IsShown() then
        HideUIPanel(SettingsPanel)
    end
    window:Show()
end)
open:SetPoint("TOPLEFT", canvas, "TOPLEFT", 16, -48)
local category = Settings.RegisterCanvasLayoutCategory(canvas, "Spellsteps")
Settings.RegisterAddOnCategory(category)

-- Minimap button: a LibDataBroker launcher shown through LibDBIcon, like other addons.
local ICON = "Interface\\AddOns\\SpellSteps\\Media\\Icon"

local launcher = ldb:NewDataObject("Spellsteps", {
    type = "launcher",
    text = "Spellsteps",
    icon = ICON,
    OnClick = function()
        addon.OpenConfig()
    end,
    OnTooltipShow = function(tooltip)
        tooltip:AddLine("Spellsteps")
        tooltip:AddLine(L.MinimapHint, 1, 1, 1)
    end,
})

local function UpdateMinimapButton()
    if not SpellstepsOptions or not dbIcon:IsRegistered("Spellsteps") then
        return
    end
    if SpellstepsOptions.minimap.hide then
        dbIcon:Hide("Spellsteps")
    else
        dbIcon:Show("Spellsteps")
    end
end

function addon.SetupMinimap()
    if not dbIcon:IsRegistered("Spellsteps") then
        dbIcon:Register("Spellsteps", launcher, SpellstepsOptions.minimap)
    end
    UpdateMinimapButton()
end

addon.refreshCallbacks[#addon.refreshCallbacks + 1] = UpdateMinimapButton
