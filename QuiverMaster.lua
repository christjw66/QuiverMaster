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
    hud = true,
    locked = false,
    hudScale = 1.0,
    hudTheme = "classic",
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
        key = "classic",
        name = "Classic",
        tag = "Default",
        desc = "Crisp dark background with a clean 1px silver hairline border.",
        bg = { 0.05, 0.05, 0.05, 0.88 },
        border = { 0.55, 0.55, 0.55, 0.95 },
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
        key = "borderless",
        name = "Borderless",
        tag = "Minimal",
        desc = "Translucent shadow pill with zero outer border for pure floating text.",
        bg = { 0.00, 0.00, 0.00, 0.48 },
        border = { 0.00, 0.00, 0.00, 0.00 },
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
    local isTestingBoss = (GetTime() < bossTestUntil)
    hudFrame:SetFrameStrata(isTestingBoss and "DIALOG" or "MEDIUM")

    if not isTestingBoss and not (QuiverMasterDB and QuiverMasterDB.enabled and QuiverMasterDB.hud) then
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

    -- Upward-growing alert pill anchored directly above the compact 1-line HUD
    if hudFrame.alertBar then
        if hint then
            hudFrame.alertBar.text:SetText(hint.text)
            hudFrame.alertBar:SetWidth(math.max(hudWidth, hudFrame.alertBar.text:GetStringWidth() + 20))
            if hint.kind == "empty" or hint.kind == "boss_combat" then
                SetPillBorderColor(hudFrame.alertBar, 1.0, 0.25, 0.25, 0.95)
            elseif hint.kind == "boss" then
                SetPillBorderColor(hudFrame.alertBar, 1.0, 0.68, 0.1, 0.95)
            else
                SetPillBorderColor(hudFrame.alertBar, 0.95, 0.82, 0.2, 0.95)
            end
            hudFrame.alertBar:Show()

            local baseKind = (hint.kind == "boss_combat") and "boss" or hint.kind
            local targetId = (hint.target and hint.target.id) or "test"
            local alertKey = baseKind .. ":" .. tostring(targetId)
            if lastAlertKey ~= alertKey then
                lastAlertKey = alertKey
                if baseKind == "boss" and not InCombat() and not hint.isTest then
                    PlayAlertSound(QuiverMasterDB.bossAmmoSound or "ready")
                end
            end
        else
            hudFrame.alertBar:Hide()
            if not InCombat() then
                lastAlertKey = nil
            end
        end
    end
end

local function RestockAmmoFromVendor()
    if not (QuiverMasterDB and QuiverMasterDB.enabled and QuiverMasterDB.autoRestock) then return end
    local kind = GetWeaponAmmoKind()
    if not kind then return end

    local total, _, _, _, totalSlots = GetAmmoState()
    if not total or totalSlots == 0 then return end

    local quiverCapSetting = QuiverMasterDB.restockQuiverCap
    if quiverCapSetting == nil then quiverCapSetting = totalSlots end
    local overflowSetting = QuiverMasterDB.restockOverflowStacks or 0

    local quiverTargetStacks = math.min(quiverCapSetting, totalSlots)
    if quiverTargetStacks <= 0 then return end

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
                        }
                    end
                end
            end
        end
    end

    if not bestMerchant then return end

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

        local batch
        if boughtSoFar == 0 then
            batch = math.min(remaining, firstBatch)
        else
            batch = math.min(remaining, maxBatch)
        end

        BuyMerchantItem(bestMerchant.index, batch)
        remaining = remaining - batch
        boughtSoFar = boughtSoFar + batch

        if remaining > 0 then
            C_Timer.After(0.15, BuyNextBatch)
        else
            FinishRestock()
        end
    end

    BuyNextBatch()
end

local function ShuffleOverflowToQuiver()
    shufflePending = false
    if not (QuiverMasterDB and QuiverMasterDB.enabled and QuiverMasterDB.autoShuffle) then return end
    if InCombat() or UnitIsDeadOrGhost("player") or CursorHasItem() then return end

    local kind = GetWeaponAmmoKind()
    if not kind then return end

    local sawLocked = false
    local partials = {}
    for bag = 1, (NUM_BAG_SLOTS or 4) do
        if IsQuiverBag(bag, kind) then
            local numSlots = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID then
                    if info.isLocked then
                        sawLocked = true
                    else
                        local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
                        if classID == PROJECTILE and subClassID == kind then
                            local maxStack = C_Item.GetItemMaxStackSizeByID(info.itemID) or 200
                            local count = info.stackCount or 1
                            if count < maxStack then
                                if partials[info.itemID] then
                                    local first = partials[info.itemID]
                                    local src, dst = first, { bag = bag, slot = slot, count = count }
                                    if count < first.count then
                                        src, dst = dst, first
                                    end
                                    C_Container.PickupContainerItem(src.bag, src.slot)
                                    if CursorHasItem() then
                                        C_Container.PickupContainerItem(dst.bag, dst.slot)
                                        if CursorHasItem() then ClearCursor() end
                                        C_Timer.After(0.25, ShuffleOverflowToQuiver)
                                        return
                                    end
                                else
                                    partials[info.itemID] = { bag = bag, slot = slot, count = count }
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local targetBag
    for bag = 1, (NUM_BAG_SLOTS or 4) do
        if IsQuiverBag(bag, kind) then
            local free = C_Container.GetContainerNumFreeSlots(bag) or 0
            if free > 0 then
                targetBag = bag
                break
            end
        end
    end
    if not targetBag then
        if sawLocked then
            C_Timer.After(0.3, ShuffleOverflowToQuiver)
            return
        end
        UpdateTrackingAndHUD()
        return
    end

    for bag = 0, (NUM_BAG_SLOTS or 4) do
        if not IsQuiverBag(bag, kind) then
            local numSlots = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID then
                    if info.isLocked then
                        sawLocked = true
                    else
                        local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
                        if classID == PROJECTILE and subClassID == kind then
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
end

local function QueueShuffle()
    if shufflePending then return end
    shufflePending = true
    C_Timer.After(0.4, ShuffleOverflowToQuiver)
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
    alertBar:SetHeight(20)
    alertBar:SetPoint("BOTTOMLEFT", hudFrame, "TOPLEFT", 0, 2)
    ApplyHUDStyle(alertBar, 1.0, 0.68, 0.1, 0.95)
    alertBar:RegisterForClicks("LeftButtonUp")
    alertBar:SetScript("OnClick", function()
        QuiverMaster_CycleAmmo()
    end)
    alertBar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Ammo Swap Reminder", 1, 0.82, 0)
        if InCombat() then
            GameTooltip:AddLine("Locked in combat (Feign Death to swap).", 1.0, 0.30, 0.30)
        else
            GameTooltip:AddLine("Click here or the HUD icon to equip recommended ammo.", 0.3, 0.9, 0.5)
            GameTooltip:AddLine("Ignore if intentionally saving Boss ammo.", 0.7, 0.7, 0.7)
        end
        GameTooltip:Show()
    end)
    alertBar:SetScript("OnLeave", function() GameTooltip:Hide() end)

    alertBar.text = alertBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    alertBar.text:SetPoint("CENTER", 0, 0)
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

    local headerIcon = panel:CreateTexture(nil, "ARTWORK")
    headerIcon:SetSize(28, 28)
    headerIcon:SetPoint("TOPLEFT", 16, -14)
    headerIcon:SetTexture("Interface\\AddOns\\QuiverMaster\\icon")
    headerIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("LEFT", headerIcon, "RIGHT", 10, 0)
    title:SetText("QuiverMaster")

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", headerIcon, "BOTTOMLEFT", 0, -6)
    subtitle:SetText("Configure ammo automation, vendor restocking, warnings, and HUD scale.")

    local controls = {}

    local soundMenu = CreateFrame("Frame", "QuiverMasterSoundMenu", panel, "BackdropTemplate")
    soundMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    soundMenu:SetSize(148, (#ALERT_SOUNDS * 22) + 12)
    soundMenu:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    soundMenu:SetBackdropColor(0.06, 0.06, 0.08, 0.97)
    soundMenu:SetBackdropBorderColor(0.65, 0.65, 0.70, 1.0)
    soundMenu:EnableMouse(true)
    soundMenu:Hide()

    local activeSoundSelect
    for idx, s in ipairs(ALERT_SOUNDS) do
        local item = CreateFrame("Button", nil, soundMenu)
        item:SetSize(136, 20)
        item:SetPoint("TOPLEFT", 6, -6 - ((idx - 1) * 22))

        local hl = item:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.22)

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
            if activeSoundSelect then
                activeSoundSelect(s.key)
            end
            PlayAlertSound(s.key)
            soundMenu:Hide()
        end)
        soundMenu.items = soundMenu.items or {}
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
            item.lbl:SetTextColor(isCur and 1 or 0.9, isCur and 0.82 or 0.9, isCur and 0 or 0.9)
        end
        soundMenu:ClearAllPoints()
        soundMenu:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -2)
        soundMenu:Show()
    end

    local function GetSoundLabel(key)
        for _, s in ipairs(ALERT_SOUNDS) do
            if s.key == key then return s.label end
        end
        return "None"
    end

    local checkboxDefs = {
        { label = "Enable QuiverMaster", tooltip = "Master switch for all QuiverMaster features and HUD.", key = "enabled", col = 0, onChange = function()
            UpdateTrackingAndHUD()
        end },
        { label = "Show Ammo HUD", tooltip = "Displays remaining ammo count and estimated combat time left.", key = "hud", col = 0, onChange = function()
            UpdateTrackingAndHUD()
        end },
        { label = "Lock HUD Position", tooltip = "Prevents accidentally dragging the ammo HUD frame.", key = "locked", col = 0 },
        { label = "Better Ammo HUD Alert", tooltip = "Shows a one-click banner above the HUD whenever higher item-level ammo is in your bags. Uncheck when carrying separate trash/boss ammo.", key = "autoEquip", col = 0, onChange = function()
            UpdateTrackingAndHUD()
        end },
        { label = "Boss Lesser-Ammo HUD Alert", tooltip = "Master switch for the upward boss ammo warning banner.", key = "bossAmmoAlert", col = 1, onChange = function()
            UpdateTrackingAndHUD()
            if panel.UpdateBossSubControls then panel:UpdateBossSubControls() end
        end },
        { label = "Alert on Raid Bosses", tooltip = "Triggers the Boss Lesser-Ammo HUD Alert on Raid bosses.", key = "bossAlertRaid", col = 1, indent = 20, compact = true, onChange = function()
            UpdateTrackingAndHUD()
        end },
        { label = "Alert on 5-Man Dungeon Bosses", tooltip = "Triggers the Boss Lesser-Ammo HUD Alert on 5-man dungeon bosses.", key = "bossAlertDungeon", col = 1, indent = 20, compact = true, onChange = function()
            UpdateTrackingAndHUD()
        end },
        { label = "Auto-Shuffle Overflow into Quiver", tooltip = "Consolidates partial stacks and moves ammo from general bags into open quiver slots.", key = "autoShuffle", col = 1, onChange = function(val)
            if val then QueueShuffle() end
        end },
        { label = "Auto-Restock Ammo at Vendors", tooltip = "Automatically buys the highest usable ammo matching your currently equipped ranged weapon (Arrows for Bows/Crossbows, Bullets for Guns) when talking to a merchant.", key = "autoRestock", col = 1 },
    }

    local col2X = 300
    local colY = { [0] = -14, [1] = -14 }
    local bottomLeftCheckbox

    for _, def in ipairs(checkboxDefs) do
        local col = def.col
        local indent = def.indent or 0
        local stepY = def.compact and 23 or 28

        local cb = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
        if def.compact then
            cb:SetScale(0.92)
            cb:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", ((col * col2X) + indent) / 0.92, colY[col] / 0.92)
        else
            cb:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", (col * col2X) + indent, colY[col])
        end
        cb.Text:SetText(def.label)
        cb.tooltipText = def.label
        cb.tooltipRequirement = def.tooltip
        cb:SetScript("OnClick", function(self)
            QuiverMasterDB[def.key] = self:GetChecked() and true or false
            if def.onChange then def.onChange(QuiverMasterDB[def.key]) end
        end)
        controls[def.key] = cb
        colY[col] = colY[col] - stepY
        if col == 0 then
            bottomLeftCheckbox = cb
        end
        if def.key == "bossAlertDungeon" then
            panel.bossSoundAnchorY = colY[1] - 2
            colY[1] = colY[1] - 28
        end
    end

    local bossSoundRow = CreateFrame("Frame", nil, panel)
    bossSoundRow:SetSize(270, 22)
    bossSoundRow:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", col2X + 22, panel.bossSoundAnchorY or -88)


    local bossSoundLabel = bossSoundRow:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    bossSoundLabel:SetPoint("LEFT", 2, 0)
    bossSoundLabel:SetText("Sound:")

    local bossSoundBtn = CreateFrame("Button", nil, bossSoundRow, "UIPanelButtonTemplate")
    bossSoundBtn:SetSize(124, 20)
    bossSoundBtn:SetPoint("LEFT", bossSoundLabel, "RIGHT", 6, 0)

    local bossTestBtn = CreateFrame("Button", nil, bossSoundRow, "UIPanelButtonTemplate")
    bossTestBtn:SetSize(46, 20)
    bossTestBtn:SetPoint("LEFT", bossSoundBtn, "RIGHT", 6, 0)
    bossTestBtn:SetText("Test")

    bossSoundBtn:SetScript("OnClick", function(self)
        local cur = (QuiverMasterDB and QuiverMasterDB.bossAmmoSound) or "ready"
        OpenSoundMenu(self, cur, function(pickedKey)
            QuiverMasterDB.bossAmmoSound = pickedKey
            if panel.UpdateBossSubControls then panel:UpdateBossSubControls() end
        end)
    end)

    bossTestBtn:SetScript("OnClick", function()
        PlayAlertSound((QuiverMasterDB and QuiverMasterDB.bossAmmoSound) or "ready")
        bossTestUntil = GetTime() + 5
        UpdateTrackingAndHUD()
        C_Timer.After(5.05, function()
            if GetTime() >= bossTestUntil then
                UpdateTrackingAndHUD()
            end
        end)
    end)

    function panel:UpdateBossSubControls()
        local active = QuiverMasterDB and QuiverMasterDB.bossAmmoAlert and true or false
        for _, subKey in ipairs({ "bossAlertRaid", "bossAlertDungeon" }) do
            local sub = controls[subKey]
            if sub then
                sub:SetEnabled(active)
                sub:SetAlpha(active and 1.0 or 0.45)
            end
        end
        local curSound = (QuiverMasterDB and QuiverMasterDB.bossAmmoSound) or "ready"
        bossSoundBtn:SetText(GetSoundLabel(curSound))
        bossSoundBtn:SetEnabled(active)
        bossTestBtn:SetEnabled(active)
        bossSoundRow:SetAlpha(active and 1.0 or 0.45)
    end

    local lastAnchor = bottomLeftCheckbox
    local sliderCounter = 0

    local function AddSlider(label, key, minVal, maxVal, step, formatFunc, onChange, offsetY, tooltip)
        sliderCounter = sliderCounter + 1
        local sliderName = "QuiverMasterSlider" .. sliderCounter

        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(575, 26)
        row:SetPoint("TOPLEFT", lastAnchor, "BOTTOMLEFT", 0, offsetY or -12)

        if tooltip then
            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
                GameTooltip:AddLine(label, 1, 0.82, 0)
                GameTooltip:AddLine(tooltip, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end

        local titleText = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        titleText:SetPoint("LEFT", 4, 0)
        titleText:SetText(label)

        local valueText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        valueText:SetPoint("LEFT", row, "LEFT", 445, 0)
        valueText:SetJustifyH("LEFT")

        local slider
        if C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo("MinimalSliderWithSteppersTemplate") then
            slider = CreateFrame("Slider", sliderName, row, "MinimalSliderWithSteppersTemplate")
            slider:SetPoint("LEFT", row, "LEFT", 245, 0)
            slider:SetWidth(185)
            local steps = math.max(1, math.floor(((maxVal - minVal) / step) + 0.5))
            slider:Init(minVal, minVal, maxVal, steps)
        else
            slider = CreateFrame("Slider", sliderName, row, "BackdropTemplate")
            slider:SetSize(185, 14)
            slider:SetPoint("LEFT", row, "LEFT", 245, 0)
            slider:SetOrientation("HORIZONTAL")
            slider:SetBackdrop({
                bgFile = "Interface\Buttons\UI-SliderBar-Background",
                edgeFile = "Interface\Buttons\UI-SliderBar-Border",
                tile = true, tileSize = 8, edgeSize = 8,
                insets = { left = 3, right = 3, top = 6, bottom = 6 },
            })
            slider:SetThumbTexture("Interface\Buttons\UI-SliderBar-Button-Horizontal")
            slider:SetMinMaxValues(minVal, maxVal)
            slider:SetValueStep(step)
            slider:SetObeyStepOnDrag(true)
        end

        slider.formatFunc = formatFunc
        slider.minVal = minVal
        slider.maxVal = maxVal
        slider.step = step

        local function Normalize(val)
            val = math.floor((val / step) + 0.5) * step
            if step < 1 then
                return tonumber(format("%.2f", val))
            end
            return math.floor(val + 0.5)
        end

        local function UpdateLabel(val)
            valueText:SetText(formatFunc(val))
        end

        slider.SyncDisplay = function(self, val)
            if self.SetValue then
                self:SetValue(val)
            elseif self.Slider and self.Slider.SetValue then
                self.Slider:SetValue(val)
            end
            UpdateLabel(val)
        end

        slider.UpdateRange = function(self, newMin, newMax)
            self.minVal = newMin
            self.maxVal = newMax
            if self.Init then
                local steps = math.max(1, math.floor(((newMax - newMin) / self.step) + 0.5))
                local cur = QuiverMasterDB[key] or newMax
                self:Init(cur, newMin, newMax, steps)
            elseif self.SetMinMaxValues then
                self:SetMinMaxValues(newMin, newMax)
            end
        end

        local function HandleChange(value)
            value = Normalize(value)
            QuiverMasterDB[key] = value
            UpdateLabel(value)
            if onChange then onChange(value) end
        end

        if slider.RegisterCallback and MinimalSliderWithSteppersMixin then
            slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
                HandleChange(value)
            end)
        else
            slider:SetScript("OnValueChanged", function(_, value)
                HandleChange(value)
            end)
        end

        controls[key] = slider
        lastAnchor = row
        return slider
    end

    local restockSummaryText

    local function UpdateRestockSummary()
        local cap = QuiverMasterDB and QuiverMasterDB.restockQuiverCap
        if cap == nil then cap = GetEquippedQuiverSlots() end
        local overflow = (QuiverMasterDB and QuiverMasterDB.restockOverflowStacks) or 0
        local isOff = (cap <= 0)

        local ovSlider = controls.restockOverflowStacks
        if ovSlider then
            local row = ovSlider:GetParent()
            if row then row:SetAlpha(isOff and 0.45 or 1.0) end
            if ovSlider.SetEnabled then ovSlider:SetEnabled(not isOff) end
            if ovSlider.Slider and ovSlider.Slider.SetEnabled then ovSlider.Slider:SetEnabled(not isOff) end
            if ovSlider.Back and ovSlider.Back.SetEnabled then ovSlider.Back:SetEnabled(not isOff) end
            if ovSlider.Forward and ovSlider.Forward.SetEnabled then ovSlider.Forward:SetEnabled(not isOff) end
        end

        if not restockSummaryText then return end
        if isOff then
            restockSummaryText:SetText("|cff888888Vendor restock disabled (0 arrows)|r")
            return
        end

        local kind = GetWeaponAmmoKind()
        local ammoWord = (kind == BULLET) and "bullets" or "arrows"

        local totalAmmo, _, _, _, _, _, equippedCount, backupCount = GetAmmoState()
        local currentVendorRounds = totalAmmo or 0
        local extraAmmo = 0
        if totalAmmo and totalAmmo > 0 and equippedCount and backupCount and backupCount > 0 then
            extraAmmo = math.min(equippedCount, backupCount)
            currentVendorRounds = math.max(equippedCount, backupCount)
        end

        local partialTopOff = 0
        local rem = currentVendorRounds % 200
        if rem > 0 then
            partialTopOff = 200 - rem
        end

        local freeQuiverSlots, freeGeneralSlots = 0, 0
        if kind then
            freeQuiverSlots, freeGeneralSlots = GetFreeSlotBreakdown(kind)
        end
        local allowedOverflow = math.min(overflow, freeGeneralSlots)
        local maxPhysicalAdd = partialTopOff + ((freeQuiverSlots + allowedOverflow) * 200)

        local desiredRounds = (cap + overflow) * 200
        local toBuy = math.max(0, math.min(desiredRounds - currentVendorRounds, maxPhysicalAdd))
        local targetVendorRounds = currentVendorRounds + toBuy
        local totalStacks = math.ceil(targetVendorRounds / 200)

        local buyDeltaStr = (toBuy > 0)
            and format("|cff33ff66+%d to buy|r", toBuy)
            or "|cff8888880 to buy|r"

        if extraAmmo > 0 then
            restockSummaryText:SetText(format(
                "|cffaaaaaaRestock target: |cffffffff%d %s|r (%d stacks) — |cff33ff66%d total|r with other ammo | You have |cffffffff%d|r (%s)|r",
                targetVendorRounds, ammoWord, totalStacks, targetVendorRounds + extraAmmo, currentVendorRounds, buyDeltaStr
            ))
        else
            restockSummaryText:SetText(format(
                "|cffaaaaaaRestock target: |cffffffff%d %s|r (%d stacks) | You have |cffffffff%d|r (%s)|r",
                targetVendorRounds, ammoWord, totalStacks, currentVendorRounds, buyDeltaStr
            ))
        end
    end

    AddSlider("Vendor Restock Cap (Quiver Stacks)", "restockQuiverCap", 0, 18, 1, function(v)
        local maxSlots = GetEquippedQuiverSlots()
        if v == 0 then return "0 (Off)" end
        if v >= maxSlots then return format("%d (Full - %d)", maxSlots, maxSlots * 200) end
        return format("%d stacks (%d)", v, v * 200)
    end, function() UpdateRestockSummary() end, -64, "Matches your equipped ranged weapon (Arrows for Bows/Crossbows, Bullets for Guns) and buys the highest usable ammo up to this many quiver stacks.")

    AddSlider("Overflow Vendor Restock (Bag Stacks)", "restockOverflowStacks", 0, 10, 1, function(v)
        return v == 0 and "0 (Quiver Only)" or format("+%d stacks (%d)", v, v * 200)
    end, function() UpdateRestockSummary() end, -8)

    local summaryRow = CreateFrame("Frame", nil, panel)
    summaryRow:SetSize(575, 18)
    summaryRow:SetPoint("TOPLEFT", lastAnchor, "BOTTOMLEFT", 0, -2)
    restockSummaryText = summaryRow:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    restockSummaryText:SetPoint("RIGHT", summaryRow, "RIGHT", -10, 0)
    restockSummaryText:SetJustifyH("RIGHT")
    lastAnchor = summaryRow

    AddSlider("Vendor Restock Gold Reserve", "restockGoldReserve", 0, 5, 0.5, function(v)
        if v == 0 then return "0 (Off)" end
        return (v % 1 == 0) and format("%dg", v) or format("%.1fg", v)
    end, nil, -8)
    AddSlider("HUD Scale", "hudScale", 0.5, 2.0, 0.05, function(v) return format("%.2fx", v) end, function() ApplyHUDSettings() end, -8)
    local tierAlertRefreshers = {}

    local function AddTierAlertControls(prefix, thresholdKey, defaultSound, resetFlag)
        local subRow = CreateFrame("Frame", nil, panel)
        subRow:SetSize(575, 22)
        subRow:SetPoint("TOPLEFT", lastAnchor, "BOTTOMLEFT", 0, -2)

        local chatKey = prefix .. "Chat"
        local screenKey = prefix .. "Screen"
        local soundKey = prefix .. "Sound"

        local function MakeMiniCheck(parent, label, tip)
            local cb = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
            cb:SetScale(0.84)
            cb.Text:SetText(label)
            cb.tooltipText = label
            cb.tooltipRequirement = tip
            return cb
        end

        local chatCb = MakeMiniCheck(subRow, "Chat", "Print a warning message in your chat window.")
        chatCb:SetPoint("LEFT", 14, 0)

        local screenCb = MakeMiniCheck(subRow, "Center Screen", "Show a Raid-style center-screen warning banner.")
        screenCb:SetPoint("LEFT", 96, 0)

        local soundLabel = subRow:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        soundLabel:SetPoint("LEFT", 245, 0)
        soundLabel:SetText("Sound:")

        local soundBtn = CreateFrame("Button", nil, subRow, "UIPanelButtonTemplate")
        soundBtn:SetSize(128, 20)
        soundBtn:SetPoint("LEFT", soundLabel, "RIGHT", 6, 0)

        local testBtn = CreateFrame("Button", nil, subRow, "UIPanelButtonTemplate")
        testBtn:SetSize(48, 20)
        testBtn:SetPoint("LEFT", soundBtn, "RIGHT", 6, 0)
        testBtn:SetText("Test")

        local function RefreshTierRow()
            local isOn = ((QuiverMasterDB[thresholdKey] or 0) > 0)
            chatCb:SetChecked(QuiverMasterDB[chatKey] ~= false)
            screenCb:SetChecked(QuiverMasterDB[screenKey] ~= false)

            local curSound = QuiverMasterDB[soundKey] or defaultSound
            soundBtn:SetText(GetSoundLabel(curSound))

            chatCb:SetEnabled(isOn)
            screenCb:SetEnabled(isOn)
            soundBtn:SetEnabled(isOn)
            testBtn:SetEnabled(isOn)
            chatCb:SetAlpha(isOn and 1.0 or 0.45)
            screenCb:SetAlpha(isOn and 1.0 or 0.45)
            soundBtn:SetAlpha(isOn and 1.0 or 0.45)
            testBtn:SetAlpha(isOn and 1.0 or 0.45)
        end

        chatCb:SetScript("OnClick", function(self)
            QuiverMasterDB[chatKey] = self:GetChecked() and true or false
        end)
        screenCb:SetScript("OnClick", function(self)
            QuiverMasterDB[screenKey] = self:GetChecked() and true or false
        end)
        soundBtn:SetScript("OnClick", function(self)
            local cur = QuiverMasterDB[soundKey] or defaultSound
            OpenSoundMenu(self, cur, function(pickedKey)
                QuiverMasterDB[soundKey] = pickedKey
                RefreshTierRow()
            end)
        end)

        testBtn:SetScript("OnClick", function()
            resetFlag()
            if prefix == "critical" then
                if QuiverMasterDB.criticalScreen ~= false then
                    RaidNotice_AddMessage(RaidWarningFrame, "ALMOST OUT! (Test Alert)", ChatTypeInfo["RAID_WARNING"])
                    UIErrorsFrame:AddMessage("ALMOST OUT! (Test Alert)", 1.0, 0.15, 0.15, 1.0, 6)
                end
                if QuiverMasterDB.criticalChat ~= false then
                    print("|cffff2222QuiverMaster:|r ALMOST OUT! (Test Alert)")
                end
            elseif prefix == "low" then
                if QuiverMasterDB.lowScreen ~= false then
                    RaidNotice_AddMessage(RaidWarningFrame, "LOW AMMO WARNING! (Test Alert)", ChatTypeInfo["RAID_WARNING"])
                end
                if QuiverMasterDB.lowChat ~= false then
                    print("|cffff6600QuiverMaster:|r LOW AMMO WARNING! (Test Alert)")
                end
            else
                if QuiverMasterDB.warnScreen ~= false then
                    RaidNotice_AddMessage(RaidWarningFrame, "Ammo Reminder (Test Alert)", ChatTypeInfo["SYSTEM"])
                end
                if QuiverMasterDB.warnChat ~= false then
                    print("|cffffcc00QuiverMaster:|r Ammo Reminder (Test Alert)")
                end
            end
            PlayAlertSound(QuiverMasterDB[soundKey] or defaultSound)
        end)

        table.insert(tierAlertRefreshers, RefreshTierRow)
        lastAnchor = subRow
        return RefreshTierRow
    end

    local refreshWarnRow
    AddSlider("Ammo Reminder Threshold", "warnAt", 0, 1200, 50, function(v) return v == 0 and "0 (Off)" or tostring(v) end, function() if refreshWarnRow then refreshWarnRow() end end, -10)
    refreshWarnRow = AddTierAlertControls("warn", "warnAt", "auction", function() warned400 = false end)

    local refreshLowRow
    AddSlider("Low Ammo Warning Threshold", "lowAt", 0, 800, 25, function(v) return v == 0 and "0 (Off)" or tostring(v) end, function() if refreshLowRow then refreshLowRow() end end, -8)
    refreshLowRow = AddTierAlertControls("low", "lowAt", "raid", function() warned200 = false end)

    local refreshCritRow
    AddSlider("Critical Ammo Warning Threshold", "criticalAt", 0, 400, 10, function(v) return v == 0 and "0 (Off)" or tostring(v) end, function() if refreshCritRow then refreshCritRow() end end, -8)
    refreshCritRow = AddTierAlertControls("critical", "criticalAt", "raid", function() warned50 = false end)
    local resetBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetBtn:SetSize(150, 24)
    resetBtn:SetPoint("TOPLEFT", lastAnchor, "BOTTOMLEFT", 4, -18)
    resetBtn:SetText("Reset HUD Position")
    resetBtn:SetScript("OnClick", function()
        QuiverMasterDB.point = { "CENTER", "UIParent", "CENTER", 0, -180 }
        ApplyHUDSettings()
        print("|cff33ff66QuiverMaster:|r HUD position reset.")
    end)

    local defaultsBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    defaultsBtn:SetSize(150, 24)
    defaultsBtn:SetPoint("LEFT", resetBtn, "RIGHT", 12, 0)
    defaultsBtn:SetText("Reset All Defaults")
    defaultsBtn:SetScript("OnClick", function()
        for k, v in pairs(defaults) do
            QuiverMasterDB[k] = type(v) == "table" and { unpack(v) } or v
        end
        ApplyHUDSettings()
        UpdateTrackingAndHUD()
        QuiverMasterDB.restockQuiverCap = GetEquippedQuiverSlots()
        panel:Refresh()
        print("|cff33ff66QuiverMaster:|r All settings reset to defaults.")
    end)

    function panel:Refresh()
        if not QuiverMasterDB then return end
        local maxQuiver = GetEquippedQuiverSlots()
        local capSlider = controls.restockQuiverCap
        if capSlider then
            local prevMax = capSlider.lastMax or maxQuiver
            if QuiverMasterDB.restockQuiverCap == nil or QuiverMasterDB.restockQuiverCap >= prevMax then
                QuiverMasterDB.restockQuiverCap = maxQuiver
            elseif QuiverMasterDB.restockQuiverCap > maxQuiver then
                QuiverMasterDB.restockQuiverCap = maxQuiver
            end
            capSlider.lastMax = maxQuiver
            capSlider:UpdateRange(0, maxQuiver)
        end

        for key, widget in pairs(controls) do
            local val = QuiverMasterDB[key]
            if widget:IsObjectType("CheckButton") then
                widget:SetChecked(val)
            elseif widget.SyncDisplay then
                widget:SyncDisplay(val)
            end
        end
        if self.UpdateBossSubControls then
            self:UpdateBossSubControls()
        end
        for _, refreshFn in ipairs(tierAlertRefreshers) do
            refreshFn()
        end
        UpdateRestockSummary()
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

    local tPanel = CreateFrame("Frame", "QuiverMasterThemesPanel")
    tPanel.name = "Themes"
    tPanel.parent = "QuiverMaster"
    themesPanel = tPanel

    local tTitle = tPanel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    tTitle:SetPoint("TOPLEFT", 16, -16)
    tTitle:SetText("QuiverMaster — HUD Themes")

    local tSub = tPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    tSub:SetPoint("TOPLEFT", tTitle, "BOTTOMLEFT", 0, -6)
    tSub:SetText("Click a style card to apply it to your ammo HUD and alert banner.")

    local cards = {}
    local cardW, cardH = 285, 118
    local gapX, gapY = 16, 14

    for idx, theme in ipairs(HUD_THEMES) do
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)

        local card = CreateFrame("Button", nil, tPanel)
        card:SetSize(cardW, cardH)
        card:SetPoint("TOPLEFT", tSub, "BOTTOMLEFT", col * (cardW + gapX), -14 - row * (cardH + gapY))
        ApplyPillVisuals(card, {
            bg = { 0.08, 0.08, 0.09, 0.85 },
            border = { 0.30, 0.30, 0.32, 0.90 },
        })

        local nameText = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        nameText:SetPoint("TOPLEFT", 12, -10)
        nameText:SetText(theme.name)

        local badgeText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        badgeText:SetPoint("TOPRIGHT", -12, -11)
        card.badgeText = badgeText

        local preview = CreateFrame("Frame", nil, card)
        preview:SetSize(215, 26)
        preview:SetPoint("TOP", 0, -34)
        ApplyPillVisuals(preview, theme)

        local prevLabel = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        prevLabel:SetPoint("LEFT", 10, 0)
        prevLabel:SetText("Ammo: |cff33ff662617|r |T132382:14:14:0:0:64:64:5:59:5:59|t  |cff666666|||r  |cffffcc00600|r |T132384:14:14:0:0:64:64:5:59:5:59|t")

        local prevSwap = CreateFrame("Frame", nil, preview)
        prevSwap:SetSize(20, 20)
        prevSwap:SetPoint("RIGHT", -4, 0)
        ApplyPillVisuals(prevSwap, theme)
        local prevSwapTex = prevSwap:CreateTexture(nil, "ARTWORK")
        prevSwapTex:SetPoint("TOPLEFT", 2, -2)
        prevSwapTex:SetPoint("BOTTOMRIGHT", -2, 2)
        prevSwapTex:SetTexture(132384)
        prevSwapTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        local descText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        descText:SetPoint("TOPLEFT", 12, -68)
        descText:SetPoint("BOTTOMRIGHT", -12, 8)
        descText:SetJustifyH("LEFT")
        descText:SetJustifyV("TOP")
        descText:SetWordWrap(true)
        descText:SetTextColor(0.75, 0.75, 0.78)
        descText:SetText(theme.desc)

        card:SetScript("OnClick", function()
            QuiverMasterDB.hudTheme = theme.key
            ApplyAllHUDThemes()
        end)
        card:SetScript("OnEnter", function(self)
            if QuiverMasterDB.hudTheme ~= theme.key then
                ApplyPillVisuals(self, {
                    bg = { 0.12, 0.12, 0.14, 0.92 },
                    border = { 0.65, 0.65, 0.70, 1.0 },
                })
            end
        end)
        card:SetScript("OnLeave", function()
            tPanel:Refresh()
        end)

        cards[theme.key] = card
    end

    local function OpenQMColorPicker(colorTbl, hasOpacity, onUpdate)
        local prevR, prevG, prevB, prevA = colorTbl[1], colorTbl[2], colorTbl[3], colorTbl[4] or 1
        local function ApplyCurrent()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            local a = hasOpacity and (ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha() or (1 - (OpacitySliderFrame and OpacitySliderFrame:GetValue() or 0))) or 1
            colorTbl[1], colorTbl[2], colorTbl[3], colorTbl[4] = r, g, b, a
            QuiverMasterDB.hudTheme = "custom"
            onUpdate()
        end
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({
                r = prevR,
                g = prevG,
                b = prevB,
                opacity = prevA,
                hasOpacity = hasOpacity,
                swatchFunc = ApplyCurrent,
                opacityFunc = ApplyCurrent,
                cancelFunc = function()
                    colorTbl[1], colorTbl[2], colorTbl[3], colorTbl[4] = prevR, prevG, prevB, prevA
                    onUpdate()
                end,
            })
        else
            ColorPickerFrame.func = ApplyCurrent
            ColorPickerFrame.opacityFunc = ApplyCurrent
            ColorPickerFrame.cancelFunc = function()
                colorTbl[1], colorTbl[2], colorTbl[3], colorTbl[4] = prevR, prevG, prevB, prevA
                onUpdate()
            end
            ColorPickerFrame.hasOpacity = hasOpacity
            ColorPickerFrame.opacity = 1 - prevA
            ColorPickerFrame:SetColorRGB(prevR, prevG, prevB)
            ColorPickerFrame:Show()
        end
    end

    local customBox = CreateFrame("Frame", nil, tPanel)
    customBox:SetSize(cardW * 2 + gapX, 78)
    customBox:SetPoint("TOPLEFT", tSub, "BOTTOMLEFT", 0, -14 - 3 * (cardH + gapY))
    ApplyPillVisuals(customBox, {
        bg = { 0.08, 0.08, 0.09, 0.85 },
        border = { 0.30, 0.30, 0.32, 0.90 },
    })

    local cTitle = customBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cTitle:SetPoint("TOPLEFT", 12, -8)
    cTitle:SetText("Custom Style")

    local cBadge = customBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cBadge:SetPoint("LEFT", cTitle, "RIGHT", 8, 0)

    local function CreateSmallToolBtn(parent, width, label, withSwatch)
        local btn = CreateFrame("Button", nil, parent)
        btn:SetSize(width, 20)
        ApplyPillVisuals(btn, {
            bg = { 0.14, 0.14, 0.16, 0.95 },
            border = { 0.45, 0.45, 0.48, 0.95 },
        })
        if withSwatch then
            local swatch = btn:CreateTexture(nil, "ARTWORK")
            swatch:SetSize(12, 12)
            swatch:SetPoint("LEFT", 5, 0)
            swatch:SetColorTexture(1, 1, 1, 1)
            btn.swatch = swatch

            local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            txt:SetPoint("LEFT", swatch, "RIGHT", 5, 0)
            txt:SetText(label)
            btn.label = txt
        else
            local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            txt:SetPoint("CENTER", 0, 0)
            txt:SetText(label)
            btn.label = txt
        end
        return btn
    end

    local bgBtn = CreateSmallToolBtn(customBox, 106, "Background", true)
    bgBtn:SetPoint("TOPLEFT", 12, -26)
    bgBtn:SetScript("OnClick", function()
        QuiverMasterDB.customBg = QuiverMasterDB.customBg or { 0.05, 0.05, 0.05, 0.88 }
        OpenQMColorPicker(QuiverMasterDB.customBg, true, ApplyAllHUDThemes)
    end)

    local borderCb = CreateFrame("CheckButton", nil, customBox, "InterfaceOptionsCheckButtonTemplate")
    borderCb:SetSize(20, 20)
    borderCb:SetPoint("LEFT", bgBtn, "RIGHT", 10, 0)
    borderCb.Text:SetFontObject("GameFontHighlightSmall")
    borderCb.Text:SetText("Border")
    borderCb:SetScript("OnClick", function(self)
        QuiverMasterDB.customBorderOn = self:GetChecked() and true or false
        QuiverMasterDB.hudTheme = "custom"
        ApplyAllHUDThemes()
    end)

    local borderBtn = CreateSmallToolBtn(customBox, 106, "Border Color", true)
    borderBtn:SetPoint("LEFT", borderCb.Text, "RIGHT", 8, 0)
    borderBtn:SetScript("OnClick", function()
        QuiverMasterDB.customBorderOn = true
        QuiverMasterDB.customBorder = QuiverMasterDB.customBorder or { 0.55, 0.55, 0.55, 0.95 }
        OpenQMColorPicker(QuiverMasterDB.customBorder, false, ApplyAllHUDThemes)
    end)

    local styleBtn = CreateSmallToolBtn(customBox, 138, "Style: Solid", false)
    styleBtn:SetPoint("TOPLEFT", 12, -50)
    styleBtn:SetScript("OnClick", function()
        local cur = QuiverMasterDB.customBorderStyle or "solid"
        local nextKey = BORDER_STYLES[1].key
        for idx, s in ipairs(BORDER_STYLES) do
            if s.key == cur then
                nextKey = BORDER_STYLES[(idx % #BORDER_STYLES) + 1].key
                break
            end
        end
        QuiverMasterDB.customBorderStyle = nextKey
        QuiverMasterDB.customBorderOn = true
        QuiverMasterDB.hudTheme = "custom"
        ApplyAllHUDThemes()
    end)

    local sizeBtn = CreateSmallToolBtn(customBox, 94, "Size: 1px", false)
    sizeBtn:SetPoint("LEFT", styleBtn, "RIGHT", 8, 0)
    sizeBtn:SetScript("OnClick", function()
        local cur = QuiverMasterDB.customBorderSize or 1
        local nextSize = (cur % 3) + 1
        QuiverMasterDB.customBorderSize = nextSize
        QuiverMasterDB.customBorderOn = true
        QuiverMasterDB.hudTheme = "custom"
        ApplyAllHUDThemes()
    end)

    local cPreview = CreateFrame("Frame", nil, customBox)
    cPreview:SetSize(205, 26)
    cPreview:SetPoint("RIGHT", -12, -4)
    local cPrevLabel = cPreview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cPrevLabel:SetPoint("LEFT", 10, 0)
    cPrevLabel:SetText("Ammo: |cff33ff662617|r |T132382:14:14:0:0:64:64:5:59:5:59|t  |cff666666|||r  |cffffcc00600|r |T132384:14:14:0:0:64:64:5:59:5:59|t")

    function tPanel:Refresh()
        local active = (QuiverMasterDB and QuiverMasterDB.hudTheme) or "classic"
        for _, theme in ipairs(HUD_THEMES) do
            local card = cards[theme.key]
            if card then
                if theme.key == active then
                    ApplyPillVisuals(card, {
                        bg = { 0.12, 0.11, 0.07, 0.95 },
                        border = { 1.0, 0.82, 0.0, 1.0 },
                    })
                    card.badgeText:SetText("|cffffd100IN USE|r")
                else
                    ApplyPillVisuals(card, {
                        bg = { 0.08, 0.08, 0.09, 0.85 },
                        border = { 0.30, 0.30, 0.32, 0.90 },
                    })
                    card.badgeText:SetText("|cff888888" .. theme.tag .. "|r")
                end
            end
        end

        local bg = (QuiverMasterDB and QuiverMasterDB.customBg) or defaults.customBg
        local b = (QuiverMasterDB and QuiverMasterDB.customBorder) or defaults.customBorder
        local borderOn = (QuiverMasterDB and QuiverMasterDB.customBorderOn ~= false)
        local styleCfg = GetBorderStyleConfig((QuiverMasterDB and QuiverMasterDB.customBorderStyle) or "solid")
        local bSize = (QuiverMasterDB and QuiverMasterDB.customBorderSize) or 1

        bgBtn.swatch:SetColorTexture(bg[1], bg[2], bg[3], 1)
        borderBtn.swatch:SetColorTexture(b[1], b[2], b[3], borderOn and 1 or 0.25)
        borderCb:SetChecked(borderOn)
        styleBtn.label:SetText("Style: " .. styleCfg.label)
        sizeBtn.label:SetText(format("Size: %dpx", bSize))
        ApplyPillVisuals(cPreview, GetThemeConfig("custom"))

        if active == "custom" then
            ApplyPillVisuals(customBox, {
                bg = { 0.12, 0.11, 0.07, 0.95 },
                border = { 1.0, 0.82, 0.0, 1.0 },
            })
            cBadge:SetText("|cffffd100IN USE|r")
        else
            ApplyPillVisuals(customBox, {
                bg = { 0.08, 0.08, 0.09, 0.85 },
                border = { 0.30, 0.30, 0.32, 0.90 },
            })
            cBadge:SetText("|cff888888Customize|r")
        end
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
        QueueShuffle()
        UpdateTrackingAndHUD()
    elseif event == "UNIT_INVENTORY_CHANGED" and arg1 == "player" then
        QueueShuffle()
        UpdateTrackingAndHUD()
    elseif event == "PLAYER_REGEN_DISABLED" then
        combatStart = GetTime()
        combatRun = nil
        UpdateTrackingAndHUD()
    elseif event == "PLAYER_REGEN_ENABLED" then
        FinishCombatTracking()
        QueueShuffle()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        UpdateTrackingAndHUD()
    elseif event == "MERCHANT_SHOW" then
        ShuffleOverflowToQuiver()
        C_Timer.After(0.35, RestockAmmoFromVendor)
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
