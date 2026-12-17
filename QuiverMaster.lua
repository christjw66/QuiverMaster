local ADDON_NAME = ...
local QM = CreateFrame("Frame", "QuiverMasterFrame")

BINDING_HEADER_QUIVERMASTER = "QuiverMaster"
BINDING_NAME_QUIVERMASTER_SWAP = "Quick-Swap Ammo (Boss / Trash)"

local AMMO_SLOT = 0
local RANGED_SLOT = 18
local PROJECTILE = 6
local ARROW, BULLET = 2, 3
local BOW, GUN, CROSSBOW = 2, 3, 18
local HUNTERS_MARK = { [1130] = true, [14323] = true, [14324] = true, [14325] = true }
local SWAP_MACRO_NAME = "QuiverMasterSwap"

local MIN_USED = 3
local MIN_SPAN = 5
local EQUIP_RETRY = 1.5

local defaults = {
    enabled = true,
    autoEquip = true,
    autoShuffle = true,
    autoRestock = true,
    restockQuiverCap = nil,
    restockOverflowStacks = 0,
    restockGoldReserve = 0,
    hud = true,
    locked = false,
    hudScale = 1.0,
    warnAt = 400,
    lowAt = 200,
    criticalAt = 50,
    point = { "CENTER", "UIParent", "CENTER", 0, -180 },
}

local session = { used = 0, seconds = 0, lastRate = nil }
local combatRun = nil
local combatStart = nil
local lastTotal = nil
local lastEquipTime = 0
local equipPending = false
local shufflePending = false
local warned400 = false
local warned200 = false
local warned50 = false
local hudFrame
local optionsCategoryID
local UpdateTrackingAndHUD

local function InCombat()
    return UnitAffectingCombat("player") or InCombatLockdown()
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

local function EquipBestAmmo(emptyOnly)
    if not (QuiverMasterDB and QuiverMasterDB.enabled) then return end
    if not emptyOnly and not QuiverMasterDB.autoEquip then return end
    if UnitIsDeadOrGhost("player") then return end
    local now = GetTime()
    if now - lastEquipTime < EQUIP_RETRY then return end

    local kind = GetWeaponAmmoKind()
    if not kind then return end

    local playerLevel = UnitLevel("player") or 1
    local best

    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.isLocked then
                local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(info.itemID)
                if classID == PROJECTILE and subClassID == kind then
                    local name, _, _, itemLevel, minLevel = C_Item.GetItemInfo(info.itemID)
                    if itemLevel and (minLevel or 0) <= playerLevel then
                        if not best or itemLevel > best.itemLevel then
                            best = { id = info.itemID, name = name, bag = bag, slot = slot, itemLevel = itemLevel }
                        end
                    end
                end
            end
        end
    end

    if not best then return end

    local currentID = GetInventoryItemID("player", AMMO_SLOT)
    local currentCount = currentID and (GetInventoryItemCount("player", AMMO_SLOT) or 0) or 0
    if currentCount <= 0 then currentID = nil end
    if currentID == best.id then return end

    local swappedFromDepleted = (currentID == nil)
    if currentID then
        local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(currentID)
        local fits = (classID == PROJECTILE and subClassID == kind)
        if fits then
            local _, _, _, currentLevel = C_Item.GetItemInfo(currentID)
            if emptyOnly or not currentLevel or currentLevel >= best.itemLevel then
                return
            end
        end
    end

    if not emptyOnly and InCombat() then
        equipPending = true
        return
    end

    lastEquipTime = now
    C_Container.PickupContainerItem(best.bag, best.slot)
    PickupInventoryItem(AMMO_SLOT)
    if CursorHasItem() then ClearCursor() end
    if InCombat() then equipPending = true end

    if swappedFromDepleted and best.name then
        print(format("|cff33ff66QuiverMaster:|r Switched to next best ammo: |cffffffff%s|r", best.name))
    end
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

    if #candidates <= 1 then return nil end

    table.sort(candidates, function(a, b)
        if a.itemLevel ~= b.itemLevel then return a.itemLevel > b.itemLevel end
        return a.id < b.id
    end)

    local currentID = GetInventoryItemID("player", AMMO_SLOT)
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
    if UnitIsDeadOrGhost("player") then return end
    local nextPick = GetNextSwapAmmo()
    if not nextPick then
        print("|cff33ff66QuiverMaster:|r Only one usable ammo type in bags.")
        return
    end

    if QuiverMasterDB and QuiverMasterDB.autoEquip then
        QuiverMasterDB.autoEquip = false
        print("|cff33ff66QuiverMaster:|r Auto-equip best ammo turned OFF for manual Boss/Trash swap.")
    end

    lastEquipTime = GetTime()
    C_Container.PickupContainerItem(nextPick.bag, nextPick.slot)
    PickupInventoryItem(AMMO_SLOT)
    if CursorHasItem() then ClearCursor() end
    C_Timer.After(0.1, UpdateTrackingAndHUD)
    print(format("|cff33ff66QuiverMaster:|r Equipped %s.", nextPick.name))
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

    if total <= criticalAt and total > 0 and not warned50 then
        warned50 = true
        warned200 = true
        warned400 = true
        local msg = format("ALMOST OUT! Only %d rounds left%s — time to pay your dues to Elune!", total, timeNote)
        RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo["RAID_WARNING"])
        UIErrorsFrame:AddMessage(msg, 1.0, 0.15, 0.15, 1.0, 6)
        print("|cffff2222QuiverMaster:|r " .. msg)
        PlaySound(SOUNDKIT.RAID_WARNING, "Master")
    elseif total <= lowAt and total > criticalAt and not warned200 then
        warned200 = true
        warned400 = true
        local msg = format("LOW AMMO WARNING: %d left%s!", total, timeNote)
        RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo["RAID_WARNING"])
        print("|cffff6600QuiverMaster:|r " .. msg)
        PlaySound(SOUNDKIT.RAID_WARNING, "Master")
    elseif total <= warnAt and total > lowAt and not warned400 then
        warned400 = true
        local msg = format("Ammo Reminder: %d left%s", total, timeNote)
        RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo["SYSTEM"])
        print("|cffffcc00QuiverMaster:|r " .. msg)
        PlaySound(SOUNDKIT.IG_QUEST_LIST_OPEN, "Master")
    end
end

local function ApplyHUDSettings()
    if not hudFrame then return end
    hudFrame:SetScale(QuiverMasterDB.hudScale or 1.0)
    local p = QuiverMasterDB.point or defaults.point
    hudFrame:ClearAllPoints()
    hudFrame:SetPoint(p[1], _G[p[2]] or UIParent, p[3], p[4], p[5])
end

local function FormatInlineIcon(icon)
    if not icon then return "" end
    return format(" |T%s:14:14:0:0:64:64:5:59:5:59|t", tostring(icon))
end

UpdateTrackingAndHUD = function()
    if not hudFrame then return end
    if not (QuiverMasterDB and QuiverMasterDB.enabled and QuiverMasterDB.hud) then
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

    local nextSwap = GetNextSwapAmmo()
    SyncSwapMacro(nextSwap, false)

    local showSwap = (not QuiverMasterDB.autoEquip) and (nextSwap ~= nil)
    if hudFrame.swapBtn then
        if showSwap then
            hudFrame.swapBtn.icon:SetTexture(nextSwap.icon or 132382)
            hudFrame.swapBtn:Show()
            hudFrame:SetWidth(hudFrame.text:GetStringWidth() + 42)
        else
            hudFrame.swapBtn:Hide()
            hudFrame:SetWidth(hudFrame.text:GetStringWidth() + 22)
        end
    else
        hudFrame:SetWidth(hudFrame.text:GetStringWidth() + 22)
    end
end

local function RestockAmmoFromVendor()
    if not (QuiverMasterDB and QuiverMasterDB.enabled and QuiverMasterDB.autoRestock) then return end
    local kind = GetWeaponAmmoKind()
    if not kind then return end

    local total, _, inBags, _, totalSlots = GetAmmoState()
    if not total or totalSlots == 0 then return end

    local quiverCapSetting = QuiverMasterDB.restockQuiverCap
    if quiverCapSetting == nil then quiverCapSetting = totalSlots end
    local overflowSetting = QuiverMasterDB.restockOverflowStacks or 0

    local quiverTargetStacks = math.min(quiverCapSetting, totalSlots)
    if quiverTargetStacks <= 0 and overflowSetting <= 0 then return end

    local _, freeGeneralSlots = GetFreeSlotBreakdown(kind)
    local stackCap = 200
    local currentBagStacks = math.ceil((inBags or 0) / stackCap)
    local allowedOverflowStacks = math.min(overflowSetting, currentBagStacks + freeGeneralSlots)

    local targetRounds = (quiverTargetStacks + allowedOverflowStacks) * stackCap
    local roundsNeeded = targetRounds - total
    if roundsNeeded <= 0 then return end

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

    local cappedByGold = false
    local maxBatch = bestMerchant.stackSize or 200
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

    local partialTopOff = 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == bestMerchant.id then
                local count = info.stackCount or 0
                if count > 0 and count < maxBatch then
                    partialTopOff = maxBatch - count
                    break
                end
            end
        end
        if partialTopOff > 0 then break end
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
    hudFrame = CreateFrame("Frame", "QuiverMasterHUD", UIParent, "BackdropTemplate")
    hudFrame:SetSize(195, 26)
    hudFrame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    hudFrame:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
    hudFrame:SetBackdropBorderColor(0.45, 0.45, 0.45, 0.9)
    hudFrame:SetMovable(true)
    hudFrame:EnableMouse(true)
    hudFrame:RegisterForDrag("LeftButton")

    ApplyHUDSettings()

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
        if not QuiverMasterDB.autoEquip and backupCount and backupCount > 0 then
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

    local swapBtn = CreateFrame("Button", "QuiverMasterHUDSwapButton", hudFrame, "BackdropTemplate")
    swapBtn:SetSize(20, 20)
    swapBtn:SetPoint("RIGHT", -5, 0)
    swapBtn:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 8,
    })
    swapBtn:SetBackdropBorderColor(0.65, 0.65, 0.65, 0.95)
    swapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    swapBtn:RegisterForDrag("LeftButton")

    swapBtn.icon = swapBtn:CreateTexture(nil, "ARTWORK")
    swapBtn.icon:SetPoint("TOPLEFT", 2, -2)
    swapBtn.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    swapBtn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local hl = swapBtn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(swapBtn.icon)
    hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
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
        local nextAmmo = GetNextSwapAmmo()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Quick-Swap Ammo", 1, 0.82, 0)
        if nextAmmo then
            GameTooltip:AddDoubleLine("Switch to:", format("%s (%d)", nextAmmo.name, nextAmmo.count), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        GameTooltip:AddLine("Click: Swap Boss / Trash ammo", 0.3, 0.9, 0.5)
        GameTooltip:AddLine("Drag: Place onto any Action Bar slot", 0.6, 0.85, 1)
        GameTooltip:Show()
    end)
    swapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    swapBtn:Hide()
    hudFrame.swapBtn = swapBtn
end

local function CreateOptionsPanel()
    local panel = CreateFrame("Frame", "QuiverMasterOptionsPanel")
    panel.name = "QuiverMaster"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("QuiverMaster")

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    subtitle:SetText("Configure ammo automation, vendor restocking, warnings, and HUD scale.")

    local controls = {}
    local lastAnchor = subtitle

    local function AddCheckbox(label, tooltip, key, onChange)
        local cb = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
        cb:SetPoint("TOPLEFT", lastAnchor, "BOTTOMLEFT", 0, lastAnchor == subtitle and -14 or -5)
        cb.Text:SetText(label)
        cb.tooltipText = label
        cb.tooltipRequirement = tooltip
        cb:SetScript("OnClick", function(self)
            QuiverMasterDB[key] = self:GetChecked() and true or false
            if onChange then onChange(QuiverMasterDB[key]) end
        end)
        controls[key] = cb
        lastAnchor = cb
        return cb
    end

    AddCheckbox("Enable QuiverMaster", "Master switch for all QuiverMaster features and HUD.", "enabled", function()
        EquipBestAmmo(InCombat())
        UpdateTrackingAndHUD()
    end)
    AddCheckbox("Show Ammo HUD", "Displays remaining ammo count and estimated combat time left.", "hud", function()
        UpdateTrackingAndHUD()
    end)
    AddCheckbox("Lock HUD Position", "Prevents accidentally dragging the ammo HUD frame.", "locked")
    AddCheckbox("Auto-Equip Best Ammo", "Automatically equips highest item-level ammo. Uncheck to enable the HUD Quick-Swap icon for Boss/Trash ammo.", "autoEquip", function(val)
        if val then EquipBestAmmo(InCombat()) end
        UpdateTrackingAndHUD()
    end)
    AddCheckbox("Auto-Shuffle Overflow into Quiver", "Consolidates partial stacks and moves ammo from general bags into open quiver slots.", "autoShuffle", function(val)
        if val then QueueShuffle() end
    end)
    AddCheckbox("Auto-Restock Ammo at Vendors", "Automatically buys ammo to fill your quiver when talking to a merchant.", "autoRestock")
    local sliderCounter = 0

    local function AddSlider(label, key, minVal, maxVal, step, formatFunc, onChange, offsetY)
        sliderCounter = sliderCounter + 1
        local sliderName = "QuiverMasterSlider" .. sliderCounter

        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(575, 26)
        row:SetPoint("TOPLEFT", lastAnchor, "BOTTOMLEFT", 0, offsetY or -12)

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
                bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
                edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
                tile = true, tileSize = 8, edgeSize = 8,
                insets = { left = 3, right = 3, top = 6, bottom = 6 },
            })
            slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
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

    AddSlider("Vendor Restock Cap (Quiver Stacks)", "restockQuiverCap", 0, 18, 1, function(v)
        local maxSlots = GetEquippedQuiverSlots()
        if v == 0 then return "0 (Off)" end
        if v >= maxSlots then return format("%d (Full - %d)", maxSlots, maxSlots * 200) end
        return format("%d stacks (%d)", v, v * 200)
    end, nil, -14)
    AddSlider("Overflow Vendor Restock (Bag Stacks)", "restockOverflowStacks", 0, 10, 1, function(v)
        return v == 0 and "0 (Quiver Only)" or format("+%d stacks (%d)", v, v * 200)
    end, nil, -8)
    AddSlider("Vendor Restock Gold Reserve", "restockGoldReserve", 0, 5, 0.5, function(v)
        if v == 0 then return "0 (Off)" end
        return (v % 1 == 0) and format("%dg", v) or format("%.1fg", v)
    end, nil, -8)
    AddSlider("HUD Scale", "hudScale", 0.5, 2.0, 0.05, function(v) return format("%.2fx", v) end, function() ApplyHUDSettings() end, -8)
    AddSlider("Ammo Reminder Threshold", "warnAt", 100, 1200, 50, function(v) return tostring(v) end, nil, -8)
    AddSlider("Low Ammo Warning Threshold", "lowAt", 50, 800, 25, function(v) return tostring(v) end, nil, -8)
    AddSlider("Critical Ammo Warning Threshold", "criticalAt", 10, 400, 10, function(v) return tostring(v) end, nil, -8)

    local previewTimer
    local function PreviewThresholdWarning(resetFlag)
        if previewTimer then previewTimer:Cancel() end
        previewTimer = C_Timer.NewTimer(0.15, function()
            resetFlag()
            UpdateTrackingAndHUD()
        end)
    end

    local function HookSliderRelease(sliderWidget, resetFlag)
        local target = sliderWidget.Slider or sliderWidget
        if target and target.HookScript then
            target:HookScript("OnMouseUp", function()
                PreviewThresholdWarning(resetFlag)
            end)
        end
    end

    HookSliderRelease(controls.warnAt, function() warned400 = false end)
    HookSliderRelease(controls.lowAt, function() warned200 = false end)
    HookSliderRelease(controls.criticalAt, function() warned50 = false end)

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
    end

    panel:SetScript("OnShow", function(self) self:Refresh() end)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        optionsCategoryID = category:GetID()
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

local function OpenOptionsPanel()
    if Settings and Settings.OpenToCategory and optionsCategoryID then
        Settings.OpenToCategory(optionsCategoryID)
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory("QuiverMaster")
        InterfaceOptionsFrame_OpenToCategory("QuiverMaster")
    end
end

QM:RegisterEvent("ADDON_LOADED")
QM:RegisterEvent("PLAYER_ENTERING_WORLD")
QM:RegisterEvent("BAG_UPDATE_DELAYED")
QM:RegisterEvent("UNIT_INVENTORY_CHANGED")
QM:RegisterEvent("PLAYER_REGEN_DISABLED")
QM:RegisterEvent("PLAYER_REGEN_ENABLED")
QM:RegisterEvent("UNIT_SPELLCAST_SENT")
QM:RegisterEvent("GET_ITEM_INFO_RECEIVED")
QM:RegisterEvent("MERCHANT_SHOW")

QM:SetScript("OnEvent", function(_, event, arg1, _, _, arg4)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        QuiverMasterDB = QuiverMasterDB or {}
        for k, v in pairs(defaults) do
            if QuiverMasterDB[k] == nil then
                QuiverMasterDB[k] = type(v) == "table" and { unpack(v) } or v
            end
        end
        CreateHUD()
        CreateOptionsPanel()
    elseif event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(1.5, function()
            EquipBestAmmo(false)
            ShuffleOverflowToQuiver()
            UpdateTrackingAndHUD()
        end)
    elseif event == "BAG_UPDATE_DELAYED" then
        EquipBestAmmo(InCombat())
        QueueShuffle()
        UpdateTrackingAndHUD()
    elseif event == "UNIT_INVENTORY_CHANGED" and arg1 == "player" then
        EquipBestAmmo(InCombat())
        QueueShuffle()
        UpdateTrackingAndHUD()
    elseif event == "PLAYER_REGEN_DISABLED" then
        combatStart = GetTime()
        combatRun = nil
        EquipBestAmmo(true)
    elseif event == "PLAYER_REGEN_ENABLED" then
        FinishCombatTracking()
        if equipPending then
            equipPending = false
            lastEquipTime = 0
            EquipBestAmmo(false)
        end
        QueueShuffle()
    elseif event == "UNIT_SPELLCAST_SENT" and arg1 == "player" and HUNTERS_MARK[arg4] then
        EquipBestAmmo(true)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        EquipBestAmmo(InCombat())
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
    elseif msg == "lock" then
        QuiverMasterDB.locked = not QuiverMasterDB.locked
        print("|cff33ff66QuiverMaster:|r HUD " .. (QuiverMasterDB.locked and "locked." or "unlocked (drag to move)."))
    elseif msg == "hud" then
        QuiverMasterDB.hud = not QuiverMasterDB.hud
        UpdateTrackingAndHUD()
        print("|cff33ff66QuiverMaster:|r HUD " .. (QuiverMasterDB.hud and "shown." or "hidden."))
    elseif msg == "equip" then
        QuiverMasterDB.autoEquip = not QuiverMasterDB.autoEquip
        if QuiverMasterDB.autoEquip then EquipBestAmmo(InCombat()) end
        UpdateTrackingAndHUD()
        print("|cff33ff66QuiverMaster:|r Auto-equip best ammo " .. (QuiverMasterDB.autoEquip and "ON." or "OFF (HUD Swap enabled)."))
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
        print("|cff33ff66QuiverMaster commands:|r /qm (options), /qm swap, /qm lock, /qm hud, /qm equip, /qm shuffle, /qm restock, /qm reset")
    end
end
