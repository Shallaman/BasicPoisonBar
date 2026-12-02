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

    textAt("Poisons shown in each weapon menu", "GameFontNormal", 16, -120)
    textAt("Only carried, level-appropriate ranks appear on the bar.", "GameFontHighlightSmall", 16, -144)
    textAt("Main hand", "GameFontNormal", 172, -172)
    textAt("Off hand", "GameFontNormal", 270, -172)
    for i, family in ipairs(addon.families) do
        local y = -192 - (i - 1) * 26
        textAt(family.key, "GameFontHighlight", 16, y - 6)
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
        for _, filter in ipairs(filters) do
            filter.check:SetEnabled(db ~= nil)
            filter.check:SetChecked(db ~= nil and not db[filter.slot].hidden[filter.key])
        end
    end
    panel:SetScript("OnShow", addon.RefreshSettings)
    addon.RefreshSettings()
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "Basic Poison Bar"))
end
