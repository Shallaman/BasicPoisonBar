local _, addon = ...

function addon.CreateSettings()
    local panel = CreateFrame("Frame")
    local filters, dropdowns = {}, {}
    local function label(text, font, x, y)
        local field = panel:CreateFontString(nil, "ARTWORK", font)
        field:SetPoint("TOPLEFT", x, y)
        field:SetText(text)
        return field
    end

    label("Basic Poison Bar", "GameFontNormalLarge", 16, -16)
    local unlock = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    unlock:SetPoint("TOPRIGHT", -110, -12)
    local unlockText = unlock:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    unlockText:SetPoint("LEFT", unlock, "RIGHT", 2, 0)
    unlockText:SetText("Unlock bar")
    unlock:SetScript("OnClick", function(self) addon.SetUnlocked(self:GetChecked()) end)

    label("Display", "GameFontNormalLarge", 16, -54)
    local function dropdown(title, x, key, default, options, changed)
        label(title, "GameFontNormal", x, -84)
        local control = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
        control:SetPoint("TOPLEFT", x, -104)
        control:SetWidth(160)
        local function menu(_, root)
            for _, option in ipairs(options) do
                root:CreateRadio(option[2], function()
                    local db = addon.GetPrefs()
                    return db and (db[key] or default) == option[1]
                end, function()
                    local db = addon.GetPrefs()
                    if db then
                        db[key] = option[1]
                        changed()
                        addon.RefreshSettings()
                    end
                end)
            end
        end
        dropdowns[#dropdowns + 1] = { control = control, menu = menu }
        return control
    end

    local layout = dropdown("Bar icon", 16, "iconLayout", "weapon", {
        {"weapon", "Weapon + poison"}, {"poison", "Poison"},
        {"poisonWeapon", "Poison + weapon"},
    }, addon.RefreshTimers)
    local timer = dropdown("Poison duration", 204, "timerStyle", "clock", {
        {"clock", "Minutes and seconds"}, {"blizzard", "Blizzard abbreviated"}, {"off", "Hidden"},
    }, addon.RefreshTimers)
    local missing = dropdown("Missing poison", 392, "missingStyle", "off", {
        {"off", "Off"}, {"subtle", "Subtle flash"}, {"aggressive", "Aggressive flash"}, {"static", "Static red"},
    }, addon.RefreshTimers)

    local sample = CreateFrame("Frame", nil, panel)
    sample:SetSize(34, 34)
    sample:SetPoint("TOPLEFT", 20, -138)
    local sampleIcon = sample:CreateTexture(nil, "ARTWORK")
    sampleIcon:SetAllPoints()
    local sampleBadge = sample:CreateTexture(nil, "OVERLAY")
    sampleBadge:SetSize(15, 15)
    sampleBadge:SetPoint("TOPRIGHT")
    local timerPreview = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    timerPreview:SetPoint("TOPLEFT", 208, -144)
    local missingSample = CreateFrame("Frame", nil, panel)
    missingSample:SetSize(28, 28)
    missingSample:SetPoint("TOPLEFT", 396, -138)
    local missingIcon = missingSample:CreateTexture(nil, "ARTWORK")
    missingIcon:SetAllPoints()
    missingIcon:SetTexture(132321)
    local missingOverlay, missingAnimation, missingFade = addon.CreateMissingIndicator(missingSample)

    label("Low-stock pill", "GameFontNormal", 16, -190)
    local style = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
    style:SetPoint("TOPLEFT", 16, -210)
    style:SetWidth(160)
    local function styleMenu(_, menu)
        for _, option in ipairs({{"off", "Off"}, {"subtle", "Subtle"}, {"prominent", "Prominent"}}) do
            menu:CreateRadio(option[2], function()
                local db = addon.GetPrefs()
                return db and (db.warningStyle or "subtle") == option[1]
            end, function()
                local db = addon.GetPrefs()
                if db then db.warningStyle = option[1]; addon.RefreshWarning(); addon.RefreshSettings() end
            end)
        end
    end
    label("Warn below", "GameFontNormal", 204, -190)
    local threshold = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    threshold:SetPoint("TOPLEFT", 210, -213)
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
        local db, value = addon.GetPrefs(), tonumber(self:GetText())
        if db and value and value >= 1 and value <= 999 then db.warningThreshold = value end
        self:SetNumber(db and db.warningThreshold or addon.defaultThreshold)
        addon.RefreshWarning()
    end)

    local fallback = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    fallback:SetPoint("TOPLEFT", 280, -210)
    local fallbackLabel = fallback:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fallbackLabel:SetPoint("LEFT", fallback, "RIGHT", 2, 0)
    fallbackLabel:SetText("Use lower rank when unavailable")
    fallback:SetScript("OnClick", function(self)
        local db = addon.GetPrefs()
        if db then
            db.allowLower = self:GetChecked() and true or nil
            addon.UpdateActions()
        end
    end)

    local hide = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    hide:SetPoint("TOPLEFT", 12, -246)
    local hideLabel = hide:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    hideLabel:SetPoint("LEFT", hide, "RIGHT", 2, 0)
    hideLabel:SetText("Hide coated weapons above")
    local hideMinutes = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    hideMinutes:SetPoint("LEFT", hideLabel, "RIGHT", 10, 0)
    hideMinutes:SetSize(42, 26)
    hideMinutes:SetNumeric(true)
    hideMinutes:SetMaxLetters(3)
    hideMinutes:SetAutoFocus(false)
    local minutesLabel = hideMinutes:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    minutesLabel:SetPoint("LEFT", hideMinutes, "RIGHT", 5, 0)
    minutesLabel:SetText("minutes")
    hide:SetScript("OnClick", function(self)
        local db = addon.GetPrefs()
        if db then
            db.hideActive = self:GetChecked() and true or nil
            addon.RefreshTimers()
            addon.RefreshSettings()
        end
    end)
    hideMinutes:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    hideMinutes:SetScript("OnEscapePressed", function(self)
        local db = addon.GetPrefs()
        self:SetNumber(db and db.hideMinutes or 10)
        self:ClearFocus()
    end)
    hideMinutes:SetScript("OnEditFocusLost", function(self)
        local db, value = addon.GetPrefs(), tonumber(self:GetText())
        if db and value and value >= 1 and value <= 999 then db.hideMinutes = value end
        self:SetNumber(db and db.hideMinutes or 10)
        addon.RefreshTimers()
        addon.RefreshSettings()
    end)
    local hideExample = label("", "GameFontHighlightSmall", 48, -279)

    label("Poison preferences", "GameFontNormalLarge", 16, -310)
    label("Click an icon to include it in that hand's menu.", "GameFontHighlightSmall", 16, -332)
    label("Shift-click a poison in the menu to apply it once.", "GameFontHighlightSmall", 290, -332)
    for column, slot in ipairs({16, 17}) do
        local x = column == 1 and 16 or 270
        label(slot == 16 and "Main hand" or "Off hand", "GameFontNormal", x, -360)
        for i, family in ipairs(addon.families) do
            local row, col = math.floor((i - 1) / 3), (i - 1) % 3
            local button = CreateFrame("Button", nil, panel)
            button:SetSize(36, 36)
            button:SetPoint("TOPLEFT", x + col * 48, -383 - row * 44)
            local icon = button:CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints()
            icon:SetTexture(C_Item.GetItemIconByID(family[1][1]))
            icon:SetTexCoord(.07, .93, .07, .93)
            local disabled = button:CreateTexture(nil, "OVERLAY")
            disabled:SetAllPoints()
            disabled:SetColorTexture(0, 0, 0, .7)
            local mark = button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            mark:SetPoint("CENTER")
            mark:SetText("X")
            button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            button:SetScript("OnClick", function()
                local db = addon.GetPrefs()
                if not db then return end
                local hand = db[slot]
                hand.hidden[family.key] = not hand.hidden[family.key] or nil
                addon.FiltersChanged(slot, family.key)
                addon.RefreshSettings()
            end)
            button:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(family[1][1])
                local db = addon.GetPrefs()
                GameTooltip:AddLine(db and db[slot].hidden[family.key] and "Hidden from menu" or "Shown in menu", 1, 1, 1)
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", GameTooltip_Hide)
            filters[#filters + 1] = {button = button, disabled = disabled, mark = mark, slot = slot, key = family.key}
        end
    end

    function addon.RefreshSettings()
        local db = addon.GetPrefs()
        unlock:SetEnabled(db ~= nil)
        fallback:SetEnabled(db ~= nil)
        fallback:SetChecked(db and db.allowLower or false)
        hide:SetEnabled(db ~= nil)
        hide:SetChecked(db and db.hideActive or false)
        hideMinutes:SetEnabled(db ~= nil and db.hideActive == true)
        hideMinutes:SetNumber(db and db.hideMinutes or 10)
        hideExample:SetText(db and db.hideActive and (15 > (db.hideMinutes or 10))
            and "15-minute example: hidden until hovered" or "15-minute example: visible")
        style:SetEnabled(db ~= nil)
        style:SetupMenu(styleMenu)
        for _, entry in ipairs(dropdowns) do
            entry.control:SetEnabled(db ~= nil)
            entry.control:SetupMenu(entry.menu)
        end
        threshold:SetNumber(db and db.warningThreshold or addon.defaultThreshold)
        threshold:SetEnabled(db ~= nil and db.warningStyle ~= "off")
        local mode = db and db.iconLayout or "weapon"
        local weapon, poison = 132321, C_Item.GetItemIconByID(6947)
        sampleIcon:SetTexture(mode == "weapon" and weapon or poison)
        sampleBadge:SetTexture(mode == "poisonWeapon" and weapon or poison)
        sampleBadge:SetShown(mode ~= "poison")
        local example = addon.FormatDuration(125, db and db.timerStyle)
        timerPreview:SetText(example ~= "" and ("Example: " .. example) or "Example: hidden")
        addon.SetMissingIndicator(missingOverlay, missingAnimation, missingFade, db and db.missingStyle, db ~= nil)
        for _, filter in ipairs(filters) do
            local hidden = not db or db[filter.slot].hidden[filter.key]
            filter.button:SetEnabled(db ~= nil)
            filter.disabled:SetShown(not not hidden)
            filter.mark:SetShown(not not hidden)
        end
    end
    panel:SetScript("OnShow", addon.RefreshSettings)
    panel:SetScript("OnHide", function() missingAnimation:Stop(); missingOverlay:Hide() end)
    addon.RefreshSettings()
    local hub = BasicSeriesSettings
    if not (type(hub) == "table" and hub.version == 1 and type(hub.RegisterPanel) == "function"
        and hub.RegisterPanel("BasicPoisonBar", panel, "Basic Poison Bar")) then
        Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "Basic Poison Bar"))
    end
end
