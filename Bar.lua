local _, addon = ...
local rogue = select(2, UnitClass("player")) == "ROGUE"
local preview
local visuals
local function prefs()
    return preview and preview.prefs or (rogue and BasicPoisonBarDB or nil)
end
addon.GetPrefs = prefs

local slots = {16, 17}
local hands, stock, totals, ranks = {}, {}, {}, {}
local combatMenus = {}
local expanded
local bar = CreateFrame("Frame", nil, UIParent)
bar:Hide()
bar:SetSize(94, 44)
bar:SetMovable(true)
bar:SetClampedToScreen(true)
bar:SetDontSavePosition(true)
local previewLabel = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
previewLabel:SetPoint("TOP", bar, "BOTTOM", 0, -16)
previewLabel:SetText("Poison preview")
previewLabel:Hide()
local handle = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
handle:SetSize(130, 22)
handle:SetPoint("TOP", bar, "BOTTOM", 0, -16)
handle:SetText("Drag Poison Bar")
handle:RegisterForDrag("LeftButton")
handle:Hide()

local pill = CreateFrame("Frame", nil, bar)
pill:SetHeight(18)
pill:SetPoint("TOP", bar, "BOTTOM", 0, -16)
local fill = pill:CreateTexture(nil, "BACKGROUND")
fill:SetPoint("TOPLEFT", 9, 0)
fill:SetPoint("BOTTOMRIGHT", -9, 0)
local ends = {}
for _, edge in ipairs({"LEFT", "RIGHT"}) do
    local cap = pill:CreateTexture(nil, "BACKGROUND")
    cap:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    cap:SetSize(18, 18)
    cap:SetPoint(edge)
    ends[#ends + 1] = cap
end
local warning = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
warning:SetPoint("CENTER")
pill:Hide()

addon.defaultThreshold = 5
function addon.RefreshWarning()
    local db = prefs()
    if not db or db.warningStyle == "off" then pill:Hide(); return end
    local labels, seen = {}, {}
    for _, slot in ipairs(slots) do
        local key = db[slot].selected
        if key and not seen[key] then
            seen[key] = true
            local count
            if preview then
                count = 0
                for _, rank in ipairs(ranks[key] or {}) do count = count + rank.count end
            else count = totals[key] end
            if count and count < (db.warningThreshold or addon.defaultThreshold) then
                labels[#labels + 1] = key .. " " .. count
            end
        end
    end
    if #labels == 0 then pill:Hide(); return end
    local bright = db.warningStyle == "prominent"
    local r, g, b = .14, .13, .11
    if bright then r, g, b = .57, .22, .04 end
    fill:SetColorTexture(r, g, b)
    for _, cap in ipairs(ends) do cap:SetVertexColor(r, g, b) end
    warning:SetText("Low: " .. table.concat(labels, "  /  "))
    pill:SetWidth(math.ceil(warning:GetStringWidth()) + 22)
    pill:SetAlpha(bright and 1 or .82)
    pill:Show()
end

local function scanStock()
    if preview then stock, ranks = preview.stock, preview.ranks else stock, totals, ranks = addon.ScanStock() end
    addon.RefreshWarning()
end

local editing, unlocked
local function updateVisibility(button, seconds, poisoned)
    local db = prefs()
    local hidden = db.hideActive and poisoned and seconds and seconds > (db.hideMinutes or 10) * 60
    hidden = hidden and not button.hovered and not editing and not unlocked
    button.visual:SetAlpha(hidden and 0 or 1)
end
local function stopMoving()
    if not bar.dragging then return end
    bar:StopMovingOrSizing()
    bar.dragging = false
    bar.altDragging = false
    local x, y = bar:GetCenter()
    local cx, cy = UIParent:GetCenter()
    local db = prefs()
    db.x, db.y = x - cx, y - cy
end
local function beginAltDrag()
    if IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown() and not InCombatLockdown() then
        bar:StartMoving()
        bar.dragging, bar.altDragging = true, true
    end
end
local function movement()
    local canMove = (editing or unlocked) and not InCombatLockdown()
    if not canMove and (not bar.altDragging or InCombatLockdown()) then stopMoving() end
    handle:SetShown(not not canMove)
    if preview then handle:SetText("Drag Poison Preview") else handle:SetText("Drag Poison Bar") end
    previewLabel:SetShown(preview ~= nil and not canMove)
    pill:ClearAllPoints()
    pill:SetPoint("TOP", bar, "BOTTOM", 0, canMove and -40 or preview and -32 or -16)
end
handle:SetScript("OnDragStart", function()
    if not InCombatLockdown() then bar:StartMoving(); bar.dragging, bar.altDragging = true, false end
end)
handle:SetScript("OnDragStop", stopMoving)
function addon.SetUnlocked(value)
    unlocked = value
    movement()
    addon.RefreshTimers()
end

local menu = CreateFrame("Frame", nil, UIParent, rogue and "BackdropTemplate,SecureHandlerStateTemplate" or "BackdropTemplate")
if rogue then
    menu:SetAttribute("_onstate-combat", 'if newstate == "1" then self:Hide() end')
    RegisterStateDriver(menu, "combat", "[combat] 1; 0")
end
menu:SetFrameStrata("DIALOG")
menu:SetClampedToScreen(true)
menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
menu:SetBackdropColor(.06,.06,.07,.97)
menu:EnableMouse(true)
menu:Hide()
local empty = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
empty:SetPoint("CENTER")
empty:SetText("No eligible poisons in bags")
local rows = {}
local rankRows = {}
local prepareTemporary, finishTemporary, updateActions

local function renderMenu()
    if not menu:IsShown() then return end
    local prefs = prefs()[menu.slot]
    local n = 0
    for _, row in ipairs(rankRows) do row:Hide(); row.family = nil end
    for i, family in ipairs(addon.families) do
        local row, item = rows[i], stock[family.key]
        if item and not prefs.hidden[family.key] then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 5, -5 - n * 27)
            row.icon:SetTexture(C_Item.GetItemIconByID(item.id))
            row.name:SetText(item.name)
            row.count:SetText(item.count)
            if prefs.selected == family.key then row:LockHighlight() else row:UnlockHighlight() end
            row:Show()
            n = n + 1
            if expanded == family.key then
                for rankIndex, rank in ipairs(ranks[family.key] or {}) do
                    local choice = rankRows[rankIndex]
                    choice:ClearAllPoints()
                    choice:SetPoint("TOPLEFT", 17, -5 - n * 27)
                    choice.name:SetText(rank.name .. " (Rank " .. rank.rank .. ")")
                    choice.count:SetText(rank.count)
                    choice.itemID = rank.id
                    choice.family = family.key
                    choice:Show()
                    n = n + 1
                end
            end
        else
            row:Hide()
        end
    end
    empty:SetShown(n == 0)
    menu:SetSize(223, 10 + math.max(1, n) * 27)
end

for i, family in ipairs(addon.families) do
    local row = CreateFrame("Button", nil, menu, rogue and "SecureActionButtonTemplate" or nil)
    rows[i] = row
    row:SetSize(213, 26)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(23, 23)
    row.icon:SetPoint("LEFT", 2, 0)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    row.count:SetPoint("RIGHT", -4, 0)
    row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(family.key .. " Poison")
        GameTooltip:AddLine("Click to set preference.", 1, 1, 1)
        GameTooltip:AddLine("Shift-click to apply once.", 1, 1, 1)
        GameTooltip:AddLine("Right-click to choose a rank.", 1, 1, 1)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:HookScript("PreClick", function(self, mouse) prepareTemporary(self, mouse, family.key) end)
    row:HookScript("PostClick", function(self, mouse)
        if mouse == "LeftButton" and IsShiftKeyDown() then
            finishTemporary(self, family.key)
            return
        end
        if mouse == "RightButton" then
            for _, rankRow in ipairs(rankRows) do rankRow:Hide(); rankRow.family = nil end
            expanded = expanded == family.key and nil or family.key
            renderMenu()
            return
        end
        prefs()[menu.slot].selected = family.key
        prefs()[menu.slot].rankID = nil
        addon.RefreshWarning()
        if not preview then updateActions() end
        menu:Hide()
    end)
end

for i = 1, 6 do
    local row = CreateFrame("Button", nil, menu, rogue and "SecureActionButtonTemplate" or nil)
    rankRows[i] = row
    row:SetSize(200, 26)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", 3, 0)
    row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    row.count:SetPoint("RIGHT", -4, 0)
    row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        GameTooltip:AddLine("Click to set preference. Shift-click to apply once.", 1, 1, 1)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:RegisterForClicks("LeftButtonUp")
    row:HookScript("PreClick", function(self, mouse) prepareTemporary(self, mouse, self.family, self.itemID) end)
    row:HookScript("PostClick", function(self, mouse)
        if mouse == "LeftButton" and IsShiftKeyDown() then
            finishTemporary(self, self.family)
            return
        end
        local hand = prefs()[menu.slot]
        hand.selected, hand.rankID = self.family, self.itemID
        expanded = nil
        addon.RefreshWarning()
        if not preview then updateActions() end
        menu:Hide()
    end)
    row:Hide()
end

local function selectedStock(hand)
    local available = ranks[hand.selected] or {}
    if not hand.rankID then return available[1] end
    local desired
    for _, family in ipairs(addon.families) do
        if family.key == hand.selected then
            for i, rank in ipairs(family) do if rank[1] == hand.rankID then desired = i end end
        end
    end
    for _, rank in ipairs(available) do
        if rank.id == hand.rankID or (prefs().allowLower and desired and rank.rank < desired) then return rank end
    end
end

function addon.FiltersChanged(slot, family)
    local prefs = prefs()[slot]
    if prefs.hidden[family] and prefs.selected == family then prefs.selected = nil end
    if not preview then updateActions() end
    addon.RefreshWarning()
    renderMenu()
end

local function equippedWeapon(slot)
    local id = GetInventoryItemID("player", slot)
    if not id then return end
    local _, _, _, equip = C_Item.GetItemInfoInstant(id)
    return equip == "INVTYPE_WEAPON" or equip == "INVTYPE_WEAPONMAINHAND"
        or equip == "INVTYPE_WEAPONOFFHAND" or equip == "INVTYPE_2HWEAPON"
end

local function disarm(button)
    button:SetAttribute("type1", nil)
    button:SetAttribute("item1", nil)
    button:SetAttribute("target-slot1", nil)
    button:SetAttribute("*type1", nil)
    button:SetAttribute("*item1", nil)
    button:SetAttribute("*target-slot1", nil)
end

updateActions = function()
    if preview or not rogue or InCombatLockdown() then return end
    for _, slot in ipairs(slots) do
        local button = hands[slot]
        if button then
            disarm(button)
            local hand = BasicPoisonBarDB[slot]
            local item = hand.selected and not hand.hidden[hand.selected] and selectedStock(hand)
            if item and equippedWeapon(slot) then
                button:SetAttribute("item1", "item:" .. item.id)
                button:SetAttribute("target-slot1", slot)
                button:SetAttribute("type1", "item")
            end
            local combatMenu = combatMenus[slot]
            local count = 0
            local handEnabled = equippedWeapon(slot)
            for _, row in ipairs(combatMenu.rows) do
                local family = row.family
                local available
                if handEnabled and not hand.hidden[family] then
                    for _, rank in ipairs(ranks[family] or {}) do
                        if rank.id == row.itemID then available = rank; break end
                    end
                end
                row:ClearAllPoints()
                row:SetAttribute("shift-type1", available and "item" or nil)
                row:SetAttribute("shift-item1", available and ("item:" .. row.itemID) or nil)
                row:SetAttribute("shift-target-slot1", available and slot or nil)
                if available then
                    row:SetPoint("TOPLEFT", 5, -5 - count * 26)
                    row.name:SetText(available.name)
                    row.count:SetText(available.count)
                    row:Show()
                    count = count + 1
                else
                    row:Hide()
                end
            end
            combatMenu.empty:SetShown(count == 0)
            combatMenu:SetHeight(10 + math.max(count, 1) * 26)
        end
    end
end
addon.UpdateActions = updateActions

prepareTemporary = function(button, mouse, family, exactID)
    button.temporaryItem = nil
    if mouse ~= "LeftButton" or not IsShiftKeyDown() or InCombatLockdown() then return end
    if not preview then
        disarm(button)
        if not equippedWeapon(menu.slot) or SpellIsTargeting() or CursorHasItem() or CursorHasSpell() then return end
        scanStock()
    end
    local item
    for _, rank in ipairs(ranks[family] or {}) do
        if not exactID or rank.id == exactID then item = rank; break end
    end
    if not item then return end
    button.temporaryItem = item
    if not preview then
        button:SetAttribute("*item1", "item:" .. item.id)
        button:SetAttribute("*target-slot1", menu.slot)
        button:SetAttribute("*type1", "item")
    end
end

finishTemporary = function(button, family)
    local item = button.temporaryItem
    if not InCombatLockdown() and not preview then disarm(button) end
    if not item then
        UIErrorsFrame:AddMessage("Poison is unavailable or the weapon cannot be targeted.", 1, .8, .2)
        return
    end
    if preview then
        preview.applied[menu.slot] = { id = item.id, expires = GetTime() + 1800 }
        item.count = item.count - 1
        if item.count == 0 then
            for i, rank in ipairs(ranks[family]) do
                if rank == item then table.remove(ranks[family], i); break end
            end
            stock[family] = ranks[family][1]
        end
        addon.RefreshEnchant(hands[menu.slot])
        addon.RefreshWarning()
    end
    button.temporaryItem = nil
    menu:Hide()
end

local function prepare(button, mouse)
    if preview or not rogue or InCombatLockdown() then return end
    if mouse ~= "LeftButton" then return end
    if IsAltKeyDown() then return end
    menu:Hide()
    if SpellIsTargeting() or CursorHasItem() or CursorHasSpell() then disarm(button); return end
    local prefs = BasicPoisonBarDB[button.slot]
    if not prefs.selected or prefs.hidden[prefs.selected] then
        UIErrorsFrame:AddMessage("Right-click this weapon to choose a poison.", 1, .8, .2)
        return
    end
    scanStock()
    updateActions()
    local item = selectedStock(prefs)
    if not item then
        UIErrorsFrame:AddMessage("No usable rank of the selected poison in your bags.", 1, .8, .2)
        return
    end
end

local function afterClick(button, mouse)
    if mouse == "LeftButton" and IsAltKeyDown() then return end
    if InCombatLockdown() then
        return
    end
    if preview and mouse == "LeftButton" then
        menu:Hide()
        local family = preview.prefs[button.slot].selected
        local item = selectedStock(preview.prefs[button.slot])
        if item then
            preview.applied[button.slot] = { id = item.id, expires = GetTime() + 1800 }
            item.count = item.count - 1
            if item.count == 0 then
                for i, rank in ipairs(ranks[family]) do if rank == item then table.remove(ranks[family], i); break end end
                stock[family] = ranks[family][1]
            end
            addon.RefreshEnchant(button)
            addon.RefreshWarning()
        else
            UIErrorsFrame:AddMessage("Right-click to choose an available sample poison.", 1, .8, .2)
        end
        return
    end
    if mouse ~= "RightButton" then return end
    if menu:IsShown() and menu.slot == button.slot then menu:Hide(); return end
    if not preview and not equippedWeapon(button.slot) then menu:Hide(); return end
    menu.slot = button.slot
    expanded = nil
    for _, row in ipairs(rankRows) do row.family = nil; row:Hide() end
    menu:ClearAllPoints()
    menu:SetPoint("BOTTOM", button, "TOP", 0, 4)
    scanStock()
    updateActions()
    menu:Show()
    renderMenu()
end

function addon.FormatDuration(seconds, mode)
    if not seconds or mode == "off" then return "" end
    if mode == "blizzard" then
        local format, value = SecondsToTimeAbbrev(seconds)
        return string.format(format, value)
    end
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

function addon.CreateMissingIndicator(parent)
    local overlay = parent:CreateTexture(nil, "OVERLAY")
    overlay:SetAllPoints()
    overlay:SetColorTexture(1, .05, .05, .55)
    overlay:Hide()
    local animation = overlay:CreateAnimationGroup()
    animation:SetLooping("BOUNCE")
    local fade = animation:CreateAnimation("Alpha")
    fade:SetFromAlpha(.15)
    fade:SetToAlpha(.65)
    fade:SetDuration(1.2)
    return overlay, animation, fade
end

function addon.SetMissingIndicator(overlay, animation, fade, style, missing)
    animation:Stop()
    overlay:SetAlpha(1)
    if not missing or not style or style == "off" then
        overlay:Hide()
        return
    end
    overlay:Show()
    if style == "static" then
        overlay:SetAlpha(.6)
    else
        fade:SetDuration(style == "aggressive" and .3 or 1.2)
        animation:Play()
    end
end

function addon.RefreshEnchant(button)
    local id, seconds
    local known = true
    if preview then
        local coating = preview.applied[button.slot]
        if coating and coating.expires > GetTime() then
            id, seconds = coating.id, math.ceil(coating.expires - GetTime())
        end
    else
        local info = C_PaperDollInfo.GetTemporaryEnchantmentInfo(button.slot)
        if issecretvalue(info) or (info and issecretvalue(info.enchantID)) then known = false end
        id = not issecretvalue(info) and info and not issecretvalue(info.enchantID) and addon.enchants[info.enchantID]
        if id and not issecretvalue(info.remainingTimeMs) then seconds = math.ceil(info.remainingTimeMs / 1000) end
    end
    local weapon = GetInventoryItemTexture("player", button.slot)
        or "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. (button.slot == 16 and "MainHand" or "SecondaryHand")
    local poison = id and C_Item.GetItemIconByID(id)
    local layout = prefs().iconLayout or "weapon"
    button.icon:SetTexture(poison and layout ~= "weapon" and poison or weapon)
    button.badge:SetTexture(layout == "poisonWeapon" and weapon or poison)
    button.badge:SetShown(poison ~= nil and layout ~= "poison")
    local lower = false
    for _, family in ipairs(addon.families) do
        for i, rank in ipairs(family) do
            if rank[1] == id then
                for nextRank = i + 1, #family do
                    if preview then
                        for _, available in ipairs(ranks[family.key] or {}) do
                            if available.rank == nextRank then lower = true end
                        end
                    else
                        local _, _, _, _, required = C_Item.GetItemInfo(family[nextRank][1])
                        if required and required <= UnitLevel("player") then lower = true end
                    end
                end
            end
        end
    end
    button.chevron:SetShown(not not lower)
    if button.tile then
        local state = id and "active" or "inactive"
        if button.tileState ~= state then
            visuals.IconTileState(button.tile, state, false)
            button.tileState = state
        end
    end
    local missing = known and not id and (preview or (UnitLevel("player") >= 20 and equippedWeapon(button.slot)))
    local style = prefs().missingStyle
    if button.missingActive ~= missing or button.missingStyle ~= style then
        addon.SetMissingIndicator(button.missing, button.missingAnimation, button.missingFade, style, missing)
        button.missingActive, button.missingStyle = missing, style
    end
    local duration = addon.FormatDuration(seconds, prefs().timerStyle)
    button.time:SetText(duration)
    if button.timeBacking then button.timeBacking:SetShown(duration ~= "") end
    updateVisibility(button, seconds, id ~= nil)
end

function addon.RefreshTimers()
    for _, button in pairs(hands) do addon.RefreshEnchant(button) end
end

local function createHand(slot, index)
    local b = CreateFrame("Button", nil, bar, rogue and "SecureActionButtonTemplate" or nil)
    b.slot = slot
    b:SetSize(44, 44)
    b:SetPoint("LEFT", (index - 1) * 50, 0)
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("alt-type1", "")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", beginAltDrag)
    b:SetScript("OnDragStop", stopMoving)
    b.visual = CreateFrame("Frame", nil, b)
    b.visual:SetAllPoints()
    b.visual:EnableMouse(false)
    b.icon = b.visual:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    if visuals then b.tile = visuals.IconTile(b.visual, b.icon) end
    b.missing, b.missingAnimation, b.missingFade = addon.CreateMissingIndicator(b.visual)
    b.badge = b.visual:CreateTexture(nil, "OVERLAY")
    b.badge:SetSize(19, 19)
    b.badge:SetPoint("TOPRIGHT")
    b.chevron = b.visual:CreateTexture(nil, "OVERLAY", nil, 7)
    b.chevron:SetPoint("BOTTOMRIGHT", b.badge, "BOTTOMRIGHT", 1, -3)
    b.chevron:SetSize(8, 3)
    b.chevron:SetColorTexture(1, .12, .12, 1)
    b.chevron:Hide()
    b.time = b.visual:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.time:SetPoint("BOTTOM", 0, 1)
    local font, fontSize = b.time:GetFont()
    if font and fontSize then b.time:SetFont(font, fontSize, "OUTLINE") end
    if visuals and type(visuals.AddTextBacking) == "function" then
        b.timeBacking = visuals.AddTextBacking(b.time)
    end
    local label = b.visual:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOP", b, "BOTTOM", 0, -1)
    label:SetText(slot == 16 and "MH" or "OH")
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:HookScript("PreClick", prepare)
    b:HookScript("PostClick", afterClick)
    b:SetScript("OnEnter", function()
        b.hovered = true
        b.visual:SetAlpha(1)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        if not GameTooltip:SetInventoryItem("player", slot) then GameTooltip:SetText(slot == 16 and "Main hand" or "Off hand") end
        local key = prefs()[slot].selected
        if preview then GameTooltip:AddLine("Preview: sample poisons", 1, .8, .2) end
        GameTooltip:AddLine("Preferred poison: " .. (key or "None"))
        GameTooltip:AddLine("Right-click to choose. Left-click to apply.", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        b.hovered = false
        addon.RefreshEnchant(b)
        GameTooltip_Hide()
    end)
    hands[slot] = b
    if rogue then
        local combatMenu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate,SecureHandlerStateTemplate")
        combatMenus[slot] = combatMenu
        combatMenu:SetSize(223, 36)
        combatMenu:SetPoint("BOTTOM", b, "TOP", 0, 4)
        combatMenu:SetFrameStrata("DIALOG")
        combatMenu:SetClampedToScreen(true)
        combatMenu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
        combatMenu:SetBackdropColor(.06, .06, .07, .97)
        combatMenu:EnableMouse(true)
        combatMenu:Hide()
        combatMenu.empty = combatMenu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        combatMenu.empty:SetPoint("CENTER")
        combatMenu.empty:SetText("No prepared poisons")
        combatMenu.rows = {}
        combatMenu:SetAttribute("_onstate-combat", 'if newstate == "0" then self:Hide() end')
        RegisterStateDriver(combatMenu, "combat", "[combat] 1; 0")
        SecureHandlerWrapScript(b, "PreClick", combatMenu, [[
            if button == "RightButton" and control:GetAttribute("state-combat") == "1" then
                if control:IsShown() then control:Hide() else control:Show() end
            end
        ]])
        for _, family in ipairs(addon.families) do
            for rank = #family, 1, -1 do
                local id = family[rank][1]
                local row = CreateFrame("Button", nil, combatMenu, "SecureActionButtonTemplate")
                row.family, row.itemID = family.key, id
                row:SetSize(213, 25)
                row:RegisterForClicks("LeftButtonUp")
                row:SetAttribute("useOnKeyDown", false)
                row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                local icon = row:CreateTexture(nil, "ARTWORK")
                icon:SetSize(23, 23)
                icon:SetPoint("LEFT", 2, 0)
                icon:SetTexture(C_Item.GetItemIconByID(id))
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
                row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
                row.count:SetPoint("RIGHT", -4, 0)
                row:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetItemByID(id)
                    GameTooltip:AddLine("Shift-click to apply once. Counts are from before combat.", 1, 1, 1)
                    GameTooltip:Show()
                end)
                row:SetScript("OnLeave", GameTooltip_Hide)
                SecureHandlerWrapScript(row, "PostClick", combatMenu, [[
                    if button == "LeftButton" then control:Hide() end
                ]])
                row:Hide()
                combatMenu.rows[#combatMenu.rows + 1] = row
            end
        end
    end
end

local function refresh()
    if not rogue and not preview then return end
    scanStock()
    updateActions()
    for _, slot in ipairs(slots) do
        addon.RefreshEnchant(hands[slot])
    end
    if not preview and menu:IsShown() and not equippedWeapon(menu.slot) then menu:Hide() end
    renderMenu()
end

local events = CreateFrame("Frame")
if rogue then events:RegisterEvent("PLAYER_LOGIN") end
local ready, queued
local ticker
local function placeBar()
    local db = prefs()
    bar:ClearAllPoints()
    bar:SetPoint("CENTER", UIParent, "CENTER", db.x or 0, db.y or -135)
end
local function onEvent(_, event)
    if not rogue and not preview then return end
    if not ready then
        if InCombatLockdown() then events:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
        if rogue then BasicPoisonBarDB = BasicPoisonBarDB or {} end
        local v, hub = BasicSeriesVisuals, BasicSeriesSettings
        if type(v) == "table" and v.version == 1 and type(v.IconTile) == "function" and type(v.IconTileState) == "function"
            and not (type(hub) == "table" and hub.version == 1 and type(hub.IsBasiclyEnabled) == "function" and hub.IsBasiclyEnabled() == false) then
            visuals = v
        end
        for i, slot in ipairs(slots) do
            if rogue then BasicPoisonBarDB[slot] = BasicPoisonBarDB[slot] or { hidden = {} } end
            createHand(slot, i)
        end
        placeBar()
        bar:Show()
        addon.CreateSettings()
        EventRegistry:RegisterCallback("EditMode.Enter", function() editing = true; movement(); addon.RefreshTimers() end, bar)
        EventRegistry:RegisterCallback("EditMode.Exit", function() editing = false; movement(); addon.RefreshTimers() end, bar)
        for _, name in ipairs({"BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP",
            "PLAYER_ENTERING_WORLD", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
            events:RegisterEvent(name)
        end
        ready = true
    end
    if not ticker then
        ticker = C_Timer.NewTicker(1, function()
            for _, slot in ipairs(slots) do addon.RefreshEnchant(hands[slot]) end
        end)
    end
    if event == "PLAYER_REGEN_DISABLED" and not rogue then menu:Hide() end
    movement()
    if not queued then
        queued = true
        C_Timer.After(0, function() queued = false; refresh() end)
    end
end
events:SetScript("OnEvent", onEvent)

SLASH_BASICPOISONBAR1 = "/bpb"
SlashCmdList.BASICPOISONBAR = function(message)
    if message:lower():match("^%s*(.-)%s*$") ~= "preview" then print("Basic Poison Bar: /bpb preview"); return end
    if InCombatLockdown() then print("Toggle poison preview out of combat."); return end
    stopMoving()
    menu:Hide()
    if preview then
        preview = nil
        if not rogue then
            ticker:Cancel()
            ticker = nil
            bar:Hide()
            addon.RefreshSettings()
            return
        end
    else
        preview = {
            prefs = { [16] = {hidden = {}}, [17] = {hidden = {}} },
            stock = {},
            ranks = {
                Instant = {{id = 6949, count = 6, name = "Instant Poison II", rank = 2}, {id = 6947, count = 6, name = "Instant Poison", rank = 1}},
                Deadly = {{id = 2892, count = 8, name = "Deadly Poison", rank = 1}},
                Crippling = {{id = 3775, count = 5, name = "Crippling Poison", rank = 1}},
            },
            applied = {},
        }
        for key, list in pairs(preview.ranks) do preview.stock[key] = list[1] end
        if ready and rogue then
            for _, b in pairs(hands) do disarm(b) end
            for _, combatMenu in pairs(combatMenus) do
                for _, row in ipairs(combatMenu.rows) do
                    row:SetAttribute("shift-type1", nil)
                    row:SetAttribute("shift-item1", nil)
                    row:SetAttribute("shift-target-slot1", nil)
                    row:Hide()
                end
                combatMenu.empty:Show()
            end
        end
    end
    onEvent()
    placeBar()
    bar:Show()
    refresh()
    addon.RefreshSettings()
end
