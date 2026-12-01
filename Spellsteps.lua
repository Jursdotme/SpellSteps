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
local display = {}
local refreshPending
local RefreshSpells
local SyncMacros
local previewFamily

local backgroundTextures = {
    flat = "Interface/Buttons/WHITE8X8",
    tooltip = "Interface/Tooltips/UI-Tooltip-Background",
    dialog = "Interface/DialogFrame/UI-DialogBox-Background",
}

local borderTextures = {
    simple = { file = "Interface/Buttons/WHITE8X8", edgeSize = 1 },
    tooltip = {
        file = "Interface/Tooltips/UI-Tooltip-Border",
        edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    },
    dialog = {
        file = "Interface/DialogFrame/UI-DialogBox-Border",
        edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    },
}

local function PopupBackdrop(backgroundKey, borderKey)
    local border = borderTextures[borderKey] or borderTextures.simple
    return {
        bgFile = backgroundTextures[backgroundKey] or backgroundTextures.flat,
        edgeFile = border.file,
        edgeSize = border.edgeSize,
        insets = border.insets,
    }
end

local backgrounds = {
    midnight = { 0.045, 0.055, 0.075 },
    ocean = { 0.03, 0.12, 0.19 },
    forest = { 0.04, 0.13, 0.09 },
    ember = { 0.18, 0.075, 0.035 },
}
local backgroundNames = { "midnight", "ocean", "forest", "ember" }

local strata = {
    { key = "LOW", label = L.LayerLow },
    { key = "MEDIUM", label = L.LayerMedium },
    { key = "HIGH", label = L.LayerHigh },
    { key = "DIALOG", label = L.LayerDialog },
}
local textureChoices = {
    { key = "flat", label = L.Flat },
    { key = "tooltip", label = L.Tooltip },
    { key = "dialog", label = L.LayerDialog },
}

local panel = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
panel:SetSize(288, 172)
panel:SetPoint("CENTER", UIParent, "CENTER", 0, -145)
panel:SetFrameStrata("DIALOG")
panel:SetBackdrop(PopupBackdrop())
panel:SetBackdropColor(0.045, 0.055, 0.075, 0.95)
panel:SetBackdropBorderColor(0.32, 0.40, 0.50, 1)
panel:SetMovable(true)
panel:SetClampedToScreen(true)
panel:Hide()

local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 14, -11)

local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
hint:SetPoint("TOPRIGHT", -14, -15)
hint:SetText(L.Cancel)

local dragHandle = CreateFrame("Button", nil, panel)
dragHandle:SetPoint("TOPLEFT", panel, "TOPLEFT")
dragHandle:SetPoint("TOPRIGHT", panel, "TOPRIGHT")
dragHandle:SetHeight(26)
dragHandle:RegisterForDrag("LeftButton")
dragHandle:SetScript("OnDragStart", function()
    if SpellstepsOptions and not SpellstepsOptions.locked and SpellstepsOptions.style ~= "overlay" then
        panel:StartMoving()
    end
end)
dragHandle:SetScript("OnDragStop", function()
    panel:StopMovingOrSizing()
    local _, _, _, x, y = panel:GetPoint(1)
    if x and y and SpellstepsOptions then
        SpellstepsOptions.x, SpellstepsOptions.y = x, y
    end
end)

for index = 1, slotCount do
    local dropTarget = CreateFrame("Button", nil, panel)
    local icon = dropTarget:CreateTexture(nil, "ARTWORK")
    local border = dropTarget:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface/Buttons/UI-Quickslot2")
    border:SetPoint("CENTER")
    local number = dropTarget:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    number:SetText(index)
    local label = dropTarget:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    label:SetWidth(200)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    display[index] = {
        frame = dropTarget, icon = icon, label = label, border = border, number = number,
    }

    dropTarget:SetScript("OnReceiveDrag", function()
        if InCombatLockdown() then
            print("Spellsteps | " .. L.ChangeSlots)
            return
        end
        local family = previewFamily or controller:GetAttribute("family")
        if family == 0 then
            return
        end
        local cursorType, itemID, _, spellID, baseSpellID = GetCursorInfo()
        local definition = families[family]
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
            return
        end
        SpellstepsSlots[family] = SpellstepsSlots[family] or {}
        local slot = SpellstepsSlots[family][index] or {}
        slot[field] = id
        SpellstepsSlots[family][index] = slot
        ClearCursor()
        RefreshSpells()
        SyncMacros(false)
    end)
end

local function LayoutPopup(style, count)
    local overlay = {}
    if style == "overlay" then
        for index = 1, count do
            local native = _G["ActionButton" .. index]
            local left, bottom, width, height
            if native and native:IsVisible() then
                left, bottom, width, height = native:GetRect()
            end
            if not left or not width or width <= 0 or height <= 0 then
                style = "bar"
                break
            end
            local scale = native:GetEffectiveScale() / panel:GetEffectiveScale()
            overlay[index] = { left * scale, bottom * scale, width * scale, height * scale }
        end
    end

    local list = style == "list"
    local options = SpellstepsOptions
    local background = backgrounds[options.background] or backgrounds.midnight
    local spacing = options.spacing or 4
    panel:SetFrameStrata(options.strata or "DIALOG")
    panel:SetScale(style == "overlay" and 1 or (options.scale or 1))
    panel:ClearAllPoints()
    if style == "overlay" then
        -- Sample coordinates so the display never anchors to a protected bar.
        panel:SetBackdrop(nil)
        panel:SetAllPoints(UIParent)
    else
        panel:SetBackdrop(PopupBackdrop(options.backgroundTexture, options.borderTexture))
        panel:SetBackdropColor(background[1], background[2], background[3], options.opacity or 0.95)
        panel:SetBackdropBorderColor(0.32, 0.40, 0.50, 1)
        local width = math.max(list and 288 or (24 + count * 44 + (count - 1) * spacing),
            title:GetStringWidth() + hint:GetStringWidth() + 48)
        panel:SetSize(width, list and (52 + count * (26 + spacing)) or 86)
        panel:SetPoint("CENTER", UIParent, "CENTER", options.x or 0, options.y or -145)
    end

    title:SetShown(style ~= "overlay")
    hint:SetShown(style ~= "overlay")
    dragHandle:EnableMouse(style ~= "overlay" and not options.locked)
    for index = 1, count do
        local row = display[index]
        row.frame:ClearAllPoints()
        row.icon:ClearAllPoints()
        row.number:ClearAllPoints()
        row.border:ClearAllPoints()
        row.label:SetShown(list)
        -- The native button already supplies the border in overlay mode.
        local showIconBorder = options.showBorder
        if showIconBorder == nil then
            showIconBorder = style == "bar"
        end
        row.border:SetShown(style ~= "overlay" and showIconBorder)
        row.frame:EnableMouse(style ~= "overlay" or previewFamily ~= nil)
        if style == "overlay" then
            local bounds = overlay[index]
            row.frame:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", bounds[1], bounds[2])
            row.frame:SetSize(bounds[3], bounds[4])
        elseif list then
            row.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -28 - (index - 1) * (26 + spacing))
            row.frame:SetSize(272, 26)
        else
            row.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 12 + (index - 1) * (44 + spacing), -32)
            row.frame:SetSize(44, 44)
        end

        if list then
            row.icon:SetPoint("LEFT", row.frame, "LEFT", 24, 0)
            row.icon:SetSize(23, 23)
            row.number:SetPoint("LEFT", row.frame, "LEFT", 6, 0)
            row.border:SetPoint("CENTER", row.icon)
            row.border:SetSize(28, 28)
        else
            row.icon:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 1, -1)
            row.icon:SetPoint("BOTTOMRIGHT", row.frame, "BOTTOMRIGHT", -1, 1)
            row.border:SetPoint("CENTER", row.frame)
            row.border:SetSize(row.frame:GetWidth() * 1.55, row.frame:GetHeight() * 1.55)
            row.number:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", -3, -3)
        end
    end
end

function controller:UpdateMenu(familyIndex)
    familyIndex = previewFamily or familyIndex
    if familyIndex == 0 or not SpellstepsOptions or
        (not previewFamily and not SpellstepsOptions.showPopup) then
        panel:Hide()
        return
    end

    local family = families[familyIndex]
    title:SetText(family.title)
    LayoutPopup(SpellstepsOptions.style, family.count)
    for index, row in ipairs(display) do
        row.frame:SetShown(index <= family.count)
    end
    for index = 1, family.count do
        local row = display[index]
        local spell = family.slots[index]
        row.icon:SetTexture(spell.icon or 134400)
        row.icon:SetDesaturated(not spell.known)
        row.frame:SetScript("OnEnter", function(frame)
            GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
            GameTooltip:SetText(spell.label)
            GameTooltip:Show()
        end)
        row.frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.label:SetText(spell.label)
        if spell.known then
            row.label:SetTextColor(1, 1, 1)
        else
            row.label:SetTextColor(0.58, 0.61, 0.66)
        end
    end
    panel:Show()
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
    previewFamily = nil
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

local admin = CreateFrame("Frame")
admin:SetSize(520, 620)
admin:Hide()

local function AdminText(text, x, y, template)
    local label = admin:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    label:SetPoint("TOPLEFT", admin, "TOPLEFT", x, y)
    label:SetText(text)
    return label
end

local function AdminButton(text, x, y, width, action)
    local button = CreateFrame("Button", nil, admin, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    button:SetPoint("TOPLEFT", admin, "TOPLEFT", x, y)
    button:SetText(text)
    button:SetWidth(math.max(width, button:GetFontString():GetStringWidth() + 24))
    button:SetScript("OnClick", action)
    return button
end

AdminText("Spellsteps", 20, -16, "GameFontNormalLarge")
AdminText(L.ActionBarMacros, 20, -46)
AdminText(L.MacroDescription, 20, -66, "GameFontHighlightSmall")
local function GenerateMacros()
    if InCombatLockdown() then
        print("Spellsteps | " .. L.GenerateAfterCombat)
        return
    end
    SyncMacros(true)
end
AdminButton(L.GenerateMacros, 20, -84, 164, GenerateMacros)

AdminText(L.AbilityPopup, 20, -124)
local showPopup = CreateFrame("CheckButton", nil, admin, "UICheckButtonTemplate")
showPopup:SetPoint("TOPLEFT", admin, "TOPLEFT", 16, -141)
AdminText(L.ShowPopup, 49, -150, "GameFontHighlight")
showPopup:SetScript("OnClick", function(self)
    SpellstepsOptions.showPopup = not not self:GetChecked()
    controller:UpdateMenu(controller:GetAttribute("family"))
end)

local styleButtons, backgroundButtons, backgroundTextureButtons = {}, {}, {}
local borderTextureButtons, strataButtons = {}, {}
local scaleSlider, spacingSlider, opacitySlider
local scaleValue, spacingValue, opacityValue
local lockedPosition, showBorder, resetPosition
local settingsRefreshing = false

local function UpdateSettings()
    settingsRefreshing = true
    local overlay = SpellstepsOptions.style == "overlay"
    showPopup:SetChecked(SpellstepsOptions.showPopup)
    lockedPosition:SetChecked(SpellstepsOptions.locked)
    lockedPosition:SetEnabled(not overlay)
    resetPosition:SetEnabled(not overlay)
    local iconBorder = SpellstepsOptions.showBorder
    if iconBorder == nil then
        iconBorder = SpellstepsOptions.style == "bar"
    end
    showBorder:SetChecked(iconBorder)
    showBorder:SetEnabled(not overlay)
    scaleSlider:SetValue(SpellstepsOptions.scale)
    spacingSlider:SetValue(SpellstepsOptions.spacing)
    opacitySlider:SetValue(SpellstepsOptions.opacity)
    scaleValue:SetText(("%d%%"):format(SpellstepsOptions.scale * 100))
    spacingValue:SetText(tostring(SpellstepsOptions.spacing))
    opacityValue:SetText(("%d%%"):format(SpellstepsOptions.opacity * 100))
    for style, button in pairs(styleButtons) do
        button:SetEnabled(style ~= SpellstepsOptions.style)
    end
    for color, button in pairs(backgroundButtons) do
        button:SetEnabled(not overlay and color ~= SpellstepsOptions.background)
        button:SetAlpha(overlay and 0.5 or 1)
        button.check:SetShown(color == SpellstepsOptions.background)
    end
    for texture, button in pairs(backgroundTextureButtons) do
        button:SetEnabled(not overlay and texture ~= SpellstepsOptions.backgroundTexture)
    end
    for texture, button in pairs(borderTextureButtons) do
        button:SetEnabled(not overlay and texture ~= SpellstepsOptions.borderTexture)
    end
    for layer, button in pairs(strataButtons) do
        button:SetEnabled(layer ~= SpellstepsOptions.strata)
    end
    scaleSlider:SetEnabled(not overlay)
    spacingSlider:SetEnabled(not overlay)
    opacitySlider:SetEnabled(not overlay)
    scaleValue:SetAlpha(overlay and 0.5 or 1)
    spacingValue:SetAlpha(overlay and 0.5 or 1)
    opacityValue:SetAlpha(overlay and 0.5 or 1)
    controller:UpdateMenu(controller:GetAttribute("family"))
    settingsRefreshing = false
end

local styles = {
    { key = "list", label = L.List },
    { key = "bar", label = L.ActionBar },
    { key = "overlay", label = L.Overlay },
}
local styleX = 20
for _, style in ipairs(styles) do
    local styleKey = style.key
    local button = AdminButton(style.label, styleX, -179, 116, function()
        SpellstepsOptions.style = styleKey
        UpdateSettings()
    end)
    styleButtons[styleKey] = button
    styleX = styleX + button:GetWidth() + 6
end

local function AdminSlider(text, x, y, width, minimum, maximum, step, formatValue, onChange)
    AdminText(text, x, y)
    local value = AdminText("", x + width - 48, y, "GameFontHighlight")
    local slider = CreateFrame("Slider", nil, admin, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", admin, "TOPLEFT", x, y - 14)
    slider:SetSize(width, 16)
    slider:SetMinMaxValues(minimum, maximum)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetScript("OnValueChanged", function(self, newValue)
        local precision = step < 1 and 2 or 0
        local rounded = tonumber(string.format("%." .. precision .. "f", newValue))
        value:SetText(formatValue(rounded))
        if not settingsRefreshing then
            onChange(rounded)
            controller:UpdateMenu(controller:GetAttribute("family"))
        end
    end)
    return slider, value
end

scaleSlider, scaleValue = AdminSlider(L.Scale, 20, -218, 210, 0.7, 1.4, 0.05,
    function(value) return ("%d%%"):format(value * 100) end,
    function(value) SpellstepsOptions.scale = value end)
spacingSlider, spacingValue = AdminSlider(L.Spacing, 270, -218, 210, 0, 12, 1,
    function(value) return tostring(value) end,
    function(value) SpellstepsOptions.spacing = value end)
opacitySlider, opacityValue = AdminSlider(L.Opacity, 20, -283, 210, 0.25, 1, 0.05,
    function(value) return ("%d%%"):format(value * 100) end,
    function(value) SpellstepsOptions.opacity = value end)

AdminText(L.Background, 270, -283)
local colorX = 270
for _, color in ipairs(backgroundNames) do
    local colorKey = color
    local background = backgrounds[colorKey]
    local button = CreateFrame("Button", nil, admin, "BackdropTemplate")
    button:SetSize(28, 26)
    button:SetPoint("TOPLEFT", admin, "TOPLEFT", colorX, -302)
    button:SetBackdrop({
        bgFile = "Interface/Buttons/WHITE8X8",
        edgeFile = "Interface/Buttons/WHITE8X8",
        edgeSize = 1,
    })
    button:SetBackdropColor(background[1], background[2], background[3], 1)
    button:SetBackdropBorderColor(0.7, 0.78, 0.9, 1)
    local check = button:CreateTexture(nil, "OVERLAY")
    check:SetTexture("Interface/Buttons/UI-CheckBox-Check")
    check:SetPoint("CENTER")
    check:SetSize(18, 18)
    button:SetScript("OnEnter", function()
        GameTooltip:SetOwner(button, "ANCHOR_TOP")
        GameTooltip:SetText(L[colorKey:gsub("^%l", string.upper)])
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function()
        SpellstepsOptions.background = colorKey
        UpdateSettings()
    end)
    backgroundButtons[colorKey] = button
    button.check = check
    colorX = colorX + 34
end

AdminText(L.BackgroundTexture, 20, -340)
AdminText(L.BorderTexture, 270, -340)
local function AddTextureChoices(buttons, optionName, x)
    for _, choice in ipairs(textureChoices) do
        local textureKey, label = choice.key, choice.label
        local button = AdminButton(label, x, -358, 78, function()
            SpellstepsOptions[optionName] = textureKey
            UpdateSettings()
        end)
        button.textureKind, button.textureKey = optionName, textureKey
        buttons[textureKey] = button
        x = x + button:GetWidth() + 6
    end
end
AddTextureChoices(backgroundTextureButtons, "backgroundTexture", 20)
AddTextureChoices(borderTextureButtons, "borderTexture", 270)

lockedPosition = CreateFrame("CheckButton", nil, admin, "UICheckButtonTemplate")
lockedPosition:SetPoint("TOPLEFT", admin, "TOPLEFT", 16, -398)
AdminText(L.LockPosition, 49, -407, "GameFontHighlight")
lockedPosition:SetScript("OnClick", function(self)
    SpellstepsOptions.locked = not not self:GetChecked()
    UpdateSettings()
end)

showBorder = CreateFrame("CheckButton", nil, admin, "UICheckButtonTemplate")
showBorder:SetPoint("TOPLEFT", admin, "TOPLEFT", 350, -398)
AdminText(L.Border, 383, -407, "GameFontHighlight")
showBorder:SetScript("OnClick", function(self)
    SpellstepsOptions.showBorder = not not self:GetChecked()
    UpdateSettings()
end)

resetPosition = AdminButton(L.ResetPosition, 170, -398, 145, function()
    SpellstepsOptions.x, SpellstepsOptions.y = 0, -145
    controller:UpdateMenu(controller:GetAttribute("family"))
end)

AdminText(L.Layer, 20, -440)
local strataX = 20
for _, layer in ipairs(strata) do
    local layerKey, layerLabel = layer.key, layer.label
    local button = AdminButton(layerLabel, strataX, -458, 78, function()
        SpellstepsOptions.strata = layerKey
        UpdateSettings()
    end)
    strataButtons[layerKey] = button
    strataX = strataX + button:GetWidth() + 6
end

AdminText(L.Preview, 20, -496)
for index, family in ipairs(families) do
    AdminButton(family.label, 20 + ((index - 1) % 2) * 200, -518 - math.floor((index - 1) / 2) * 30, 190, function()
        if InCombatLockdown() or controller:GetAttribute("family") ~= 0 then
            print("Spellsteps | " .. L.PreviewUnavailable)
            return
        end
        previewFamily = previewFamily ~= index and index or nil
        controller:UpdateMenu(0)
    end)
end

admin:SetScript("OnShow", UpdateSettings)
admin:SetScript("OnHide", function()
    previewFamily = nil
    controller:UpdateMenu(controller:GetAttribute("family"))
end)

local settingsCategory = Settings.RegisterCanvasLayoutCategory(admin, "Spellsteps")
Settings.RegisterAddOnCategory(settingsCategory)

SLASH_SPELLSTEPS1 = "/spellsteps"
SlashCmdList.SPELLSTEPS = function(input)
    local command = input:match("^%s*(.-)%s*$"):lower()
    if command == "" then
        Settings.OpenToCategory(settingsCategory:GetID())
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
        SpellstepsSlots[family] = SpellstepsSlots[family] or {}
        local slot = SpellstepsSlots[family][index] or {}
        slot.iconID = iconID ~= 0 and iconID or nil
        SpellstepsSlots[family][index] = slot
        RefreshSpells()
        SyncMacros(false)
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
        local defaults = {
            showPopup = true, style = "list", scale = 1, spacing = 4,
            opacity = 0.95, background = "midnight",
            backgroundTexture = "flat", borderTexture = "simple",
            locked = true, strata = "DIALOG", x = 0, y = -145,
        }
        for key, value in pairs(defaults) do
            if SpellstepsOptions[key] == nil then
                SpellstepsOptions[key] = value
            end
        end
        if SpellstepsOptions.style ~= "list" and SpellstepsOptions.style ~= "bar" and
            SpellstepsOptions.style ~= "overlay" then
            SpellstepsOptions.style = "list"
        end
        if not backgrounds[SpellstepsOptions.background] then
            SpellstepsOptions.background = "midnight"
        end
        if not backgroundTextures[SpellstepsOptions.backgroundTexture] then
            SpellstepsOptions.backgroundTexture = "flat"
        end
        if not borderTextures[SpellstepsOptions.borderTexture] then
            SpellstepsOptions.borderTexture = "simple"
        end
        local validStrata = { LOW = true, MEDIUM = true, HIGH = true, DIALOG = true }
        if not validStrata[SpellstepsOptions.strata] then
            SpellstepsOptions.strata = "DIALOG"
        end
        if type(SpellstepsOptions.scale) ~= "number" then SpellstepsOptions.scale = 1 end
        if type(SpellstepsOptions.spacing) ~= "number" then SpellstepsOptions.spacing = 4 end
        if type(SpellstepsOptions.opacity) ~= "number" then SpellstepsOptions.opacity = 0.95 end
        if type(SpellstepsOptions.x) ~= "number" then SpellstepsOptions.x = 0 end
        if type(SpellstepsOptions.y) ~= "number" then SpellstepsOptions.y = -145 end
        SpellstepsOptions.scale = math.max(0.7, math.min(1.4, SpellstepsOptions.scale))
        SpellstepsOptions.spacing = math.max(0, math.min(12, math.floor(SpellstepsOptions.spacing + 0.5)))
        SpellstepsOptions.opacity = math.max(0.25, math.min(1, SpellstepsOptions.opacity))
        RefreshSpells()
        UpdateSettings()
        SyncMacros(false)
    elseif SpellstepsSlots and (event ~= "PLAYER_REGEN_ENABLED" or refreshPending) then
        RefreshSpells()
        if not refreshPending then
            SyncMacros(false)
        end
    end
end)
