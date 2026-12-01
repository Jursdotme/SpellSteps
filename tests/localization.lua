local locales = { "enUS", "deDE", "frFR", "esES", "esMX", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "unknown" }
local classes = { "SHAMAN", "PALADIN", "MAGE", "WARLOCK", "ROGUE" }
local unpackValues = table.unpack or unpack
local expectedMacros = {
    SHAMAN = { "Earth", "Fire", "Water", "Air" },
    PALADIN = { "Auras", "Blessings", "Seals" },
    MAGE = { "Teleport", "Portal" },
    WARLOCK = { "Summon", "Curses" },
    ROGUE = { "Main Hand", "Off Hand" },
}

for _, locale in ipairs(locales) do
    for _, class in ipairs(classes) do
        local frames, macros, messages = {}, {}, {}
        local movingFrames = 0
        local frameMethods = {}
        local frameMeta = { __index = function(_, key) return frameMethods[key] or function() end end }
        local function frame(name)
            local result = setmetatable({ attributes = {}, scripts = {}, name = name }, frameMeta)
            if name then _G[name] = result end
            frames[#frames + 1] = result
            return result
        end
        function frameMethods:CreateFontString() return frame() end
        function frameMethods:CreateTexture() return frame() end
        function frameMethods:SetText(text) self.text = text end
        function frameMethods:GetStringWidth() return #(rawget(self, "text") or "") * 5 end
        function frameMethods:GetFontString() return self end
        function frameMethods:SetSize(width, height) self.width, self.height = width, height end
        function frameMethods:SetWidth(width) self.width = width end
        function frameMethods:GetWidth() return rawget(self, "width") or 44 end
        function frameMethods:GetHeight() return rawget(self, "height") or 44 end
        function frameMethods:SetScript(event, handler) self.scripts[event] = handler end
        function frameMethods:SetPoint(...)
            self.point = { ... }
        end
        function frameMethods:ClearAllPoints() self.point = nil end
        function frameMethods:GetPoint()
            if self.point then return unpackValues(self.point) end
        end
        function frameMethods:StartMoving()
            movingFrames = movingFrames + 1
            self.point = { "CENTER", UIParent, "CENTER", 55, 66 }
        end
        function frameMethods:StopMovingOrSizing() end
        function frameMethods:SetAttribute(key, value) self.attributes[key] = value end
        function frameMethods:GetAttribute(key) return self.attributes[key] end
        function frameMethods:SetMinMaxValues(minimum, maximum) self.minimum, self.maximum = minimum, maximum end
        function frameMethods:SetValueStep(step) self.step = step end
        function frameMethods:SetValue(value)
            self.value = value
            if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
        end
        function frameMethods:SetChecked(value) self.checked = value end
        function frameMethods:GetChecked() return self.checked end
        function frameMethods:GetEffectiveScale() return 1 end
        function frameMethods:SetEnabled(enabled) self.enabled = enabled end
        function frameMethods:SetAlpha(alpha) self.alpha = alpha end
        function frameMethods:IsVisible() return false end
        function frameMethods:SetShown(shown) self.shown = shown end
        function frameMethods:Show() self.shown = true end
        function frameMethods:Hide() self.shown = false end

        UIParent = frame()
        GameTooltip = frame()
        CreateFrame = function(_, name) return frame(name) end
        GetLocale = function() return locale end
        UnitClass = function() return "localized class", class end
        UnitFactionGroup = function() return "Alliance" end
        InCombatLockdown = function() return false end
        print = function(message) messages[#messages + 1] = message end
        Enum = { SpellBookSpellBank = { Player = 1 }, SpellBookItemType = { Spell = 1 } }
        C_SpellBook = {
            GetNumSpellBookSkillLines = function() return 1 end,
            GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 1 } end,
            GetSpellBookItemInfo = function() return { itemType = 1, name = "localized spell" } end,
        }
        C_Spell = { GetSpellInfo = function() return { name = "localized spell", iconID = 123 } end }
        C_Item = {
            GetItemCount = function() return 1 end,
            GetItemIconByID = function() return 123 end,
            GetItemNameByID = function() return "localized poison" end,
        }
        GetMacroIndexByName = function(name)
            for index, macro in ipairs(macros) do if macro.name == name then return index end end
            return 0
        end
        GetMacroInfo = function(index) local m = macros[index]; return m.name, m.icon, m.body end
        GetNumMacros = function() return 0, #macros end
        CreateMacro = function(name, icon, body)
            macros[#macros + 1] = { name = name, icon = icon, body = body }
            return #macros
        end
        EditMacro = function(index, _, icon, body)
            macros[index].icon, macros[index].body = icon, body
            return index
        end
        Settings = {
            RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end,
            RegisterAddOnCategory = function() end,
            OpenToCategory = function() end,
        }
        SlashCmdList = {}
        SpellstepsSlots, SpellstepsOptions = nil, nil
        local addon = {}
        local originalPairs = pairs
        local localeKeys
        pairs = function(values)
            localeKeys = values
            return originalPairs(values)
        end
        assert(loadfile("Localization.lua"))("Spellsteps", addon)
        pairs = originalPairs
        if locale ~= "enUS" and locale ~= "unknown" then
            for key in pairs(addon.L) do
                assert(type(localeKeys[key]) == "string" and localeKeys[key] ~= "", locale .. ": missing " .. key)
            end
        end
        assert(addon.L.MacrosSkipped:format(2):find("2", 1, true))
        if locale == "unknown" then assert(addon.L.Earth == "Earth") end
        if locale == "deDE" then assert(addon.L.Earth == "Erde") end
        if locale == "zhCN" then assert(addon.L.Earth == "大地") end
        assert(loadfile("Spellsteps.lua"))("Spellsteps", addon)
        if locale ~= "enUS" then
            for _, name in ipairs(expectedMacros[class]) do
                macros[#macros + 1] = {
                    name = name,
                    icon = 1,
                    body = "/click SpellstepsOpen" .. name:gsub(" ", "") .. " LeftButton 0\n# Spellsteps",
                }
            end
        end
        local events
        for _, f in ipairs(frames) do
            if f.scripts.OnEvent then events = f end
        end
        assert(events, locale .. " " .. class .. ": event frame missing")
        events.scripts.OnEvent(events, "PLAYER_LOGIN")
        assert(SpellstepsOptions.scale == 1 and SpellstepsOptions.spacing == 4)
        assert(SpellstepsOptions.backgroundTexture == "flat" and SpellstepsOptions.borderTexture == "simple")
        local scaleControl, spacingControl, opacityControl
        for _, f in ipairs(frames) do
            if f.minimum == 0.7 then scaleControl = f end
            if f.minimum == 0 then spacingControl = f end
            if f.minimum == 0.25 then opacityControl = f end
        end
        assert(scaleControl and spacingControl and opacityControl)
        scaleControl:SetValue(1.25)
        spacingControl:SetValue(8)
        opacityControl:SetValue(0.55)
        assert(SpellstepsOptions.scale == 1.25 and SpellstepsOptions.spacing == 8)
        assert(SpellstepsOptions.opacity == 0.55)
        for _, f in ipairs(frames) do
            if f.textureKind == "backgroundTexture" and f.textureKey == "dialog" then
                f.scripts.OnClick(f)
            elseif f.textureKind == "borderTexture" and f.textureKey == "tooltip" then
                f.scripts.OnClick(f)
            end
        end
        assert(SpellstepsOptions.backgroundTexture == "dialog")
        assert(SpellstepsOptions.borderTexture == "tooltip")
        local dragHandle, lockControl
        for _, f in ipairs(frames) do
            if f.scripts.OnDragStart and f.scripts.OnDragStop then dragHandle = f end
            if f.point and f.point[4] == 16 and f.point[5] == -398 and f.scripts.OnClick then
                lockControl = f
            end
        end
        assert(dragHandle and lockControl)
        dragHandle.scripts.OnDragStart(dragHandle)
        assert(movingFrames == 0)
        lockControl:SetChecked(false)
        lockControl.scripts.OnClick(lockControl)
        assert(not SpellstepsOptions.locked)
        dragHandle.scripts.OnDragStart(dragHandle)
        assert(movingFrames == 1)
        dragHandle.scripts.OnDragStop(dragHandle)
        assert(SpellstepsOptions.x == 55 and SpellstepsOptions.y == 66)
        lockControl:SetChecked(true)
        lockControl.scripts.OnClick(lockControl)
        for _, f in ipairs(frames) do
            if f.text == addon.L.LayerHigh and f.scripts.OnClick then
                f.scripts.OnClick(f)
                break
            end
        end
        assert(SpellstepsOptions.strata == "HIGH")
        SpellstepsOptions.x, SpellstepsOptions.y = 88, 32
        for _, f in ipairs(frames) do
            if f.text == addon.L.ResetPosition and f.scripts.OnClick then
                f.scripts.OnClick(f)
                break
            end
        end
        assert(SpellstepsOptions.x == 0 and SpellstepsOptions.y == -145)
        local function clickSettingsButton(text)
            for _, f in ipairs(frames) do
                if f.text == text and f.scripts.OnClick then
                    f.scripts.OnClick(f)
                    return true
                end
            end
            return false
        end
        assert(clickSettingsButton(addon.L.List) and SpellstepsOptions.style == "list")
        assert(clickSettingsButton(addon.L.ActionBar) and SpellstepsOptions.style == "bar")
        assert(clickSettingsButton(addon.L.Overlay) and SpellstepsOptions.style == "overlay")
        if locale ~= "enUS" then
            for _, macro in ipairs(macros) do assert(macro.icon == 123) end
        end
        SlashCmdList.SPELLSTEPS("macros")
        assert(#macros == #expectedMacros[class])
        for index, name in ipairs(expectedMacros[class]) do
            assert(macros[index].name == name)
            local opener = "SpellstepsOpen" .. name:gsub(" ", "")
            assert(macros[index].body == "/click " .. opener .. " LeftButton 0\n# Spellsteps")
            assert(_G[opener], locale .. " " .. class .. ": missing stable opener")
        end
        if class ~= "ROGUE" then
            assert(SpellstepsSlot1:GetAttribute("family1") == "localized spell")
        else
            assert(SpellstepsSlot1:GetAttribute("item1"):match("^item:%d+$"))
        end
        local preview
        for _, f in ipairs(frames) do
            if f.text == addon.L[expectedMacros[class][1]:gsub(" ", "")] and f.scripts.OnClick then
                preview = f
            end
        end
        assert(preview, locale .. " " .. class .. ": missing localized preview")
        preview.scripts.OnClick(preview)
        SlashCmdList.SPELLSTEPS("icon 1 1 42")
        assert(SpellstepsSlots[1][1].iconID == 42)
        SlashCmdList.SPELLSTEPS("icon 1 1 0")
        assert(SpellstepsSlots[1][1].iconID == nil)
        assert(#messages > 0)
        macros[1].body = "user macro"
        events.scripts.OnEvent(events, "SPELLS_CHANGED")
        SlashCmdList.SPELLSTEPS("macros")
        assert(macros[1].body == "user macro")
        assert(messages[#messages] == "Spellsteps | " .. addon.L.MacrosSkipped:format(1))
    end
end
