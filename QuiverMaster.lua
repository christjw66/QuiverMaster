local ADDON_NAME = ...
local QM = CreateFrame("Frame", "QuiverMasterFrame")

BINDING_HEADER_QUIVERMASTER = "QuiverMaster"
BINDING_NAME_QUIVERMASTER_SWAP = "Quick-Swap Ammo (Boss / Trash)"

local AMMO_SLOT = 0
local RANGED_SLOT = 18
local PROJECTILE = 6
local ARROW, BULLET = 2, 3
local BOW, GUN, CROSSBOW = 2, 3, 18
local SWAP_MACRO_NAME = "QuiverMasterSwap"

local MIN_USED = 3
local MIN_SPAN = 5

local defaults = {
    enabled = true,
    autoEquip = true,
    bossAmmoAlert = true,
    bossAmmoSound = "ready",
    bossAlertRaid = true,
    bossAlertDungeon = true,
    autoShuffle = true,
    autoRestock = true,
    restockQuiverCap = nil,
    restockOverflowStacks = 0,
    restockGoldReserve = 0,
    userPresets = {
        { name = "Preset 1", q = 16, o = 4 },
        { name = "Preset 2", q = 16, o = 12 },
    },
    barTrackBg     = { 0.09, 0.11, 0.14, 0.95 },
    barTrackBorder = { 0.20, 0.78, 0.45, 1.00 },
    barQuiverFill  = { 0.20, 0.85, 0.48, 1.00 },
    barOverflowFill= { 0.36, 0.78, 1.00, 1.00 },
    barTickColor   = { 1.00, 1.00, 1.00, 0.25 },
    barBorderSize  = 1,
    barShowTicks   = true,
    barHeight      = 12,
    hud = true,
    locked = false,
    hudScale = 1.0,
    hudTheme = "emerald",
    customBg = { 0.05, 0.05, 0.05, 0.88 },
    customBorderOn = true,
    customBorder = { 0.55, 0.55, 0.55, 0.95 },
    customBorderStyle = "solid",
    customBorderSize = 1,

    warnAt = 400,
    warnChat = true,
    warnScreen = true,
    warnSound = "auction",

    lowAt = 200,
    lowChat = true,
    lowScreen = true,
    lowSound = "raid",

    criticalAt = 50,
    criticalChat = true,
    criticalScreen = true,
    criticalSound = "raid",

    point = { "CENTER", "UIParent", "CENTER", 0, -180 },
}

local ALERT_SOUNDS = {
    { key = "none", label = "None", kit = 0 },
    { key = "raid", label = "Raid Warning", kit = SOUNDKIT.RAID_WARNING or 8959 },
    { key = "pvp", label = "Battle Horn", kit = SOUNDKIT.PVP_THROUGH_QUEUE or 8458 },
    { key = "ready", label = "Ready Check", kit = SOUNDKIT.READY_CHECK or 8960 },
    { key = "alarm", label = "Alarm Clock", kit = SOUNDKIT.ALARM_CLOCK_WARNING_3 or 12867 },
    { key = "bell", label = "Timer Bell", kit = SOUNDKIT.ALARM_CLOCK_WARNING_2 or 12889 },
    { key = "ping", label = "Minimap Ping", kit = SOUNDKIT.MAP_PING or 3175 },
    { key = "pvpflag", label = "PvP Chime", kit = SOUNDKIT.IG_PVP_UPDATE or 4574 },
    { key = "auction", label = "Auction Bell", kit = SOUNDKIT.AUCTION_WINDOW_OPEN or 5274 },
}


local function PlayAlertSound(soundKey)
    if not soundKey or soundKey == "none" then return end
    for _, s in ipairs(ALERT_SOUNDS) do
        if s.key == soundKey and s.kit and s.kit > 0 then
            PlaySound(s.kit, "Master")
            return
        end
    end
end

local session = { used = 0, seconds = 0, lastRate = nil }
local combatRun = nil
local combatStart = nil
local lastTotal = nil
local lastEquipTime = 0
local shufflePending = false
local lastAlertKey = nil
local bossTestUntil = 0
local countTestUntil = 0
local countTestKind = nil
local warned400 = false
local warned200 = false
local warned50 = false
local hudFrame
local optionsCategoryID
local optionsPanel
local themesCategoryID
local themesPanel
local UpdateTrackingAndHUD

local HUD_THEMES = {
    {
        key = "emerald",
        name = "Emerald Glass",
        tag = "Flat",
        desc = "Dark slate glass framed by emerald green borders and ice-blue accents.",
        bg = { 0.06, 0.07, 0.09, 0.96 },
        border = { 0.20, 0.78, 0.45, 1.00 },
        header = { 0.20, 1.00, 0.40, 1.00 },
        text = { 0.84, 0.88, 0.92, 1.00 },
        accent = { 0.36, 0.78, 1.00, 1.00 },
        track = { 0.09, 0.11, 0.14, 0.95 },
        fill = { 0.20, 0.85, 0.48, 1.00 },
        overflow = { 0.36, 0.78, 1.00, 1.00 },
        ticks = { 1.00, 1.00, 1.00, 0.25 },
        inner = nil,
    },
    {
        key = "classic",
        name = "Classic",
        tag = "Default",
        desc = "Crisp dark background with a clean 1px silver hairline border.",
        bg = { 0.05, 0.05, 0.05, 0.88 },
        border = { 0.55, 0.55, 0.55, 0.95 },
        header = { 1.00, 0.82, 0.00, 1.00 },
        text = { 0.92, 0.92, 0.92, 1.00 },
        accent = { 0.20, 1.00, 0.40, 1.00 },
        track = { 0.14, 0.14, 0.15, 1.00 },
        fill = { 0.20, 1.00, 0.40, 1.00 },
        overflow = { 1.00, 0.80, 0.00, 1.00 },
        ticks = { 1.00, 1.00, 1.00, 0.25 },
        inner = nil,
    },
    {
        key = "blackmodern",
        name = "Black Modern",
        tag = "Modern",
        desc = "Pitch-black glass fill with razor-sharp black edges and subtle inner bevel.",
        bg = { 0.01, 0.01, 0.01, 0.94 },
        border = { 0.00, 0.00, 0.00, 1.00 },
        inner = { 0.22, 0.22, 0.24, 0.80 },
    },
    {
        key = "slate",
        name = "Slate",
        tag = "Modern",
        desc = "Cool graphite glass fill with steel hairline borders.",
        bg = { 0.09, 0.11, 0.14, 0.92 },
        border = { 0.36, 0.42, 0.50, 0.95 },
        inner = nil,
    },
    {
        key = "hunter",
        name = "Hunter Green",
        tag = "Class",
        desc = "Dark forest-charcoal fill accented with a Hunter class-green border.",
        bg = { 0.04, 0.08, 0.04, 0.90 },
        border = { 0.67, 0.83, 0.45, 0.95 },
        inner = nil,
    },
    {
        key = "leather",
        name = "Quiver Leather",
        tag = "Fantasy",
        desc = "Warm dark-brown leather fill framed by a burnished gold-bronze border.",
        bg = { 0.14, 0.09, 0.05, 0.92 },
        border = { 0.72, 0.54, 0.24, 0.95 },
        inner = nil,
    },
    {
        key = "arcane",
        name = "Arcane Sentinel",
        tag = "Stylish",
        desc = "Midnight-indigo glass with arcane violet borders and moonwell cyan fill.",
        bg = { 0.06, 0.05, 0.11, 0.95 },
        border = { 0.62, 0.42, 0.98, 0.95 },
        header = { 0.78, 0.64, 1.00, 1.00 },
        text = { 0.88, 0.86, 0.96, 1.00 },
        accent = { 0.40, 0.92, 0.96, 1.00 },
        track = { 0.12, 0.10, 0.20, 1.00 },
        fill = { 0.62, 0.42, 0.98, 1.00 },
        overflow = { 0.40, 0.92, 0.96, 1.00 },
        ticks = { 0.85, 0.78, 1.00, 0.26 },
        inner = nil,
    },
    {
        key = "borderless",
        name = "Borderless",
        tag = "Minimal",
        desc = "Translucent shadow pill with zero outer border for pure floating text.",
        bg = { 0.00, 0.00, 0.00, 0.48 },
        border = { 0.00, 0.00, 0.00, 0.00 },
        header = { 1.00, 1.00, 1.00, 1.00 },
        text = { 0.90, 0.90, 0.90, 1.00 },
        accent = { 0.36, 0.78, 1.00, 1.00 },
        track = { 0.12, 0.12, 0.12, 0.85 },
        fill = { 0.36, 0.78, 1.00, 1.00 },
        overflow = { 0.96, 0.68, 0.24, 1.00 },
        ticks = { 1.00, 1.00, 1.00, 0.22 },
        inner = nil,
    },
}

local BORDER_STYLES = {
    { key = "solid", label = "Solid" },
    { key = "double", label = "Double" },
    { key = "tooltip", label = "Tooltip", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 },
    { key = "gold", label = "Gold Trim", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 10 },
}

local function GetBorderStyleConfig(styleKey)
    for _, s in ipairs(BORDER_STYLES) do
        if s.key == styleKey then return s end
    end
    return BORDER_STYLES[1]
end

local function GetThemeConfig(key)
    if key == "hunterbis" then key = "emerald" end
    if key == "custom" and QuiverMasterDB then
        local bg = QuiverMasterDB.customBg or defaults.customBg
        local b = QuiverMasterDB.customBorder or defaults.customBorder
        local borderOn = (QuiverMasterDB.customBorderOn ~= false)
        local style = QuiverMasterDB.customBorderStyle or "solid"
        local size = QuiverMasterDB.customBorderSize or 1
        return {
            key = "custom",
            name = "Custom",
            tag = "Custom",
            bg = { bg[1], bg[2], bg[3], bg[4] or 0.88 },
            border = borderOn and { b[1], b[2], b[3], b[4] or 0.95 } or { 0, 0, 0, 0 },
            borderStyle = borderOn and style or "solid",
            borderSize = size,
            inner = (borderOn and style == "double") and {
                math.min(1, b[1] + 0.25),
                math.min(1, b[2] + 0.25),
                math.min(1, b[3] + 0.25),
                0.75,
            } or nil,
        }
    end
    for _, t in ipairs(HUD_THEMES) do
        if t.key == key then return t end
    end
    return HUD_THEMES[1]
end

local function ApplyPillVisuals(frame, theme, borderOverride)
    if not frame then return end
    if not frame.qmBg then
        frame.qmBg = frame:CreateTexture(nil, "BACKGROUND")
        frame.qmBg:SetAllPoints()
    end
    frame.qmBg:SetColorTexture(unpack(theme.bg))

    if not frame.qmBorders then
        frame.qmBorders = {
            top = frame:CreateTexture(nil, "BORDER"),
            bottom = frame:CreateTexture(nil, "BORDER"),
            left = frame:CreateTexture(nil, "BORDER"),
            right = frame:CreateTexture(nil, "BORDER"),
        }
        frame.qmBorders.top:SetPoint("TOPLEFT", 0, 0)
        frame.qmBorders.top:SetPoint("TOPRIGHT", 0, 0)
        frame.qmBorders.bottom:SetPoint("BOTTOMLEFT", 0, 0)
        frame.qmBorders.bottom:SetPoint("BOTTOMRIGHT", 0, 0)
        frame.qmBorders.left:SetPoint("TOPLEFT", 0, 0)
        frame.qmBorders.left:SetPoint("BOTTOMLEFT", 0, 0)
        frame.qmBorders.right:SetPoint("TOPRIGHT", 0, 0)
        frame.qmBorders.right:SetPoint("BOTTOMRIGHT", 0, 0)
    end

    if not frame.qmInnerBorders then
        frame.qmInnerBorders = {
            top = frame:CreateTexture(nil, "BORDER", nil, 1),
            bottom = frame:CreateTexture(nil, "BORDER", nil, 1),
            left = frame:CreateTexture(nil, "BORDER", nil, 1),
            right = frame:CreateTexture(nil, "BORDER", nil, 1),
        }
        frame.qmInnerBorders.top:SetPoint("TOPLEFT", 1, -1)
        frame.qmInnerBorders.top:SetPoint("TOPRIGHT", -1, -1)
        frame.qmInnerBorders.top:SetHeight(1)
        frame.qmInnerBorders.bottom:SetPoint("BOTTOMLEFT", 1, 1)
        frame.qmInnerBorders.bottom:SetPoint("BOTTOMRIGHT", -1, 1)
        frame.qmInnerBorders.bottom:SetHeight(1)
        frame.qmInnerBorders.left:SetPoint("TOPLEFT", 1, -1)
        frame.qmInnerBorders.left:SetPoint("BOTTOMLEFT", 1, 1)
        frame.qmInnerBorders.left:SetWidth(1)
        frame.qmInnerBorders.right:SetPoint("TOPRIGHT", -1, -1)
        frame.qmInnerBorders.right:SetPoint("BOTTOMRIGHT", -1, 1)
        frame.qmInnerBorders.right:SetWidth(1)
    end

    local b = borderOverride or theme.border
    local styleCfg = GetBorderStyleConfig(theme.borderStyle or "solid")
    local size = theme.borderSize or 1

    if styleCfg.edgeFile and (b[4] or 0) > 0 then
        for _, tex in pairs(frame.qmBorders) do tex:Hide() end
        for _, tex in pairs(frame.qmInnerBorders) do tex:Hide() end

        if not frame.qmArtBorder and BackdropTemplateMixin then
            frame.qmArtBorder = CreateFrame("Frame", nil, frame, "BackdropTemplate")
            frame.qmArtBorder:SetPoint("TOPLEFT", -2, 2)
            frame.qmArtBorder:SetPoint("BOTTOMRIGHT", 2, -2)
        end
        if frame.qmArtBorder then
            frame.qmArtBorder:SetBackdrop({
                edgeFile = styleCfg.edgeFile,
                edgeSize = (styleCfg.edgeSize or 10) + ((size - 1) * 2),
            })
            frame.qmArtBorder:SetBackdropBorderColor(b[1], b[2], b[3], b[4])
            frame.qmArtBorder:Show()
        end
    else
        if frame.qmArtBorder then frame.qmArtBorder:Hide() end

        frame.qmBorders.top:SetHeight(size)
        frame.qmBorders.bottom:SetHeight(size)
        frame.qmBorders.left:SetWidth(size)
        frame.qmBorders.right:SetWidth(size)
        for _, tex in pairs(frame.qmBorders) do
            tex:Show()
            tex:SetColorTexture(b[1], b[2], b[3], b[4])
        end

        if theme.inner then
            for _, tex in pairs(frame.qmInnerBorders) do
                tex:Show()
                tex:SetColorTexture(unpack(theme.inner))
            end
        else
            for _, tex in pairs(frame.qmInnerBorders) do
                tex:Hide()
            end
        end
    end
end

local function ApplyAllHUDThemes()
    local theme = GetThemeConfig(QuiverMasterDB and QuiverMasterDB.hudTheme or "classic")
    ApplyPillVisuals(hudFrame, theme)
    if hudFrame and hudFrame.swapBtn then
        ApplyPillVisuals(hudFrame.swapBtn, theme)
    end
    if hudFrame and hudFrame.alertBar and not hudFrame.alertBar.activeColor then
        ApplyPillVisuals(hudFrame.alertBar, theme)
    end
    if themesPanel and themesPanel:IsShown() then
        themesPanel:Refresh()
    end
end

local function InCombat()
    return UnitAffectingCombat("player") or InCombatLockdown()
end

local function IsInSupportedInstance()
    local inInstance, instanceType = IsInInstance()
    if inInstance and (instanceType == "raid" or instanceType == "party") then
        return true, instanceType
    end
    if IsInRaid() then
        return true, "raid"
    end
    return false, instanceType
end

local function IsBossTarget()
    if not (UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")) then
        return false
    end
    local inInst, instType = IsInSupportedInstance()
    if not inInst then return false end

    if instType == "raid" and not (QuiverMasterDB and QuiverMasterDB.bossAlertRaid) then
        return false
    end
    if instType == "party" and not (QuiverMasterDB and QuiverMasterDB.bossAlertDungeon) then
        return false
    end

    if UnitIsBossMob and UnitIsBossMob("target") then
        return true
    end

    local classification = UnitClassification("target")
    local targetLevel = UnitLevel("target") or 0
    if classification == "worldboss" or classification == "rareelite" or targetLevel == -1 then
        return true
    end
    if instType == "party" and classification == "elite" and targetLevel >= 61 then
        return true
    end
    return false
end

local function GetWeaponAmmoKind()
    local id = GetInventoryItemID("player", RANGED_SLOT)
    if not id then return nil end
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
    if classID ~= 2 then return nil end
    if subClassID == BOW or subClassID == CROSSBOW then return ARROW end
    if subClassID == GUN then return BULLET end
    return nil
end

local function GetEquippedBagFamily(bag)
    if bag < 1 or bag > (NUM_BAG_SLOTS or 4) then return 0 end
    local invID = (C_Container and C_Container.ContainerIDToInventoryID)
        and C_Container.ContainerIDToInventoryID(bag)
        or (ContainerIDToInventoryID and ContainerIDToInventoryID(bag))
    local bagItemID = invID and GetInventoryItemID("player", invID)
    if not bagItemID then return 0 end
    if C_Item and C_Item.GetItemFamily then
        return C_Item.GetItemFamily(bagItemID) or 0
    elseif GetItemFamily then
        return GetItemFamily(bagItemID) or 0
    end
    return 0
end

local function IsQuiverBag(bag, kind)
    local family = GetEquippedBagFamily(bag)
    if family == 0 then return false end
    local wanted = (kind == ARROW and 1) or (kind == BULLET and 2) or 3
    return bit.band(family, wanted) ~= 0
end

local function GetFreeSlotBreakdown(kind)
    local freeQuiverSlots, freeGeneralSlots = 0, 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local free = C_Container.GetContainerNumFreeSlots(bag) or 0
        if IsQuiverBag(bag, kind) then
            freeQuiverSlots = freeQuiverSlots + free
        elseif bag == 0 or GetEquippedBagFamily(bag) == 0 then
            freeGeneralSlots = freeGeneralSlots + free
        end
    end
    return freeQuiverSlots, freeGeneralSlots
end

local function GetEquippedQuiverSlots()
    local kind = GetWeaponAmmoKind()
    local slots = 0
    for bag = 1, (NUM_BAG_SLOTS or 4) do
        local family = GetEquippedBagFamily(bag)
        if family ~= 0 then
            if not kind or IsQuiverBag(bag, kind) then
                slots = slots + (C_Container.GetContainerNumSlots(bag) or 0)
            end
        end
    end
    return slots > 0 and slots or 18
end

local function GetAmmoState()
    local kind = GetWeaponAmmoKind()
    if not kind then return nil end

    local equippedID = GetInventoryItemID("player", AMMO_SLOT)
    local total, inQuiver, inBags = 0, 0, 0
    local equippedCount, backupCount = 0, 0
    local equippedIcon, backupIcon = nil, nil
    local filledSlots, totalSlots = 0, 0
    local highestItemLevel = 0

    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local slots = C_Container.GetContainerNumSlots(bag) or 0
        local isQuiver = IsQuiverBag(bag, kind)
        if isQuiver then
            totalSlots = totalSlots + slots
            filledSlots = filledSlots + (slots - (C_Container.GetContainerNumFreeSlots(bag) or 0))
        end
        for slot = 1, slots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
                if classID == PROJECTILE and subClassID == kind then
                    local count = info.stackCount or 1
                    local icon = C_Item.GetItemIconByID(info.itemID)
                    total = total + count
                    if isQuiver then
                        inQuiver = inQuiver + count
                    else
                        inBags = inBags + count
                    end
                    if equippedID and info.itemID == equippedID then
                        equippedCount = equippedCount + count
                        equippedIcon = icon or equippedIcon
                    else
                        backupCount = backupCount + count
                        backupIcon = icon or backupIcon
                    end
                    local _, _, _, itemLevel = C_Item.GetItemInfo(info.itemID)
                    if itemLevel and itemLevel > highestItemLevel then
                        highestItemLevel = itemLevel
                    end
                end
            end
        end
    end

    if equippedCount == 0 and total > 0 then
        equippedCount = total
        equippedIcon = backupIcon
        backupCount = 0
        backupIcon = nil
    end

    return total, inQuiver, inBags, filledSlots, totalSlots, highestItemLevel, equippedCount, backupCount, equippedIcon, backupIcon
end

local function GetUsableAmmoExtremes()
    local kind = GetWeaponAmmoKind()
    if not kind then return nil, nil end

    local playerLevel = UnitLevel("player") or 1
    local highest, lowest

    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.isLocked and (info.stackCount or 0) > 0 then
                local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
                if classID == PROJECTILE and subClassID == kind then
                    local name, link, _, itemLevel, minLevel = C_Item.GetItemInfo(info.itemID)
                    if itemLevel and (minLevel or 0) <= playerLevel then
                        if not highest or itemLevel > highest.itemLevel or (itemLevel == highest.itemLevel and info.itemID < highest.id) then
                            highest = {
                                id = info.itemID,
                                name = link or name or "ammo",
                                plainName = name or "ammo",
                                icon = C_Item.GetItemIconByID(info.itemID),
                                bag = bag,
                                slot = slot,
                                itemLevel = itemLevel,
                            }
                        end
                        if not lowest or itemLevel < lowest.itemLevel or (itemLevel == lowest.itemLevel and info.itemID > lowest.id) then
                            lowest = {
                                id = info.itemID,
                                name = link or name or "ammo",
                                plainName = name or "ammo",
                                icon = C_Item.GetItemIconByID(info.itemID),
                                bag = bag,
                                slot = slot,
                                itemLevel = itemLevel,
                            }
                        end
                    end
                end
            end
        end
    end

    return highest, lowest
end

-- Hardware-event-safe equip helper: ONLY call from direct user clicks/keypresses
local function EquipFromBagHardware(bag, slot)
    if InCombat() or CursorHasItem() then return false end
    if bag == nil or slot == nil then return false end
    C_Container.PickupContainerItem(bag, slot)
    if CursorHasItem() then
        PickupInventoryItem(AMMO_SLOT)
        if CursorHasItem() then ClearCursor() end
        return true
    end
    return false
end

local function EvaluateEquipHint()
    if not (QuiverMasterDB and QuiverMasterDB.enabled) then return nil end
    if UnitIsDeadOrGhost("player") then return nil end

    if GetTime() < bossTestUntil then
        local highest = GetUsableAmmoExtremes()
        local sampleName = (highest and highest.plainName) or "Boss Ammo"
        return {
            kind = "boss",
            target = highest,
            isTest = true,
            text = format("|cffffaa00Boss Targeted (Test):|r Lesser ammo equipped — swap to %s?", sampleName),
        }
    end

    local kind = GetWeaponAmmoKind()
    if not kind then return nil end

    local highest, lowest = GetUsableAmmoExtremes()
    if not highest then return nil end

    local currentID = GetInventoryItemID("player", AMMO_SLOT)
    local currentCount = currentID and (GetInventoryItemCount("player", AMMO_SLOT) or 0) or 0
    if currentCount <= 0 then currentID = nil end

    local currentLevel = 0
    if currentID then
        local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(currentID)
        if classID == PROJECTILE and subClassID == kind then
            local _, _, _, lvl = C_Item.GetItemInfo(currentID)
            currentLevel = lvl or 0
        else
            currentID = nil
        end
    end

    if not currentID then
        return {
            kind = "empty",
            target = highest,
            text = format("|cffff4444No Ammo Equipped!|r Click HUD to load %s", highest.plainName),
        }
    end

    if QuiverMasterDB.bossAmmoAlert and (UnitLevel("player") or 1) >= 52 and IsBossTarget() and highest.id ~= lowest.id and currentLevel < highest.itemLevel then
        local inCombat = InCombat()
        return {
            kind = inCombat and "boss_combat" or "boss",
            target = highest,
            text = inCombat
                and format("|cffff4444Boss Fight:|r Lesser ammo equipped — Feign Death to swap (%s)", highest.plainName)
                or format("|cffffaa00Boss Targeted:|r Lesser ammo equipped — swap to %s?", highest.plainName),
        }
    end

    if QuiverMasterDB.autoEquip and not InCombat() and currentLevel < highest.itemLevel then
        return {
            kind = "upgrade",
            target = highest,
            text = format("|cffffcc00Better Ammo Available:|r Click HUD to equip %s", highest.plainName),
        }
    end

    return nil
end

local function GetNextSwapAmmo()
    local kind = GetWeaponAmmoKind()
    if not kind then return nil end

    local playerLevel = UnitLevel("player") or 1
    local seen = {}
    local candidates = {}

    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
                if classID == PROJECTILE and subClassID == kind then
                    local name, link, _, itemLevel, minLevel = C_Item.GetItemInfo(info.itemID)
                    if itemLevel and (minLevel or 0) <= playerLevel then
                        if not seen[info.itemID] then
                            seen[info.itemID] = {
                                id = info.itemID,
                                name = link or name or "ammo",
                                plainName = name or "ammo",
                                icon = C_Item.GetItemIconByID(info.itemID),
                                bag = bag,
                                slot = slot,
                                itemLevel = itemLevel,
                                count = info.stackCount or 1,
                            }
                            table.insert(candidates, seen[info.itemID])
                        else
                            seen[info.itemID].count = seen[info.itemID].count + (info.stackCount or 1)
                        end
                    end
                end
            end
        end
    end

    if #candidates == 0 then return nil end

    table.sort(candidates, function(a, b)
        if a.itemLevel ~= b.itemLevel then return a.itemLevel > b.itemLevel end
        return a.id < b.id
    end)

    local currentID = GetInventoryItemID("player", AMMO_SLOT)
    local currentCount = currentID and (GetInventoryItemCount("player", AMMO_SLOT) or 0) or 0
    if not currentID or currentCount <= 0 then
        return candidates[1]
    end
    if #candidates == 1 then
        if candidates[1].id ~= currentID then
            return candidates[1]
        end
        return nil
    end

    for idx, entry in ipairs(candidates) do
        if entry.id == currentID then
            return candidates[(idx % #candidates) + 1]
        end
    end
    return candidates[1]
end

local function SyncSwapMacro(nextAmmo, createIfMissing)
    if InCombat() or not GetMacroIndexByName then return nil end
    local icon = (nextAmmo and nextAmmo.icon) or 132382
    local body = "/qm swap"
    local idx = GetMacroIndexByName(SWAP_MACRO_NAME)
    if idx and idx > 0 then
        EditMacro(idx, SWAP_MACRO_NAME, icon, body)
        return idx
    elseif createIfMissing and CreateMacro then
        local numGlobal, numPerChar = GetNumMacros()
        local perChar = (numPerChar or 0) < 18
        if perChar or (numGlobal or 0) < 120 then
            return CreateMacro(SWAP_MACRO_NAME, icon, body, perChar)
        end
    end
    return nil
end

function QuiverMaster_CycleAmmo()
    if GetTime() < bossTestUntil then
        bossTestUntil = 0
        UpdateTrackingAndHUD()
        return
    end
    if UnitIsDeadOrGhost("player") then return end
    if InCombat() then
        print("|cff33ff66QuiverMaster:|r Cannot swap ammo while in combat.")
        return
    end

    local hint = EvaluateEquipHint()
    local pick = (hint and hint.target) or GetNextSwapAmmo()
    if not pick then
        print("|cff33ff66QuiverMaster:|r Only one usable ammo type in bags.")
        return
    end

    if not hint and QuiverMasterDB and QuiverMasterDB.autoEquip then
        QuiverMasterDB.autoEquip = false
        if optionsPanel and optionsPanel:IsShown() then optionsPanel:Refresh() end
        print("|cff33ff66QuiverMaster:|r Better Ammo HUD Alert turned OFF for manual Boss/Trash swap.")
    end

    lastEquipTime = GetTime()
    if EquipFromBagHardware(pick.bag, pick.slot) then
        C_Timer.After(0.1, UpdateTrackingAndHUD)
        print(format("|cff33ff66QuiverMaster:|r Equipped %s.", pick.name))
    end
end

local function FormatTimeLeft(minutes)
    if not minutes or minutes <= 0 then return "--" end
    if minutes >= 60 then
        return format("%dh %dm", math.floor(minutes / 60), math.floor(minutes % 60))
    end
    return format("%dm", math.max(1, math.floor(minutes + 0.5)))
end

local function GetAverageRoundsPerMin()
    if session.seconds > 0 and session.used > 0 then
        return (session.used / session.seconds) * 60
    end
    return nil
end

local function CheckAmmoWarnings(total, timeStr)
    local warnAt = QuiverMasterDB.warnAt or 400
    local lowAt = QuiverMasterDB.lowAt or 200
    local criticalAt = QuiverMasterDB.criticalAt or 50

    if total > warnAt then
        warned400 = false
        warned200 = false
        warned50 = false
        return
    end
    if total > lowAt then
        warned200 = false
        warned50 = false
    elseif total > criticalAt then
        warned50 = false
    end

    local timeNote = (timeStr ~= "--") and format(" (~%s left)", timeStr) or ""

    if criticalAt > 0 and total <= criticalAt and total > 0 and not warned50 then
        warned50 = true
        warned200 = true
        warned400 = true
        local msg = format("ALMOST OUT! Only %d rounds left%s — time to pay your dues to Elune!", total, timeNote)
        if QuiverMasterDB.criticalScreen ~= false then
            RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo["RAID_WARNING"])
            UIErrorsFrame:AddMessage(msg, 1.0, 0.15, 0.15, 1.0, 6)
        end
        if QuiverMasterDB.criticalChat ~= false then
            print("|cffff2222QuiverMaster:|r " .. msg)
        end
        PlayAlertSound(QuiverMasterDB.criticalSound or "raid")
    elseif lowAt > 0 and total <= lowAt and total > criticalAt and not warned200 then
        warned200 = true
        warned400 = true
        local msg = format("LOW AMMO WARNING: %d left%s!", total, timeNote)
        if QuiverMasterDB.lowScreen ~= false then
            RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo["RAID_WARNING"])
        end
        if QuiverMasterDB.lowChat ~= false then
            print("|cffff6600QuiverMaster:|r " .. msg)
        end
        PlayAlertSound(QuiverMasterDB.lowSound or "raid")
    elseif warnAt > 0 and total <= warnAt and total > lowAt and not warned400 then
        warned400 = true
        local msg = format("Ammo Reminder: %d left%s", total, timeNote)
        if QuiverMasterDB.warnScreen ~= false then
            RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo["SYSTEM"])
        end
        if QuiverMasterDB.warnChat ~= false then
            print("|cffffcc00QuiverMaster:|r " .. msg)
        end
        PlayAlertSound(QuiverMasterDB.warnSound or "auction")
    end
end

local function SetPillBorderColor(frame, r, g, b, a)
    if not frame or not frame.qmBorders then return end
    for _, tex in pairs(frame.qmBorders) do
        tex:SetColorTexture(r, g, b, a or 0.95)
    end
end

local function ApplyHUDStyle(frame, borderR, borderG, borderB, borderA)
    if not frame then return end
    local theme = GetThemeConfig(QuiverMasterDB and QuiverMasterDB.hudTheme or "classic")
    ApplyPillVisuals(frame, theme, borderR and { borderR, borderG, borderB, borderA or 0.95 } or nil)
end

local function ApplyHUDSettings()
    if not hudFrame then return end
    hudFrame:SetScale(QuiverMasterDB.hudScale or 1.0)
    local p = QuiverMasterDB.point or defaults.point
    hudFrame:ClearAllPoints()
    hudFrame:SetPoint(p[1], _G[p[2]] or UIParent, p[3], p[4], p[5])
    ApplyAllHUDThemes()
end

local function FormatInlineIcon(icon)
    if not icon then return "" end
    return format(" |T%s:14:14:0:0:64:64:5:59:5:59|t", tostring(icon))
end

UpdateTrackingAndHUD = function()
    if not hudFrame then return end
    local nowTime = GetTime()
    local isTestingAny = (nowTime < bossTestUntil) or (nowTime < countTestUntil)
    hudFrame:SetFrameStrata(isTestingAny and "DIALOG" or "MEDIUM")

    if not isTestingAny and not (QuiverMasterDB and QuiverMasterDB.enabled and QuiverMasterDB.hud) then
        hudFrame:Hide()
        return
    end

    local total, _, _, _, _, _, equippedCount, backupCount, equippedIcon, backupIcon = GetAmmoState()
    if not total then
        lastTotal = nil
        hudFrame:Hide()
        return
    end

    local now = GetTime()
    if lastTotal and InCombat() and total < lastTotal then
        if not combatRun then
            combatRun = { start = combatStart or now, used = 0, last = now }
        end
        combatRun.used = combatRun.used + (lastTotal - total)
        combatRun.last = now
    end
    lastTotal = total

    hudFrame:Show()

    local function GetCountColor(count)
        if count <= 0 or count <= (QuiverMasterDB.criticalAt or 50) then
            return "|cffff2222"
        elseif count <= (QuiverMasterDB.lowAt or 200) then
            return "|cffff6600"
        elseif count <= (QuiverMasterDB.warnAt or 400) then
            return "|cffffcc00"
        end
        return "|cff33ff66"
    end

    local activeCount = equippedCount or total
    local color = GetCountColor(activeCount)

    local countStr = format("%s%d|r%s", color, activeCount, FormatInlineIcon(equippedIcon))
    if backupCount and backupCount > 0 then
        local backupColor = (backupCount <= (QuiverMasterDB.lowAt or 200)) and "|cffff2222" or GetCountColor(backupCount)
        countStr = countStr .. format("  |cff666666|||r  %s%d|r%s", backupColor, backupCount, FormatInlineIcon(backupIcon))
    end

    local avgRate = GetAverageRoundsPerMin()
    local timeStr = (avgRate and avgRate > 0 and activeCount > 0)
        and FormatTimeLeft(activeCount / avgRate)
        or "--"

    CheckAmmoWarnings(total, timeStr)

    if timeStr ~= "--" then
        hudFrame.text:SetText(format("Ammo: %s  |cff88ccff|  %s|r", countStr, timeStr))
    else
        hudFrame.text:SetText(format("Ammo: %s", countStr))
    end

    local hint = EvaluateEquipHint()
    local nextSwap = (hint and hint.target) or GetNextSwapAmmo()
    SyncSwapMacro(nextSwap, false)

    local showSwap = (nextSwap ~= nil) and ((not QuiverMasterDB.autoEquip) or (hint ~= nil))
    local hudWidth = hudFrame.text:GetStringWidth() + (showSwap and 42 or 22)
    hudFrame:SetWidth(hudWidth)

    local inCombat = InCombat()
    if hudFrame.swapBtn then
        if showSwap then
            hudFrame.swapBtn.icon:SetTexture(nextSwap.icon or 132382)
            hudFrame.swapBtn:SetEnabled(not inCombat)
            hudFrame.swapBtn:SetAlpha(inCombat and 0.35 or 1.0)
            hudFrame.swapBtn.icon:SetDesaturated(inCombat)
            if inCombat then
                SetPillBorderColor(hudFrame.swapBtn, 0.55, 0.20, 0.20, 0.85)
            elseif hint then
                SetPillBorderColor(hudFrame.swapBtn, 1.0, 0.78, 0.1, 1.0)
            else
                ApplyPillVisuals(hudFrame.swapBtn, GetThemeConfig(QuiverMasterDB.hudTheme or "classic"))
            end

            hudFrame.swapBtn:Show()
        else
            hudFrame.swapBtn:Hide()
        end
    end

    if hudFrame.alertBar then
        hudFrame.alertBar:SetEnabled(not inCombat)
    end

    -- Upward-growing alert pill centered directly above the HUD and matched to HUD width
    if hudFrame.alertBar then
        local activeBanner = hint
        if not activeBanner then
            local warnAt = QuiverMasterDB.warnAt or 400
            local lowAt = QuiverMasterDB.lowAt or 200
            local criticalAt = QuiverMasterDB.criticalAt or 50
            local timeNote = (timeStr ~= "--") and format(" (~%s)", timeStr) or ""
            local isCountTest = (GetTime() < countTestUntil)

            if (isCountTest and countTestKind == "critical") or (not isCountTest and total > 0 and criticalAt > 0 and total <= criticalAt) then
                local showCount = isCountTest and criticalAt or total
                activeBanner = {
                    kind = "count_crit",
                    isCount = true,
                    text = format("|cffff2222CRITICAL AMMO: %d left%s!|r\nRestock soon!", showCount, timeNote),
                }
            elseif (isCountTest and countTestKind == "low") or (not isCountTest and total > 0 and lowAt > 0 and total <= lowAt) then
                local showCount = isCountTest and lowAt or total
                activeBanner = {
                    kind = "count_low",
                    isCount = true,
                    text = format("|cffff6600Low Ammo: %d left%s|r\nRestock at next vendor", showCount, timeNote),
                }
            elseif (isCountTest and countTestKind == "warn") or (not isCountTest and total > 0 and warnAt > 0 and total <= warnAt) then
                local showCount = isCountTest and warnAt or total
                activeBanner = {
                    kind = "count_warn",
                    isCount = true,
                    text = format("|cffffcc00Ammo Reminder: %d left%s|r", showCount, timeNote),
                }
            end
        end

        if activeBanner then
            local bannerText = activeBanner.text
            if activeBanner.kind == "boss" then
                local targetName = (activeBanner.target and activeBanner.target.plainName) or "Boss Ammo"
                local prefix = activeBanner.isTest and "|cffffaa00Boss (Test):|r" or "|cffffaa00Boss:|r"
                bannerText = format("%s Lesser ammo!\nSwap -> %s", prefix, targetName)
            elseif activeBanner.kind == "boss_combat" then
                local targetName = (activeBanner.target and activeBanner.target.plainName) or "Boss Ammo"
                bannerText = format("|cffff4444Boss Fight:|r Lesser ammo!\nFeign Death -> %s", targetName)
            end

            local targetWidth = math.max(hudWidth, 195)
            hudFrame.alertBar.isCountAlert = activeBanner.isCount and true or false
            hudFrame.alertBar:SetWidth(targetWidth)
            hudFrame.alertBar.text:SetWidth(targetWidth - 16)
            hudFrame.alertBar.text:SetText(bannerText)
            hudFrame.alertBar:SetHeight(math.max(22, hudFrame.alertBar.text:GetStringHeight() + 10))

            if activeBanner.kind == "empty" or activeBanner.kind == "boss_combat" or activeBanner.kind == "count_crit" then
                SetPillBorderColor(hudFrame.alertBar, 1.0, 0.25, 0.25, 0.95)
            elseif activeBanner.kind == "boss" or activeBanner.kind == "count_low" then
                SetPillBorderColor(hudFrame.alertBar, 1.0, 0.68, 0.1, 0.95)
            else
                SetPillBorderColor(hudFrame.alertBar, 0.95, 0.82, 0.2, 0.95)
            end
            hudFrame.alertBar:Show()

            local baseKind = (activeBanner.kind == "boss_combat") and "boss" or activeBanner.kind
            local targetId = (activeBanner.target and activeBanner.target.id) or "test"
            local alertKey = baseKind .. ":" .. tostring(targetId)
            if lastAlertKey ~= alertKey then
                lastAlertKey = alertKey
                if baseKind == "boss" and not InCombat() and not activeBanner.isTest then
                    PlayAlertSound(QuiverMasterDB.bossAmmoSound or "ready")
                end
            end
        else
            hudFrame.alertBar.isCountAlert = false
            hudFrame.alertBar:Hide()
            if not InCombat() then
                lastAlertKey = nil
            end
        end
    end
end

local manualVendorCard
local RefreshManualVendorCard

local function GetExpectedVendorAmmoMinLevel()
    local lvl = UnitLevel("player") or 1
    if lvl >= 40 then
        return 40
    elseif lvl >= 25 then
        return 25
    elseif lvl >= 10 then
        return 10
    end
    return 1
end

local function RestockAmmoFromVendor()
    if not (QuiverMasterDB and QuiverMasterDB.enabled and (QuiverMasterDB.restockQuiverCap or 0) > 0) then return end
    local kind = GetWeaponAmmoKind()
    if not kind then return end

    local total, _, _, _, totalSlots = GetAmmoState()
    if not total or totalSlots == 0 then return end

    local quiverCapSetting = QuiverMasterDB.restockQuiverCap
    if quiverCapSetting == nil then quiverCapSetting = totalSlots end
    local quiverTargetStacks = math.min(quiverCapSetting, totalSlots)
    if quiverTargetStacks <= 0 then return end

    -- Remembered overflow only activates when Quiver target is at full quiver capacity
    local overflowSetting = (quiverTargetStacks >= totalSlots) and (QuiverMasterDB.restockOverflowStacks or 0) or 0

    local playerLevel = UnitLevel("player") or 1
    local bestMerchant

    for i = 1, GetMerchantNumItems() do
        local itemID = GetMerchantItemID(i)
        if itemID then
            local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
            if classID == PROJECTILE and subClassID == kind then
                local price, stackSize, numAvailable, isUsable = 0, 200, -1, true
                if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
                    local info = C_MerchantFrame.GetItemInfo(i)
                    if info then
                        price = info.price or 0
                        stackSize = info.stackSize or 200
                        numAvailable = info.numAvailable
                        isUsable = info.isUsable
                    end
                elseif GetMerchantItemInfo then
                    local _, _, p, s, n, u = GetMerchantItemInfo(i)
                    price = p or 0
                    stackSize = s or 200
                    numAvailable = n
                    isUsable = u
                end

                local itemName, itemLink, _, itemLevel, minLevel = C_Item.GetItemInfo(itemID)
                itemLevel = itemLevel or minLevel or 0
                if (isUsable ~= false) and (minLevel or 0) <= playerLevel and (numAvailable == nil or numAvailable == -1 or numAvailable > 0) then
                    if not bestMerchant or itemLevel > bestMerchant.itemLevel then
                        bestMerchant = {
                            index = i,
                            id = itemID,
                            name = itemLink or itemName or GetMerchantItemLink(i) or "ammo",
                            price = price,
                            stackSize = stackSize,
                            itemLevel = itemLevel,
                            minLevel = minLevel or 1,
                        }
                    end
                end
            end
        end
    end

    if not bestMerchant then return end

    local expectedMinLevel = GetExpectedVendorAmmoMinLevel()
    if (bestMerchant.minLevel or 1) < expectedMinLevel then
        print(format("|cff33ff66QuiverMaster:|r |cffffaa00Auto-buy skipped|r — vendor only sells %s (Req Lvl %d, below your Lvl %d tier). Opened manual card.", bestMerchant.name, bestMerchant.minLevel or 1, expectedMinLevel))
        if RefreshManualVendorCard then
            if manualVendorCard then manualVendorCard.preferUpgrade = nil end
            RefreshManualVendorCard(false, true)
        end
        return
    end

    local stackCap = bestMerchant.stackSize or 200
    local vendorTotal, vendorInBags = 0, 0
    local partialTopOff = 0

    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local isQuiver = IsQuiverBag(bag, kind)
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == bestMerchant.id then
                local count = info.stackCount or 0
                vendorTotal = vendorTotal + count
                if not isQuiver then
                    vendorInBags = vendorInBags + count
                end
                if partialTopOff == 0 and count > 0 and count < stackCap then
                    partialTopOff = stackCap - count
                end
            end
        end
    end

    local freeQuiverSlots, freeGeneralSlots = GetFreeSlotBreakdown(kind)
    local currentBagStacks = math.ceil(vendorInBags / stackCap)
    local allowedOverflowStacks = math.min(overflowSetting, currentBagStacks + freeGeneralSlots)

    local targetRounds = (quiverTargetStacks + allowedOverflowStacks) * stackCap
    local roundsNeeded = targetRounds - vendorTotal
    if roundsNeeded <= 0 then return end

    local cappedBySpace = false
    local maxPhysicalAdd = partialTopOff + ((freeQuiverSlots + math.max(0, allowedOverflowStacks - currentBagStacks)) * stackCap)
    if maxPhysicalAdd <= 0 then
        print("|cff33ff66QuiverMaster:|r Skipped vendor restock (quiver and bags are full).")
        return
    end
    if maxPhysicalAdd < roundsNeeded then
        roundsNeeded = maxPhysicalAdd
        cappedBySpace = true
    end

    local cappedByGold = false
    local maxBatch = stackCap

    if (bestMerchant.price or 0) > 0 then
        local reserveCopper = (QuiverMasterDB.restockGoldReserve or 0) * 10000
        local spendable = math.max(0, (GetMoney() or 0) - reserveCopper - 1)
        local unitPrice = bestMerchant.price / math.max(1, maxBatch)
        local maxAffordable = math.floor(spendable / unitPrice)
        if maxAffordable <= 0 then
            if reserveCopper > 0 then
                print(format("|cff33ff66QuiverMaster:|r Skipped vendor restock (protecting %dg reserve).", QuiverMasterDB.restockGoldReserve))
            else
                print("|cff33ff66QuiverMaster:|r Skipped vendor restock (not enough gold).")
            end
            return
        end
        if maxAffordable < roundsNeeded then
            roundsNeeded = maxAffordable
            cappedByGold = true
        end
    end

    local remaining = roundsNeeded
    if partialTopOff > 0 and remaining >= partialTopOff then
        local afterTopOff = remaining - partialTopOff
        remaining = partialTopOff + (math.floor(afterTopOff / maxBatch) * maxBatch)
    else
        remaining = math.floor(remaining / maxBatch) * maxBatch
    end
    if remaining <= 0 then return end

    local boughtSoFar = 0
    local firstBatch = (partialTopOff > 0) and partialTopOff or maxBatch

     local function FinishRestock()
        if cappedByGold then
            print(format("|cff33ff66QuiverMaster:|r Restocked %dx %s (limited by gold / reserve).", boughtSoFar, bestMerchant.name))
        elseif cappedBySpace then
            print(format("|cff33ff66QuiverMaster:|r Restocked %dx %s (limited by bag / quiver space).", boughtSoFar, bestMerchant.name))
        else
            print(format("|cff33ff66QuiverMaster:|r Restocked %dx %s (up to %d).", boughtSoFar, bestMerchant.name, targetRounds))
        end
        C_Timer.After(0.3, function()
            if not InCombat() then
                ShuffleOverflowToQuiver()
            end
        end)
    end

    local function BuyNextBatch()
        if remaining <= 0 then
            FinishRestock()
            return
        end
        if MerchantFrame and not MerchantFrame:IsShown() then
            if boughtSoFar > 0 then
                print(format("|cff33ff66QuiverMaster:|r Restocked %dx %s (vendor closed).", boughtSoFar, bestMerchant.name))
            end
            return
        end

        local isFirst = (boughtSoFar == 0)
        local batch = isFirst and math.min(remaining, firstBatch) or math.min(remaining, maxBatch)

        BuyMerchantItem(bestMerchant.index, batch)
        remaining = remaining - batch
        boughtSoFar = boughtSoFar + batch

        if remaining > 0 then
            local delay = (isFirst and partialTopOff > 0) and 0.35 or 0.15
            C_Timer.After(delay, BuyNextBatch)
        else
            FinishRestock()
        end
    end

    BuyNextBatch()
end

local function FormatQMCoin(copper)
    copper = math.floor(copper or 0)
    if copper <= 0 then return "|cffffffff0c|r" end
    if GetCoinTextureString then
        return GetCoinTextureString(copper)
    elseif C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(copper)
    end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local out = ""
    if g > 0 then out = out .. format("|cffffd100%dg|r ", g) end
    if s > 0 or g > 0 then out = out .. format("|cffc7c7cf%ds|r ", s) end
    if c > 0 then out = out .. format("|cffeda55f%dc|r", c) end
    return out
end

local function GetMerchantCompatibleAmmo()
    local kind = GetWeaponAmmoKind()
    if not kind or not MerchantFrame or not MerchantFrame:IsShown() then return nil end

    local playerLevel = UnitLevel("player") or 1
    local equippedID = GetInventoryItemID("player", AMMO_SLOT)
    local equippedLevel = 0
    if equippedID then
        local _, _, _, _, _, cID, sID = C_Item.GetItemInfoInstant(equippedID)
        if cID == PROJECTILE and sID == kind then
            local _, _, _, lvl = C_Item.GetItemInfo(equippedID)
            equippedLevel = lvl or 0
        end
    end

    local bestUpgrade, matchingEquipped, bestOverall
    for i = 1, GetMerchantNumItems() do
        local itemID = GetMerchantItemID(i)
        if itemID then
            local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
            if classID == PROJECTILE and subClassID == kind then
                local price, stackSize, numAvailable, isUsable = 0, 200, -1, true
                if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
                    local info = C_MerchantFrame.GetItemInfo(i)
                    if info then
                        price = info.price or 0
                        stackSize = info.stackSize or 200
                        numAvailable = info.numAvailable
                        isUsable = info.isUsable
                    end
                elseif GetMerchantItemInfo then
                    local _, _, p, s, n, u = GetMerchantItemInfo(i)
                    price = p or 0
                    stackSize = s or 200
                    numAvailable = n
                    isUsable = u
                end

                local itemName, itemLink, _, itemLevel, minLevel, _, _, _, _, icon = C_Item.GetItemInfo(itemID)
                itemLevel = itemLevel or minLevel or 0
                if (isUsable ~= false) and (minLevel or 0) <= playerLevel and (numAvailable == nil or numAvailable == -1 or numAvailable > 0) then
                    local entry = {
                        index = i,
                        id = itemID,
                        name = itemName or "Ammo",
                        link = itemLink or itemName or GetMerchantItemLink(i) or "Ammo",
                        icon = icon or 132382,
                        price = price,
                        stackSize = stackSize or 200,
                        itemLevel = itemLevel,
                        minLevel = minLevel or 0,
                        isUpgrade = (equippedLevel > 0 and itemLevel > equippedLevel),
                    }
                    if equippedID and itemID == equippedID then
                        matchingEquipped = entry
                    end
                    if entry.isUpgrade and (not bestUpgrade or itemLevel > bestUpgrade.itemLevel) then
                        bestUpgrade = entry
                    end
                    if not bestOverall or itemLevel > bestOverall.itemLevel then
                        bestOverall = entry
                    end
                end
            end
        end
    end

    return bestUpgrade or matchingEquipped or bestOverall, bestUpgrade, matchingEquipped
end

local function BuildManualVendorCard()

    if manualVendorCard then return end
    local f = CreateFrame("Frame", "QuiverMasterManualVendorCard", UIParent, "BackdropTemplate")
    f:SetWidth(376)
    f:SetHeight(178)
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()

    f.header = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.header:SetPoint("TOPLEFT", 10, -9)
    f.header:SetText("|cff33ff66QUIVERMASTER — MANUAL RESTOCK|r")

    local closeBtn = CreateFrame("Button", nil, f, "BackdropTemplate")
    closeBtn:SetSize(18, 18)
    closeBtn:SetPoint("TOPRIGHT", -6, -6)
    closeBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    closeBtn:SetBackdropColor(0.14, 0.08, 0.08, 0.95)
    closeBtn:SetBackdropBorderColor(0.85, 0.25, 0.25, 0.9)
    local closeFs = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    closeFs:SetPoint("CENTER")
    closeFs:SetText("x")
     closeBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    f.upgradeBanner = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.upgradeBanner:SetHeight(26)
    f.upgradeBanner:SetPoint("TOPLEFT", 10, -28)
    f.upgradeBanner:SetPoint("TOPRIGHT", -10, -28)
    f.upgradeBanner:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f.upgradeBanner:SetBackdropColor(0.14, 0.11, 0.04, 0.95)
    f.upgradeBanner:SetBackdropBorderColor(1.0, 0.78, 0.15, 0.95)
    f.upgradeBanner:Hide()

    f.upgradeText = f.upgradeBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.upgradeText:SetPoint("LEFT", 8, 0)

    f.useUpgradeBtn = CreateFrame("Button", nil, f.upgradeBanner, "BackdropTemplate")
    f.useUpgradeBtn:SetSize(86, 18)
    f.useUpgradeBtn:SetPoint("RIGHT", -4, 0)
    f.useUpgradeBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f.useUpgradeBtn:SetBackdropColor(0.08, 0.18, 0.11, 0.95)
    f.useUpgradeBtn:SetBackdropBorderColor(0.20, 0.85, 0.48, 1.0)
    local upgBtnFs = f.useUpgradeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    upgBtnFs:SetPoint("CENTER")
    upgBtnFs:SetText("|cff33ff66Use Upgrade|r")
    f.useUpgradeBtn.fs = upgBtnFs

    f.ammoRow = CreateFrame("Frame", nil, f)
    f.ammoRow:SetHeight(28)
    f.ammoRow:SetPoint("TOPLEFT", 10, -30)
    f.ammoRow:SetPoint("TOPRIGHT", -10, -30)

    f.ammoIcon = f.ammoRow:CreateTexture(nil, "ARTWORK")
    f.ammoIcon:SetSize(24, 24)
    f.ammoIcon:SetPoint("LEFT", 0, 0)
    f.ammoIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    f.ammoTitle = f.ammoRow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.ammoTitle:SetPoint("LEFT", f.ammoIcon, "RIGHT", 8, 5)

    f.ammoStock = f.ammoRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.ammoStock:SetPoint("LEFT", f.ammoIcon, "RIGHT", 8, -6)

    f.stackLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")

    f.stackLabel:SetPoint("TOPLEFT", f.ammoRow, "BOTTOMLEFT", 0, -10)
    f.stackLabel:SetText("Full Stacks (x200):")

    f.stackVal = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.stackVal:SetPoint("TOPRIGHT", f.ammoRow, "BOTTOMRIGHT", 0, -10)

    f.stackSlider = CreateFrame("Slider", nil, f)
    f.stackSlider:SetPoint("TOPLEFT", f.stackLabel, "BOTTOMLEFT", 2, -6)
    f.stackSlider:SetPoint("TOPRIGHT", f.stackVal, "BOTTOMRIGHT", -2, -6)
    f.stackSlider:SetHeight(14)
    f.stackSlider:SetOrientation("HORIZONTAL")
    f.stackSlider:SetMinMaxValues(0, 20)
    f.stackSlider:SetValueStep(1)
    f.stackSlider:SetObeyStepOnDrag(true)
    f.stackSlider:SetValue(2)

    local sTrack = f.stackSlider:CreateTexture(nil, "BACKGROUND")
    sTrack:SetAllPoints()
    sTrack:SetHeight(5)
    sTrack:SetColorTexture(0.09, 0.11, 0.14, 0.95)

    local sThumb = f.stackSlider:CreateTexture(nil, "OVERLAY")
    sThumb:SetSize(10, 14)
    sThumb:SetColorTexture(0.36, 0.78, 1.00, 1.0)
    f.stackSlider:SetThumbTexture(sThumb)

    local sFill = f.stackSlider:CreateTexture(nil, "ARTWORK")
    sFill:SetPoint("LEFT", sTrack, "LEFT", 0, 0)
    sFill:SetHeight(5)
    sFill:SetColorTexture(0.20, 0.85, 0.48, 1.0)
    f.sFill = sFill

    local sOverflowFill = f.stackSlider:CreateTexture(nil, "ARTWORK")
    sOverflowFill:SetHeight(5)
    sOverflowFill:SetColorTexture(0.36, 0.78, 1.00, 1.0)
    f.sOverflowFill = sOverflowFill

    f.quiverFullTick = f.stackSlider:CreateTexture(nil, "OVERLAY")
    f.quiverFullTick:SetSize(2, 14)
    f.quiverFullTick:SetColorTexture(1.0, 0.22, 0.22, 0.95)

    f.quiverFullText = f.stackSlider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.quiverFullText:SetPoint("TOP", f.quiverFullTick, "BOTTOM", 0, -2)
    f.quiverFullText:SetText("|cffff4444Q Full|r")

    f.stackSlider:SetScript("OnValueChanged", function(_, val)
        f.selectedStacks = math.floor(val + 0.5)
        if RefreshManualVendorCard then RefreshManualVendorCard(true) end
    end)

    f.costText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.costText:SetPoint("BOTTOMLEFT", 10, 14)

    f.buyBtn = CreateFrame("Button", nil, f, "BackdropTemplate")
    f.buyBtn:SetSize(128, 24)
    f.buyBtn:SetPoint("BOTTOMRIGHT", -10, 8)

    f.topOffCb = CreateFrame("CheckButton", nil, f, "InterfaceOptionsCheckButtonTemplate")
    f.topOffCb:SetScale(0.82)
    f.topOffCb:SetPoint("RIGHT", f.buyBtn, "LEFT", -76 / 0.82, 0)
    f.topOffCb:SetChecked(true)
    f.topOffCb:SetScript("OnClick", function()
        if RefreshManualVendorCard then RefreshManualVendorCard() end
    end)

    f.buyBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f.buyBtn:SetBackdropColor(0.08, 0.18, 0.11, 0.98)
    f.buyBtn:SetBackdropBorderColor(0.20, 0.85, 0.48, 1.0)
    f.buyBtn.fs = f.buyBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.buyBtn.fs:SetPoint("CENTER")

    f.buyBtn:SetScript("OnClick", function()
        if not MerchantFrame or not MerchantFrame:IsShown() then return end
        local target = f.activeAmmo
        local toBuy = f.pendingRounds or 0
        if not target or toBuy <= 0 then return end

        if f.isLowTierWarning and not f.lowTierConfirmed then
            f.lowTierConfirmed = true
            f.buyBtn:SetBackdropColor(0.24, 0.12, 0.04, 0.98)
            f.buyBtn:SetBackdropBorderColor(1.0, 0.55, 0.10, 1.0)
            f.buyBtn.fs:SetText(format("|cffff9922Confirm (%d)|r", toBuy))
            return
        end
        f.lowTierConfirmed = false

        local batchSize = target.stackSize or 200

        local firstBatch = (f.pendingTopOff and f.pendingTopOff > 0) and f.pendingTopOff or batchSize
        local remaining = toBuy
        local bought = 0
        local function StepBuy()
            if remaining <= 0 or not MerchantFrame or not MerchantFrame:IsShown() then
                if bought > 0 then
                    print(format("|cff33ff66QuiverMaster:|r Purchased %dx %s.", bought, target.link))
                end
                C_Timer.After(0.2, function()
                    if RefreshManualVendorCard then RefreshManualVendorCard() end
                end)
                return
            end
            local isFirst = (bought == 0)
            local b = isFirst and math.min(remaining, firstBatch) or math.min(remaining, batchSize)
            BuyMerchantItem(target.index, b)
            remaining = remaining - b
            bought = bought + b
            if remaining > 0 then
                local delay = (isFirst and f.pendingTopOff and f.pendingTopOff > 0) and 0.35 or 0.15
                C_Timer.After(delay, StepBuy)
            else
                print(format("|cff33ff66QuiverMaster:|r Purchased %dx %s.", bought, target.link))
                C_Timer.After(0.2, function()
                    if RefreshManualVendorCard then RefreshManualVendorCard() end
                end)
            end
        end
        StepBuy()
    end)

    manualVendorCard = f
    if VendorCardEngine and VendorCardEngine.RegisterPanel then
        VendorCardEngine:RegisterPanel("QuiverMaster", f, 10)
    else
        f:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, -2)
    end
end

RefreshManualVendorCard = function(fromSlider, forceShow)
    if forceShow ~= nil and manualVendorCard then
        manualVendorCard.forcedByFallback = forceShow
    end
    local isForced = manualVendorCard and manualVendorCard.forcedByFallback

    if not QuiverMasterDB or not QuiverMasterDB.enabled or ((QuiverMasterDB.restockQuiverCap or 0) > 0 and not isForced) then
        if manualVendorCard then manualVendorCard:Hide() end
        return
    end
    if not MerchantFrame or not MerchantFrame:IsShown() then
        if manualVendorCard then
            manualVendorCard.forcedByFallback = false
            manualVendorCard:Hide()
        end
        return
    end

    local defaultAmmo, upgradeAmmo, currentAmmo = GetMerchantCompatibleAmmo()
    if not defaultAmmo then
        if manualVendorCard then manualVendorCard:Hide() end
        return
    end

    BuildManualVendorCard()
    if forceShow ~= nil then
        manualVendorCard.forcedByFallback = forceShow
    end
    if not fromSlider then
        manualVendorCard.lowTierConfirmed = false
    end

    local theme = GetThemeConfig(QuiverMasterDB.hudTheme or "emerald")
    manualVendorCard:SetBackdropColor(unpack(theme.bg))
    manualVendorCard:SetBackdropBorderColor(theme.border[1], theme.border[2], theme.border[3], math.max(0.45, theme.border[4] or 1))

    if not (VendorCardEngine and VendorCardEngine.RegisterPanel) then
        manualVendorCard:ClearAllPoints()
        manualVendorCard:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, -2)
    end

    if not fromSlider and upgradeAmmo and manualVendorCard.preferUpgrade == nil then
        manualVendorCard.preferUpgrade = true
    end

    local chosen = (upgradeAmmo and manualVendorCard.preferUpgrade and upgradeAmmo) or currentAmmo or defaultAmmo
    manualVendorCard.activeAmmo = chosen

    local expectedMinLevel = GetExpectedVendorAmmoMinLevel()
    local isUnderleveled = ((chosen.minLevel or 1) < expectedMinLevel)
    manualVendorCard.isLowTierWarning = isUnderleveled

    if upgradeAmmo then
        manualVendorCard.upgradeBanner:Show()
        manualVendorCard.upgradeBanner:SetBackdropColor(0.14, 0.11, 0.04, 0.95)
        manualVendorCard.upgradeBanner:SetBackdropBorderColor(1.0, 0.78, 0.15, 0.95)
        manualVendorCard.useUpgradeBtn:Show()
        manualVendorCard.upgradeText:SetText(format("|cffffd100Upgrade:|r %s (Lvl %d)", upgradeAmmo.link, upgradeAmmo.minLevel))
        manualVendorCard.useUpgradeBtn.fs:SetText(manualVendorCard.preferUpgrade and "|cff33ff66Selected|r" or "|cffffd100Switch|r")
        manualVendorCard.useUpgradeBtn:SetScript("OnClick", function()
            manualVendorCard.preferUpgrade = not manualVendorCard.preferUpgrade
            RefreshManualVendorCard()
        end)
        manualVendorCard.ammoRow:ClearAllPoints()
        manualVendorCard.ammoRow:SetPoint("TOPLEFT", 10, -60)
        manualVendorCard.ammoRow:SetPoint("TOPRIGHT", -10, -60)
        manualVendorCard:SetHeight(172)
    elseif isUnderleveled then
        manualVendorCard.upgradeBanner:Show()
        manualVendorCard.upgradeBanner:SetBackdropColor(0.20, 0.08, 0.04, 0.95)
        manualVendorCard.upgradeBanner:SetBackdropBorderColor(1.0, 0.45, 0.10, 0.95)
        manualVendorCard.useUpgradeBtn:Hide()
        manualVendorCard.upgradeText:SetText(format("|cffff6622Low-Tier Ammo:|r Req Lvl %d (below Lvl %d tier)", chosen.minLevel or 1, expectedMinLevel))
        manualVendorCard.ammoRow:ClearAllPoints()
        manualVendorCard.ammoRow:SetPoint("TOPLEFT", 10, -60)
        manualVendorCard.ammoRow:SetPoint("TOPRIGHT", -10, -60)
        manualVendorCard:SetHeight(172)
    else
        manualVendorCard.upgradeBanner:Hide()
        manualVendorCard.ammoRow:ClearAllPoints()
        manualVendorCard.ammoRow:SetPoint("TOPLEFT", 10, -30)
        manualVendorCard.ammoRow:SetPoint("TOPRIGHT", -10, -30)
        manualVendorCard:SetHeight(142)
    end

    local kind = GetWeaponAmmoKind()
    local stackCap = chosen.stackSize or 200
    local ownedChosen, partialTopOff = 0, 0
    local quiverHasPartial = false

    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local isQuiver = IsQuiverBag(bag, kind)
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == chosen.id then
                local c = info.stackCount or 0
                ownedChosen = ownedChosen + c
                if partialTopOff == 0 and c > 0 and c < stackCap then
                    partialTopOff = stackCap - c
                    quiverHasPartial = isQuiver
                end
            end
        end
    end

    local freeQ, freeB = GetFreeSlotBreakdown(kind)
    local totalFreeSlots = freeQ + freeB
    local maxStacks = math.max(0, math.min(20, totalFreeSlots))
    manualVendorCard.stackSlider:SetMinMaxValues(0, maxStacks)
    local curStacks = math.min(maxStacks, manualVendorCard.selectedStacks or 2)
    manualVendorCard.selectedStacks = curStacks
    if not fromSlider then
        manualVendorCard.stackSlider:SetValue(curStacks)
    end

    manualVendorCard.ammoIcon:SetTexture(chosen.icon)
    manualVendorCard.ammoTitle:SetText(chosen.link)
    manualVendorCard.ammoStock:SetText(format("|cff8b929eOwned:|r |cffffffff%d|r  |cff6c727d|||r  |cff8b929eQuiver Free:|r |cff33ff66%d|r  |cff6c727d|||r  |cff8b929eBag Free:|r |cff5cc8ff%d|r", ownedChosen, freeQ, freeB))

    if partialTopOff > 0 then
        manualVendorCard.topOffCb.Text:SetText(format("Top off (+%d)", partialTopOff))
        manualVendorCard.topOffCb:Enable()
        manualVendorCard.topOffCb:SetAlpha(1.0)
    else
        manualVendorCard.topOffCb.Text:SetText("Top off (Full)")
        manualVendorCard.topOffCb:SetChecked(false)
        manualVendorCard.topOffCb:Disable()
        manualVendorCard.topOffCb:SetAlpha(0.45)
    end

    local isTopOffChecked = (partialTopOff > 0 and manualVendorCard.topOffCb:GetChecked())
    local topOffRounds = isTopOffChecked and partialTopOff or 0
    local stackRounds = curStacks * stackCap
    local totalBuyRounds = topOffRounds + stackRounds
    manualVendorCard.pendingTopOff = topOffRounds
    manualVendorCard.pendingRounds = totalBuyRounds

    local stacksToFillQuiver = freeQ
    if quiverHasPartial and not isTopOffChecked and stacksToFillQuiver > 0 then
        stacksToFillQuiver = stacksToFillQuiver + 1
    end

    local sliderW = manualVendorCard.stackSlider:GetWidth()
    if not sliderW or sliderW <= 0 then sliderW = 352 end

    local qStacks = math.min(curStacks, stacksToFillQuiver)
    local oStacks = math.max(0, curStacks - stacksToFillQuiver)

    if maxStacks > 0 and qStacks > 0 then
        manualVendorCard.sFill:SetWidth(sliderW * (qStacks / maxStacks))
        manualVendorCard.sFill:Show()
    else
        manualVendorCard.sFill:Hide()
    end

    if maxStacks > 0 and oStacks > 0 then
        local qEndX = sliderW * (qStacks / maxStacks)
        manualVendorCard.sOverflowFill:ClearAllPoints()
        manualVendorCard.sOverflowFill:SetPoint("LEFT", manualVendorCard.stackSlider, "LEFT", qEndX, 0)
        manualVendorCard.sOverflowFill:SetWidth(sliderW * (oStacks / maxStacks))
        manualVendorCard.sOverflowFill:Show()
    else
        manualVendorCard.sOverflowFill:Hide()
    end

    if maxStacks > 0 and stacksToFillQuiver > 0 and stacksToFillQuiver <= maxStacks then
        local pct = stacksToFillQuiver / maxStacks
        manualVendorCard.quiverFullTick:ClearAllPoints()
        manualVendorCard.quiverFullTick:SetPoint("CENTER", manualVendorCard.stackSlider, "LEFT", sliderW * pct, 0)
        manualVendorCard.quiverFullTick:Show()
        manualVendorCard.quiverFullText:Show()
    else
        manualVendorCard.quiverFullTick:Hide()
        manualVendorCard.quiverFullText:Hide()
    end

    manualVendorCard.stackVal:SetText(format("%d stack%s (+%d)", curStacks, curStacks == 1 and "" or "s", stackRounds))

    local unitPrice = (chosen.price or 0) / math.max(1, stackCap)
    local totalCopper = math.floor((totalBuyRounds * unitPrice) + 0.5)
    manualVendorCard.costText:SetText(format("Cost: %s", FormatQMCoin(totalCopper)))

    local canAfford = ((GetMoney() or 0) >= totalCopper)
    if totalBuyRounds <= 0 then
        manualVendorCard.buyBtn:Disable()
        manualVendorCard.buyBtn:SetAlpha(0.45)
        manualVendorCard.buyBtn:SetBackdropColor(0.08, 0.18, 0.11, 0.98)
        manualVendorCard.buyBtn:SetBackdropBorderColor(0.20, 0.85, 0.48, 1.0)
        manualVendorCard.buyBtn.fs:SetText("Select Amount")
    elseif not canAfford then
        manualVendorCard.buyBtn:Disable()
        manualVendorCard.buyBtn:SetAlpha(0.45)
        manualVendorCard.buyBtn:SetBackdropColor(0.08, 0.18, 0.11, 0.98)
        manualVendorCard.buyBtn:SetBackdropBorderColor(0.20, 0.85, 0.48, 1.0)
        manualVendorCard.buyBtn.fs:SetText("|cffff4444Not Enough Gold|r")
    elseif isUnderleveled and not manualVendorCard.lowTierConfirmed then
        manualVendorCard.buyBtn:Enable()
        manualVendorCard.buyBtn:SetAlpha(1.0)
        manualVendorCard.buyBtn:SetBackdropColor(0.20, 0.10, 0.04, 0.98)
        manualVendorCard.buyBtn:SetBackdropBorderColor(1.0, 0.55, 0.10, 1.0)
        manualVendorCard.buyBtn.fs:SetText(format("|cffffaa22Low Tier (%d)|r", totalBuyRounds))
    else
        manualVendorCard.buyBtn:Enable()
        manualVendorCard.buyBtn:SetAlpha(1.0)
        manualVendorCard.buyBtn:SetBackdropColor(0.08, 0.18, 0.11, 0.98)
        manualVendorCard.buyBtn:SetBackdropBorderColor(0.20, 0.85, 0.48, 1.0)
        manualVendorCard.buyBtn.fs:SetText(format("|cff33ff66Buy %d Rounds|r", totalBuyRounds))
    end

    manualVendorCard:Show()
end

local shuffleCallbacks = {}

local function RunShuffleCallbacks()
    if #shuffleCallbacks == 0 then return end
    local pending = shuffleCallbacks
    shuffleCallbacks = {}
    for _, fn in ipairs(pending) do
        fn()
    end
end

local function ShuffleOverflowToQuiver(onDone)
    if type(onDone) == "function" then
        table.insert(shuffleCallbacks, onDone)
    end
    shufflePending = false
    if not (QuiverMasterDB and QuiverMasterDB.enabled and QuiverMasterDB.autoShuffle) then
        RunShuffleCallbacks()
        return
    end
    if InCombat() or UnitIsDeadOrGhost("player") or CursorHasItem() then
        RunShuffleCallbacks()
        return
    end

    local sawLocked = false
    local partials = {}

    -- PHASE 1: Consolidate ALL partial projectile stacks across all bags/quivers regardless of equipped weapon
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local isSpecializedBag = (bag >= 1 and GetEquippedBagFamily(bag) ~= 0)
        local numSlots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                if info.isLocked then
                    sawLocked = true
                else
                    local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(info.itemID)
                    if classID == PROJECTILE then
                        local maxStack = C_Item.GetItemMaxStackSizeByID(info.itemID) or 200
                        local count = info.stackCount or 1
                        if count < maxStack then
                            if partials[info.itemID] then
                                local first = partials[info.itemID]
                                local second = { bag = bag, slot = slot, count = count, isSpecializedBag = isSpecializedBag }
                                local src, dst = first, second

                                -- Always merge INTO the quiver/pouch stack first; otherwise merge smaller into larger
                                if first.isSpecializedBag ~= second.isSpecializedBag then
                                    if first.isSpecializedBag then
                                        src, dst = second, first
                                    else
                                        src, dst = first, second
                                    end
                                elseif count < first.count then
                                    src, dst = second, first
                                end

                                C_Container.PickupContainerItem(src.bag, src.slot)
                                if CursorHasItem() then
                                    C_Container.PickupContainerItem(dst.bag, dst.slot)
                                    if CursorHasItem() then ClearCursor() end
                                    C_Timer.After(0.25, ShuffleOverflowToQuiver)
                                    return
                                else
                                    sawLocked = true
                                end
                            else
                                partials[info.itemID] = { bag = bag, slot = slot, count = count, isSpecializedBag = isSpecializedBag }
                            end
                        end
                    end
                end
            end
        end
    end

    -- PHASE 2: Move any projectile stack from normal bags into a matching quiver/pouch with free space
    local function FindFreeSpecializedBag(ammoSubClass)
        for bag = 1, (NUM_BAG_SLOTS or 4) do
            if IsQuiverBag(bag, ammoSubClass) then
                local free = C_Container.GetContainerNumFreeSlots(bag) or 0
                if free > 0 then
                    return bag
                end
            end
        end
        return nil
    end

    for bag = 0, (NUM_BAG_SLOTS or 4) do
        if bag == 0 or GetEquippedBagFamily(bag) == 0 then
            local numSlots = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID then
                    if info.isLocked then
                        sawLocked = true
                    else
                        local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
                        if classID == PROJECTILE then
                            local targetBag = FindFreeSpecializedBag(subClassID)
                            if targetBag then
                                C_Container.PickupContainerItem(bag, slot)
                                if CursorHasItem() then
                                    for qSlot = 1, (C_Container.GetContainerNumSlots(targetBag) or 0) do
                                        if not C_Container.GetContainerItemInfo(targetBag, qSlot) then
                                            C_Container.PickupContainerItem(targetBag, qSlot)
                                            if CursorHasItem() then ClearCursor() end
                                            C_Timer.After(0.25, ShuffleOverflowToQuiver)
                                            return
                                        end
                                    end
                                    if CursorHasItem() then ClearCursor() end
                                else
                                    sawLocked = true
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if sawLocked then
        C_Timer.After(0.3, ShuffleOverflowToQuiver)
        return
    end

    UpdateTrackingAndHUD()
    RunShuffleCallbacks()
end


local SHUFFLE_DELAY = 3.0 -- seconds after leaving combat / bag changes before pushing overflow ammo to quiver

local function QueueShuffle(delay, onDone)
    if InCombat() then
        if type(onDone) == "function" then onDone() end
        return
    end
    if delay == 0 then
        shufflePending = false
        ShuffleOverflowToQuiver(onDone)
        return
    end
    if type(onDone) == "function" then
        table.insert(shuffleCallbacks, onDone)
    end
    if shufflePending then return end
    shufflePending = true
    C_Timer.After(delay or SHUFFLE_DELAY, ShuffleOverflowToQuiver)
end

local function FinishCombatTracking()
    if combatRun then
        local span = (combatRun.last or 0) - combatRun.start
        if combatRun.used >= MIN_USED and span >= MIN_SPAN then
            session.used = session.used + combatRun.used
            session.seconds = session.seconds + span
            session.lastRate = (combatRun.used / span) * 60
        end
    end
    combatRun = nil
    combatStart = nil
    UpdateTrackingAndHUD()
end

local function CreateHUD()
    hudFrame = CreateFrame("Frame", "QuiverMasterHUD", UIParent)
    hudFrame:SetSize(195, 26)
    ApplyHUDStyle(hudFrame, 0.45, 0.45, 0.45, 0.95)
    hudFrame:SetMovable(true)
    hudFrame:EnableMouse(true)
    hudFrame:RegisterForDrag("LeftButton")

    ApplyHUDSettings()

    local alertBar = CreateFrame("Button", "QuiverMasterHUDAlertBar", hudFrame)
    alertBar:SetHeight(28)
    alertBar:SetPoint("BOTTOM", hudFrame, "TOP", 0, 3)
    ApplyHUDStyle(alertBar, 1.0, 0.68, 0.1, 0.95)
    alertBar:RegisterForClicks("LeftButtonUp")
    alertBar:SetScript("OnClick", function()
        if alertBar.isCountAlert then
            countTestUntil = 0
            alertBar.dismissedTotal = lastTotal
            alertBar:Hide()
        else
            QuiverMaster_CycleAmmo()
        end
    end)
    alertBar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.isCountAlert then
            GameTooltip:AddLine("Ammo Threshold Alert", 1, 0.82, 0)
            GameTooltip:AddLine("Click to dismiss until ammo drops further.", 0.7, 0.7, 0.7)
        else
            GameTooltip:AddLine("Ammo Swap Reminder", 1, 0.82, 0)
            if InCombat() then
                GameTooltip:AddLine("Locked in combat (Feign Death to swap).", 1.0, 0.30, 0.30)
            else
                GameTooltip:AddLine("Click here or the HUD icon to equip recommended ammo.", 0.3, 0.9, 0.5)
                GameTooltip:AddLine("Ignore if intentionally saving Boss ammo.", 0.7, 0.7, 0.7)
            end
        end
        GameTooltip:Show()
    end)
    alertBar:SetScript("OnLeave", function() GameTooltip:Hide() end)

    alertBar.text = alertBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    alertBar.text:SetPoint("CENTER", 0, 0)
    alertBar.text:SetJustifyH("CENTER")
    alertBar.text:SetWordWrap(true)
    alertBar:Hide()
    hudFrame.alertBar = alertBar

    hudFrame:SetScript("OnDragStart", function(self)
        if not QuiverMasterDB.locked then
            self:StartMoving()
        end
    end)
    hudFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        QuiverMasterDB.point = { point, "UIParent", relPoint, x, y }
    end)

    hudFrame:SetScript("OnEnter", function(self)
        local total, inQuiver, inBags, filledSlots, totalSlots, _, equippedCount, backupCount = GetAmmoState()
        if not total then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("QuiverMaster", 1, 0.82, 0)
        local equippedID = GetInventoryItemID("player", AMMO_SLOT)
        if equippedID then
            local equippedName = C_Item.GetItemNameByID(equippedID)
            if equippedName then
                GameTooltip:AddDoubleLine("Equipped:", format("%s (%d)", equippedName, equippedCount or total), 0.8, 0.8, 0.8, 0.2, 1, 0.4)
            end
        end
        if backupCount and backupCount > 0 then
            GameTooltip:AddDoubleLine("Backup Reserve:", tostring(backupCount), 0.8, 0.8, 0.8, 0.85, 0.85, 0.85)
        end
        GameTooltip:AddDoubleLine("Total Ammo:", tostring(total), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine("In Quiver:", format("%d (%d/%d slots)", inQuiver, filledSlots, totalSlots), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("In Main Bags:", tostring(inBags), 0.8, 0.8, 0.8, 0.6, 0.85, 1)
        local avg = GetAverageRoundsPerMin()
        if avg then
            GameTooltip:AddDoubleLine("Avg Usage:", format("%.1f / min", avg), 0.8, 0.8, 0.8, 0.6, 0.85, 1)
            GameTooltip:AddDoubleLine("Est. Time Left:", FormatTimeLeft((equippedCount or total) / avg), 0.8, 0.8, 0.8, 0.6, 0.85, 1)
        else
            GameTooltip:AddDoubleLine("Est. Time Left:", "Shoot in combat to measure", 0.8, 0.8, 0.8, 0.6, 0.6, 0.6)
        end
        if backupCount and backupCount > 0 then
            GameTooltip:AddLine("Click icon to swap | Drag icon to Action Bar", 0.3, 0.9, 0.5)
        end
        if not QuiverMasterDB.locked then
            GameTooltip:AddLine("Drag bar to move | /qm options for settings", 0.5, 0.5, 0.5)
        end
        GameTooltip:Show()
    end)
    hudFrame:SetScript("OnLeave", function() GameTooltip:Hide() end)

    hudFrame.text = hudFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hudFrame.text:SetPoint("LEFT", 11, 0)

    local swapBtn = CreateFrame("Button", "QuiverMasterHUDSwapButton", hudFrame)
    swapBtn:SetSize(20, 20)
    swapBtn:SetPoint("RIGHT", -5, 0)
    ApplyHUDStyle(swapBtn, 0.65, 0.65, 0.65, 0.95)
    swapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    swapBtn:RegisterForDrag("LeftButton")

    swapBtn.icon = swapBtn:CreateTexture(nil, "ARTWORK")
    swapBtn.icon:SetPoint("TOPLEFT", 2, -2)
    swapBtn.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    swapBtn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local hl = swapBtn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(swapBtn.icon)
    hl:SetTexture("Interface\Buttons\ButtonHilight-Square")
    hl:SetBlendMode("ADD")

    swapBtn:SetScript("OnClick", function()
        QuiverMaster_CycleAmmo()
    end)
    swapBtn:SetScript("OnDragStart", function()
        if InCombat() then
            print("|cff33ff66QuiverMaster:|r Leave combat first to drag the swap macro onto an action bar.")
            return
        end
        local nextAmmo = GetNextSwapAmmo()
        local macroIdx = SyncSwapMacro(nextAmmo, true)
        if macroIdx and PickupMacro then
            PickupMacro(macroIdx)
        else
            print("|cff33ff66QuiverMaster:|r Macro slots full—bind a key under Options -> Key Bindings -> QuiverMaster.")
        end
    end)
    swapBtn:SetScript("OnEnter", function(self)
        local hint = EvaluateEquipHint()
        local nextAmmo = (hint and hint.target) or GetNextSwapAmmo()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Quick-Swap Ammo", 1, 0.82, 0)
        if nextAmmo then
            GameTooltip:AddDoubleLine("Switch to:", format("%s (%d)", nextAmmo.name, nextAmmo.count or 0), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        if InCombat() then
            GameTooltip:AddLine("Locked in combat (Feign Death to swap).", 1.0, 0.30, 0.30)
        else
            GameTooltip:AddLine("Click: Swap Boss / Trash ammo", 0.3, 0.9, 0.5)
            GameTooltip:AddLine("Drag: Place onto any Action Bar slot", 0.6, 0.85, 1)
        end
        GameTooltip:Show()
    end)
    swapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    swapBtn:Hide()
    hudFrame.swapBtn = swapBtn
end

local function CreateOptionsPanel()
    local panel = CreateFrame("Frame", "QuiverMasterOptionsPanel")
    panel.name = "QuiverMaster"
    optionsPanel = panel

    local tPanel = CreateFrame("Frame", "QuiverMasterThemesPanel")
    tPanel.name = "Themes"
    tPanel.parent = "QuiverMaster"
    themesPanel = tPanel

    local themedWidgets = {}
    local swatchUpdaters = {}
    local syncCallbacks = {}

    local function GetActiveBarPalette()
        local key = (QuiverMasterDB and QuiverMasterDB.hudTheme) or "emerald"
        local base = GetThemeConfig(key)
        return {
            bg           = base.bg,
            border       = base.border,
            header       = base.header or { 0.20, 1.00, 0.40, 1.00 },
            text         = base.text or { 0.84, 0.88, 0.92, 1.00 },
            accent       = base.accent or { 0.36, 0.78, 1.00, 1.00 },
            trackBg      = (QuiverMasterDB and QuiverMasterDB.barTrackBg) or base.track or { 0.09, 0.11, 0.14, 0.95 },
            trackBorder  = (QuiverMasterDB and QuiverMasterDB.barTrackBorder) or base.border,
            quiverFill   = (QuiverMasterDB and QuiverMasterDB.barQuiverFill) or base.fill or { 0.20, 0.85, 0.48, 1.00 },
            overflowFill = (QuiverMasterDB and QuiverMasterDB.barOverflowFill) or base.overflow or { 0.36, 0.78, 1.00, 1.00 },
            tickColor    = (QuiverMasterDB and QuiverMasterDB.barTickColor) or base.ticks or { 1.00, 1.00, 1.00, 0.25 },
            borderSize   = (QuiverMasterDB and QuiverMasterDB.barBorderSize) or 1,
            showTicks    = (QuiverMasterDB and QuiverMasterDB.barShowTicks ~= false),
            barHeight    = (QuiverMasterDB and QuiverMasterDB.barHeight) or 12,
        }
    end

    local function NotifySync()
        for _, fn in ipairs(syncCallbacks) do fn() end
    end

    local function RefreshOptionsTheme()
        local pal = GetActiveBarPalette()
        local h = pal.barHeight or 12

        for _, p in ipairs({ panel, tPanel }) do
            if p.cardBg then p.cardBg:SetColorTexture(unpack(pal.bg)) end
            if p.cardBorder then
                local bA = (pal.border[4] or 0) > 0 and pal.border[4] or 0.35
                p.cardBorder:SetBackdropBorderColor(pal.border[1], pal.border[2], pal.border[3], bA)
            end
            if p.titleFs then p.titleFs:SetTextColor(unpack(pal.header)) end
        end

        if panel.themeBadge then
            local tCfg = GetThemeConfig((QuiverMasterDB and QuiverMasterDB.hudTheme) or "emerald")
            panel.themeBadge:SetText("Theme: " .. (tCfg.name or "Custom"))
        end

        for _, item in ipairs(themedWidgets) do
            if item.kind == "header" then
                item.fs:SetTextColor(unpack(pal.header))
            elseif item.kind == "divider" then
                item.tex:SetColorTexture(pal.border[1], pal.border[2], pal.border[3], 0.45)
            elseif item.kind == "label" then
                item.fs:SetTextColor(unpack(pal.text))
            elseif item.kind == "accentLabel" then
                item.fs:SetTextColor(unpack(pal.accent))
            elseif item.kind == "flatBtn" then
                item.bg:SetColorTexture(unpack(pal.trackBg))
                if item.border then item.border:SetBackdropBorderColor(unpack(pal.border)) end
                item.fs:SetTextColor(unpack(pal.text))
            elseif item.kind == "userPresetBtn" then
                item.bg:SetColorTexture(unpack(pal.trackBg))
                item.border:SetBackdropBorderColor(unpack(pal.accent))
                item.fs:SetTextColor(unpack(pal.accent))
            elseif item.kind == "miniSlider" then
                item.track:SetColorTexture(unpack(pal.trackBg))
                item.fill:SetColorTexture(unpack(pal.quiverFill))
                item.thumb:SetColorTexture(unpack(pal.overflowFill))
            elseif item.kind == "dualSlider" then
                item.topTitle:SetTextColor(unpack(pal.header))
                item.liveReadout:SetTextColor(unpack(pal.accent))
                item.subText:SetTextColor(pal.text[1] * 0.85, pal.text[2] * 0.85, pal.text[3] * 0.85, 1)
                item.track:SetHeight(h)
                item.quiverFill:SetHeight(h)
                item.overflowFill:SetHeight(h)
                item.track:SetColorTexture(unpack(pal.trackBg))
                item.quiverFill:SetColorTexture(unpack(pal.quiverFill))
                item.overflowFill:SetColorTexture(unpack(pal.overflowFill))
                item.topIcon:SetVertexColor(unpack(pal.quiverFill))
                item.botIcon:SetVertexColor(unpack(pal.overflowFill))

                if pal.borderSize > 0 then
                    item.trackBorder:Show()
                    item.trackBorder:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = pal.borderSize })
                    item.trackBorder:SetBackdropBorderColor(unpack(pal.trackBorder))
                else
                    item.trackBorder:Hide()
                end

                for i, tick in ipairs(item.ticks) do
                    if pal.showTicks then
                        tick:Show()
                        tick:SetHeight(i == item.maxQuiver and (h + 6) or math.max(4, h - 3))
                        if i == item.maxQuiver then
                            tick:SetColorTexture(pal.tickColor[1], pal.tickColor[2], pal.tickColor[3], math.min(1, (pal.tickColor[4] or 0.25) + 0.45))
                        else
                            tick:SetColorTexture(unpack(pal.tickColor))
                        end
                    else
                        tick:Hide()
                    end
                end
            end
        end

        for _, fn in ipairs(swatchUpdaters) do fn() end
    end

    local function MakeFlatButton(parent, width, height, text, onClick)
        local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
        btn:SetSize(width, height)
        local bg = btn:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture("Interface\\Buttons\\WHITE8X8")

        local border = CreateFrame("Frame", nil, btn, "BackdropTemplate")
        border:SetAllPoints()
        border:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })

        local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("CENTER")
        fs:SetText(text)

        btn:SetScript("OnClick", onClick)
        table.insert(themedWidgets, { kind = "flatBtn", bg = bg, border = border, fs = fs })
        return btn, fs
    end

    local soundMenu = CreateFrame("Frame", "QuiverMasterSoundMenu", panel, "BackdropTemplate")
    soundMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    soundMenu:SetSize(148, (#ALERT_SOUNDS * 22) + 12)
    soundMenu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    soundMenu:SetBackdropColor(0.06, 0.07, 0.09, 0.98)
    soundMenu:SetBackdropBorderColor(0.20, 0.78, 0.45, 1.0)
    soundMenu:EnableMouse(true)
    soundMenu:Hide()

    local activeSoundSelect
    soundMenu.items = {}
    for idx, s in ipairs(ALERT_SOUNDS) do
        local item = CreateFrame("Button", nil, soundMenu)
        item:SetSize(136, 20)
        item:SetPoint("TOPLEFT", 6, -6 - ((idx - 1) * 22))
        local hl = item:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.20, 0.78, 0.45, 0.22)
        local check = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        check:SetPoint("LEFT", 4, 0)
        check:SetText("|cff33ff66>|r")
        item.check = check
        local lbl = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", 16, 0)
        lbl:SetText(s.label)
        item.lbl = lbl
        item.soundKey = s.key
        item:SetScript("OnClick", function()
            if activeSoundSelect then activeSoundSelect(s.key) end
            PlayAlertSound(s.key)
            soundMenu:Hide()
        end)
        soundMenu.items[idx] = item
    end
    panel:HookScript("OnHide", function() soundMenu:Hide() end)

    local function OpenSoundMenu(anchorBtn, currentKey, onSelect)
        if soundMenu:IsShown() and soundMenu.anchor == anchorBtn then
            soundMenu:Hide()
            return
        end
        soundMenu.anchor = anchorBtn
        activeSoundSelect = onSelect
        for _, item in ipairs(soundMenu.items) do
            local isCur = (item.soundKey == currentKey)
            item.check:SetShown(isCur)
            item.lbl:SetTextColor(isCur and 0.2 or 0.9, isCur and 1.0 or 0.9, isCur and 0.4 or 0.9)
        end
        soundMenu:ClearAllPoints()
        soundMenu:SetPoint("BOTTOMLEFT", anchorBtn, "TOPLEFT", 0, 2)
        soundMenu:Show()
    end

    local function GetSoundLabel(key)
        for _, s in ipairs(ALERT_SOUNDS) do
            if s.key == key then return s.label end
        end
        return "None"
    end

        local function CreateDualVendorSlider(parent)
        local container = CreateFrame("Frame", nil, parent)
        container:SetHeight(106)

        local topTitle = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        topTitle:SetPoint("TOPLEFT", 0, 0)
        topTitle:SetText("Auto-Vendor Ammo Target")

        local liveReadout = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        liveReadout:SetPoint("TOPRIGHT", 0, 0)

        local track = container:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("TOPLEFT", 2, -46)
        track:SetPoint("TOPRIGHT", -2, -46)
        track:SetHeight(12)
        track:SetTexture("Interface\\Buttons\\WHITE8X8")

        local trackBorder = CreateFrame("Frame", nil, container, "BackdropTemplate")
        trackBorder:SetPoint("TOPLEFT", track, "TOPLEFT", -1, 1)
        trackBorder:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", 1, -1)

        local quiverFill = container:CreateTexture(nil, "ARTWORK", nil, 1)
        quiverFill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
        quiverFill:SetHeight(12)
        quiverFill:SetTexture("Interface\\Buttons\\WHITE8X8")

        local overflowFill = container:CreateTexture(nil, "ARTWORK", nil, 1)
        overflowFill:SetHeight(12)
        overflowFill:SetTexture("Interface\\Buttons\\WHITE8X8")

        local ticks = {}
        for i = 1, 35 do
            local tick = container:CreateTexture(nil, "ARTWORK", nil, 3)
            ticks[i] = tick
        end

        local topThumb = CreateFrame("Button", nil, container)
        topThumb:SetSize(28, 22)
        topThumb:EnableMouse(true)
        local topIcon = topThumb:CreateTexture(nil, "OVERLAY")
        topIcon:SetSize(15, 15)
        topIcon:SetPoint("BOTTOM", topThumb, "BOTTOM", 0, 0)
        topIcon:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
        topIcon:SetRotation(math.rad(-90))
        local topTag = topThumb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        topTag:SetPoint("BOTTOM", topIcon, "TOP", 0, 1)

        local botThumb = CreateFrame("Button", nil, container)
        botThumb:SetSize(44, 22)
        botThumb:EnableMouse(true)
        local botIcon = botThumb:CreateTexture(nil, "OVERLAY")
        botIcon:SetSize(15, 15)
        botIcon:SetPoint("TOP", botThumb, "TOP", 0, 0)
        botIcon:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
        botIcon:SetRotation(math.rad(90))
        local botTag = botThumb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        botTag:SetPoint("TOP", botIcon, "BOTTOM", 0, -1)

        local capMarker = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        capMarker:SetText("Q Full")

        local subText = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        subText:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -90)

        local sliderWidgetData = {
            kind = "dualSlider",
            topTitle = topTitle,
            liveReadout = liveReadout,
            subText = subText,
            track = track,
            trackBorder = trackBorder,
            quiverFill = quiverFill,
            overflowFill = overflowFill,
            topIcon = topIcon,
            botIcon = botIcon,
            ticks = ticks,
            maxQuiver = 16,
        }
        table.insert(themedWidgets, sliderWidgetData)

        local draggingMode = nil

        local function GetBounds()
            local maxQuiver = GetEquippedQuiverSlots()
            local maxOverflow = 16
            return maxQuiver, maxOverflow, maxQuiver + maxOverflow
        end

        local function UpdateLayout()
            if not QuiverMasterDB then return end
            local trackW = track:GetWidth()
            if not trackW or trackW <= 0 then return end

            local maxQuiver, _, maxTotal = GetBounds()
            sliderWidgetData.maxQuiver = maxQuiver

            local qVal = QuiverMasterDB.restockQuiverCap
            if qVal == nil then qVal = maxQuiver end
            qVal = math.min(maxQuiver, math.max(0, qVal))
            QuiverMasterDB.restockQuiverCap = qVal

            local savedOverflow = math.min(16, math.max(0, QuiverMasterDB.restockOverflowStacks or 0))
            local isQuiverFull = (qVal >= maxQuiver)
            local activeOverflow = isQuiverFull and savedOverflow or 0

            local capX = trackW * (maxQuiver / maxTotal)
            local qX = trackW * (qVal / maxTotal)
            local oEnd = trackW * ((maxQuiver + activeOverflow) / maxTotal)

            quiverFill:SetWidth(math.max(0.1, qX))
            overflowFill:ClearAllPoints()
            overflowFill:SetPoint("TOPLEFT", track, "TOPLEFT", capX, 0)
            overflowFill:SetWidth(math.max(0.1, oEnd - capX))

            local pal = GetActiveBarPalette()
            local h = pal.barHeight or 12
            for i = 1, #ticks do
                if i < maxTotal and pal.showTicks then
                    ticks[i]:Show()
                    ticks[i]:SetSize(i == maxQuiver and 2 or 1, i == maxQuiver and (h + 6) or math.max(4, h - 3))
                    ticks[i]:ClearAllPoints()
                    ticks[i]:SetPoint("CENTER", track, "LEFT", trackW * (i / maxTotal), 0)
                    if i == maxQuiver then
                        ticks[i]:SetColorTexture(pal.tickColor[1], pal.tickColor[2], pal.tickColor[3], math.min(1, (pal.tickColor[4] or 0.25) + 0.45))
                    else
                        ticks[i]:SetColorTexture(unpack(pal.tickColor))
                    end
                else
                    ticks[i]:Hide()
                end
            end

            capMarker:ClearAllPoints()
            capMarker:SetPoint("BOTTOM", track, "TOPLEFT", capX, 4)
            if isQuiverFull then
                capMarker:SetTextColor(unpack(pal.quiverFill))
            else
                capMarker:SetTextColor(0.65, 0.68, 0.72, 0.85)
            end

            topThumb:ClearAllPoints()
            topThumb:SetPoint("BOTTOM", track, "TOPLEFT", qX, 2)
            if isQuiverFull then
                topIcon:Hide()
                topTag:Hide()
            else
                topIcon:Show()
                topTag:Show()
                topTag:ClearAllPoints()
                if qVal == 0 then
                    topTag:SetPoint("BOTTOMLEFT", topIcon, "TOPLEFT", 0, 1)
                    topTag:SetText("Manual")
                else
                    topTag:SetPoint("BOTTOM", topIcon, "TOP", 0, 1)
                    topTag:SetText("Q:" .. qVal)
                end
            end

            botThumb:ClearAllPoints()
            botThumb:SetPoint("TOP", track, "BOTTOMLEFT", oEnd, -2)
            if isQuiverFull then
                botThumb:SetAlpha(1.0)
                botTag:SetText("+" .. activeOverflow)
                subText:SetText(format("Quiver full (%d/%d) — click or drag right half to set bag overflow (+0 to +16).", maxQuiver, maxQuiver))
            else
                botThumb:SetAlpha(0.35)
                botTag:SetText(savedOverflow > 0 and format("Locked (+%d)", savedOverflow) or "Locked")
                subText:SetText(format("Fill Quiver to %d/%d to unlock Bag Overflow slots (previous +%d remembered).", maxQuiver, maxQuiver, savedOverflow))
            end

            local totalStacks = qVal + activeOverflow
            if totalStacks == 0 then
                liveReadout:SetText("|cff5cc8ffManual Vendor Card (0 rounds)|r")
            else
                liveReadout:SetText(format("Quiver: %d  |  Overflow: +%d  |  Total: %d (%d)",
                    qVal, activeOverflow, totalStacks, totalStacks * 200))
            end
        end

        local function SlotFromCursor()
            local left = track:GetLeft()
            local trackW = track:GetWidth()
            local _, _, maxTotal = GetBounds()
            if not left or not trackW or trackW <= 0 then return 0 end
            local cursorX = GetCursorPosition() / track:GetEffectiveScale()
            local pct = math.max(0, math.min(1, (cursorX - left) / trackW))
            return math.floor((pct * maxTotal) + 0.5)
        end

        local trackHit = CreateFrame("Button", nil, container)
        trackHit:SetPoint("TOPLEFT", track, "TOPLEFT", -4, 4)
        trackHit:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", 4, -4)
        trackHit:EnableMouse(true)

        trackHit:SetScript("OnMouseDown", function()
            local maxQuiver, maxOverflow = GetBounds()
            local slot = SlotFromCursor()
            if slot <= maxQuiver then
                QuiverMasterDB.restockQuiverCap = math.max(0, slot)
                draggingMode = "top"
            elseif (QuiverMasterDB.restockQuiverCap or 0) >= maxQuiver then
                QuiverMasterDB.restockOverflowStacks = math.min(maxOverflow, math.max(0, slot - maxQuiver))
                draggingMode = "bottom"
            end
            NotifySync()
        end)
        trackHit:SetScript("OnMouseUp", function() draggingMode = nil end)

        topThumb:SetScript("OnMouseDown", function() draggingMode = "top" end)
        topThumb:SetScript("OnMouseUp", function() draggingMode = nil end)
        botThumb:SetScript("OnMouseDown", function()
            local maxQuiver = GetBounds()
            if (QuiverMasterDB.restockQuiverCap or 0) >= maxQuiver then draggingMode = "bottom" end
        end)
        botThumb:SetScript("OnMouseUp", function() draggingMode = nil end)

        container:SetScript("OnUpdate", function()
            if not draggingMode then return end
            if not IsMouseButtonDown("LeftButton") then draggingMode = nil return end
            local maxQuiver, maxOverflow = GetBounds()
            local slot = SlotFromCursor()
            if draggingMode == "top" then
                QuiverMasterDB.restockQuiverCap = math.min(maxQuiver, math.max(0, slot))
            elseif draggingMode == "bottom" and (QuiverMasterDB.restockQuiverCap or 0) >= maxQuiver then
                QuiverMasterDB.restockOverflowStacks = math.min(maxOverflow, math.max(0, slot - maxQuiver))
            end
            NotifySync()
        end)

        container:SetScript("OnSizeChanged", UpdateLayout)
        container:SetScript("OnShow", UpdateLayout)
        table.insert(syncCallbacks, UpdateLayout)
        return container
    end

    local function MakeUserPresetButton(parent, height, slotIndex)
        local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
        btn:SetHeight(height)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local bg = btn:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture("Interface\\Buttons\\WHITE8X8")

        local border = CreateFrame("Frame", nil, btn, "BackdropTemplate")
        border:SetAllPoints()
        border:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })

        local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("CENTER")
        fs:SetWordWrap(false)

        local function GetPresetSlot()
            QuiverMasterDB.userPresets = QuiverMasterDB.userPresets or {
                { name = "Preset 1", q = 16, o = 4 },
                { name = "Preset 2", q = 16, o = 12 },
            }
            return QuiverMasterDB.userPresets[slotIndex]
        end

        local function RefreshLabel()
            if not QuiverMasterDB then return end
            local p = GetPresetSlot()
            local suffix = format(" (%d+%d)", p.q or 0, p.o or 0)
            local maxTextWidth = math.max(40, (btn:GetWidth() or 120) - 10)
            local displayName = p.name or ("Preset " .. slotIndex)

            fs:SetText(displayName .. suffix)
            if fs:GetUnboundedStringWidth() > maxTextWidth then
                local trimmed = displayName
                while #trimmed > 1 do
                    trimmed = trimmed:sub(1, -2)
                    fs:SetText(trimmed .. "..." .. suffix)
                    if fs:GetUnboundedStringWidth() <= maxTextWidth then break end
                end
            end
        end
        btn:SetScript("OnSizeChanged", RefreshLabel)
        table.insert(syncCallbacks, RefreshLabel)

        local function PromptPresetName()
            if not panel.renameBox then
                local box = CreateFrame("Frame", nil, panel, "BackdropTemplate")
                box:SetSize(290, 86)
                box:SetPoint("CENTER")
                box:SetFrameStrata("FULLSCREEN_DIALOG")
                box:SetBackdrop({
                    bgFile = "Interface\\Buttons\\WHITE8X8",
                    edgeFile = "Interface\\Buttons\\WHITE8X8",
                    edgeSize = 2,
                })
                box:SetBackdropColor(0.06, 0.07, 0.09, 0.98)
                box:SetBackdropBorderColor(0.20, 0.78, 0.45, 1.0)
                box:EnableMouse(true)

                local title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                title:SetPoint("TOP", 0, -10)
                title:SetText("Name Your Saved Preset")

                local eb = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
                eb:SetSize(230, 22)
                eb:SetPoint("TOP", 0, -32)
                eb:SetMaxLetters(24)
                eb:SetAutoFocus(true)
                box.eb = eb

                local saveBtn = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
                saveBtn:SetSize(90, 22)
                saveBtn:SetPoint("BOTTOM", 0, 10)
                saveBtn:SetText("Save")

                local function Commit()
                    local txt = strtrim(eb:GetText() or "")
                    if txt ~= "" and box.targetPreset then
                        box.targetPreset.name = txt
                    end
                    if box.refreshFn then box.refreshFn() end
                    box:Hide()
                end

                eb:SetScript("OnEnterPressed", Commit)
                eb:SetScript("OnEscapePressed", function() box:Hide() end)
                saveBtn:SetScript("OnClick", Commit)
                panel.renameBox = box
            end

            local box = panel.renameBox
            box.targetPreset = GetPresetSlot()
            box.refreshFn = RefreshLabel
            box.eb:SetText(box.targetPreset.name or ("Preset " .. slotIndex))
            box:Show()
            box.eb:SetFocus()
            box.eb:HighlightText()
        end

        btn:SetScript("OnClick", function(_, mouseButton)
            local p = GetPresetSlot()
            if mouseButton == "RightButton" or IsShiftKeyDown() then
                p.q = QuiverMasterDB.restockQuiverCap or GetEquippedQuiverSlots()
                p.o = QuiverMasterDB.restockOverflowStacks or 0
                RefreshLabel()
                PromptPresetName()
            else
                QuiverMasterDB.restockQuiverCap = math.min(GetEquippedQuiverSlots(), p.q or 0)
                QuiverMasterDB.restockOverflowStacks = p.o or 0
                NotifySync()
            end
        end)

        btn:SetScript("OnEnter", function(self)
            local p = GetPresetSlot()
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(format("%s (%d Quiver + %d Overflow)", p.name or "Preset", p.q or 0, p.o or 0), 1, 1, 1)
            GameTooltip:AddLine("Left-Click: Load preset", 0.3, 0.9, 0.5)
            GameTooltip:AddLine("Right-Click or Shift-Click: Save & rename", 1.0, 0.82, 0.0)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

        table.insert(themedWidgets, { kind = "userPresetBtn", bg = bg, border = border, fs = fs })
        return btn
    end

    local sliderSyncers = {}
    local function CreateThemedSliderRow(parent, labelStr, key, minVal, maxVal, step, formatFunc, onChange)
        local row = CreateFrame("Frame", nil, parent)
        row:SetHeight(22)

        local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lbl:SetPoint("LEFT", 0, 0)
        lbl:SetText(labelStr)
        table.insert(themedWidgets, { kind = "label", fs = lbl })

        local valFs = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        valFs:SetPoint("RIGHT", 0, 0)
        valFs:SetWidth(64)
        valFs:SetJustifyH("RIGHT")
        table.insert(themedWidgets, { kind = "accentLabel", fs = valFs })

        local slider = CreateFrame("Slider", nil, row)
        slider:SetPoint("LEFT", 215, 0)
        slider:SetPoint("RIGHT", valFs, "LEFT", -10, 0)
        slider:SetHeight(14)
        slider:SetOrientation("HORIZONTAL")
        slider:SetMinMaxValues(minVal, maxVal)
        slider:SetValueStep(step)
        slider:SetObeyStepOnDrag(true)

        local track = slider:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT", 0, 0)
        track:SetPoint("RIGHT", 0, 0)
        track:SetHeight(4)
        track:SetTexture("Interface\\Buttons\\WHITE8X8")

        local thumb = slider:CreateTexture(nil, "OVERLAY")
        thumb:SetSize(8, 14)
        thumb:SetTexture("Interface\\Buttons\\WHITE8X8")
        slider:SetThumbTexture(thumb)

        local fill = slider:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("LEFT", track, "LEFT", 0, 0)
        fill:SetPoint("RIGHT", thumb, "CENTER", 0, 0)
        fill:SetHeight(4)
        fill:SetTexture("Interface\\Buttons\\WHITE8X8")

        local updating = false
        local function SyncVal(val)
            updating = true
            val = math.floor((val / step) + 0.5) * step
            if step < 1 then val = tonumber(format("%.2f", val)) end
            slider:SetValue(val)
            valFs:SetText(formatFunc(val))
            updating = false
        end

        slider:SetScript("OnValueChanged", function(_, val)
            if updating or not QuiverMasterDB then return end
            val = math.floor((val / step) + 0.5) * step
            if step < 1 then val = tonumber(format("%.2f", val)) end
            QuiverMasterDB[key] = val
            valFs:SetText(formatFunc(val))
            if onChange then onChange(val) end
        end)

        table.insert(sliderSyncers, function()
            SyncVal(QuiverMasterDB[key] or minVal)
        end)
        table.insert(themedWidgets, { kind = "miniSlider", track = track, fill = fill, thumb = thumb })
        return row
    end

        local card = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    card:SetPoint("TOPLEFT", 8, -8)
    card:SetPoint("BOTTOMRIGHT", -8, 8)

    panel.cardBg = card:CreateTexture(nil, "BACKGROUND")
    panel.cardBg:SetAllPoints()
    panel.cardBg:SetTexture("Interface\\Buttons\\WHITE8X8")

    panel.cardBorder = CreateFrame("Frame", nil, card, "BackdropTemplate")
    panel.cardBorder:SetAllPoints()
    panel.cardBorder:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })

    local headerIcon = card:CreateTexture(nil, "ARTWORK")
    headerIcon:SetSize(22, 22)
    headerIcon:SetPoint("TOPLEFT", 16, -12)
    headerIcon:SetTexture("Interface\\AddOns\\QuiverMaster\\icon")
    headerIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    panel.titleFs = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    panel.titleFs:SetPoint("LEFT", headerIcon, "RIGHT", 8, 0)
    panel.titleFs:SetText("QuiverMaster")

    panel.themeBadge = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.themeBadge:SetPoint("LEFT", panel.titleFs, "RIGHT", 12, -1)

    local openThemesBtn = MakeFlatButton(card, 120, 22, "Themes Page >", function()
        if Settings and Settings.OpenToCategory and themesCategoryID then
            Settings.OpenToCategory(themesCategoryID)
        end
    end)
    openThemesBtn:SetPoint("TOPRIGHT", -16, -12)

    local lockHudBtn, lockHudFs
    lockHudBtn, lockHudFs = MakeFlatButton(card, 96, 22, "HUD: Unlocked", function()
        QuiverMasterDB.locked = not QuiverMasterDB.locked
        if panel.UpdateLockButton then panel:UpdateLockButton() end
    end)
    lockHudBtn:SetPoint("RIGHT", openThemesBtn, "LEFT", -8, 0)

    function panel:UpdateLockButton()
        if not QuiverMasterDB then return end
        lockHudFs:SetText(QuiverMasterDB.locked and "|cffffcc00HUD: Locked|r" or "HUD: Unlocked")
    end

    -- ScrollFrame inside the themed card so all controls have generous breathing room
    local scrollFrame = CreateFrame("ScrollFrame", nil, card, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 14, -42)
    scrollFrame:SetPoint("BOTTOMRIGHT", -30, 12)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(540, 520)
    scrollFrame:SetScrollChild(content)
    scrollFrame:SetScript("OnSizeChanged", function(self)
        content:SetWidth(self:GetWidth())
    end)

    local function AddDivider(anchor, yOff)
        local d = content:CreateTexture(nil, "ARTWORK")
        d:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, yOff or -10)
        d:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, 0)
        d:SetHeight(1)
        table.insert(themedWidgets, { kind = "divider", tex = d })
        return d
    end

    -- 1. VENDOR DUAL-THUMB SLIDER FIRST (Full Window Width)
    local dualSlider = CreateDualVendorSlider(content)
    dualSlider:SetPoint("TOPLEFT", 2, -2)
    dualSlider:SetPoint("TOPRIGHT", -4, -2)

    -- 4 Equal-Width Preset Buttons spanning the exact width of the slider bar
    local presetRow = CreateFrame("Frame", nil, content)
    presetRow:SetPoint("TOPLEFT", dualSlider, "BOTTOMLEFT", 0, -4)
    presetRow:SetPoint("TOPRIGHT", dualSlider, "BOTTOMRIGHT", 0, -4)
    presetRow:SetHeight(24)

    local btnManual = MakeFlatButton(presetRow, 100, 24, "Manual Card (0+0)", function()
        QuiverMasterDB.restockQuiverCap = 0
        QuiverMasterDB.restockOverflowStacks = 0
        NotifySync()
    end)
    local btnFull = MakeFlatButton(presetRow, 100, 24, "Full Quiver", function()
        QuiverMasterDB.restockQuiverCap = GetEquippedQuiverSlots()
        QuiverMasterDB.restockOverflowStacks = 0
        NotifySync()
    end)
    local btnUser1 = MakeUserPresetButton(presetRow, 24, 1)
    local btnUser2 = MakeUserPresetButton(presetRow, 24, 2)

    local presetBtns = { btnManual, btnFull, btnUser1, btnUser2 }
    presetRow:SetScript("OnSizeChanged", function(self)
        local w = self:GetWidth()
        if not w or w <= 0 then return end
        local gap = 8
        local bW = (w - (gap * 3)) / 4
        for i, b in ipairs(presetBtns) do
            b:ClearAllPoints()
            b:SetWidth(bW)
            b:SetPoint("TOPLEFT", (i - 1) * (bW + gap), 0)
        end
    end)

    local goldSlider = CreateThemedSliderRow(content, "Vendor Restock Gold Reserve", "restockGoldReserve", 0, 5, 0.5, function(v)
        if v == 0 then return "0 (Off)" end
        return (v % 1 == 0) and format("%dg", v) or format("%.1fg", v)
    end)
    goldSlider:SetPoint("TOPLEFT", presetRow, "BOTTOMLEFT", 0, -10)
    goldSlider:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, 0)

    local div1 = AddDivider(goldSlider, -10)

    -- 2. CHECKBOX OPTIONS SECOND (Clean 2-Column Grid)
    local cbHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cbHeader:SetPoint("TOPLEFT", div1, "BOTTOMLEFT", 0, -8)
    cbHeader:SetText("General & Automation")
    table.insert(themedWidgets, { kind = "header", fs = cbHeader })

    local cbGrid = CreateFrame("Frame", nil, content)
    cbGrid:SetPoint("TOPLEFT", cbHeader, "BOTTOMLEFT", 0, -4)
    cbGrid:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, 0)
    cbGrid:SetHeight(48)

    local checkControls = {}
    local checkDefs = {
        { key = "enabled",     label = "Enable QuiverMaster",           col = 0, row = 0, onChange = function() UpdateTrackingAndHUD() end },
        { key = "hud",         label = "Show Ammo HUD",                 col = 0, row = 1, onChange = function() UpdateTrackingAndHUD() end },
        { key = "autoEquip",   label = "Better Ammo HUD Alert",         col = 1, row = 0, onChange = function() UpdateTrackingAndHUD() end },
        { key = "autoShuffle", label = "Auto-Shuffle Overflow to Quiver", col = 1, row = 1, onChange = function(v) if v then QueueShuffle() end end },
    }

    for _, def in ipairs(checkDefs) do
        local cb = CreateFrame("CheckButton", nil, cbGrid, "InterfaceOptionsCheckButtonTemplate")
        cb:SetScale(0.90)
        cb:SetPoint("TOPLEFT", (def.col * 270) / 0.90, -(def.row * 24) / 0.90)
        cb.Text:SetText(def.label)
        cb:SetScript("OnClick", function(self)
            QuiverMasterDB[def.key] = self:GetChecked() and true or false
            if def.onChange then def.onChange(QuiverMasterDB[def.key]) end
        end)
        checkControls[def.key] = cb
    end

    local scaleSlider = CreateThemedSliderRow(content, "HUD Scale", "hudScale", 0.5, 2.0, 0.05, function(v)
        return format("%.2fx", v)
    end, function() ApplyHUDSettings() end)
    scaleSlider:SetPoint("TOPLEFT", cbGrid, "BOTTOMLEFT", 0, -6)
    scaleSlider:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, 0)

    local div2 = AddDivider(scaleSlider, -10)
    -- 3. ALERT BARS + BOSS LESSER-AMMO ALERT AT THE BOTTOM
    local alertHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    alertHeader:SetPoint("TOPLEFT", div2, "BOTTOMLEFT", 0, -8)
    alertHeader:SetText("Ammo Thresholds & Boss Alerts")
    table.insert(themedWidgets, { kind = "header", fs = alertHeader })

    local tierRefreshers = {}
    local function BuildAlertTier(anchor, labelStr, prefix, thresholdKey, minVal, maxVal, step, defaultSound, resetFlag)
        local refreshRow
        local sRow = CreateThemedSliderRow(content, labelStr, thresholdKey, minVal, maxVal, step, function(v)
            return v == 0 and "0 (Off)" or tostring(v)
        end, function() if refreshRow then refreshRow() end end)
        sRow:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8)
        sRow:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, 0)

        local sub = CreateFrame("Frame", nil, content)
        sub:SetPoint("TOPLEFT", sRow, "BOTTOMLEFT", 0, -2)
        sub:SetPoint("TOPRIGHT", sRow, "TOPRIGHT", 0, -2)
        sub:SetHeight(22)

        local chatCb = CreateFrame("CheckButton", nil, sub, "InterfaceOptionsCheckButtonTemplate")
        chatCb:SetScale(0.84)
        chatCb:SetPoint("LEFT", 12 / 0.84, 0)
        chatCb.Text:SetText("Chat")
        chatCb:SetScript("OnClick", function(self) QuiverMasterDB[prefix .. "Chat"] = self:GetChecked() and true or false end)

        local scrCb = CreateFrame("CheckButton", nil, sub, "InterfaceOptionsCheckButtonTemplate")
        scrCb:SetScale(0.84)
        scrCb:SetPoint("LEFT", 105 / 0.84, 0)
        scrCb.Text:SetText("Center Screen")
        scrCb:SetScript("OnClick", function(self) QuiverMasterDB[prefix .. "Screen"] = self:GetChecked() and true or false end)

        local tstBtn = MakeFlatButton(sub, 54, 20, "Test", function()
            resetFlag()
            countTestKind = prefix
            countTestUntil = GetTime() + 5
            UpdateTrackingAndHUD()
            C_Timer.After(5.05, function()
                if GetTime() >= countTestUntil then UpdateTrackingAndHUD() end
            end)
            if prefix == "critical" then
                RaidNotice_AddMessage(RaidWarningFrame, "ALMOST OUT! (Test Alert)", ChatTypeInfo["RAID_WARNING"])
            elseif prefix == "low" then
                RaidNotice_AddMessage(RaidWarningFrame, "LOW AMMO WARNING! (Test Alert)", ChatTypeInfo["RAID_WARNING"])
            else
                RaidNotice_AddMessage(RaidWarningFrame, "Ammo Reminder (Test Alert)", ChatTypeInfo["SYSTEM"])
            end
            PlayAlertSound(QuiverMasterDB[prefix .. "Sound"] or defaultSound)
        end)
        tstBtn:SetPoint("RIGHT", 0, 0)

        local sndBtn, sndFs = MakeFlatButton(sub, 134, 20, "Sound", function(self)
            local cur = QuiverMasterDB[prefix .. "Sound"] or defaultSound
            OpenSoundMenu(self, cur, function(picked)
                QuiverMasterDB[prefix .. "Sound"] = picked
                if refreshRow then refreshRow() end
            end)
        end)
        sndBtn:SetPoint("RIGHT", tstBtn, "LEFT", -6, 0)

        refreshRow = function()
            local isOn = ((QuiverMasterDB[thresholdKey] or 0) > 0)
            chatCb:SetChecked(QuiverMasterDB[prefix .. "Chat"] ~= false)
            scrCb:SetChecked(QuiverMasterDB[prefix .. "Screen"] ~= false)
            sndFs:SetText(GetSoundLabel(QuiverMasterDB[prefix .. "Sound"] or defaultSound))
            sub:SetAlpha(isOn and 1.0 or 0.45)
        end
        table.insert(tierRefreshers, refreshRow)
        return sub
    end

    local warnSub = BuildAlertTier(alertHeader, "Ammo Reminder Threshold", "warn", "warnAt", 0, 1200, 50, "auction", function() warned400 = false end)
    local lowSub  = BuildAlertTier(warnSub, "Low Ammo Warning Threshold", "low", "lowAt", 0, 800, 25, "raid", function() warned200 = false end)
    local critSub = BuildAlertTier(lowSub, "Critical Ammo Threshold", "critical", "criticalAt", 0, 400, 10, "raid", function() warned50 = false end)

    local div3 = AddDivider(critSub, -10)

    -- Boss Lesser-Ammo Alert & Sound Selector grouped cleanly at the very bottom
    local bossRow = CreateFrame("Frame", nil, content)
    bossRow:SetPoint("TOPLEFT", div3, "BOTTOMLEFT", 0, -10)
    bossRow:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, 0)
    bossRow:SetHeight(24)

    local bossCb = CreateFrame("CheckButton", nil, bossRow, "InterfaceOptionsCheckButtonTemplate")
    bossCb:SetScale(0.90)
    bossCb:SetPoint("LEFT", 0, 0)
    bossCb.Text:SetText("Boss Lesser-Ammo Alert")
    checkControls.bossAmmoAlert = bossCb

    local raidCb = CreateFrame("CheckButton", nil, bossRow, "InterfaceOptionsCheckButtonTemplate")
    raidCb:SetScale(0.84)
    raidCb:SetPoint("LEFT", 215 / 0.84, 0)
    raidCb.Text:SetText("Raid")
    checkControls.bossAlertRaid = raidCb

    local dungCb = CreateFrame("CheckButton", nil, bossRow, "InterfaceOptionsCheckButtonTemplate")
    dungCb:SetScale(0.84)
    dungCb:SetPoint("LEFT", 280 / 0.84, 0)
    dungCb.Text:SetText("Dungeon")
    checkControls.bossAlertDungeon = dungCb

    local bossTestBtn = MakeFlatButton(bossRow, 54, 20, "Test", function()
        PlayAlertSound((QuiverMasterDB and QuiverMasterDB.bossAmmoSound) or "ready")
        bossTestUntil = GetTime() + 5
        UpdateTrackingAndHUD()
        C_Timer.After(5.05, function()
            if GetTime() >= bossTestUntil then UpdateTrackingAndHUD() end
        end)
    end)
    bossTestBtn:SetPoint("RIGHT", 0, 0)

    local bossSoundBtn, bossSoundFs = MakeFlatButton(bossRow, 134, 20, "Ready Check", function(self)
        local cur = (QuiverMasterDB and QuiverMasterDB.bossAmmoSound) or "ready"
        OpenSoundMenu(self, cur, function(picked)
            QuiverMasterDB.bossAmmoSound = picked
            if panel.UpdateBossSubControls then panel:UpdateBossSubControls() end
        end)
    end)
    bossSoundBtn:SetPoint("RIGHT", bossTestBtn, "LEFT", -6, 0)

    function panel:UpdateBossSubControls()
        local active = QuiverMasterDB and QuiverMasterDB.bossAmmoAlert and true or false
        raidCb:SetEnabled(active); raidCb:SetAlpha(active and 1.0 or 0.45)
        dungCb:SetEnabled(active); dungCb:SetAlpha(active and 1.0 or 0.45)
        bossSoundFs:SetText(GetSoundLabel((QuiverMasterDB and QuiverMasterDB.bossAmmoSound) or "ready"))
        bossSoundBtn:SetAlpha(active and 1.0 or 0.45)
        bossTestBtn:SetAlpha(active and 1.0 or 0.45)
    end

    bossCb:SetScript("OnClick", function(self)
        QuiverMasterDB.bossAmmoAlert = self:GetChecked() and true or false
        UpdateTrackingAndHUD()
        panel:UpdateBossSubControls()
    end)
    raidCb:SetScript("OnClick", function(self) QuiverMasterDB.bossAlertRaid = self:GetChecked() and true or false; UpdateTrackingAndHUD() end)
    dungCb:SetScript("OnClick", function(self) QuiverMasterDB.bossAlertDungeon = self:GetChecked() and true or false; UpdateTrackingAndHUD() end)

    -- Reset Buttons at bottom of scroll area
    local resetHudBtn = MakeFlatButton(content, 145, 22, "Reset HUD Position", function()
        QuiverMasterDB.point = { "CENTER", "UIParent", "CENTER", 0, -180 }
        ApplyHUDSettings()
        print("|cff33ff66QuiverMaster:|r HUD position reset.")
    end)
    resetHudBtn:SetPoint("TOPLEFT", bossRow, "BOTTOMLEFT", 0, -14)

    local resetAllBtn = MakeFlatButton(content, 145, 22, "Reset All Defaults", function()
        for k, v in pairs(defaults) do
            QuiverMasterDB[k] = type(v) == "table" and { unpack(v) } or v
        end
        QuiverMasterDB.restockQuiverCap = GetEquippedQuiverSlots()
        ApplyHUDSettings()
        UpdateTrackingAndHUD()
        panel:Refresh()
        print("|cff33ff66QuiverMaster:|r All settings reset to defaults.")
    end)
    resetAllBtn:SetPoint("LEFT", resetHudBtn, "RIGHT", 12, 0)

    function panel:Refresh()
        if not QuiverMasterDB then return end
        for k, cb in pairs(checkControls) do
            cb:SetChecked(QuiverMasterDB[k] and true or false)
        end
        for _, fn in ipairs(sliderSyncers) do fn() end
        for _, fn in ipairs(tierRefreshers) do fn() end
        if self.UpdateLockButton then self:UpdateLockButton() end
        self:UpdateBossSubControls()
        NotifySync()
        RefreshOptionsTheme()
    end

    panel:SetScript("OnShow", function(self) self:Refresh() end)

    local mainCategory
    if Settings and Settings.RegisterCanvasLayoutCategory then
        mainCategory = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(mainCategory)
        optionsCategoryID = mainCategory:GetID()
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end

        local tCardFrame = CreateFrame("Frame", nil, tPanel, "BackdropTemplate")
    tCardFrame:SetPoint("TOPLEFT", 8, -8)
    tCardFrame:SetPoint("BOTTOMRIGHT", -8, 8)

    tPanel.cardBg = tCardFrame:CreateTexture(nil, "BACKGROUND")
    tPanel.cardBg:SetAllPoints()
    tPanel.cardBg:SetTexture("Interface\\Buttons\\WHITE8X8")

    tPanel.cardBorder = CreateFrame("Frame", nil, tCardFrame, "BackdropTemplate")
    tPanel.cardBorder:SetAllPoints()
    tPanel.cardBorder:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })

    tPanel.titleFs = tCardFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    tPanel.titleFs:SetPoint("TOPLEFT", 18, -14)
    tPanel.titleFs:SetText("QuiverMaster — Themes & Bar Customization")

    local tSub = tCardFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tSub:SetPoint("TOPLEFT", 18, -38)
    tSub:SetText("Click a theme card to apply it to your Ammo HUD, Settings UI, and Auto-Vendor bar.")

    local cards = {}
    local cardW, cardH = 266, 68
    local gapX, gapY = 14, 8

    for idx, theme in ipairs(HUD_THEMES) do
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)

        local tCard = CreateFrame("Button", nil, tCardFrame, "BackdropTemplate")
        tCard:SetSize(cardW, cardH)
        tCard:SetPoint("TOPLEFT", 18 + col * (cardW + gapX), -56 - row * (cardH + gapY))
        tCard:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })

        tCard.bg = tCard:CreateTexture(nil, "BACKGROUND")
        tCard.bg:SetAllPoints()
        tCard.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        tCard.bg:SetColorTexture(unpack(theme.bg))

        local nameText = tCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nameText:SetPoint("TOPLEFT", 10, -7)
        nameText:SetText(theme.name)
        nameText:SetTextColor(unpack(theme.header or { 1, 0.82, 0 }))

        local badgeText = tCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        badgeText:SetPoint("TOPRIGHT", -10, -7)
        tCard.badgeText = badgeText

        local prevTrack = tCard:CreateTexture(nil, "ARTWORK")
        prevTrack:SetSize(cardW - 20, 7)
        prevTrack:SetPoint("TOPLEFT", 10, -24)
        prevTrack:SetColorTexture(unpack(theme.track or { 0.12, 0.14, 0.18, 1 }))

        local prevQ = tCard:CreateTexture(nil, "OVERLAY")
        prevQ:SetSize((cardW - 20) * 0.5, 7)
        prevQ:SetPoint("LEFT", prevTrack, "LEFT", 0, 0)
        prevQ:SetColorTexture(unpack(theme.fill or { 0.20, 0.85, 0.48, 1 }))

        local prevO = tCard:CreateTexture(nil, "OVERLAY")
        prevO:SetSize((cardW - 20) * 0.25, 7)
        prevO:SetPoint("LEFT", prevQ, "RIGHT", 0, 0)
        prevO:SetColorTexture(unpack(theme.overflow or { 0.36, 0.78, 1.00, 1 }))

        local descText = tCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        descText:SetPoint("TOPLEFT", 10, -36)
        descText:SetPoint("BOTTOMRIGHT", -10, 5)
        descText:SetJustifyH("LEFT")
        descText:SetJustifyV("TOP")
        descText:SetWordWrap(true)
        descText:SetTextColor(0.75, 0.77, 0.80)
        descText:SetText(theme.desc)

        tCard:SetScript("OnClick", function()
            QuiverMasterDB.hudTheme = theme.key
            QuiverMasterDB.barTrackBg = theme.track and { unpack(theme.track) } or nil
            QuiverMasterDB.barTrackBorder = theme.border and { unpack(theme.border) } or nil
            QuiverMasterDB.barQuiverFill = theme.fill and { unpack(theme.fill) } or nil
            QuiverMasterDB.barOverflowFill = theme.overflow and { unpack(theme.overflow) } or nil
            QuiverMasterDB.barTickColor = theme.ticks and { unpack(theme.ticks) } or nil
            ApplyAllHUDThemes()
            RefreshOptionsTheme()
            tPanel:Refresh()
        end)
        cards[theme.key] = tCard
    end

    local customHeader = tCardFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    customHeader:SetPoint("TOPLEFT", 18, -366)
    customHeader:SetText("Custom Bar Colors, Slot Ticks, Border & Height")
    table.insert(themedWidgets, { kind = "header", fs = customHeader })

    local function OpenBarColorPicker(dbKey, palKey)
        local pal = GetActiveBarPalette()
        local c = QuiverMasterDB[dbKey] or pal[palKey]
        local prevR, prevG, prevB, prevA = c[1], c[2], c[3], c[4] or 1.0
        local function ApplyCurrent()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            local a = ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha()
                or (1.0 - (OpacitySliderFrame and OpacitySliderFrame:GetValue() or 0))
            QuiverMasterDB[dbKey] = { r, g, b, a }
            RefreshOptionsTheme()
        end
        ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({
                r = prevR, g = prevG, b = prevB, opacity = prevA,
                hasOpacity = true,
                swatchFunc = ApplyCurrent,
                opacityFunc = ApplyCurrent,
                cancelFunc = function()
                    QuiverMasterDB[dbKey] = { prevR, prevG, prevB, prevA }
                    RefreshOptionsTheme()
                end,
            })
        else
            ColorPickerFrame.func = ApplyCurrent
            ColorPickerFrame.opacityFunc = ApplyCurrent
            ColorPickerFrame.cancelFunc = function()
                QuiverMasterDB[dbKey] = { prevR, prevG, prevB, prevA }
                RefreshOptionsTheme()
            end
            ColorPickerFrame.hasOpacity = true
            ColorPickerFrame.opacity = 1.0 - prevA
            ColorPickerFrame:SetColorRGB(prevR, prevG, prevB)
            ColorPickerFrame:Show()
        end
    end

    local function CreateBarSwatch(label, dbKey, palKey)
        local btn = CreateFrame("Button", nil, tCardFrame, "BackdropTemplate")
        btn:SetSize(96, 24)
        btn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        btn:SetBackdropColor(0.10, 0.11, 0.14, 0.9)
        btn:SetBackdropBorderColor(0.32, 0.35, 0.42, 1)
        local sw = btn:CreateTexture(nil, "OVERLAY")
        sw:SetSize(13, 13)
        sw:SetPoint("LEFT", 6, 0)
        sw:SetTexture("Interface\\Buttons\\WHITE8X8")
local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
fs:SetPoint("LEFT", sw, "RIGHT", 6, 0)
fs:SetText(label)
btn:SetScript("OnClick", function() OpenBarColorPicker(dbKey, palKey) end)
table.insert(swatchUpdaters, function()
local pal = GetActiveBarPalette()
sw:SetColorTexture(unpack(pal[palKey]))
end)
return btn
end
local sBg = CreateBarSwatch("Track BG", "barTrackBg", "trackBg")
sBg:SetPoint("TOPLEFT", 18, -386)
local sQ = CreateBarSwatch("Quiver", "barQuiverFill", "quiverFill")
sQ:SetPoint("TOPLEFT", 122, -386)
local sO = CreateBarSwatch("Overflow", "barOverflowFill", "overflowFill")
sO:SetPoint("TOPLEFT", 226, -386)
local sT = CreateBarSwatch("Slot Ticks", "barTickColor", "tickColor")
sT:SetPoint("TOPLEFT", 330, -386)
local sB = CreateBarSwatch("Border", "barTrackBorder", "trackBorder")
sB:SetPoint("TOPLEFT", 434, -386)
local borderBtn, borderFs
borderBtn, borderFs = MakeFlatButton(tCardFrame, 140, 22, "Border: 1px", function()
local cur = QuiverMasterDB.barBorderSize or 1
local nxt = (cur == 0 and 1) or (cur == 1 and 2) or 0
QuiverMasterDB.barBorderSize = nxt
borderFs:SetText(nxt == 0 and "Border: Off" or ("Border: " .. nxt .. "px"))
RefreshOptionsTheme()
end)
borderBtn:SetPoint("TOPLEFT", 18, -416)
local ticksBtn, ticksFs
ticksBtn, ticksFs = MakeFlatButton(tCardFrame, 140, 22, "Slot Ticks: On", function()
QuiverMasterDB.barShowTicks = not (QuiverMasterDB.barShowTicks ~= false)
ticksFs:SetText(QuiverMasterDB.barShowTicks and "Slot Ticks: On" or "Slot Ticks: Off")
RefreshOptionsTheme()
end)
ticksBtn:SetPoint("TOPLEFT", 166, -416)
local heights = { 8, 12, 16, 20 }
local heightBtn, heightFs
heightBtn, heightFs = MakeFlatButton(tCardFrame, 140, 22, "Height: 12px", function()
local cur = QuiverMasterDB.barHeight or 12
local nxt = 12
for i, v in ipairs(heights) do
if v == cur then nxt = heights[(i % #heights) + 1]; break end
end
QuiverMasterDB.barHeight = nxt
heightFs:SetText("Height: " .. nxt .. "px")
RefreshOptionsTheme()
end)
heightBtn:SetPoint("TOPLEFT", 314, -416)
function tPanel:Refresh()
local active = (QuiverMasterDB and QuiverMasterDB.hudTheme) or "emerald"
for _, theme in ipairs(HUD_THEMES) do
local tc = cards[theme.key]
if tc then
tc.bg:SetColorTexture(unpack(theme.bg))
if theme.key == active then
tc:SetBackdropBorderColor(0.20, 1.00, 0.40, 1.0)
tc.badgeText:SetText("|cff33ff66IN USE|r")
else
local bA = (theme.border[4] or 0) > 0 and theme.border[4] or 0.35
tc:SetBackdropBorderColor(theme.border[1], theme.border[2], theme.border[3], bA)
tc.badgeText:SetText("|cff888888" .. theme.tag .. "|r")
end
end
end
local bSz = (QuiverMasterDB and QuiverMasterDB.barBorderSize) or 1
borderFs:SetText(bSz == 0 and "Border: Off" or ("Border: " .. bSz .. "px"))
ticksFs:SetText((QuiverMasterDB and QuiverMasterDB.barShowTicks ~= false) and "Slot Ticks: On" or "Slot Ticks: Off")
heightFs:SetText("Height: " .. ((QuiverMasterDB and QuiverMasterDB.barHeight) or 12) .. "px")
RefreshOptionsTheme()
end
tPanel:SetScript("OnShow", function(self) self:Refresh() end)
    if Settings and Settings.RegisterCanvasLayoutSubcategory and mainCategory then
        local subCat = Settings.RegisterCanvasLayoutSubcategory(mainCategory, tPanel, tPanel.name)
        Settings.RegisterAddOnCategory(subCat)
        themesCategoryID = subCat:GetID()
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(tPanel)
    end
end

local function OpenOptionsPanel()
    if InCombat() then
        print("|cff33ff66QuiverMaster:|r Cannot open settings while in combat.")
        return
    end
    if Settings and Settings.OpenToCategory and optionsCategoryID then
        Settings.OpenToCategory(optionsCategoryID)
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory("QuiverMaster")
        InterfaceOptionsFrame_OpenToCategory("QuiverMaster")
    end
end

local function CreateMinimapButton()
    if _G["LibDBIcon10_QuiverMaster"] or not Minimap then return end

    local btn = CreateFrame("Button", "LibDBIcon10_QuiverMaster", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local overlay = btn:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT")

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetTexture("Interface\\AddOns\\QuiverMaster\\icon")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetPoint("CENTER", 0, 1)
    btn.icon = icon

    local function UpdatePosition()
        local angle = math.rad((QuiverMasterDB and QuiverMasterDB.minimapAngle) or 220)
        local radius = 80
        btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    end
    UpdatePosition()

    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local angle = math.deg(math.atan2((cy / scale) - my, (cx / scale) - mx))
            QuiverMasterDB.minimapAngle = angle
            self:ClearAllPoints()
            UpdatePosition()
        end)
    end)
    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnClick", function(_, mouseBtn)
        if mouseBtn == "RightButton" then
            QuiverMaster_CycleAmmo()
        else
            OpenOptionsPanel()
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("QuiverMaster", 1, 0.82, 0)
        GameTooltip:AddLine("Left-Click: Open Settings", 0.3, 0.9, 0.5)
        GameTooltip:AddLine("Right-Click: Quick-Swap Ammo", 0.6, 0.85, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

QM:RegisterEvent("ADDON_LOADED")
QM:RegisterEvent("PLAYER_ENTERING_WORLD")
QM:RegisterEvent("PLAYER_TARGET_CHANGED")
QM:RegisterEvent("UNIT_FACTION")
QM:RegisterEvent("BAG_UPDATE_DELAYED")
QM:RegisterEvent("UNIT_INVENTORY_CHANGED")
QM:RegisterEvent("PLAYER_REGEN_DISABLED")
QM:RegisterEvent("PLAYER_REGEN_ENABLED")
QM:RegisterEvent("GET_ITEM_INFO_RECEIVED")
QM:RegisterEvent("MERCHANT_SHOW")
QM:RegisterEvent("MERCHANT_CLOSED")

QM:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        QuiverMasterDB = QuiverMasterDB or {}
        for k, v in pairs(defaults) do
            if QuiverMasterDB[k] == nil then
                QuiverMasterDB[k] = type(v) == "table" and { unpack(v) } or v
            end
        end
        CreateHUD()
        CreateOptionsPanel()
        CreateMinimapButton()
    elseif event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(1.5, function()
            ShuffleOverflowToQuiver()
            UpdateTrackingAndHUD()
        end)
    elseif event == "PLAYER_TARGET_CHANGED" or event == "UNIT_FACTION" then
        UpdateTrackingAndHUD()
    elseif event == "BAG_UPDATE_DELAYED" then
        if not InCombat() then
            QueueShuffle()
        end
        UpdateTrackingAndHUD()
    elseif event == "UNIT_INVENTORY_CHANGED" and arg1 == "player" then
        if not InCombat() then
            QueueShuffle()
        end
        UpdateTrackingAndHUD()
    elseif event == "PLAYER_REGEN_DISABLED" then
        combatStart = GetTime()
        combatRun = nil
        UpdateTrackingAndHUD()
    elseif event == "PLAYER_REGEN_ENABLED" then
        FinishCombatTracking()
        QueueShuffle(SHUFFLE_DELAY)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        UpdateTrackingAndHUD()
     elseif event == "MERCHANT_SHOW" then
        C_Timer.After(0.15, function()
            if not MerchantFrame or not MerchantFrame:IsShown() then return end
            ShuffleOverflowToQuiver(function()
                if not MerchantFrame or not MerchantFrame:IsShown() then return end
                if QuiverMasterDB and (QuiverMasterDB.restockQuiverCap or 0) > 0 then
                    RestockAmmoFromVendor()
                elseif RefreshManualVendorCard then
                    if manualVendorCard then manualVendorCard.preferUpgrade = nil end
                    RefreshManualVendorCard()
                end
            end)
        end)
    elseif event == "MERCHANT_CLOSED" then
        if manualVendorCard then
            manualVendorCard.forcedByFallback = false
            manualVendorCard.lowTierConfirmed = false
            manualVendorCard:Hide()
        end
    end
end)

SLASH_QUIVERMASTER1 = "/qm"
SLASH_QUIVERMASTER2 = "/quivermaster"
SlashCmdList["QUIVERMASTER"] = function(msg)
    msg = (msg or ""):lower():trim()
    if msg == "" or msg == "options" or msg == "config" or msg == "settings" then
        OpenOptionsPanel()
    elseif msg == "themes" or msg == "theme" then
        if InCombat() then
            print("|cff33ff66QuiverMaster:|r Cannot open settings while in combat.")
            return
        end
        if Settings and Settings.OpenToCategory and themesCategoryID then
            Settings.OpenToCategory(themesCategoryID)
        elseif InterfaceOptionsFrame_OpenToCategory then
            InterfaceOptionsFrame_OpenToCategory("Themes")
            InterfaceOptionsFrame_OpenToCategory("Themes")
        end
    elseif msg == "lock" then
        QuiverMasterDB.locked = not QuiverMasterDB.locked
        if optionsPanel and optionsPanel.UpdateLockButton then optionsPanel:UpdateLockButton() end
        print("|cff33ff66QuiverMaster:|r HUD " .. (QuiverMasterDB.locked and "locked." or "unlocked (drag to move)."))
    elseif msg == "hud" then
        QuiverMasterDB.hud = not QuiverMasterDB.hud
        UpdateTrackingAndHUD()
        print("|cff33ff66QuiverMaster:|r HUD " .. (QuiverMasterDB.hud and "shown." or "hidden."))
    elseif msg == "equip" then
        QuiverMasterDB.autoEquip = not QuiverMasterDB.autoEquip
        if optionsPanel and optionsPanel:IsShown() then optionsPanel:Refresh() end
        UpdateTrackingAndHUD()
        print("|cff33ff66QuiverMaster:|r Better Ammo HUD Alert " .. (QuiverMasterDB.autoEquip and "ON." or "OFF (HUD Swap always shown)."))
    elseif msg == "bossalert" or msg == "autoswap" then
        QuiverMasterDB.bossAmmoAlert = not QuiverMasterDB.bossAmmoAlert
        if optionsPanel and optionsPanel:IsShown() then optionsPanel:Refresh() end
        UpdateTrackingAndHUD()
        print("|cff33ff66QuiverMaster:|r Boss lesser-ammo alert " .. (QuiverMasterDB.bossAmmoAlert and "ON." or "OFF."))
    elseif msg == "swap" or msg == "cycle" then
        QuiverMaster_CycleAmmo()
    elseif msg == "shuffle" then
        QuiverMasterDB.autoShuffle = not QuiverMasterDB.autoShuffle
        if QuiverMasterDB.autoShuffle then ShuffleOverflowToQuiver() end
        print("|cff33ff66QuiverMaster:|r Auto-shuffle to quiver " .. (QuiverMasterDB.autoShuffle and "ON." or "OFF."))
    elseif msg == "restock" then
        QuiverMasterDB.autoRestock = not QuiverMasterDB.autoRestock
        print("|cff33ff66QuiverMaster:|r Vendor auto-restock " .. (QuiverMasterDB.autoRestock and "ON." or "OFF."))
    elseif msg == "reset" then
        QuiverMasterDB.point = { "CENTER", "UIParent", "CENTER", 0, -180 }
        ApplyHUDSettings()
        print("|cff33ff66QuiverMaster:|r HUD position reset.")
    else
        print("|cff33ff66QuiverMaster commands:|r /qm (options), /qm swap, /qm bossalert, /qm lock, /qm hud, /qm equip, /qm shuffle, /qm restock, /qm reset")
    end
end
