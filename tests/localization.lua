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
        function frameMethods:CreateFontString()
            local fontString = frame()
            fontString.parent = self
            return fontString
        end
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
        function frameMethods:GetLeft() return 100 end
        function frameMethods:GetBottom() return 200 end
        function frameMethods:SetEnabled(enabled) self.enabled = enabled end
        function frameMethods:SetAlpha(alpha) self.alpha = alpha end
        function frameMethods:IsVisible() return false end
        function frameMethods:SetShown(shown) self.shown = shown end
        function frameMethods:Show() self.shown = true end
        function frameMethods:Hide() self.shown = false end
        function frameMethods:IsShown() return rawget(self, "shown") end
        function frameMethods:GetThumbTexture() return frame() end
        function frameMethods:GetHighlightTexture() return frame() end

        local cursor
        local colorInfo
        local broker, dbIconState = {}, { shown = nil, registered = nil }
        local dbIcon = {
            Register = function(_, name, object, db) dbIconState.registered, dbIconState.object, dbIconState.db = name, object, db end,
            IsRegistered = function(_, name) return dbIconState.registered == name end,
            Show = function() dbIconState.shown = true end,
            Hide = function() dbIconState.shown = false end,
            IsButtonCompartmentAvailable = function() return true end,
            AddButtonToCompartment = function() dbIconState.compartment = true end,
            RemoveButtonFromCompartment = function() dbIconState.compartment = false end,
        }
        local ldb = {
            NewDataObject = function(_, name, object) broker[name] = object return object end,
        }
        LibStub = function(name)
            if name == "LibDataBroker-1.1" then return ldb end
            if name == "LibDBIcon-1.0" then return dbIcon end
            return {
                Register = function() end,
                Fetch = function(_, _, name) return "Interface\\" .. tostring(name) end,
                List = function() return { "Solid" } end,
            }
        end
        ColorPickerFrame = {
            SetupColorPickerAndShow = function(_, info) colorInfo = info end,
            GetColorRGB = function() return 0.2, 0.3, 0.4 end,
            GetColorAlpha = function() return 0.5 end,
        }
        GetCursorInfo = function()
            if cursor then return unpackValues(cursor) end
        end
        ClearCursor = function() cursor = nil end
        tinsert = table.insert
        UISpecialFrames = {}

        Minimap = frame()
        UIParent = frame()
        UIParent:SetSize(1920, 1080)
        GameTooltip = frame()
        CreateFrame = function(_, name, parent)
            local created = frame(name)
            if parent then
                parent.children = parent.children or {}
                parent.children[#parent.children + 1] = created
            end
            return created
        end
        function frameMethods:GetChildren() return unpackValues(rawget(self, "children") or {}) end
        function frameMethods:EnableMouse(enabled) self.mouse = enabled end
        GetLocale = function() return locale end
        UnitClass = function() return "localized class", class end
        UnitFactionGroup = function() return "Alliance" end
        InCombatLockdown = function() return false end
        IsShiftKeyDown = function() return false end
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
        assert(loadfile("Config.lua"))("Spellsteps", addon)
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
        local defaults = addon.defaults
        assert(SpellstepsOptions.iconSize == 32 and SpellstepsOptions.spacing == 4 and SpellstepsOptions.padding == 10)
        assert(SpellstepsOptions.iconZoom == 0)
        assert(SpellstepsOptions.bgTexture == "Solid" and SpellstepsOptions.edgeTexture == "Solid")
        assert(SpellstepsOptions.scale == nil and SpellstepsOptions.showTitle and SpellstepsOptions.showHint)
        local legacy = { scale = 1.5, background = "ocean", opacity = 0.5 }
        addon.NormalizeOptions(legacy)
        assert(legacy.iconSize == 48 and legacy.bgColor[4] == 0.5 and legacy.scale == nil and legacy.background == nil)
        local broken = { iconSize = 999, bgColor = "red", style = "weird" }
        addon.NormalizeOptions(broken)
        assert(broken.iconSize == 64 and broken.style == "list" and #broken.bgColor == 4)

        SlashCmdList.SPELLSTEPS("")
        assert(SpellstepsConfig.shown, "config window should open")
        local function findSlider(minimum, maximum)
            for _, f in ipairs(frames) do
                if f.minimum == minimum and f.maximum == maximum then return f end
            end
        end
        local iconSizeSlider, spacingSlider = findSlider(16, 64), findSlider(0, 24)
        local paddingSlider, titleSlider = findSlider(0, 32), findSlider(8, 28)
        assert(iconSizeSlider and spacingSlider and paddingSlider and titleSlider)
        iconSizeSlider:SetValue(40)
        spacingSlider:SetValue(8)
        paddingSlider:SetValue(14)
        titleSlider:SetValue(20)
        assert(SpellstepsOptions.iconSize == 40 and SpellstepsOptions.spacing == 8)
        assert(SpellstepsOptions.padding == 14 and SpellstepsOptions.titleSize == 20)
        local zoomSlider = findSlider(0, 40)
        assert(zoomSlider, "icon zoom slider")
        zoomSlider:SetValue(20)
        assert(SpellstepsOptions.iconZoom == 20)

        local function clickButton(text)
            for _, f in ipairs(frames) do
                if f.text == text and f.parent and f.parent.scripts.OnClick then
                    f.parent.scripts.OnClick(f.parent)
                    return true
                end
            end
            return false
        end
        assert(clickButton(addon.L.ShowTitle) and not SpellstepsOptions.showTitle)
        assert(clickButton(addon.L.ShowTitle) and SpellstepsOptions.showTitle)
        assert(clickButton(addon.L.ShowHint) and not SpellstepsOptions.showHint)
        assert(clickButton(addon.L.ShowHint) and SpellstepsOptions.showHint)
        local launcher = broker.Spellsteps
        assert(launcher and launcher.type == "launcher" and launcher.icon:match("Icon$"))
        assert(dbIconState.registered == "Spellsteps" and dbIconState.db == SpellstepsOptions.minimap)
        assert(dbIconState.shown == true and SpellstepsOptions.minimap.hide == false)
        assert(SpellstepsOptions.minimap.minimapPos == 215 and SpellstepsOptions.minimap.showInCompartment == true)
        assert(clickButton(addon.L.ShowAddonsMenu) and dbIconState.compartment == false)
        assert(SpellstepsOptions.minimap.showInCompartment == nil)
        assert(clickButton(addon.L.ShowAddonsMenu) and dbIconState.compartment == true)
        assert(SpellstepsOptions.minimap.showInCompartment == true)
        assert(clickButton(addon.L.ShowMinimap) and SpellstepsOptions.minimap.hide and dbIconState.shown == false)
        assert(clickButton(addon.L.ShowMinimap) and not SpellstepsOptions.minimap.hide and dbIconState.shown == true)
        local savedOptions = { minimapAngle = 30, showMinimap = false }
        addon.NormalizeOptions(savedOptions)
        assert(savedOptions.minimap.minimapPos == 30 and savedOptions.minimap.hide == true)
        assert(savedOptions.minimapAngle == nil and savedOptions.showMinimap == nil)
        local freshOptions = {}
        addon.NormalizeOptions(freshOptions)
        assert(freshOptions.minimap.minimapPos == 215 and freshOptions.minimap.hide == false)
        assert(not SpellstepsConfig.shown)
        launcher.OnClick()
        assert(SpellstepsConfig.shown)
        local tooltipLines = 0
        launcher.OnTooltipShow({ AddLine = function() tooltipLines = tooltipLines + 1 end })
        assert(tooltipLines == 2)

        local swatch
        for _, f in ipairs(frames) do
            if f.width == 56 and f.scripts.OnClick then swatch = f break end
        end
        assert(swatch)
        swatch.scripts.OnClick(swatch)
        colorInfo.swatchFunc()
        local color = SpellstepsOptions.bgColor
        assert(color[1] == 0.2 and color[2] == 0.3 and color[3] == 0.4 and color[4] == 0.5)
        colorInfo.cancelFunc()
        assert(SpellstepsOptions.bgColor[4] == defaults.bgColor[4])

        local w, h = addon.PanelSize()
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        assert(SpellstepsOptions.anchor == "CENTER" and SpellstepsOptions.x == 0 and SpellstepsOptions.y == -145)
        addon.SetAnchor("TOPLEFT")
        assert(SpellstepsOptions.anchor == "TOPLEFT")
        assert(SpellstepsOptions.x == (sw - w) / 2 and SpellstepsOptions.y == -145 + (h - sh) / 2)
        local startX, startY = SpellstepsOptions.x, SpellstepsOptions.y
        assert(clickButton("^") and SpellstepsOptions.y == startY + 1 and SpellstepsOptions.x == startX)
        assert(clickButton(">") and SpellstepsOptions.x == startX + 1)
        addon.CenterPopup(true, false)
        assert(SpellstepsOptions.x == (sw - w) / 2 and SpellstepsOptions.y == startY + 1)
        addon.CenterPopup(false, true)
        assert(SpellstepsOptions.y == (sh - h) * -0.5)
        addon.SetAnchor("CENTER")
        addon.CenterPopup(true, true)
        assert(SpellstepsOptions.x == 0 and SpellstepsOptions.y == 0)
        assert(findSlider(-2000, 2000) and findSlider(-1200, 1200), "offset sliders")
        assert(clickButton(addon.L.LayerHigh) and SpellstepsOptions.strata == "HIGH")
        assert(clickButton(addon.L.ResetPosition))
        assert(SpellstepsOptions.anchor == "CENTER" and SpellstepsOptions.x == 0 and SpellstepsOptions.y == -145)
        assert(clickButton(addon.L.List) and SpellstepsOptions.style == "list")
        assert(clickButton(addon.L.ActionBar) and SpellstepsOptions.style == "bar")
        assert(clickButton(addon.L.Overlay) and SpellstepsOptions.style == "overlay")
        assert(iconSizeSlider.mouse == false and swatch.mouse == false, "overlay should disable child controls")
        assert(clickButton(addon.L.List) and SpellstepsOptions.style == "list")
        assert(iconSizeSlider.mouse == true and swatch.mouse == true)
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
        local slotDrop
        for _, f in ipairs(frames) do
            if f.scripts.OnReceiveDrag then slotDrop = f break end
        end
        assert(slotDrop, locale .. " " .. class .. ": missing slot drop target")
        local expectedField, expectedID
        if class == "ROGUE" then
            cursor, expectedField, expectedID = { "item", 8928 }, "itemID", 8928
        else
            cursor, expectedField, expectedID = { "spell", 1, "spell", 999, 999 }, "spellID", 999
        end
        slotDrop.scripts.OnReceiveDrag(slotDrop)
        assert(SpellstepsSlots[1][1][expectedField] == expectedID and cursor == nil)
        assert(addon.ResetSlot(1, 1) and SpellstepsSlots[1][1] == nil)
        cursor = { "item", 1 }
        slotDrop.scripts.OnReceiveDrag(slotDrop)
        assert(SpellstepsSlots[1][1] == nil)
        cursor = nil
        SlashCmdList.SPELLSTEPS("icon 1 1 42")
        assert(SpellstepsSlots[1][1].iconID == 42)
        SlashCmdList.SPELLSTEPS("icon 1 1 0")
        assert(SpellstepsSlots[1][1] == nil)
        assert(#messages > 0)
        macros[1].body = "user macro"
        events.scripts.OnEvent(events, "SPELLS_CHANGED")
        SlashCmdList.SPELLSTEPS("macros")
        assert(macros[1].body == "user macro")
        assert(messages[#messages] == "Spellsteps | " .. addon.L.MacrosSkipped:format(1))
    end
end
