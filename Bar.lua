local _, addon = ...
if select(2, UnitClass("player")) ~= "ROGUE" then return end

local slots = {16, 17}
local hands, stock = {}, {}
local bar = CreateFrame("Frame", nil, UIParent)
bar:SetSize(94, 44)
bar:SetMovable(true)
bar:SetClampedToScreen(true)
bar:SetDontSavePosition(true)
local handle = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
handle:SetSize(130, 22)
handle:SetPoint("TOP", bar, "BOTTOM", 0, -16)
handle:SetText("Drag Poison Bar")
handle:RegisterForDrag("LeftButton")
handle:Hide()

local editing, unlocked
local function stopMoving()
    if not bar.dragging then return end
    bar:StopMovingOrSizing()
    bar.dragging = false
    local x, y = bar:GetCenter()
    local cx, cy = UIParent:GetCenter()
    BasicPoisonBarDB.x, BasicPoisonBarDB.y = x - cx, y - cy
end
local function movement()
    local canMove = (editing or unlocked) and not InCombatLockdown()
    if not canMove then stopMoving() end
    handle:SetShown(not not canMove)
end
handle:SetScript("OnDragStart", function()
    if not InCombatLockdown() then bar:StartMoving(); bar.dragging = true end
end)
handle:SetScript("OnDragStop", stopMoving)
function addon.SetUnlocked(value)
    unlocked = value
    movement()
end

local menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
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

local function renderMenu()
    if not menu:IsShown() then return end
    local prefs = BasicPoisonBarDB[menu.slot]
    local n = 0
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
        else
            row:Hide()
        end
    end
    empty:SetShown(n == 0)
    menu:SetSize(223, 10 + math.max(1, n) * 27)
end

for i, family in ipairs(addon.families) do
    local row = CreateFrame("Button", nil, menu)
    rows[i] = row
    row:SetSize(213, 26)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(23, 23)
    row.icon:SetPoint("LEFT", 2, 0)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    row.count:SetPoint("RIGHT", -4, 0)
    row:SetScript("OnClick", function()
        BasicPoisonBarDB[menu.slot].selected = family.key
        menu:Hide()
    end)
end

function addon.FiltersChanged(slot, family)
    local prefs = BasicPoisonBarDB[slot]
    if prefs.hidden[family] and prefs.selected == family then prefs.selected = nil end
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
end

local function prepare(button, mouse)
    if InCombatLockdown() then return end
    disarm(button)
    if mouse ~= "LeftButton" then return end
    menu:Hide()
    if not equippedWeapon(button.slot) then return end
    if SpellIsTargeting() or CursorHasItem() or CursorHasSpell() then return end
    local prefs = BasicPoisonBarDB[button.slot]
    if not prefs.selected or prefs.hidden[prefs.selected] then
        UIErrorsFrame:AddMessage("Right-click this weapon to choose a poison.", 1, .8, .2)
        return
    end
    stock = addon.ScanStock()
    local item = stock[prefs.selected]
    if not item then
        UIErrorsFrame:AddMessage("No usable rank of the selected poison in your bags.", 1, .8, .2)
        return
    end
    button:SetAttribute("item1", "item:" .. item.id)
    button:SetAttribute("target-slot1", button.slot)
    button:SetAttribute("type1", "item")
end

local function afterClick(button, mouse)
    if InCombatLockdown() then
        if mouse == "LeftButton" then UIErrorsFrame:AddMessage("Apply poisons out of combat.", 1, .8, .2) end
        return
    end
    disarm(button)
    if mouse ~= "RightButton" then return end
    if menu:IsShown() and menu.slot == button.slot then menu:Hide(); return end
    if not equippedWeapon(button.slot) then menu:Hide(); return end
    menu.slot = button.slot
    menu:ClearAllPoints()
    menu:SetPoint("BOTTOM", button, "TOP", 0, 4)
    stock = addon.ScanStock()
    menu:Show()
    renderMenu()
end

local function refreshEnchant(button)
    local info = C_PaperDollInfo.GetTemporaryEnchantmentInfo(button.slot)
    local id = not issecretvalue(info) and info and not issecretvalue(info.enchantID) and addon.enchants[info.enchantID]
    button.badge:SetShown(not not id)
    if id then button.badge:SetTexture(C_Item.GetItemIconByID(id)) end
    local ms = id and not issecretvalue(info.remainingTimeMs) and info.remainingTimeMs
    local seconds = ms and math.ceil(ms / 1000)
    button.time:SetText(seconds and string.format("%d:%02d", math.floor(seconds / 60), seconds % 60) or "")
end

local function createHand(slot, index)
    local b = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
    b.slot = slot
    b:SetSize(44, 44)
    b:SetPoint("LEFT", (index - 1) * 50, 0)
    b:SetAttribute("useOnKeyDown", false)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.badge = b:CreateTexture(nil, "OVERLAY")
    b.badge:SetSize(19, 19)
    b.badge:SetPoint("TOPRIGHT")
    b.time = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.time:SetPoint("BOTTOM", 0, 1)
    local label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOP", b, "BOTTOM", 0, -1)
    label:SetText(slot == 16 and "MH" or "OH")
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:HookScript("PreClick", prepare)
    b:HookScript("PostClick", afterClick)
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        if not GameTooltip:SetInventoryItem("player", slot) then GameTooltip:SetText(slot == 16 and "Main hand" or "Off hand") end
        local key = BasicPoisonBarDB[slot].selected
        GameTooltip:AddLine("Preferred poison: " .. (key or "None"))
        GameTooltip:AddLine("Right-click to choose. Left-click to apply.", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    hands[slot] = b
end

local function refresh()
    stock = addon.ScanStock()
    for _, slot in ipairs(slots) do
        local fallback = slot == 16 and "MainHand" or "SecondaryHand"
        hands[slot].icon:SetTexture(GetInventoryItemTexture("player", slot) or "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. fallback)
        refreshEnchant(hands[slot])
    end
    if menu:IsShown() and not equippedWeapon(menu.slot) then menu:Hide() end
    renderMenu()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
local ready, queued
events:SetScript("OnEvent", function(_, event)
    if not ready then
        if InCombatLockdown() then events:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
        BasicPoisonBarDB = BasicPoisonBarDB or {}
        for i, slot in ipairs(slots) do
            BasicPoisonBarDB[slot] = BasicPoisonBarDB[slot] or { hidden = {} }
            createHand(slot, i)
        end
        bar:SetPoint("CENTER", UIParent, "CENTER", BasicPoisonBarDB.x or 0, BasicPoisonBarDB.y or -135)
        addon.CreateSettings()
        EventRegistry:RegisterCallback("EditMode.Enter", function() editing = true; movement() end, bar)
        EventRegistry:RegisterCallback("EditMode.Exit", function() editing = false; movement() end, bar)
        for _, name in ipairs({"BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP",
            "PLAYER_ENTERING_WORLD", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
            events:RegisterEvent(name)
        end
        -- Re-read the actual enchants, including ones applied outside this bar.
        C_Timer.NewTicker(1, function()
            for _, slot in ipairs(slots) do refreshEnchant(hands[slot]) end
        end)
        ready = true
    end
    if event == "PLAYER_REGEN_DISABLED" then menu:Hide() end
    movement()
    if not queued then
        queued = true
        C_Timer.After(0, function() queued = false; refresh() end)
    end
end)
