local _, NS = ...

local KEYRING_BAG    = (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or -1
local BANK_TAB_FIRST = (Enum and Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1) or 6
local BANK_TAB_LAST  = (Enum and Enum.BagIndex and Enum.BagIndex.CharacterBankTab_9) or 14
local EQUIP_SLOTS = 19

local bankOpen = false
local isSecret = issecretvalue or function() return false end

local function EnsureChar()
	if not AltTabDB or not AltTabDB.characters then return nil end
	local guid = NS:GetCurrentGUID()
	local name = NS:GetPlayerFullName()
	if not guid or not name then return nil end

	local char = AltTabDB.characters[guid]
	if not char then
		char = {
			guid = guid,
			equipment = {},
			bags = {},
			bank = {},
			professions = {},
			reputations = {},
			mails = {},
			auctions = {},
			quests = {},
			lockouts = {},
			knownRecipes = {},
			skillUpRecipes = {},
			skills = {},
			currencies = {},
			milestones = {},
		}
		AltTabDB.characters[guid] = char
	end

	char.guid = guid
	char.name = name
	char.realm = NS:GetNormalizedRealm()
	local rulesetKey, rulesetName = NS:GetCurrentRuleset()
	char.ruleset = rulesetKey
	char.rulesetName = rulesetName
	return char
end

function NS:ScanCharacterInfo()
	local char = EnsureChar()
	if not char then return end

	local localizedClass, classFile = UnitClass("player")
	local raceName, raceFile = UnitRace("player")
	local faction = UnitFactionGroup("player")
	local guildName, guildRank = GetGuildInfo("player")

	if localizedClass then char.className = localizedClass end
	if classFile then char.classFile = classFile end
	if raceName then char.raceName = raceName end
	if raceFile then char.raceFile = raceFile end
	if faction then char.faction = faction end

	local lvl = UnitLevel("player")
	if lvl and lvl > 0 then char.level = lvl end

	local xpMax = UnitXPMax("player")
	if xpMax and xpMax > 0 then
		char.xp = UnitXP("player") or char.xp or 0
		char.xpMax = xpMax
		char.restXP = GetXPExhaustion() or 0
	end

	char.isResting = IsResting() and true or false

	local money = GetMoney()
	if money ~= nil then
		NS:RecordSessionMoney(money)
		char.money = money
	end

	local zone = GetRealZoneText() or GetZoneText()
	if zone and zone ~= "" then char.zone = zone end
	char.subZone = GetSubZoneText() or char.subZone or ""
	if type(GetBindLocation) == "function" then
		local bind = GetBindLocation()
		if bind and bind ~= "" then
			char.bindLocation = bind
		end
	end
	char.guildName = guildName
	char.guildRank = guildRank
	char.lastSeen = time()
end

function NS:ScanDurability(forceClearEmpty)
	local char = EnsureChar()
	if not char or type(GetInventoryItemDurability) ~= "function" then return false end

	local totalCur, totalMax = 0, 0
	local slotsWithDur = 0
	local brokenCount = 0
	local lowestPct = 100

	for slot = 1, EQUIP_SLOTS do
		if slot ~= 4 and slot ~= 19 then
			local cur, max = GetInventoryItemDurability(slot)
			if max and max > 0 then
				cur = cur or 0
				slotsWithDur = slotsWithDur + 1
				totalCur = totalCur + cur
				totalMax = totalMax + max
				local slotPct = math.floor((cur / max) * 100 + 0.5)
				if slotPct < lowestPct then lowestPct = slotPct end
				if cur == 0 then brokenCount = brokenCount + 1 end
				if char.equipment and char.equipment[slot] then
					char.equipment[slot].durCur = cur
					char.equipment[slot].durMax = max
				end
			elseif char.equipment and char.equipment[slot] then
				char.equipment[slot].durCur = nil
				char.equipment[slot].durMax = nil
			end
		end
	end

	local prevDur = char.durability
	local prevBroken = char.brokenCount
	if slotsWithDur > 0 and totalMax > 0 then
		char.durability = math.floor((totalCur / totalMax) * 100 + 0.5)
		char.lowestDurability = lowestPct
		char.brokenCount = brokenCount
	elseif forceClearEmpty then
		char.durability = nil
		char.lowestDurability = nil
		char.brokenCount = 0
	end

	return (char.durability ~= prevDur) or (char.brokenCount ~= prevBroken)
end

function NS:ScanEquipment(forceClearEmpty)
	local char = EnsureChar()
	if not char then return end

	local foundAny = false
	local temp = {}
	local totalILvl, countILvl = 0, 0

	for slot = 1, EQUIP_SLOTS do
		local link = GetInventoryItemLink("player", slot)
		if link then
			foundAny = true
			local itemID = NS:GetItemIDFromLink(link)
			local _, _, quality, itemLevel = C_Item.GetItemInfo(link)
			if C_Item.GetDetailedItemLevelInfo then
				itemLevel = C_Item.GetDetailedItemLevelInfo(link) or itemLevel
			end
			local icon = C_Item.GetItemIconByID(itemID or link) or (select(5, C_Item.GetItemInfoInstant(itemID or link)))
			local durCur, durMax
			if slot ~= 4 and slot ~= 19 and type(GetInventoryItemDurability) == "function" then
				local c, m = GetInventoryItemDurability(slot)
				if m and m > 0 then
					durCur = c or 0
					durMax = m
				end
			end
			temp[slot] = {
				id = itemID,
				link = link,
				ilvl = itemLevel or 0,
				quality = quality or 1,
				icon = icon,
				durCur = durCur,
				durMax = durMax,
			}
			if slot ~= 4 and slot ~= 19 and (itemLevel or 0) > 0 then
				totalILvl = totalILvl + itemLevel
				countILvl = countILvl + 1
			end
		end
	end

	-- Protect against WoW Forever returning nil links right at login:
	-- never wipe an existing saved equipment table unless we actually got links or it's an explicit equipment change.
	if foundAny or forceClearEmpty then
		char.equipment = temp
		if countILvl > 0 then
			char.avgItemLevel = math.floor((totalILvl / countILvl) * 10 + 0.5) / 10
		elseif type(GetAverageItemLevel) == "function" then
			local _, equipped = GetAverageItemLevel()
			if equipped and equipped > 0 then
				char.avgItemLevel = math.floor(equipped * 10 + 0.5) / 10
			end
		end
	end
	NS:ScanDurability(forceClearEmpty)
end

local function ScanSingleContainer(bagID)
	local numSlots = C_Container.GetContainerNumSlots(bagID) or 0
	local freeSlots = C_Container.GetContainerNumFreeSlots(bagID) or 0
	if numSlots == 0 then return nil end

	local bagLink, bagIcon
	if bagID == 0 then
		bagIcon = "Interface\\Buttons\\Button-Backpack-Up"
	elseif bagID == KEYRING_BAG then
		bagIcon = "Interface\\Icons\\INV_Misc_Key_14"
	elseif bagID == BANK_TAB_FIRST then
		bagIcon = "Interface\\Icons\\INV_Misc_EngGizmos_17"
	else
		local invID = C_Container.ContainerIDToInventoryID(bagID)
		if invID then
			bagLink = GetInventoryItemLink("player", invID)
			bagIcon = GetInventoryItemTexture("player", invID)
		end
	end

	local slots = {}
	for slot = 1, numSlots do
		local info = C_Container.GetContainerItemInfo(bagID, slot)
		if info and info.itemID then
			local link = info.hyperlink or C_Container.GetContainerItemLink(bagID, slot)
			slots[slot] = NS:MakeCompactContainerSlot(info.itemID, link, info.stackCount or 1, nil, info.quality)
		end
	end

	return {
		size = numSlots,
		free = freeSlots,
		link = bagLink,
		icon = bagIcon,
		slots = slots,
	}
end

function NS:ScanBags()
	local char = EnsureChar()
	if not char then return end

	local bags = {}
	local totalSlots, totalFree = 0, 0
	for bagID = 0, 5 do
		local data = ScanSingleContainer(bagID)
		if data then
			bags[bagID] = data
			totalSlots = totalSlots + data.size
			totalFree = totalFree + data.free
		end
	end
	char.bags = bags
	char.bagSlots = totalSlots
	char.bagFree = totalFree
	char.keyring = ScanSingleContainer(KEYRING_BAG)
end

function NS:ScanBank()
	if not bankOpen then return end
	local char = EnsureChar()
	if not char then return end

	local bank = {}
	local totalSlots, totalFree = 0, 0

	for bagID = BANK_TAB_FIRST, BANK_TAB_LAST do
		local data = ScanSingleContainer(bagID)
		if data then
			bank[bagID] = data
			totalSlots = totalSlots + data.size
			totalFree = totalFree + data.free
		end
	end

	char.bank = bank
	char.bankVisited = true
	char.bankSlots = totalSlots
	char.bankFree = totalFree
end

local function ClassifySecondaryProf(name)
	if type(name) ~= "string" then return nil end
	local lower = name:lower()
	if lower:find("cook") then return "cooking" end
	if lower:find("first") then return "firstAid" end
	if lower:find("fish") then return "fishing" end
	return nil
end

local function CollectAllSkillLines()
	local result = {}
	if C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then
		local num = C_SkillInfo.GetNumSkillLines() or 0
		local currentHeader = "General"
		for i = 1, num do
			local info = C_SkillInfo.GetSkillLineInfo(i)
			if info and info.name and info.name ~= "" then
				if info.isHeader then
					currentHeader = info.name
				else
					table.insert(result, {
						name = info.name,
						header = currentHeader,
						rank = info.rank or 0,
						maxRank = info.maxRank or 0,
						modifier = info.modifier or 0,
						skillID = info.skillID,
					})
				end
			end
		end
	elseif type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
		local num = GetNumSkillLines() or 0
		local currentHeader = "General"
		for i = 1, num do
			local name, isHeader, _, rank, _, modifier, maxRank = GetSkillLineInfo(i)
			if name and name ~= "" then
				if isHeader then
					currentHeader = name
				else
					table.insert(result, {
						name = name,
						header = currentHeader,
						rank = rank or 0,
						maxRank = maxRank or 0,
						modifier = modifier or 0,
					})
				end
			end
		end
	end
	return result
end

function NS:ScanProfessions()
	local char = EnsureChar()
	if not char then return end

	local prev = char.professions or {}
	local profs = {}

	if type(GetProfessions) == "function" then
		local p1, p2, s3, s4, s5, s6 = GetProfessions()
		if p1 then
			local name, icon, rank, maxRank = GetProfessionInfo(p1)
			if name then profs.prof1 = { name = name, icon = icon, rank = rank or 0, maxRank = maxRank or 0 } end
		end
		if p2 then
			local name, icon, rank, maxRank = GetProfessionInfo(p2)
			if name then profs.prof2 = { name = name, icon = icon, rank = rank or 0, maxRank = maxRank or 0 } end
		end
		for _, idx in ipairs({ s3, s4, s5, s6 }) do
			if idx then
				local name, icon, rank, maxRank = GetProfessionInfo(idx)
				local key = ClassifySecondaryProf(name)
				if key then
					profs[key] = { name = name, icon = icon, rank = rank or 0, maxRank = maxRank or 0 }
				end
			end
		end
	end

	-- Also check C_SkillInfo / Classic skill lines (WoW Forever omits First Aid from GetProfessions())
	local allSkills = CollectAllSkillLines()
	local pCount = (profs.prof1 and 1 or 0) + (profs.prof2 and 1 or 0)
	for _, sk in ipairs(allSkills) do
		local secKey = ClassifySecondaryProf(sk.name)
		if secKey and not profs[secKey] then
			profs[secKey] = { name = sk.name, rank = sk.rank, maxRank = sk.maxRank }
		elseif (sk.header == TRADE_SKILLS or sk.header == "Professions") and pCount < 2 then
			local already = (profs.prof1 and profs.prof1.name == sk.name) or (profs.prof2 and profs.prof2.name == sk.name)
			if not already then
				pCount = pCount + 1
				local slotKey = profs.prof1 and "prof2" or "prof1"
				profs[slotKey] = { name = sk.name, rank = sk.rank, maxRank = sk.maxRank }
			end
		end
	end

	-- Preserve First Aid if it was captured via C_TradeSkillUI when opening the First Aid window
	if not profs.firstAid and prev.firstAid then
		profs.firstAid = prev.firstAid
	end

	char.professions = profs
end

function NS:ScanSkills()
	local char = EnsureChar()
	if not char then return end

	local allSkills = CollectAllSkillLines()
	if #allSkills > 0 then
		local filtered = {}
		for _, sk in ipairs(allSkills) do
			if NS:IsRelevantSkillLine(sk) then
				local entry = {
					name = sk.name,
					header = sk.header,
					rank = sk.rank or 0,
					maxRank = sk.maxRank or 0,
				}
				if sk.modifier and sk.modifier ~= 0 then
					entry.modifier = sk.modifier
				end
				table.insert(filtered, entry)
			end
		end
		char.skills = filtered
	end
end

function NS:ScanCurrencies(forceClear)
	local char = EnsureChar()
	if not char then return end
	if not C_CurrencyInfo or not C_CurrencyInfo.GetCurrencyListSize or not C_CurrencyInfo.GetCurrencyListInfo then return end

	local cat = NS:EnsureCatalog()
	local currencies = {}
	local foundAny = false
	local num = C_CurrencyInfo.GetCurrencyListSize() or 0
	local currentHeader = "Miscellaneous"

	for i = 1, num do
		local info = C_CurrencyInfo.GetCurrencyListInfo(i)
		if info and info.name and info.name ~= "" then
			if info.isHeader then
				currentHeader = info.name
			else
				local cid = info.currencyID
				if not cid and C_CurrencyInfo.GetCurrencyListLink then
					local link = C_CurrencyInfo.GetCurrencyListLink(i)
					if link then cid = tonumber(link:match("currency:(%d+)")) end
				end
				local key = cid or info.name
				local meta = cat.currencies[key]
				if not meta then
					cat.currencies[key] = {
						id = cid,
						name = info.name,
						header = currentHeader,
						icon = info.iconFileID,
					}
				else
					meta.name = info.name
					meta.header = currentHeader
					if info.iconFileID then meta.icon = info.iconFileID end
				end
				local qty = info.quantity or 0
				if qty > 0 then
					currencies[key] = qty
				end
				foundAny = true
			end
		end
	end

	if foundAny or forceClear then
		char.currencies = currencies
	end
end

function NS:ScanReputations()
	local char = EnsureChar()
	if not char then return end

	local reps = {}
	if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
		local num = C_Reputation.GetNumFactions() or 0
		for i = 1, num do
			local info = C_Reputation.GetFactionDataByIndex(i)
			if info and info.name and not info.isHeader then
				reps[info.name] = {
					standing = info.reaction or 4,
					current = (info.currentStanding or 0) - (info.currentReactionThreshold or 0),
					max = math.max(1, (info.nextReactionThreshold or 1) - (info.currentReactionThreshold or 0)),
				}
			end
		end
	elseif type(GetNumFactions) == "function" then
		local num = GetNumFactions() or 0
		for i = 1, num do
			local name, _, standingID, barMin, barMax, barValue, _, _, isHeader = GetFactionInfo(i)
			if name and not isHeader then
				reps[name] = {
					standing = standingID or 4,
					current = (barValue or 0) - (barMin or 0),
					max = math.max(1, (barMax or 1) - (barMin or 0)),
				}
			end
		end
	end

	if next(reps) then
		char.reputations = reps
	end
end

local function ExtractAuctionSubjectItem(subject)
	if type(subject) ~= "string" or subject == "" then return nil end
	local patterns = {}
	for _, globalFmt in ipairs({ AUCTION_SOLD_MAIL_SUBJECT, AUCTION_EXPIRED_MAIL_SUBJECT, AUCTION_REMOVED_MAIL_SUBJECT }) do
		if type(globalFmt) == "string" and globalFmt:find("%%s") then
			local escaped = globalFmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)")
			table.insert(patterns, "^" .. escaped .. "$")
		end
	end
	table.insert(patterns, "^Auction successful:%s*(.+)$")
	table.insert(patterns, "^Auction expired:%s*(.+)$")
	table.insert(patterns, "^Auction cancelled:%s*(.+)$")
	table.insert(patterns, "^Auction canceled:%s*(.+)$")

	for _, pat in ipairs(patterns) do
		local itemPart = subject:match(pat)
		if itemPart and itemPart ~= "" then
			-- Strip trailing stack suffix like " (20)" if present
			itemPart = itemPart:gsub("%s*%(%d+%)$", ""):gsub("^%s+", ""):gsub("%s+$", "")
			return itemPart:lower()
		end
	end
	return nil
end

function NS:ScanMail()
	local char = EnsureChar()
	if not char then return end

	local now = time()
	local lastReconciled = math.max(char.auctionsLastChecked or 0, char.auctionsReconciledAt or 0)
	local finishedAuctionNames = {}

	local mails = {}
	local num = GetInboxNumItems() or 0
	for i = 1, num do
		local _, _, sender, subject, money, _, daysLeft, hasItem, _, wasReturned = GetInboxHeaderInfo(i)
		local expiresAt = now + math.floor((daysLeft or 0) * 86400)
		-- Standard AH mail starts with a 30-day expiry; estimate arrival timestamp
		local arrivedAt = expiresAt - (30 * 86400)
		if arrivedAt > (lastReconciled + 2) then
			local ahItemLower = ExtractAuctionSubjectItem(subject)
			if ahItemLower then
				table.insert(finishedAuctionNames, ahItemLower)
			end
		end

		local attachments = {}
		if hasItem and hasItem > 0 then
			for a = 1, ATTACHMENTS_MAX_RECEIVE or 12 do
				local itemName, itemID, icon, count = GetInboxItem(i, a)
				local link = GetInboxItemLink(i, a)
				if itemName or link then
					table.insert(attachments, {
						id = itemID or NS:GetItemIDFromLink(link),
						name = itemName,
						link = link,
						icon = icon,
						count = count or 1,
					})
				end
			end
		end
		table.insert(mails, {
			sender = sender or "Unknown",
			subject = subject or "(No Subject)",
			money = money or 0,
			expiresAt = expiresAt,
			wasReturned = wasReturned and true or false,
			attachments = attachments,
		})
	end
	char.mails = mails
	char.mailLastChecked = now

	-- Reconcile offline posted auctions that expired, sold, or were cancelled since the last AH scan
	if char.auctions and #char.auctions > 0 then
		local kept = {}
		for _, auc in ipairs(char.auctions) do
			if not auc.expiresAt or auc.expiresAt > now then
				table.insert(kept, auc)
			end
		end
		for _, finishedLower in ipairs(finishedAuctionNames) do
			for idx, auc in ipairs(kept) do
				local aName = (auc.name or (auc.id and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(auc.id)) or ""):lower()
				if aName ~= "" and aName == finishedLower then
					table.remove(kept, idx)
					break
				end
			end
		end
		char.auctions = kept
		char.auctionsReconciledAt = now
	end
end

local AH_BAND_MAX_SECONDS = {
	[0] = 1800,   -- Short (< 30m)
	[1] = 7200,   -- Medium (30m - 2h)
	[2] = 43200,  -- Long (2h - 12h)
	[3] = 172800, -- Very Long (12h - 48h)
	[4] = 172800, -- Classic 4-based Very Long
}

function NS:ScanAuctions()
	local char = EnsureChar()
	if not char then return end

	local now = time()
	local auctions = {}

	if C_AuctionHouse and type(C_AuctionHouse.GetNumOwnedAuctions) == "function" and type(C_AuctionHouse.GetOwnedAuctionInfo) == "function" then
		local okNum, num = pcall(C_AuctionHouse.GetNumOwnedAuctions)
		if not okNum or not num then return end
		local soldVal = (Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold) or 1

		for i = 1, num do
			local okInfo, info = pcall(C_AuctionHouse.GetOwnedAuctionInfo, i)
			if okInfo and info and info.status ~= soldVal then
				local itemID = (info.itemKey and info.itemKey.itemID) or NS:GetItemIDFromLink(info.itemLink)
				if itemID then
					local name, fullLink, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(info.itemLink or itemID)
					name = name or (C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID))
					icon = icon or (C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID))
					local rem = info.timeLeftSeconds
					if not rem or rem <= 0 then
						rem = AH_BAND_MAX_SECONDS[info.timeLeft or 3] or 172800
					end
					table.insert(auctions, {
						auctionID = info.auctionID,
						id = itemID,
						link = info.itemLink or fullLink,
						name = name,
						icon = icon,
						quality = quality or 1,
						count = info.quantity or 1,
						buyout = info.buyoutAmount or 0,
						bid = info.bidAmount or 0,
						timeLeftBand = info.timeLeft,
						expiresAt = now + rem,
					})
				end
			end
		end
		char.auctions = auctions
		char.auctionsLastChecked = now
		char.auctionsReconciledAt = now
	elseif type(GetNumAuctionItems) == "function" and type(GetAuctionItemInfo) == "function" then
		local num = GetNumAuctionItems("owner") or 0
		for i = 1, num do
			local name, icon, count, quality, _, _, _, minBid, _, buyoutPrice, _, _, _, saleStatus, itemID = GetAuctionItemInfo("owner", i)
			if saleStatus ~= 1 then
				local link = (type(GetAuctionItemLink) == "function") and GetAuctionItemLink("owner", i) or nil
				itemID = itemID or NS:GetItemIDFromLink(link)
				local band = (type(GetAuctionItemTimeLeft) == "function") and GetAuctionItemTimeLeft("owner", i) or 4
				local rem = AH_BAND_MAX_SECONDS[band] or 172800
				if itemID or name then
					table.insert(auctions, {
						id = itemID,
						link = link,
						name = name,
						icon = icon,
						quality = quality or 1,
						count = (count and count > 0) and count or 1,
						buyout = buyoutPrice or 0,
						bid = minBid or 0,
						timeLeftBand = band,
						expiresAt = now + rem,
					})
				end
			end
		end
		char.auctions = auctions
		char.auctionsLastChecked = now
		char.auctionsReconciledAt = now
	end
end

function NS:ScanQuests()
	local char = EnsureChar()
	if not char then return end

	local quests = {}
	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		local num = C_QuestLog.GetNumQuestLogEntries() or 0
		local header = "General"
		for i = 1, num do
			local info = C_QuestLog.GetInfo(i)
			if info then
				if info.isHeader then
					header = info.title or "General"
				elseif not info.isHidden then
					table.insert(quests, {
						id = info.questID,
						title = info.title or "Quest",
						level = info.level or 0,
						header = header,
						isComplete = info.questID and C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID) or false,
					})
				end
			end
		end
	end
	char.quests = quests
end

function NS:ScanLockouts()
	local char = EnsureChar()
	if not char then return end

	local lockouts = {}
	local num = GetNumSavedInstances() or 0
	for i = 1, num do
		local name, id, reset, difficulty, locked, extended, _, isRaid, maxPlayers, diffName, numEncounters, encounterProgress = GetSavedInstanceInfo(i)
		if name and (locked or extended) and (reset or 0) > 0 then
			table.insert(lockouts, {
				name = name,
				id = id,
				expiresAt = time() + reset,
				diffName = diffName or "",
				isRaid = isRaid and true or false,
				numEncounters = numEncounters or 0,
				encounterProgress = encounterProgress or 0,
			})
		end
	end
	char.lockouts = lockouts
end

local function NormalizeRecipeName(name)
	if type(name) ~= "string" then return nil end
	local clean = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	clean = clean:gsub("^%s+", ""):gsub("%s+$", ""):lower()
	if clean == "" then return nil end
	return clean
end

local function ClassifyRecipeDifficulty(info, fallbackType)
	local dStr = (info and type(info.difficulty) == "string" and info.difficulty:lower())
		or (type(fallbackType) == "string" and fallbackType:lower())
		or nil
	if dStr then
		if dStr == "optimal" then return 1 end
		if dStr == "medium" then return 2 end
		if dStr == "easy" then return 3 end
		if dStr == "trivial" then return nil end
	end

	local rel = info and info.relativeDifficulty
	if rel ~= nil then
		local E = Enum and Enum.TradeskillRelativeDifficulty
		if E then
			if rel == E.Optimal then return 1 end
			if rel == E.Medium then return 2 end
			if rel == E.Easy then return 3 end
			if rel == E.Trivial then return nil end
		else
			if rel == 0 then return 1 end
			if rel == 1 then return 2 end
			if rel == 2 then return 3 end
		end
	end

	return nil
end

local function ResolveItemName(itemID, fallbackName)
	if fallbackName and fallbackName ~= "" then return fallbackName end
	if not itemID then return nil end
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
	if not name or name == "" then
		name = C_Item and C_Item.GetItemInfo and select(1, C_Item.GetItemInfo(itemID))
	end
	return (name and name ~= "") and name or nil
end

local function ExtractModernRecipeReagents(recipeID)
	local reagents = {}
	if C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic then
		local ok, schem = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
		if ok and schem and schem.reagentSlotSchematics then
			for _, slot in ipairs(schem.reagentSlotSchematics) do
				local qty = slot.quantityRequired or 0
				local isRequired = (slot.required ~= false)
				if qty > 0 and isRequired and slot.reagents and slot.reagents[1] then
					local itemID = slot.reagents[1].itemID
					if itemID then
						table.insert(reagents, {
							id = itemID,
							name = ResolveItemName(itemID),
							count = qty,
						})
					end
				end
			end
		end
	end
	if #reagents == 0 and C_TradeSkillUI and C_TradeSkillUI.GetRecipeNumReagents and C_TradeSkillUI.GetRecipeReagentInfo then
		local okNum, numR = pcall(C_TradeSkillUI.GetRecipeNumReagents, recipeID)
		if okNum and numR and numR > 0 then
			for rIdx = 1, numR do
				local okR, rName, _, rCount = pcall(C_TradeSkillUI.GetRecipeReagentInfo, recipeID, rIdx)
				local rLink = C_TradeSkillUI.GetRecipeReagentItemLink and C_TradeSkillUI.GetRecipeReagentItemLink(recipeID, rIdx)
				local itemID = NS:GetItemIDFromLink(rLink)
				if okR and (itemID or rName) and (rCount or 0) > 0 then
					table.insert(reagents, {
						id = itemID,
						name = ResolveItemName(itemID, rName),
						count = rCount,
					})
				end
			end
		end
	end
	return reagents
end

local function FindKnownProfRank(char, profKey)
	if not char or not char.professions then return 0 end
	for _, p in pairs(char.professions) do
		if p and p.name and p.name:lower() == profKey then
			return p.rank or 0
		end
	end
	return 0
end

local function SortSkillUpRecipes(a, b)
	if a.diff ~= b.diff then return a.diff < b.diff end
	if (a.numSkillUps or 1) ~= (b.numSkillUps or 1) then return (a.numSkillUps or 1) > (b.numSkillUps or 1) end
	return (a.name or "") < (b.name or "")
end

local function ExtractBagSlotTag(outputID)
	if not outputID then return nil end
	local classID = C_Item and C_Item.GetItemInfoInstant and select(6, C_Item.GetItemInfoInstant(outputID))
	if classID ~= 1 then return nil end -- Enum.ItemClass.Container == 1
	if C_TooltipInfo and C_TooltipInfo.GetItemByID then
		local ok, data = pcall(C_TooltipInfo.GetItemByID, outputID)
		if ok and data and type(data.lines) == "table" then
			for i = 2, math.min(#data.lines, 5) do
				local txt = data.lines[i] and data.lines[i].leftText
				if txt and not isSecret(txt) and type(txt) == "string" then
					local slotTag = txt:match("(%d+%s+Slot%s+[^%c]+)") or txt:match("(%d+%s+Slot)")
					if slotTag then return slotTag end
				end
			end
		end
	end
	return nil
end

local function RecordCatalogRecipe(profKey, profName, norm, name, recipeID, icon, outputID, reagents)
	if not profKey or profKey == "" or profKey == "profession" or not norm or norm == "" then return end
	local cat = NS:EnsureCatalog()
	local rKey = profKey .. ":" .. norm
	local entry = cat.recipes[rKey]
	if not entry then
		entry = {
			name = name,
			prof = profName,
			profKey = profKey,
		}
		cat.recipes[rKey] = entry
	else
		if name and name ~= "" then entry.name = name end
		if profName and profName ~= "" then entry.prof = profName end
	end
	if recipeID then entry.id = recipeID end
	if icon then entry.icon = icon end
	if outputID then
		entry.outputID = outputID
		if not entry.tag then
			local tag = ExtractBagSlotTag(outputID)
			if tag then entry.tag = tag end
		end
		if not entry.icon and C_Item and C_Item.GetItemIconByID then
			entry.icon = C_Item.GetItemIconByID(outputID)
		end
	end
	if reagents and #reagents > 0 then
		entry.reagents = reagents
	end
end

function NS:ScanProfessionCooldowns()
	local char = EnsureChar()
	if not char then return end
	char.cooldowns = char.cooldowns or {}
	char.knownRecipes = char.knownRecipes or {}
	char.skillUpRecipes = char.skillUpRecipes or {}

	-- Never overwrite our own data when viewing someone else's linked/guild profession
	if C_TradeSkillUI then
		if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
		if C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild() then return end
	end

	local now = time()

	-- Modern C_TradeSkillUI API (10.0-12.x / Forever engine)
	if C_TradeSkillUI and C_TradeSkillUI.IsTradeSkillReady and C_TradeSkillUI.IsTradeSkillReady() and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeCooldown then
		local baseInfo = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
		local profName = (baseInfo and baseInfo.professionName) or "Profession"
		local profKey = profName:lower()
		local curRank = (baseInfo and baseInfo.skillLevel and baseInfo.skillLevel > 0 and baseInfo.skillLevel) or FindKnownProfRank(char, profKey)
		-- Also capture secondary profession rank (e.g. First Aid) directly from the open trade skill window
		local secKey = ClassifySecondaryProf(profName)
		if secKey and baseInfo and baseInfo.maxSkillLevel and baseInfo.maxSkillLevel > 0 then
			char.professions = char.professions or {}
			char.professions[secKey] = {
				name = profName,
				rank = baseInfo.skillLevel or 0,
				maxRank = baseInfo.maxSkillLevel or 0,
			}
		end
		local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs()
		if recipeIDs and #recipeIDs > 0 then
			local known = char.knownRecipes[profKey] or {}
			local catRecipes = NS:EnsureCatalog().recipes
			local skillUps = {}
			for _, recipeID in ipairs(recipeIDs) do
				local info = C_TradeSkillUI.GetRecipeInfo and C_TradeSkillUI.GetRecipeInfo(recipeID)
				if info and info.learned and info.name then
					local norm = NormalizeRecipeName(info.name)
					if norm then known[norm] = true end

					local diffTier = (curRank < 300) and ClassifyRecipeDifficulty(info) or nil
					local rKey = norm and (profKey .. ":" .. norm) or nil
					local existingCat = rKey and catRecipes[rKey] or nil
					local needReagents = (diffTier ~= nil) or (not existingCat) or (not existingCat.reagents)
					local reagents = needReagents and ExtractModernRecipeReagents(recipeID) or (existingCat and existingCat.reagents)

					local outputID = existingCat and existingCat.outputID or nil
					if not outputID then
						if C_TradeSkillUI.GetRecipeItemLink then
							local okL, link = pcall(C_TradeSkillUI.GetRecipeItemLink, recipeID)
							if okL and link then outputID = NS:GetItemIDFromLink(link) end
						end
						if not outputID and C_TradeSkillUI.GetRecipeSchematic then
							local okS, schem = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
							if okS and schem and schem.outputItemID then outputID = schem.outputItemID end
						end
					end

					if norm then
						RecordCatalogRecipe(profKey, profName, norm, info.name, recipeID, info.icon, outputID, reagents)
					end

					if diffTier then
						table.insert(skillUps, {
							id = recipeID,
							name = info.name,
							diff = diffTier,
							numSkillUps = info.numSkillUps or 1,
							reagents = reagents or {},
						})
					end

					local cooldown = C_TradeSkillUI.GetRecipeCooldown(recipeID)
					if cooldown and cooldown > 60 then
						char.cooldowns[info.name] = {
							name = info.name,
							profession = profName,
							recipeID = recipeID,
							expiresAt = now + math.floor(cooldown),
						}
					elseif char.cooldowns[info.name] and (not cooldown or cooldown <= 0) then
						-- Mark as ready now
						char.cooldowns[info.name].expiresAt = now
					end
				end
			end
			table.sort(skillUps, SortSkillUpRecipes)
			char.knownRecipes[profKey] = known
			if profKey ~= "profession" then
				char.skillUpRecipes[profKey] = {
					profession = profName,
					scannedRank = curRank,
					scannedAt = now,
					list = skillUps,
				}
			end
		end
	-- Classic fallback
	elseif type(GetNumTradeSkills) == "function" and type(GetTradeSkillCooldown) == "function" then
		local profName, lineRank = "Profession", 0
		if type(GetTradeSkillLine) == "function" then
			local pName, pRank = GetTradeSkillLine()
			if pName and pName ~= "" and pName ~= "UNKNOWN" then
				profName = pName
				lineRank = tonumber(pRank) or 0
			end
		end
		local profKey = profName:lower()
		local curRank = (lineRank > 0 and lineRank) or FindKnownProfRank(char, profKey)
		local num = GetNumTradeSkills() or 0
		if num > 0 then
			local known = char.knownRecipes[profKey] or {}
			local catRecipes = NS:EnsureCatalog().recipes
			local skillUps = {}
			for i = 1, num do
				local name, skillType = GetTradeSkillInfo(i)
				if name and skillType ~= "header" and skillType ~= "subheader" then
					local norm = NormalizeRecipeName(name)
					if norm then known[norm] = true end

					local diffTier = (curRank < 300) and ClassifyRecipeDifficulty(nil, skillType) or nil
					local rKey = norm and (profKey .. ":" .. norm) or nil
					local existingCat = rKey and catRecipes[rKey] or nil
					local needReagents = (diffTier ~= nil) or (not existingCat) or (not existingCat.reagents)
					local reagents = existingCat and existingCat.reagents or nil
					if needReagents then
						reagents = {}
						if type(GetTradeSkillNumReagents) == "function" and type(GetTradeSkillReagentInfo) == "function" then
							local numR = GetTradeSkillNumReagents(i) or 0
							for rIdx = 1, numR do
								local rName, _, rCount = GetTradeSkillReagentInfo(i, rIdx)
								local rLink = (type(GetTradeSkillReagentItemLink) == "function") and GetTradeSkillReagentItemLink(i, rIdx) or nil
								local itemID = NS:GetItemIDFromLink(rLink)
								if (itemID or rName) and (rCount or 0) > 0 then
									table.insert(reagents, {
										id = itemID,
										name = ResolveItemName(itemID, rName),
										count = rCount,
									})
								end
							end
						end
					end

					if norm then
						local outLink = (type(GetTradeSkillItemLink) == "function") and GetTradeSkillItemLink(i) or nil
						local outID = NS:GetItemIDFromLink(outLink)
						local icon = (type(GetTradeSkillIcon) == "function") and GetTradeSkillIcon(i) or nil
						RecordCatalogRecipe(profKey, profName, norm, name, nil, icon, outID, reagents)
					end

					if diffTier then
						table.insert(skillUps, {
							name = name,
							diff = diffTier,
							numSkillUps = 1,
							reagents = reagents or {},
						})
					end

					local cooldown = GetTradeSkillCooldown(i)
					if cooldown and cooldown > 60 then
						char.cooldowns[name] = {
							name = name,
							profession = profName,
							expiresAt = now + math.floor(cooldown),
						}
					elseif char.cooldowns[name] and (not cooldown or cooldown <= 0) then
						char.cooldowns[name].expiresAt = now
					end
				end
			end
			table.sort(skillUps, SortSkillUpRecipes)
			char.knownRecipes[profKey] = known
			if profKey ~= "profession" then
				char.skillUpRecipes[profKey] = {
					profession = profName,
					scannedRank = curRank,
					scannedAt = now,
					list = skillUps,
				}
			end
		end
	end
end

function NS:ScanClassicCraftWindow()
	if type(GetCraftDisplaySkillLine) ~= "function" or type(GetNumCrafts) ~= "function" then return end
	local profName, curRank = GetCraftDisplaySkillLine()
	if not profName or profName == "" then return end
	local char = EnsureChar()
	if not char then return end
	char.knownRecipes = char.knownRecipes or {}
	char.skillUpRecipes = char.skillUpRecipes or {}

	local profKey = profName:lower()
	curRank = tonumber(curRank) or FindKnownProfRank(char, profKey)
	local num = GetNumCrafts() or 0
	if num <= 0 then return end

	local known = char.knownRecipes[profKey] or {}
	local catRecipes = NS:EnsureCatalog().recipes
	local skillUps = {}
	for i = 1, num do
		local name, _, craftType = GetCraftInfo(i)
		if name and craftType ~= "header" and craftType ~= "subheader" then
			local norm = NormalizeRecipeName(name)
			if norm then known[norm] = true end

			local diffTier = (curRank < 300) and ClassifyRecipeDifficulty(nil, craftType) or nil
			local rKey = norm and (profKey .. ":" .. norm) or nil
			local existingCat = rKey and catRecipes[rKey] or nil
			local needReagents = (diffTier ~= nil) or (not existingCat) or (not existingCat.reagents)
			local reagents = existingCat and existingCat.reagents or nil
			if needReagents then
				reagents = {}
				if type(GetCraftNumReagents) == "function" and type(GetCraftReagentInfo) == "function" then
					local numR = GetCraftNumReagents(i) or 0
					for rIdx = 1, numR do
						local rName, _, rCount = GetCraftReagentInfo(i, rIdx)
						local rLink = (type(GetCraftReagentItemLink) == "function") and GetCraftReagentItemLink(i, rIdx) or nil
						local itemID = NS:GetItemIDFromLink(rLink)
						if (itemID or rName) and (rCount or 0) > 0 then
							table.insert(reagents, {
								id = itemID,
								name = ResolveItemName(itemID, rName),
								count = rCount,
							})
						end
					end
				end
			end

			if norm then
				local icon = (type(GetCraftIcon) == "function") and GetCraftIcon(i) or nil
				RecordCatalogRecipe(profKey, profName, norm, name, nil, icon, nil, reagents)
			end

			if diffTier then
				table.insert(skillUps, {
					name = name,
					diff = diffTier,
					numSkillUps = 1,
					reagents = reagents or {},
				})
			end
		end
	end
	table.sort(skillUps, SortSkillUpRecipes)
	char.knownRecipes[profKey] = known
	char.skillUpRecipes[profKey] = {
		profession = profName,
		scannedRank = curRank,
		scannedAt = time(),
		list = skillUps,
	}
end

function NS:ScanTalents()
	local char = EnsureChar()
	if not char then return end

	local trees = {}
	local _, _, classID = UnitClass("player")

	-- 1. Try Classic Talent Tree API (GetNumTalentTabs / GetTalentTabInfo / GetTalentInfo)
	if #trees == 0 and type(GetNumTalentTabs) == "function" and type(GetTalentInfo) == "function" then
		local okNum, numTabs = pcall(GetNumTalentTabs)
		if okNum and numTabs and numTabs > 0 then
			for tabNum = 1, numTabs do
				local okTab, a, b, c, d, e = pcall(GetTalentTabInfo, tabNum)
				if okTab then
					-- Handle both Classic (name, icon, pointsSpent) and Cata+ (id, name, desc, icon, pointsSpent) signatures
					local name, icon, pointsSpent
					if type(a) == "string" then
						name, icon, pointsSpent = a, b, c
					else
						name, icon, pointsSpent = b, d, e
					end
					if name then
						local tree = {
							name = name,
							icon = icon,
							points = tonumber(pointsSpent) or 0,
							talents = {},
						}
						local numTalents = (type(GetNumTalents) == "function" and GetNumTalents(tabNum)) or 0
						for i = 1, numTalents do
							local tName, tIcon, tier, col, rank, maxRank = GetTalentInfo(tabNum, i)
							if tName then
								table.insert(tree.talents, {
									index = i,
									name = tName,
									icon = tIcon,
									tier = tier or 1,
									column = col or 1,
									rank = rank or 0,
									maxRank = maxRank or 1,
								})
							end
						end
						if #tree.talents > 0 then
							table.insert(trees, tree)
						end
					end
				end
			end
		end
	end

	-- 2. Try C_SpecializationInfo talent tree API
	if #trees == 0 and C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID and C_SpecializationInfo.GetSpecializationInfo and C_SpecializationInfo.GetTalentInfo then
		local numSpecs = C_SpecializationInfo.GetNumSpecializationsForClassID(classID) or 0
		for tabNum = 1, numSpecs do
			local specID, name, _, icon, _, _, pointsSpent = C_SpecializationInfo.GetSpecializationInfo(tabNum)
			if name then
				local tree = {
					id = specID,
					name = name,
					icon = icon,
					points = pointsSpent or 0,
					talents = {},
				}
				local idx = 1
				while idx <= 50 do
					local ok, info = pcall(C_SpecializationInfo.GetTalentInfo, {
						specializationIndex = tabNum,
						target = "player",
						talentIndex = idx,
					})
					if not ok or not info then break end
					table.insert(tree.talents, {
						index = idx,
						name = info.name or ("Talent " .. idx),
						icon = info.icon,
						tier = info.tier or 1,
						column = info.column or 1,
						rank = info.rank or 0,
						maxRank = info.maxRank or 1,
						spellID = info.spellID,
						talentID = info.talentID,
					})
					idx = idx + 1
				end
				if #tree.talents > 0 then
					table.insert(trees, tree)
				end
			end
		end
	end

	-- 3. Try modern C_ClassTalents + C_Traits API (used on 10.0-12.x / Forever engine)
	local traitsUnspent = 0
	local seenClassCurrencies = {}
	if #trees == 0 and C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo then
		local configID = C_ClassTalents.GetActiveConfigID()
		if configID then
			local cfgInfo = C_Traits.GetConfigInfo(configID)
			if cfgInfo and cfgInfo.treeIDs then
				for tIdx, treeID in ipairs(cfgInfo.treeIDs) do
					if C_Traits.GetTreeCurrencyInfo then
						local okCur, curList = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, true)
						if okCur and curList then
							for _, cur in ipairs(curList) do
								local cid = cur.traitCurrencyID or treeID
								if not seenClassCurrencies[cid] then
									seenClassCurrencies[cid] = true
									traitsUnspent = traitsUnspent + (cur.quantity or 0)
								end
							end
						end
					end
					local treeNodes = C_Traits.GetTreeNodes and C_Traits.GetTreeNodes(treeID)
					if treeNodes and #treeNodes > 0 then
						local grouped = {}
						local groupOrder = {}
						for _, nodeID in ipairs(treeNodes) do
							local nodeInfo = C_Traits.GetNodeInfo and C_Traits.GetNodeInfo(configID, nodeID)
							if nodeInfo then
								local entryID = (nodeInfo.activeEntry and nodeInfo.activeEntry.entryID) or (nodeInfo.entryIDs and nodeInfo.entryIDs[1])
								local entryInfo = entryID and C_Traits.GetEntryInfo and C_Traits.GetEntryInfo(configID, entryID)
								local defInfo = entryInfo and entryInfo.definitionID and C_Traits.GetDefinitionInfo and C_Traits.GetDefinitionInfo(entryInfo.definitionID)
								local spellID = defInfo and defInfo.spellID
								local name = (defInfo and defInfo.overrideName) or (spellID and C_Spell and C_Spell.GetSpellName(spellID))
								local icon = (defInfo and defInfo.overrideIcon) or (spellID and C_Spell and C_Spell.GetSpellTexture(spellID))
								local rank = nodeInfo.currentRank or nodeInfo.ranksPurchased or 0
								local maxRank = nodeInfo.maxRanks or 1
								local desc
								if entryID and C_Traits.GetTraitDescription then
									local okDesc, traitDesc = pcall(C_Traits.GetTraitDescription, entryID, math.max(1, rank))
									if okDesc and traitDesc and traitDesc ~= "" then desc = traitDesc end
								end
								if name and name ~= "" then
									local subKey = nodeInfo.subTreeID or tIdx
									if not grouped[subKey] then
										local gName = (cfgInfo.name and cfgInfo.name ~= "" and cfgInfo.name) or (char.className or "Talents")
										if nodeInfo.subTreeID and C_Traits.GetSubTreeInfo then
											local stInfo = C_Traits.GetSubTreeInfo(configID, nodeInfo.subTreeID)
											if stInfo and stInfo.name then gName = stInfo.name end
										end
										grouped[subKey] = {
											name = gName,
											icon = icon,
											points = 0,
											talents = {},
										}
										table.insert(groupOrder, subKey)
									end
									local g = grouped[subKey]
									g.points = g.points + rank
									table.insert(g.talents, {
										index = nodeID,
										name = name,
										icon = icon,
										desc = desc,
										tier = math.floor((nodeInfo.posY or 0) / 100),
										column = math.floor((nodeInfo.posX or 0) / 100),
										rank = rank,
										maxRank = maxRank,
										spellID = spellID,
									})
								end
							end
						end
						for _, key in ipairs(groupOrder) do
							table.insert(trees, grouped[key])
						end
					end
				end
			end
		end
	end

	if #trees > 0 then
		local classicUnspent = (type(UnitCharacterPoints) == "function" and UnitCharacterPoints("player")) or 0
		local unspent = math.max(classicUnspent, traitsUnspent)
		local cFile = char.classFile or select(2, UnitClass("player"))
		if cFile then
			char.classFile = cFile
			local cat = NS:EnsureCatalog()
			local catTrees = {}
			local points, ranks, descs = {}, {}, {}
			local prevTrees = cat.classTrees[cFile]

			for tIdx, tr in ipairs(trees) do
				points[tIdx] = tr.points or 0
				local prevTree = prevTrees and prevTrees[tIdx]
				local catTree = { name = tr.name, icon = tr.icon, talents = {} }
				catTrees[tIdx] = catTree

				for i, tal in ipairs(tr.talents or {}) do
					local tKey = tIdx .. ":" .. tostring(tal.index or i)
					local prevTal = prevTree and prevTree.talents and prevTree.talents[i]
					local r = tal.rank or 0
					-- Preserve rank-1 base description in catalog when this character has invested rank > 1
					local baseDesc = (r <= 1 and tal.desc) or (prevTal and prevTal.desc) or tal.desc
					table.insert(catTree.talents, {
						key = tKey,
						index = tal.index or i,
						name = tal.name,
						icon = tal.icon,
						desc = baseDesc,
						tier = tal.tier or 1,
						column = tal.column or 1,
						maxRank = tal.maxRank or 1,
						spellID = tal.spellID,
					})
					if r > 0 then
						ranks[tKey] = r
						if tal.desc and tal.desc ~= "" and tal.desc ~= baseDesc then
							descs[tKey] = tal.desc
						end
					end
				end
			end

			cat.classTrees[cFile] = catTrees
			char.talents = {
				points = points,
				ranks = ranks,
				descs = next(descs) and descs or nil,
				unspent = unspent,
				lastUpdated = time(),
			}
		else
			char.talents = {
				trees = trees,
				unspent = unspent,
				lastUpdated = time(),
			}
		end
	end
end

function NS:ScanLegacyTalents()
	local char = EnsureChar()
	if not char then return end

	local cat = NS:EnsureCatalog()
	local catNodes = cat.legacyNodes
	local ranks = {}
	local descs = {}
	local foundNodes = 0
	local totalSpent = 0
	local totalUnspent = 0
	local seenCurrencies = {}

	-- 1. Scan C_Traits generic configs (used by modern 12.x engine custom/legacy trees)
	if C_Traits and C_Traits.GetConfigsByType and Enum and Enum.TraitConfigType and Enum.TraitConfigType.Generic then
		local ok, configs = pcall(C_Traits.GetConfigsByType, Enum.TraitConfigType.Generic)
		if ok and configs then
			for _, configID in ipairs(configs) do
				local cfgInfo = C_Traits.GetConfigInfo and C_Traits.GetConfigInfo(configID)
				if cfgInfo and cfgInfo.treeIDs then
					for _, treeID in ipairs(cfgInfo.treeIDs) do
						local treeNodes = C_Traits.GetTreeNodes and C_Traits.GetTreeNodes(treeID)
						if treeNodes and #treeNodes > 0 then
							if C_Traits.GetTreeCurrencyInfo then
								local okCur, curList = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, true)
								if okCur and curList then
									for _, cur in ipairs(curList) do
										local cid = cur.traitCurrencyID or treeID
										if not seenCurrencies[cid] then
											seenCurrencies[cid] = true
											local avail = cur.quantity or 0
											if cur.maxQuantity and cur.spent and cur.quantity == cur.maxQuantity then
												avail = math.max(0, cur.maxQuantity - cur.spent)
											end
											totalUnspent = totalUnspent + avail
										end
									end
								end
							end
							for _, nodeID in ipairs(treeNodes) do
								local nodeInfo = C_Traits.GetNodeInfo and C_Traits.GetNodeInfo(configID, nodeID)
								if nodeInfo then
									local rank = nodeInfo.currentRank or nodeInfo.ranksPurchased or 0
									local base = catNodes[nodeID]
									local entryID = (nodeInfo.activeEntry and nodeInfo.activeEntry.entryID) or (nodeInfo.entryIDs and nodeInfo.entryIDs[1])

									if not base or not base.name or base.name == "" or not base.desc or base.desc == "" then
										local entryInfo = entryID and C_Traits.GetEntryInfo and C_Traits.GetEntryInfo(configID, entryID)
										local defInfo = entryInfo and entryInfo.definitionID and C_Traits.GetDefinitionInfo and C_Traits.GetDefinitionInfo(entryInfo.definitionID)
										local spellID = defInfo and defInfo.spellID
										local name = (defInfo and defInfo.overrideName) or (spellID and C_Spell and C_Spell.GetSpellName(spellID))
										local icon = (defInfo and defInfo.overrideIcon) or (spellID and C_Spell and C_Spell.GetSpellTexture(spellID))
										if name and name ~= "" then
											local baseDesc
											if entryID and C_Traits.GetTraitDescription then
												local okDesc, traitDesc = pcall(C_Traits.GetTraitDescription, entryID, 1)
												if okDesc and traitDesc and traitDesc ~= "" then
													baseDesc = traitDesc
												end
											end
											if not baseDesc or baseDesc == "" then
												baseDesc = (defInfo and defInfo.overrideDescription) or (spellID and C_Spell and C_Spell.GetSpellDescription(spellID))
											end
											base = {
												id = nodeID,
												entryID = entryID,
												name = name,
												icon = icon,
												desc = baseDesc or "",
												spellID = spellID,
												maxRank = nodeInfo.maxRanks or 1,
												posX = nodeInfo.posX or 0,
												posY = nodeInfo.posY or 0,
												treeName = cfgInfo.name or "Legacy",
											}
											catNodes[nodeID] = base
										end
									end

									if base then
										foundNodes = foundNodes + 1
										if rank > 0 then
											totalSpent = totalSpent + rank
											ranks[nodeID] = rank
											if entryID and C_Traits.GetTraitDescription then
												local okDesc, rankDesc = pcall(C_Traits.GetTraitDescription, entryID, rank)
												if okDesc and rankDesc and rankDesc ~= "" and rankDesc ~= base.desc then
													descs[nodeID] = rankDesc
												end
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end

	if foundNodes > 0 then
		char.legacyTalents = {
			ranks = ranks,
			descs = next(descs) and descs or nil,
			totalSpent = totalSpent,
			unspent = totalUnspent,
			lastUpdated = time(),
		}
	end
end

local HEARTHSTONE_ITEM_ID = 6948

local PROFESSION_COOLDOWN_ITEMS = {
	[15846] = { name = "Salt Shaker",    profession = "Leatherworking" },
	[17716] = { name = "Snowmaster 9000", profession = "Engineering" },
}

local function GetContainerSlotCooldownRemaining(bagID, slot, uptime)
	local startTime, duration, enable = C_Container.GetContainerItemCooldown(bagID, slot)
	if enable == 1 and startTime and startTime > 0 and duration and duration > 60 then
		-- Handle WoW's 32-bit millisecond GetTime() wraparound when a multi-day cooldown spans a PC reboot
		if startTime > uptime then
			startTime = startTime - 4294967.296
		end
		local rem = (startTime + duration) - uptime
		if rem > 0 then return rem end
	end
	return 0
end

function NS:ScanItemCooldowns()
	local char = EnsureChar()
	if not char then return false end
	char.cooldowns = char.cooldowns or {}

	local now = time()
	local uptime = GetTime()
	local changed = false
	local foundHearth = false

	for bagID = 0, 5 do
		local numSlots = C_Container.GetContainerNumSlots(bagID) or 0
		for slot = 1, numSlots do
			local info = C_Container.GetContainerItemInfo(bagID, slot)
			local itemID = info and info.itemID
			if itemID == HEARTHSTONE_ITEM_ID then
				foundHearth = true
				local remaining = GetContainerSlotCooldownRemaining(bagID, slot, uptime)
				local prevExp = char.hearthExpiresAt or 0
				if remaining > 0 then
					local newExp = now + math.floor(remaining)
					if math.abs(prevExp - newExp) > 5 then
						changed = true
					end
					char.hearthExpiresAt = newExp
				elseif prevExp > now then
					char.hearthExpiresAt = 0
					changed = true
				end
			end
			local meta = itemID and PROFESSION_COOLDOWN_ITEMS[itemID]
			if meta then
				local remaining = GetContainerSlotCooldownRemaining(bagID, slot, uptime)
				local prev = char.cooldowns[meta.name]
				if remaining > 0 then
					local newExp = now + math.floor(remaining)
					if not prev or math.abs((prev.expiresAt or 0) - newExp) > 5 then
						changed = true
					end
					char.cooldowns[meta.name] = {
						name = meta.name,
						profession = meta.profession,
						itemID = itemID,
						expiresAt = newExp,
					}
				elseif prev and (prev.expiresAt or 0) > now then
					prev.expiresAt = now
					changed = true
				end
			end
		end
	end
	if not foundHearth and (char.hearthExpiresAt or 0) > now then
		char.hearthExpiresAt = 0
		changed = true
	end
	return changed
end

local LEGACY_COOLDOWN_TALENTS = {
	{
		name = "Dedicated Study",
		matchName = "dedicated study",
		source = "Legacy Talent",
	},
}

local function GetSpellCooldownRemaining(spellIdentifier, uptime)
	if not spellIdentifier then return nil end

	local startTime, duration, isEnabled
	if C_Spell and type(C_Spell.GetSpellCooldown) == "function" then
		local ok, info = pcall(C_Spell.GetSpellCooldown, spellIdentifier)
		if ok and type(info) == "table" then
			startTime = info.startTime
			duration = info.duration
			isEnabled = info.isEnabled
		end
	elseif type(GetSpellCooldown) == "function" then
		local ok, s, d, en = pcall(GetSpellCooldown, spellIdentifier)
		if ok then
			startTime = s
			duration = d
			isEnabled = (en == 1 or en == true)
		end
	end

	if isSecret(startTime) or isSecret(duration) or isSecret(isEnabled) then
		return nil
	end
	if type(startTime) ~= "number" or type(duration) ~= "number" then
		return nil
	end

	if isEnabled ~= false and startTime > 0 and duration > 10 then
		-- Handle WoW's 32-bit millisecond GetTime() wraparound when a multi-day cooldown spans a PC reboot
		if startTime > uptime then
			startTime = startTime - 4294967.296
		end
		local rem = (startTime + duration) - uptime
		if rem > 0 then
			return rem
		end
	end

	return 0
end

local function FindInvestedLegacyNode(char, matchLower)
	local nodes = NS:GetCharacterLegacyNodes(char, true)
	if not nodes then return nil end
	for _, node in ipairs(nodes) do
		if node.name and node.name:lower() == matchLower and (node.rank or 0) > 0 then
			return node
		end
	end
	return nil
end

function NS:ScanLegacyCooldowns()
	local char = EnsureChar()
	if not char then return false end
	if InCombatLockdown and InCombatLockdown() then return false end

	char.cooldowns = char.cooldowns or {}
	local now = time()
	local uptime = GetTime()
	local changed = false
	local hasLegacyData = (char.legacyTalents ~= nil)

	for _, def in ipairs(LEGACY_COOLDOWN_TALENTS) do
		local node = hasLegacyData and FindInvestedLegacyNode(char, def.matchName) or nil
		local prev = char.cooldowns[def.name]

		if node then
			local spellID = node.spellID
			local overrideID = nil
			if spellID and C_Spell and type(C_Spell.GetOverrideSpell) == "function" then
				local ok, ov = pcall(C_Spell.GetOverrideSpell, spellID)
				if ok and ov and not isSecret(ov) and ov ~= spellID then
					overrideID = ov
				end
			end

			local remByName = GetSpellCooldownRemaining(def.name, uptime)
			local remByID = spellID and GetSpellCooldownRemaining(spellID, uptime) or nil
			local remByOverride = overrideID and GetSpellCooldownRemaining(overrideID, uptime) or nil

			local remaining = remByName
			if remByID ~= nil and (remaining == nil or remByID > remaining) then
				remaining = remByID
			end
			if remByOverride ~= nil and (remaining == nil or remByOverride > remaining) then
				remaining = remByOverride
			end

			if remaining ~= nil then
				if remaining > 0 then
					local newExp = now + math.floor(remaining)
					if not prev or prev.category ~= "legacy" or math.abs((prev.expiresAt or 0) - newExp) > 5 then
						changed = true
					end
					char.cooldowns[def.name] = {
						name = def.name,
						profession = def.source,
						category = "legacy",
						spellID = overrideID or spellID,
						expiresAt = newExp,
					}
				else
					local readyExp = (prev and prev.expiresAt and prev.expiresAt <= now) and prev.expiresAt or now
					if not prev or prev.category ~= "legacy" or (prev.expiresAt or 0) > now then
						changed = true
					end
					char.cooldowns[def.name] = {
						name = def.name,
						profession = def.source,
						category = "legacy",
						spellID = overrideID or spellID,
						expiresAt = readyExp,
					}
				end
			end
		elseif hasLegacyData and prev and prev.category == "legacy" then
			char.cooldowns[def.name] = nil
			changed = true
		end
	end

	return changed
end

local MILESTONE_QUEST_IDS = {
	4182, 6403, 6502,       -- Onyxia (Alliance): Dragonkin Menace -> Great Masquerade -> Drakefire Amulet
	4903, 4941, 6566, 6602, -- Onyxia (Horde): Warlord's Command -> Eitrigg -> Wind Carries -> Blood of Black Dragon Champion
	94981, 94974,           -- Krol'dok Stronghold: Key Ingredients (Alliance / Horde -> Krol'dok Compound Key)
	7046,                   -- Maraudon: The Scepter of Celebras
	3201,                   -- Searing Gorge: At Last! (Alliance -> Key to Searing Gorge)
	4743,                   -- UBRS: Seal of Ascension
	5505, 5511,             -- Scholomance: The Key to Scholomance (Alliance / Horde)
	3802,                   -- BRD: Dark Iron Legacy (Shadowforge Key)
}

local MILESTONE_SPELL_IDS = {
	33388, -- Apprentice Riding (60%)
	33391, -- Journeyman Riding (100%)
	5784,  -- Felsteed (Warlock 60%)
	23161, -- Dreadsteed (Warlock 100%)
	13819, -- Summon Warhorse (Paladin 60%)
	23214, -- Summon Charger (Paladin 100%)
}

local function CheckQuestCompleted(questID)
	if C_QuestLog and type(C_QuestLog.IsQuestFlaggedCompleted) == "function" then
		local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, questID)
		if ok and done then return true end
	end
	if type(IsQuestFlaggedCompleted) == "function" then
		local ok, done = pcall(IsQuestFlaggedCompleted, questID)
		if ok and done then return true end
	end
	return false
end

local function CheckPlayerKnowsSpell(spellID)
	if type(IsPlayerSpell) == "function" then
		local ok, known = pcall(IsPlayerSpell, spellID)
		if ok and known then return true end
	end
	if type(IsSpellKnown) == "function" then
		local ok, known = pcall(IsSpellKnown, spellID)
		if ok and known then return true end
	end
	if C_SpellBook and type(C_SpellBook.IsSpellKnown) == "function" then
		local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID)
		if ok and known then return true end
	end
	return false
end

function NS:ScanMilestones()
	local char = EnsureChar()
	if not char then return end

	local prev = char.milestones or {}
	local quests = prev.quests or {}
	local spells = prev.spells or {}

	for _, qID in ipairs(MILESTONE_QUEST_IDS) do
		if CheckQuestCompleted(qID) then
			quests[qID] = true
		end
	end

	for _, sID in ipairs(MILESTONE_SPELL_IDS) do
		if CheckPlayerKnowsSpell(sID) then
			spells[sID] = true
		end
	end

	char.milestones = {
		quests = quests,
		spells = spells,
		scannedAt = time(),
	}
end

-- World Buff Tracking (Classic + Chronoboon + Forever world buffs, pause-aware offline timers, 12.x secret-value safe)

local WORLD_BUFF_DEFS = {
	{ key = "dragonslayer",  order = 1,  name = "Rallying Cry of the Dragonslayer", icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",       spells = { 22888, 355366 }, boonMatch = "dragonslayer" },
	{ key = "zandalar",      order = 2,  name = "Spirit of Zandalar",               icon = "Interface\\Icons\\Ability_Creature_Poison_05",    spells = { 24425, 355365 }, boonMatch = "zandalar" },
	{ key = "warchief",      order = 3,  name = "Warchief's Blessing",              icon = "Interface\\Icons\\Spell_Arcane_TeleportOrgrimmar", spells = { 16609, 355363 }, boonMatch = "warchief" },
	{ key = "stormwind",     order = 4,  name = "Might of Stormwind",               icon = "Interface\\Icons\\Spell_Arcane_TeleportStormwind", spells = { 460939, 460940 }, boonMatch = "might of stormwind" },
	{ key = "songflower",    order = 5,  name = "Songflower Serenade",              icon = "Interface\\Icons\\Spell_Holy_MindVision",         spells = { 15366, 355364 }, boonMatch = "songflower" },
	{ key = "moldar",        order = 6,  name = "Mol'dar's Moxie",                  icon = "Interface\\Icons\\Spell_Nature_MassTeleport",     spells = { 22818, 355359 }, boonMatch = "moxie" },
	{ key = "fengus",        order = 7,  name = "Fengus' Ferocity",                 icon = "Interface\\Icons\\Spell_Nature_UndyingStrength",  spells = { 22817, 355358 }, boonMatch = "ferocity" },
	{ key = "slipkik",       order = 8,  name = "Slip'kik's Savvy",                 icon = "Interface\\Icons\\Spell_Holy_LesserHeal02",       spells = { 22820, 355360 }, boonMatch = "savvy" },
	{ key = "dmf",           order = 9,  name = "Sayge's Dark Fortune",             icon = "Interface\\Icons\\INV_Misc_Orb_02",               spells = { 23768, 23769, 23767, 23766, 23738, 23737, 23736, 23735, 355357 }, boonMatch = "sayge", prefixMatch = "sayge's dark fortune" },
	{ key = "firefest_fury", order = 10, name = "Fire Festival Fury",               icon = "Interface\\Icons\\INV_SummerFest_FireDrink",      spells = { 29338 } },
	{ key = "firefest_fort", order = 11, name = "Fire Festival Fortitude",          icon = "Interface\\Icons\\INV_SummerFest_FireSpirit",     spells = { 29235 } },
	{ key = "ribbon_dance",  order = 12, name = "Ribbon Dance",                     icon = "Interface\\Icons\\INV_SummerFest_Symbol_Medium",  spells = { 29175 } },
	{ key = "wickerman",     order = 13, name = "Invocation of the Wickerman",      icon = "Interface\\Icons\\Spell_Shadow_Requiem",          spells = { 24705 } },
	{ key = "silithyst",     order = 14, name = "Traces of Silithyst",              icon = "Interface\\Icons\\Spell_Nature_TimeStop",         spells = { 29534 } },
	{ key = "lordaeron",     order = 15, name = "Echoes of Lordaeron",              icon = "Interface\\Icons\\INV_BannerPVP_02",              spells = { 11413, 11414, 11415, 29520 } },
	{ key = "blackfathom",   order = 16, name = "Boon of Blackfathom",              icon = "Interface\\Icons\\INV_Misc_Orb_04",               spells = { 430947 } },
	{ key = "ashenvale",     order = 17, name = "Ashenvale Rallying Cry",           icon = "Interface\\Icons\\INV_Misc_Horn_02",              spells = { 430352 } },
	{ key = "inspiration",   order = 18, name = "Spark of Inspiration",             icon = "Interface\\Icons\\Spell_Nature_LightningOverload", spells = { 438536, 438537 } },
	{ key = "temple_fervor", order = 19, name = "Fervor of the Temple Explorer",    icon = "Interface\\Icons\\INV_Enchant_EssenceAstralLarge", spells = { 446695, 446698 } },
}

local CHRONOBOON_AURA_SPELL = 349981
local WORLD_BUFF_BY_SPELL = {}
local WORLD_BUFF_BY_NAME = {}
for _, def in ipairs(WORLD_BUFF_DEFS) do
	WORLD_BUFF_BY_NAME[def.name:lower()] = def
	if def.spells then
		for _, sid in ipairs(def.spells) do
			WORLD_BUFF_BY_SPELL[sid] = def
		end
	end
end

local function MatchWorldBuffDef(spellID, auraName)
	if spellID and not isSecret(spellID) and WORLD_BUFF_BY_SPELL[spellID] then
		return WORLD_BUFF_BY_SPELL[spellID]
	end
	if auraName and not isSecret(auraName) and type(auraName) == "string" then
		local lower = auraName:lower()
		if WORLD_BUFF_BY_NAME[lower] then
			return WORLD_BUFF_BY_NAME[lower]
		end
		for _, def in ipairs(WORLD_BUFF_DEFS) do
			if def.prefixMatch and lower:sub(1, #def.prefixMatch) == def.prefixMatch then
				return def
			end
		end
	end
	return nil
end

local function ParseBoonDurationFromLine(lowerLine)
	local hrs = tonumber(lowerLine:match("(%d+)%s*hour")) or tonumber(lowerLine:match("(%d+)%s*hr"))
	local mins = tonumber(lowerLine:match("(%d+)%s*min"))
	local secs = tonumber(lowerLine:match("(%d+)%s*sec"))
	if not hrs and not mins and not secs then
		hrs, mins = lowerLine:match("(%d+)h%s*(%d+)m")
		hrs = tonumber(hrs)
		mins = tonumber(mins)
		if not hrs then
			mins = tonumber(lowerLine:match("(%d+)m"))
		end
	end
	local total = ((hrs or 0) * 3600) + ((mins or 0) * 60) + (secs or 0)
	return total
end

local function ExtractChronoboonBuffs(aura, auraIndex, byKey, now)
	local added = 0
	if C_TooltipInfo then
		local okTT, ttData
		if aura and aura.auraInstanceID and not isSecret(aura.auraInstanceID) and C_TooltipInfo.GetUnitBuffByAuraInstanceID then
			okTT, ttData = pcall(C_TooltipInfo.GetUnitBuffByAuraInstanceID, "player", aura.auraInstanceID)
		end
		if (not okTT or not ttData) and auraIndex and C_TooltipInfo.GetUnitBuff then
			okTT, ttData = pcall(C_TooltipInfo.GetUnitBuff, "player", auraIndex, "HELPFUL")
		end
		if okTT and ttData and type(ttData.lines) == "table" then
			for _, line in ipairs(ttData.lines) do
				local txt = line and line.leftText
				if txt and not isSecret(txt) and type(txt) == "string" then
					local lower = txt:lower()
					for _, def in ipairs(WORLD_BUFF_DEFS) do
						if def.boonMatch and lower:find(def.boonMatch, 1, true) then
							local dur = ParseBoonDurationFromLine(lower)
							local key = def.key .. "_boon"
							if not byKey[key] then
								byKey[key] = {
									key = def.key,
									name = def.name,
									icon = def.icon,
									remaining = dur,
									scannedAt = now,
									booned = true,
									order = def.order,
								}
								added = added + 1
							end
							break
						end
					end
				end
			end
		end
	end

	if added > 0 then
		byKey["chronoboon"] = nil
	else
		local aName = (aura and aura.name and not isSecret(aura.name) and aura.name) or "Chronobooned World Buffs"
		local aIcon = (aura and aura.icon and not isSecret(aura.icon) and aura.icon) or "Interface\\Icons\\INV_Misc_Performances_01"
		byKey["chronoboon"] = {
			key = "chronoboon",
			name = aName,
			icon = aIcon,
			remaining = 0,
			scannedAt = now,
			booned = true,
			order = 20,
		}
	end
end

local function FreezeWorldBuffTimers(char)
	if not char or type(char.worldBuffs) ~= "table" then return end
	local now = time()
	local kept = {}
	for i = 1, #char.worldBuffs do
		local wb = char.worldBuffs[i]
		if wb then
			if wb.booned then
				kept[#kept + 1] = wb
			else
				local elapsed = math.max(0, now - (tonumber(wb.scannedAt) or now))
				local rem = (tonumber(wb.remaining) or 0) - elapsed
				if rem > 0 then
					wb.remaining = rem
					wb.scannedAt = now
					kept[#kept + 1] = wb
				end
			end
		end
	end
	char.worldBuffs = (#kept > 0) and kept or nil
end

local function HaveWorldBuffsMeaningfullyChanged(oldList, newList)
	local oldN = (type(oldList) == "table") and #oldList or 0
	local newN = (type(newList) == "table") and #newList or 0
	if oldN ~= newN then return true end
	for i = 1, newN do
		local a, b = oldList[i], newList[i]
		if not a or not b then return true end
		if a.key ~= b.key or (a.booned and true or false) ~= (b.booned and true or false) then
			return true
		end
		if not b.booned then
			local elapsed = math.max(0, (b.scannedAt or 0) - (a.scannedAt or 0))
			local expected = math.max(0, (a.remaining or 0) - elapsed)
			if math.abs((b.remaining or 0) - expected) > 5 then
				return true
			end
		end
	end
	return false
end

function NS:ScanWorldBuffs()
	local char = EnsureChar()
	if not char then return false end
	-- Skip direct aura reads during combat lockdown (12.x secret-value / restriction safety)
	if InCombatLockdown and InCombatLockdown() then
		return false
	end
	if not C_UnitAuras then return false end

	local now = time()
	local nowGT = GetTime()
	local byKey = {}

	local function RecordAura(aura, auraIndex)
		if not aura or type(aura) ~= "table" then return end
		local sid = aura.spellId
		local aName = aura.name
		if (sid and isSecret(sid)) or (aName and isSecret(aName)) then return end

		if sid == CHRONOBOON_AURA_SPELL or (type(aName) == "string" and aName:lower():find("chronoboon displacer", 1, true)) then
			ExtractChronoboonBuffs(aura, auraIndex, byKey, now)
			return
		end

		local def = MatchWorldBuffDef(sid, aName)
		if not def or byKey[def.key] then return end

		local exp = aura.expirationTime
		if not exp or isSecret(exp) or type(exp) ~= "number" or exp <= 0 then return end
		if exp > (nowGT + 4000000) then
			exp = exp - 4294967.296
		end
		local rem = math.floor((exp - nowGT) + 0.5)
		if rem <= 0 then return end

		local icon = (aura.icon and not isSecret(aura.icon) and aura.icon) or def.icon
		local displayName = (def.prefixMatch and type(aName) == "string" and aName ~= "") and aName or def.name
		byKey[def.key] = {
			key = def.key,
			name = displayName,
			icon = icon,
			remaining = rem,
			scannedAt = now,
			booned = false,
			order = def.order,
		}
	end

	-- Fast O(1) lookup for known world buff spell IDs
	if C_UnitAuras.GetPlayerAuraBySpellID then
		for sid in pairs(WORLD_BUFF_BY_SPELL) do
			local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, sid)
			if ok and aura then RecordAura(aura, nil) end
		end
		local okBoon, boonAura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, CHRONOBOON_AURA_SPELL)
		if okBoon and boonAura then RecordAura(boonAura, nil) end
	end

	-- Index scan fallback to catch custom Forever spell IDs matching canonical world buff names
	if C_UnitAuras.GetAuraDataByIndex then
		for i = 1, 64 do
			local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok or not aura then break end
			RecordAura(aura, i)
		end
	end

	local list = {}
	for _, entry in pairs(byKey) do
		list[#list + 1] = entry
	end
	table.sort(list, function(a, b)
		if (a.booned and true or false) ~= (b.booned and true or false) then
			return not a.booned
		end
		if (a.order or 99) ~= (b.order or 99) then
			return (a.order or 99) < (b.order or 99)
		end
		return (a.name or "") < (b.name or "")
	end)

	local prev = char.worldBuffs
	local changed = HaveWorldBuffsMeaningfullyChanged(prev, list)
	char.worldBuffs = (#list > 0) and list or nil
	return changed
end

function NS:ScanAll()
	NS:ScanCharacterInfo()
	NS:ScanEquipment(false)
	NS:ScanBags()
	NS:ScanProfessions()
	NS:ScanSkills()
	NS:ScanCurrencies(false)
	NS:ScanReputations()
	NS:ScanQuests()
	NS:ScanLockouts()
	NS:ScanTalents()
	NS:ScanLegacyTalents()
	NS:ScanItemCooldowns()
	NS:ScanLegacyCooldowns()
	NS:ScanMilestones()
	NS:ScanWorldBuffs()
	NS:Fire("DATA_UPDATED")
end

-- Lightweight per-subsystem debouncer so bursts of WoW events collapse into a single scan
local pendingScans = {}
local function ScheduleScan(key, delay, fn)
	if pendingScans[key] then return end
	pendingScans[key] = true
	C_Timer.After(delay, function()
		pendingScans[key] = nil
		fn()
	end)
end

-- Silent /played sync once per login session (suppresses ChatFrame1 spam for our automatic request)
local playedRequestedThisSession = false
local restoreChatPlayedEvent = false

local function RestorePlayedChatMsg()
	if restoreChatPlayedEvent then
		restoreChatPlayedEvent = false
		if ChatFrame1 and ChatFrame1.RegisterEvent then
			ChatFrame1:RegisterEvent("TIME_PLAYED_MSG")
		end
	end
end

local function RequestTimePlayedSilent()
	if playedRequestedThisSession or type(RequestTimePlayed) ~= "function" then return end
	playedRequestedThisSession = true
	if ChatFrame1 and ChatFrame1.IsEventRegistered and ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG") then
		restoreChatPlayedEvent = true
		ChatFrame1:UnregisterEvent("TIME_PLAYED_MSG")
		C_Timer.After(4, RestorePlayedChatMsg)
	end
	RequestTimePlayed()
end

-- Event hooks (100% event-driven, zero polling)
NS:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	C_Timer.After(1, function()
		NS:ScanAll()
		if type(RequestRaidInfo) == "function" then
			RequestRaidInfo()
		end
	end)
	C_Timer.After(3, RequestTimePlayedSilent)
	C_Timer.After(5, function()
		NS:ScanEquipment(false)
		NS:ScanBags()
		NS:ScanTalents()
		NS:ScanLegacyTalents()
		NS:ScanLegacyCooldowns()
		NS:Fire("DATA_UPDATED")
	end)
end)

-- On PLAYER_LOGOUT, WoW can return 0/nil for GetMoney() and GetXPExhaustion(),
-- so only stamp lastSeen and freeze elapsed online World Buff timers here!
NS:RegisterEvent("PLAYER_LOGOUT", function()
	local char = EnsureChar()
	if char then
		FreezeWorldBuffTimers(char)
		char.lastSeen = time()
	end
end)

local function ScheduleWorldBuffScan()
	ScheduleScan("worldBuffs", 0.35, function()
		if NS:ScanWorldBuffs() then
			NS:Fire("DATA_UPDATED")
		end
	end)
end

NS:RegisterEvent("UNIT_AURA", function(_, unit)
	if not unit or isSecret(unit) or unit ~= "player" then return end
	if InCombatLockdown and InCombatLockdown() then return end
	ScheduleWorldBuffScan()
end)

local function ScheduleLegacyCooldownScan()
	if InCombatLockdown and InCombatLockdown() then return end
	ScheduleScan("legacyCD", 0.5, function()
		if NS:ScanLegacyCooldowns() then
			NS:Fire("DATA_UPDATED")
		end
	end)
end

NS:RegisterEvent("SPELL_UPDATE_COOLDOWN", ScheduleLegacyCooldownScan)

NS:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	ScheduleWorldBuffScan()
	ScheduleLegacyCooldownScan()
end)
NS:RegisterEvent("PLAYER_ALIVE", ScheduleWorldBuffScan)
NS:RegisterEvent("PLAYER_UNGHOST", ScheduleWorldBuffScan)

local function ScheduleCharInfo()
	ScheduleScan("charInfo", 0.2, function()
		NS:ScanCharacterInfo()
		NS:Fire("DATA_UPDATED")
	end)
end

NS:RegisterEvent("PLAYER_UPDATE_RESTING", ScheduleCharInfo)
NS:RegisterEvent("UPDATE_EXHAUSTION", ScheduleCharInfo)
NS:RegisterEvent("PLAYER_MONEY", ScheduleCharInfo)
NS:RegisterEvent("PLAYER_XP_UPDATE", ScheduleCharInfo)
NS:RegisterEvent("ZONE_CHANGED_NEW_AREA", ScheduleCharInfo)
NS:RegisterEvent("PLAYER_GUILD_UPDATE", ScheduleCharInfo)
NS:RegisterEvent("HEARTHSTONE_BOUND", ScheduleCharInfo)
NS:RegisterEvent("CONFIRM_BINDER", ScheduleCharInfo)

NS:RegisterEvent("UPDATE_INVENTORY_DURABILITY", function()
	ScheduleScan("durability", 0.3, function()
		NS:ScanDurability(false)
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("PLAYER_LEVEL_UP", function()
	ScheduleScan("levelUp", 0.5, function()
		NS:ScanCharacterInfo()
		NS:ScanTalents()
		NS:ScanLegacyTalents()
		NS:ScanLegacyCooldowns()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function()
	ScheduleScan("equipment", 0.2, function()
		NS:ScanEquipment(true)
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("BAG_UPDATE_DELAYED", function()
	ScheduleScan("bags", 0.25, function()
		NS:ScanBags()
		NS:ScanItemCooldowns()
		if bankOpen then NS:ScanBank() end
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("BAG_UPDATE_COOLDOWN", function()
	ScheduleScan("itemCD", 0.5, function()
		if NS:ScanItemCooldowns() then
			NS:Fire("DATA_UPDATED")
		end
	end)
end)

NS:RegisterEvent("BANKFRAME_OPENED", function()
	bankOpen = true
	NS:ScanBank()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("BANKFRAME_CLOSED", function()
	bankOpen = false
end)

NS:RegisterEvent("PLAYERBANKSLOTS_CHANGED", function()
	if not bankOpen then return end
	ScheduleScan("bank", 0.25, function()
		if bankOpen then
			NS:ScanBank()
			NS:Fire("DATA_UPDATED")
		end
	end)
end)

NS:RegisterEvent("MAIL_SHOW", function()
	ScheduleScan("mail", 0.3, function()
		NS:ScanMail()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("MAIL_INBOX_UPDATE", function()
	ScheduleScan("mail", 0.25, function()
		NS:ScanMail()
		NS:Fire("DATA_UPDATED")
	end)
end)

-- Outgoing In-Transit Mail Tracking (records packages sent to your own alts immediately on MAIL_SEND_SUCCESS)
local pendingMailDraft = { attachments = {}, money = 0 }
local lastOutgoingAttempt = nil

local function CaptureSendMailDraft()
	local atts = {}
	if type(GetSendMailItem) == "function" then
		local maxSend = ATTACHMENTS_MAX_SEND or 16
		for i = 1, maxSend do
			local itemName, itemID, icon, count = GetSendMailItem(i)
			local link = (type(GetSendMailItemLink) == "function") and GetSendMailItemLink(i) or nil
			if itemName or link or itemID then
				local resolvedID = itemID or NS:GetItemIDFromLink(link)
				table.insert(atts, {
					id = resolvedID,
					name = itemName or (resolvedID and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(resolvedID)) or nil,
					link = link,
					icon = icon or (resolvedID and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(resolvedID)) or nil,
					count = (count and count > 0) and count or 1,
				})
			end
		end
	end
	local cod = (type(GetSendMailCOD) == "function" and GetSendMailCOD()) or 0
	local money = (cod == 0 and type(GetSendMailMoney) == "function" and GetSendMailMoney()) or 0
	return atts, money
end

local function UpdatePendingMailDraft()
	local atts, money = CaptureSendMailDraft()
	pendingMailDraft.attachments = atts
	pendingMailDraft.money = money
end

NS:RegisterEvent("SEND_MAIL_ITEM_CHANGED", UpdatePendingMailDraft)
NS:RegisterEvent("SEND_MAIL_MONEY_CHANGED", UpdatePendingMailDraft)

if type(hooksecurefunc) == "function" and type(SendMail) == "function" then
	hooksecurefunc("SendMail", function(recipient, subject)
		if type(recipient) ~= "string" or recipient == "" then return end
		local liveAtts, liveMoney = CaptureSendMailDraft()
		local atts = (#liveAtts > 0) and liveAtts or pendingMailDraft.attachments or {}
		local money = (liveMoney > 0) and liveMoney or pendingMailDraft.money or 0
		-- Clone attachments table so clearing pendingMailDraft doesn't mutate it
		local copiedAtts = {}
		for i = 1, #atts do
			local a = atts[i]
			copiedAtts[i] = { id = a.id, name = a.name, link = a.link, icon = a.icon, count = a.count }
		end
		lastOutgoingAttempt = {
			recipient = recipient,
			subject = subject,
			money = money,
			attachments = copiedAtts,
			timestamp = time(),
		}
	end)
end

local function FindSamePoolAltByName(senderChar, rawRecipient)
	if not senderChar or not AltTabDB or not AltTabDB.characters or type(rawRecipient) ~= "string" then return nil end
	local clean = rawRecipient:gsub("^%s+", ""):gsub("%s+$", "")
	if clean == "" then return nil end
	local lowerFull = clean:lower()
	local lowerStripped = clean:gsub("%s*%-[^%-]+$", ""):lower()

	local fallbackMatch = nil
	for _, c in pairs(AltTabDB.characters) do
		if c.guid ~= senderChar.guid and c.name and NS:AreSameMailPool(senderChar, c) then
			local cLower = c.name:lower()
			if cLower == lowerFull then
				return c
			elseif cLower == lowerStripped then
				fallbackMatch = c
			end
		end
	end
	return fallbackMatch
end

NS:RegisterEvent("MAIL_SEND_SUCCESS", function()
	local attempt = lastOutgoingAttempt
	lastOutgoingAttempt = nil
	pendingMailDraft = { attachments = {}, money = 0 }

	if not attempt or (time() - (attempt.timestamp or 0)) > 30 then return end
	local senderChar = EnsureChar()
	local targetChar = FindSamePoolAltByName(senderChar, attempt.recipient)
	if not targetChar then return end

	if (#attempt.attachments == 0) and ((attempt.money or 0) <= 0) and (not attempt.subject or attempt.subject == "") then
		return
	end

	targetChar.mails = targetChar.mails or {}
	table.insert(targetChar.mails, 1, {
		sender = (senderChar and senderChar.name) or "Alt",
		subject = (attempt.subject and attempt.subject ~= "" and attempt.subject) or "(In Transit)",
		money = attempt.money or 0,
		expiresAt = time() + (30 * 86400),
		wasReturned = false,
		inTransit = true,
		attachments = attempt.attachments,
	})
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("MAIL_FAILED", function()
	lastOutgoingAttempt = nil
end)

NS:RegisterEvent("MAIL_CLOSED", function()
	lastOutgoingAttempt = nil
	pendingMailDraft = { attachments = {}, money = 0 }
end)

-- Owned Auction House Tracking (C_AuctionHouse & Classic fallback)
local function ScheduleAuctionScan()
	ScheduleScan("auctions", 0.35, function()
		NS:ScanAuctions()
		NS:Fire("DATA_UPDATED")
	end)
end

NS:RegisterEvent("AUCTION_HOUSE_SHOW", function()
	C_Timer.After(0.45, function()
		if C_AuctionHouse and type(C_AuctionHouse.QueryOwnedAuctions) == "function" then
			pcall(C_AuctionHouse.QueryOwnedAuctions, {})
		else
			ScheduleAuctionScan()
		end
	end)
end)

NS:RegisterEvent("OWNED_AUCTIONS_UPDATED", ScheduleAuctionScan)
NS:RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED", function()
	C_Timer.After(0.5, function()
		if C_AuctionHouse and type(C_AuctionHouse.QueryOwnedAuctions) == "function" then
			pcall(C_AuctionHouse.QueryOwnedAuctions, {})
		end
		ScheduleAuctionScan()
	end)
end)
NS:RegisterEvent("AUCTION_CANCELED", ScheduleAuctionScan)
NS:RegisterEvent("AUCTION_OWNED_LIST_UPDATE", ScheduleAuctionScan)

NS:RegisterEvent("SKILL_LINES_CHANGED", function()
	ScheduleScan("professions", 0.35, function()
		NS:ScanProfessions()
		NS:ScanSkills()
		NS:ScanMilestones()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("QUEST_TURNED_IN", function()
	ScheduleScan("milestones", 0.5, function()
		NS:ScanQuests()
		NS:ScanMilestones()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("SPELLS_CHANGED", function()
	ScheduleScan("milestonesSpells", 0.6, function()
		NS:ScanMilestones()
		NS:ScanLegacyCooldowns()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("CURRENCY_DISPLAY_UPDATE", function()
	ScheduleScan("currencies", 0.3, function()
		NS:ScanCurrencies(true)
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("UPDATE_FACTION", function()
	ScheduleScan("reputations", 0.35, function()
		NS:ScanReputations()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("QUEST_LOG_UPDATE", function()
	ScheduleScan("quests", 0.5, function()
		NS:ScanQuests()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("UPDATE_INSTANCE_INFO", function()
	ScheduleScan("lockouts", 0.25, function()
		NS:ScanLockouts()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("TIME_PLAYED_MSG", function(_, totalPlayed)
	RestorePlayedChatMsg()
	local char = EnsureChar()
	if char and totalPlayed then
		char.played = totalPlayed
		NS:Fire("DATA_UPDATED")
	end
end)

local function ScheduleTalentScan()
	ScheduleScan("talents", 0.3, function()
		NS:ScanTalents()
		NS:ScanLegacyTalents()
		NS:ScanLegacyCooldowns()
		NS:Fire("DATA_UPDATED")
	end)
end

NS:RegisterEvent("CHARACTER_POINTS_CHANGED", ScheduleTalentScan)
NS:RegisterEvent("PLAYER_TALENT_UPDATE", ScheduleTalentScan)
NS:RegisterEvent("TRAIT_CONFIG_UPDATED", ScheduleTalentScan)
NS:RegisterEvent("TRAIT_TREE_CURRENCY_INFO_UPDATED", ScheduleTalentScan)
NS:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED", ScheduleTalentScan)

local function OnTradeSkillScan()
	ScheduleScan("tradeskill", 0.3, function()
		NS:ScanProfessions()
		NS:ScanProfessionCooldowns()
		NS:Fire("DATA_UPDATED")
	end)
end

NS:RegisterEvent("TRADE_SKILL_SHOW", OnTradeSkillScan)
NS:RegisterEvent("TRADE_SKILL_LIST_UPDATE", OnTradeSkillScan)
NS:RegisterEvent("TRADE_SKILL_ITEM_CRAFTED_RESULT", OnTradeSkillScan)

local function OnClassicCraftScan()
	ScheduleScan("classicCraft", 0.3, function()
		NS:ScanProfessions()
		NS:ScanClassicCraftWindow()
		NS:Fire("DATA_UPDATED")
	end)
end

NS:RegisterEvent("CRAFT_SHOW", OnClassicCraftScan)
NS:RegisterEvent("CRAFT_UPDATE", OnClassicCraftScan)

NS:RegisterEvent("NEW_RECIPE_LEARNED", function(_, recipeID)
	local char = EnsureChar()
	if not char or not recipeID then return end
	local rName
	if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
		local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
		if info and info.name then rName = info.name end
	end
	if not rName and C_Spell and C_Spell.GetSpellName then
		rName = C_Spell.GetSpellName(recipeID)
	end
	local norm = NormalizeRecipeName(rName)
	if norm then
		char.knownRecipes = char.knownRecipes or {}
		char.knownRecipes._any = char.knownRecipes._any or {}
		char.knownRecipes._any[norm] = true
	end
	OnTradeSkillScan()
end)
