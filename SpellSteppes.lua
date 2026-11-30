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
    family.opener = "SpellSteppesOpen" .. family.name:gsub(" ", "")
    -- Keep old /click macros working, including macros the addon cannot update.
    family.previousOpener = "SpellstepOpen" .. family.name:gsub(" ", "")
    family.legacyOpener = "TotemKeysOpen" .. family.name:gsub(" ", "")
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

local popupBackdrop = {
    bgFile = "Interface/Buttons/WHITE8X8",
    edgeFile = "Interface/Buttons/WHITE8X8",
    edgeSize = 1,
}

local panel = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
panel:SetSize(288, 172)
panel:SetPoint("CENTER", UIParent, "CENTER", 0, -145)
panel:SetFrameStrata("DIALOG")
panel:SetBackdrop(popupBackdrop)
panel:SetBackdropColor(0.045, 0.055, 0.075, 0.95)
panel:SetBackdropBorderColor(0.32, 0.40, 0.50, 1)
panel:Hide()

local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 14, -11)

local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
hint:SetPoint("TOPRIGHT", -14, -15)
hint:SetText("Esc to cancel")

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
    display[index] = {
        frame = dropTarget, icon = icon, label = label, border = border, number = number,
    }

    dropTarget:SetScript("OnReceiveDrag", function()
        if InCombatLockdown() then
            print("SpellSteppes | Change slots after combat.")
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
        SpellSteppesSlots[family] = SpellSteppesSlots[family] or {}
        local slot = SpellSteppesSlots[family][index] or {}
        slot[field] = id
        SpellSteppesSlots[family][index] = slot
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
    panel:ClearAllPoints()
    if style == "overlay" then
        -- Sample coordinates so the display never anchors to a protected bar.
        panel:SetBackdrop(nil)
        panel:SetAllPoints(UIParent)
    else
        panel:SetBackdrop(popupBackdrop)
        panel:SetBackdropColor(0.045, 0.055, 0.075, 0.95)
        panel:SetBackdropBorderColor(0.32, 0.40, 0.50, 1)
        panel:SetSize(list and 288 or (20 + count * 48), list and (52 + count * 30) or 86)
        panel:SetPoint("CENTER", UIParent, "CENTER", 0, -145)
    end

    title:SetShown(style ~= "overlay")
    hint:SetShown(style ~= "overlay")
    for index = 1, count do
        local row = display[index]
        row.frame:ClearAllPoints()
        row.icon:ClearAllPoints()
        row.number:ClearAllPoints()
        row.label:SetShown(list)
        -- The native button already supplies the border in overlay mode.
        row.border:SetShown(style == "bar")
        row.frame:EnableMouse(style ~= "overlay" or previewFamily ~= nil)
        if style == "overlay" then
            local bounds = overlay[index]
            row.frame:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", bounds[1], bounds[2])
            row.frame:SetSize(bounds[3], bounds[4])
        elseif list then
            row.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -28 - (index - 1) * 30)
            row.frame:SetSize(272, 26)
        else
            row.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 12 + (index - 1) * 48, -32)
            row.frame:SetSize(44, 44)
        end

        if list then
            row.icon:SetPoint("LEFT", row.frame, "LEFT", 24, 0)
            row.icon:SetSize(23, 23)
            row.number:SetPoint("LEFT", row.frame, "LEFT", 6, 0)
        else
            row.icon:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 1, -1)
            row.icon:SetPoint("BOTTOMRIGHT", row.frame, "BOTTOMRIGHT", -1, 1)
            row.border:SetSize(row.frame:GetWidth() * 1.55, row.frame:GetHeight() * 1.55)
            row.number:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", -3, -3)
        end
    end
end

function controller:UpdateMenu(familyIndex)
    familyIndex = previewFamily or familyIndex
    if familyIndex == 0 or not SpellSteppesOptions or
        (not previewFamily and not SpellSteppesOptions.showPopup) then
        panel:Hide()
        return
    end

    local family = families[familyIndex]
    LayoutPopup(SpellSteppesOptions.style, family.count)
    title:SetText(class == "SHAMAN" and (family.name .. " Totems") or family.name)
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

local cancel = CreateFrame("Button", "SpellSteppesCancel", UIParent, "SecureHandlerClickTemplate")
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
    local previousCommand = "/click " .. families[family].previousOpener .. " LeftButton 0"
    local legacyCommand = "/click " .. families[family].legacyOpener .. " LeftButton 0"
    for _, prefix in ipairs(nativeActionBars) do
        for slot = 1, 12 do
            local button = _G[prefix .. slot]
            if button and button.action and button:GetButtonState() == "PUSHED" then
                local actionType, macroID = GetActionInfo(button.action)
                if actionType == "macro" and macroID then
                    local body = GetMacroBody(macroID)
                    local firstLine = body and body:match("^[^\r\n]+")
                    if firstLine == openerCommand or firstLine == previousCommand or firstLine == legacyCommand then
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
        self:SetBindingClick(true, tostring(slot), "SpellSteppesSlot" .. slot)
    end
    self:SetBindingClick(true, "ESCAPE", "SpellSteppesCancel")
    self:CallMethod("ShowFamily", family)
]])

for index, family in ipairs(families) do
    controller:SetAttribute("count" .. index, family.count)
    for _, name in ipairs({ family.opener, family.previousOpener, family.legacyOpener }) do
        local opener = CreateFrame("Button", name, UIParent, "SecureHandlerClickTemplate")
        opener:RegisterForClicks("AnyUp")
        opener:SetFrameRef("controller", controller)
        opener:SetAttribute("family", index)
        opener:SetAttribute("_onclick", [[
            if not down then
                self:GetFrameRef("controller"):RunAttribute("OpenMenu", self:GetAttribute("family"))
            end
        ]])
    end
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
    local button = CreateFrame("Button", "SpellSteppesSlot" .. index, UIParent, "SecureActionButtonTemplate")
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
        local settings = SpellSteppesSlots[familyIndex] or {}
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
                    label = C_Item.GetItemNameByID(itemID) or "Poison",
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
                    label = name or "Unavailable",
                    known = known,
                }
                button:SetAttribute("family" .. familyIndex, known and name or nil)
            end
        end
    end

    controller:UpdateMenu(controller:GetAttribute("family"))
end

local macroTag = "# SpellSteppes"
local previousMacroTag = "# Spellstep"
local legacyMacroTag = "# TotemKeys"
local function WriteMacro(name, icon, commands, previousCommands, legacyCommands, create)
    local index = GetMacroIndexByName(name)
    local body = commands .. "\n" .. macroTag
    if #body > 255 then
        return false
    end
    icon = icon or 134400
    if index == 0 then
        local legacyIndex = GetMacroIndexByName("TK " .. name)
        if legacyIndex > 0 then
            local _, _, legacyBody = GetMacroInfo(legacyIndex)
            if legacyBody == body or legacyBody == previousCommands .. "\n" .. previousMacroTag or
                legacyBody == legacyCommands .. "\n" .. legacyMacroTag then
                return not not EditMacro(legacyIndex, name, icon, body)
            end
        end
    end
    if index > 0 then
        local _, currentIcon, currentBody = GetMacroInfo(index)
        if not currentBody or (currentBody:sub(-(#macroTag + 1)) ~= "\n" .. macroTag and
            currentBody:sub(-(#previousMacroTag + 1)) ~= "\n" .. previousMacroTag and
            currentBody:sub(-(#legacyMacroTag + 1)) ~= "\n" .. legacyMacroTag) then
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
        local previousCommands = "/click " .. family.previousOpener .. " LeftButton 0"
        local legacyCommands = "/click " .. family.legacyOpener .. " LeftButton 0"
        if not WriteMacro(name, family.slots[1].icon, commands, previousCommands, legacyCommands, createOpeners) then
            skipped = skipped + 1
        end
    end
    if skipped > 0 and createOpeners then
        print("SpellSteppes | " .. skipped .. " macros skipped. Check free character macro slots and family macro name conflicts.")
    elseif createOpeners then
        print("SpellSteppes | Macros ready in /macro under character-specific macros.")
    end
end

local admin = CreateFrame("Frame")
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
    button:SetScript("OnClick", action)
    return button
end

AdminText("SpellSteppes", 20, -16, "GameFontNormalLarge")
AdminText("Action-bar macros", 20, -46)
AdminText("Generate or refresh character-specific macros.", 20, -66, "GameFontHighlightSmall")
local function GenerateMacros()
    if InCombatLockdown() then
        print("SpellSteppes | Generate macros after combat.")
        return
    end
    SyncMacros(true)
end
AdminButton("Generate family macros", 20, -84, 164, GenerateMacros)

AdminText("Ability popup", 20, -124)
local showPopup = CreateFrame("CheckButton", nil, admin, "UICheckButtonTemplate")
showPopup:SetPoint("TOPLEFT", admin, "TOPLEFT", 16, -141)
AdminText("Show popup when selecting a family", 49, -150, "GameFontHighlight")
showPopup:SetScript("OnClick", function(self)
    SpellSteppesOptions.showPopup = not not self:GetChecked()
    controller:UpdateMenu(controller:GetAttribute("family"))
end)

local styleButtons = {}
local function UpdateSettings()
    showPopup:SetChecked(SpellSteppesOptions.showPopup)
    for style, button in pairs(styleButtons) do
        button:SetEnabled(style ~= SpellSteppesOptions.style)
    end
    controller:UpdateMenu(controller:GetAttribute("family"))
end

local styles = {
    { key = "list", label = "List" },
    { key = "bar", label = "Action bar" },
    { key = "overlay", label = "Overlay bar 1" },
}
for index, style in ipairs(styles) do
    styleButtons[style.key] = AdminButton(style.label, 20 + (index - 1) * 122, -179, 116, function()
        SpellSteppesOptions.style = style.key
        UpdateSettings()
    end)
end

AdminText("Preview and edit slots", 20, -224)
for index, family in ipairs(families) do
    AdminButton(family.name, 20 + (index - 1) * 94, -246, 88, function()
        if InCombatLockdown() or controller:GetAttribute("family") ~= 0 then
            print("SpellSteppes | Close the active menu and leave combat to preview.")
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

local settingsCategory = Settings.RegisterCanvasLayoutCategory(admin, "SpellSteppes")
Settings.RegisterAddOnCategory(settingsCategory)

SLASH_SPELLSTEPPES1 = "/spellsteppes"
SLASH_SPELLSTEPPES2 = "/spellstep"
SLASH_SPELLSTEPPES3 = "/totemkeys"
SlashCmdList.SPELLSTEPPES = function(input)
    local command = input:match("^%s*(.-)%s*$"):lower()
    if command == "" then
        Settings.OpenToCategory(settingsCategory:GetID())
        return
    end
    local family, index, iconID = command:match("^icon%s+(%d+)%s+(%d+)%s+(%d+)$")
    if command ~= "macros" and not family then
        print("SpellSteppes | /spellsteppes macros creates the menu opener macros.")
        print("SpellSteppes | /spellsteppes icon <family> <slot> <file ID or 0 to reset>")
        return
    end
    if InCombatLockdown() then
        print("SpellSteppes | Change settings after combat.")
        return
    end

    if family then
        family, index, iconID = tonumber(family), tonumber(index), tonumber(iconID)
        if not families[family] or index < 1 or index > families[family].count then
            print("SpellSteppes | That menu slot does not exist.")
            return
        end
        SpellSteppesSlots[family] = SpellSteppesSlots[family] or {}
        local slot = SpellSteppesSlots[family][index] or {}
        slot.iconID = iconID ~= 0 and iconID or nil
        SpellSteppesSlots[family][index] = slot
        RefreshSpells()
        SyncMacros(false)
        print("SpellSteppes | Icon updated.")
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
        -- Migrate variables loaded from this addon's existing saved-variables file.
        SpellSteppesSlots = SpellSteppesSlots or SpellstepSlots or TotemKeysSlots or {}
        SpellSteppesOptions = SpellSteppesOptions or SpellstepOptions or TotemKeysOptions or { showPopup = true, style = "list" }
        SpellstepSlots = nil
        SpellstepOptions = nil
        TotemKeysSlots = nil
        TotemKeysOptions = nil
        RefreshSpells()
        SyncMacros(false)
    elseif SpellSteppesSlots and (event ~= "PLAYER_REGEN_ENABLED" or refreshPending) then
        RefreshSpells()
        if not refreshPending then
            SyncMacros(false)
        end
    end
end)
