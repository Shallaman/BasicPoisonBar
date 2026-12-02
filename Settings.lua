local _, addon = ...

function addon.CreateSettings()
    local panel = CreateFrame("Frame")
    local filters = {}
    local function textAt(text, font, x, y)
        local label = panel:CreateFontString(nil, "ARTWORK", font)
        label:SetPoint("TOPLEFT", x, y)
        label:SetText(text)
        return label
    end
    textAt("Basic Poison Bar", "GameFontNormalLarge", 16, -16)
    textAt("Move the bar using its handle in Edit Mode or unlock it here.", "GameFontHighlight", 16, -48)
    local unlock = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    unlock:SetPoint("TOPLEFT", 12, -68)
    textAt("Unlock bar", "GameFontHighlight", 48, -78)
    unlock:SetScript("OnClick", function(self) addon.SetUnlocked(self:GetChecked()) end)

    textAt("Low-stock pill", "GameFontNormal", 16, -118)
    local style = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
    style:SetPoint("TOPLEFT", 112, -110)
    style:SetWidth(135)
    local function styleMenu(_, menu)
        local function choice(key, label)
            menu:CreateRadio(label, function()
                local db = addon.GetPrefs()
                return db and (db.warningStyle or "subtle") == key
            end, function()
                local db = addon.GetPrefs()
                if db then
                    db.warningStyle = key
                    addon.RefreshWarning()
                    addon.RefreshSettings()
                end
            end)
        end
        choice("off", "Off")
        choice("subtle", "Subtle")
        choice("prominent", "Prominent")
    end
    textAt("Warn below", "GameFontHighlight", 264, -118)
    local threshold = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    threshold:SetPoint("TOPLEFT", 350, -111)
    threshold:SetSize(42, 26)
    threshold:SetNumeric(true)
    threshold:SetMaxLetters(3)
    threshold:SetAutoFocus(false)
    threshold:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    threshold:SetScript("OnEscapePressed", function(self)
        local db = addon.GetPrefs()
        self:SetNumber(db and db.warningThreshold or addon.defaultThreshold)
        self:ClearFocus()
    end)
    threshold:SetScript("OnEditFocusLost", function(self)
        local db = addon.GetPrefs()
        local value = tonumber(self:GetText())
        if db and value and value >= 1 and value <= 999 then db.warningThreshold = value end
        self:SetNumber(db and db.warningThreshold or addon.defaultThreshold)
        addon.RefreshWarning()
    end)

    textAt("Poison duration", "GameFontNormal", 16, -158)
    local timer = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
    timer:SetPoint("TOPLEFT", 138, -150)
    timer:SetWidth(180)
    local timerPreview = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    timerPreview:SetPoint("LEFT", timer, "RIGHT", 12, 0)
    local function timerMenu(_, menu)
        local function choice(key, label)
            menu:CreateRadio(label, function()
                local db = addon.GetPrefs()
                return db and (db.timerStyle or "clock") == key
            end, function()
                local db = addon.GetPrefs()
                if db then
                    db.timerStyle = key
                    addon.RefreshTimers()
                    addon.RefreshSettings()
                end
            end)
        end
        choice("clock", "Minutes and seconds")
        choice("blizzard", "Blizzard abbreviated")
        choice("off", "Hidden")
    end
    textAt("Missing poison", "GameFontNormal", 16, -196)
    local missing = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
    missing:SetPoint("TOPLEFT", 138, -188)
    missing:SetWidth(180)
    local sample = CreateFrame("Frame", nil, panel)
    sample:SetSize(28, 28)
    sample:SetPoint("LEFT", missing, "RIGHT", 12, 0)
    local sampleIcon = sample:CreateTexture(nil, "ARTWORK")
    sampleIcon:SetAllPoints()
    sampleIcon:SetTexture(132321)
    local sampleOverlay, sampleAnimation, sampleFade = addon.CreateMissingIndicator(sample)
    local function missingMenu(_, menu)
        local function choice(key, label)
            menu:CreateRadio(label, function()
                local db = addon.GetPrefs()
                return db and (db.missingStyle or "off") == key
            end, function()
                local db = addon.GetPrefs()
                if db then
                    db.missingStyle = key
                    addon.RefreshTimers()
                    addon.RefreshSettings()
                end
            end)
        end
        choice("off", "Off")
        choice("subtle", "Subtle flash")
        choice("aggressive", "Aggressive flash")
        choice("static", "Static red")
    end
    local fallback = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    fallback:SetPoint("TOPLEFT", 12, -218)
    textAt("Use lower rank if selected rank is unavailable", "GameFontHighlight", 48, -228)
    fallback:SetScript("OnClick", function(self)
        local db = addon.GetPrefs()
        if db then db.allowLower = self:GetChecked() and true or nil end
    end)
    textAt("Poisons shown in each weapon menu", "GameFontNormal", 16, -263)
    textAt("Right-click a poison in the menu to choose a carried rank.", "GameFontHighlightSmall", 16, -287)
    textAt("Main hand", "GameFontNormal", 172, -315)
    textAt("Off hand", "GameFontNormal", 270, -315)
    for i, family in ipairs(addon.families) do
        local y = -335 - (i - 1) * 26
        local icon = panel:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("TOPLEFT", 16, y - 3)
        icon:SetTexture(C_Item.GetItemIconByID(family[1][1]))
        icon:SetTexCoord(.07, .93, .07, .93)
        textAt(family.key, "GameFontHighlight", 42, y - 6)
        for column, slot in ipairs({16, 17}) do
            local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
            check:SetSize(26, 26)
            check:SetPoint("TOPLEFT", 187 + (column - 1) * 94, y)
            filters[#filters + 1] = {check = check, slot = slot, key = family.key}
            check:SetScript("OnClick", function(self)
                local db = addon.GetPrefs()
                if not db then return end
                local prefs = db[slot]
                prefs.hidden[family.key] = not self:GetChecked() or nil
                addon.FiltersChanged(slot, family.key)
            end)
        end
    end
    function addon.RefreshSettings()
        local db = addon.GetPrefs()
        unlock:SetEnabled(db ~= nil)
        fallback:SetEnabled(db ~= nil)
        fallback:SetChecked(db and db.allowLower or false)
        style:SetEnabled(db ~= nil)
        style:SetupMenu(styleMenu)
        timer:SetEnabled(db ~= nil)
        timer:SetupMenu(timerMenu)
        missing:SetEnabled(db ~= nil)
        missing:SetupMenu(missingMenu)
        addon.SetMissingIndicator(sampleOverlay, sampleAnimation, sampleFade, db and db.missingStyle, db ~= nil)
        local example = addon.FormatDuration(125, db and db.timerStyle)
        timerPreview:SetText(example ~= "" and ("Example: " .. example) or "Example: hidden")
        threshold:SetNumber(db and db.warningThreshold or addon.defaultThreshold)
        threshold:SetEnabled(db ~= nil and db.warningStyle ~= "off")
        for _, filter in ipairs(filters) do
            filter.check:SetEnabled(db ~= nil)
            filter.check:SetChecked(db ~= nil and not db[filter.slot].hidden[filter.key])
        end
    end
    panel:SetScript("OnShow", addon.RefreshSettings)
    panel:SetScript("OnHide", function() sampleAnimation:Stop(); sampleOverlay:Hide() end)
    addon.RefreshSettings()
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "Basic Poison Bar"))
end
