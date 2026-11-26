local _, NS = ...

local MAIN_BANK_BAG = -1
local MAIN_BANK_SLOTS = NUM_BANKGENERIC_SLOTS or 28
local EQUIP_SLOTS = 19

local bankOpen = false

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
			bids = {},
			quests = {},
			lockouts = {},
			spells = {},
		}
		AltTabDB.characters[guid] = char
	end

	char.guid = guid
	char.name = name
	char.realm = NS:GetNormalizedRealm()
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
		char.money = money
	end

	local zone = GetRealZoneText() or GetZoneText()
	if zone and zone ~= "" then char.zone = zone end
	char.subZone = GetSubZoneText() or char.subZone or ""
	char.guildName = guildName
	char.guildRank = guildRank
	char.lastSeen = time()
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
			temp[slot] = {
				id = itemID,
				link = link,
				ilvl = itemLevel or 0,
				quality = quality or 1,
				icon = icon,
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
end

local function ScanSingleContainer(bagID)
	local numSlots = (bagID == MAIN_BANK_BAG) and MAIN_BANK_SLOTS or (C_Container.GetContainerNumSlots(bagID) or 0)
	local freeSlots = C_Container.GetContainerNumFreeSlots(bagID) or 0
	if numSlots == 0 then return nil end

	local bagLink, bagIcon
	if bagID == 0 then
		bagIcon = "Interface\\Buttons\\Button-Backpack-Up"
	elseif bagID == MAIN_BANK_BAG then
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
			slots[slot] = {
				id = info.itemID,
				link = info.hyperlink or C_Container.GetContainerItemLink(bagID, slot),
				count = info.stackCount or 1,
				icon = info.iconFileID,
				quality = info.quality or 1,
			}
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
end

function NS:ScanBank()
	if not bankOpen then return end
	local char = EnsureChar()
	if not char then return end

	local bank = {}
	local totalSlots, totalFree = 0, 0

	local mainData = ScanSingleContainer(MAIN_BANK_BAG)
	if mainData then
		bank[MAIN_BANK_BAG] = mainData
		totalSlots = totalSlots + mainData.size
		totalFree = totalFree + mainData.free
	end

	for bagID = 6, 12 do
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

function NS:ScanProfessions()
	local char = EnsureChar()
	if not char then return end

	local profs = {}
	if type(GetProfessions) == "function" then
		local p1, p2, arch, fish, cook, firstAid = GetProfessions()
		local map = {
			{ key = "prof1", idx = p1 },
			{ key = "prof2", idx = p2 },
			{ key = "cooking", idx = cook },
			{ key = "firstAid", idx = firstAid },
			{ key = "fishing", idx = fish },
		}
		for _, entry in ipairs(map) do
			if entry.idx then
				local name, icon, rank, maxRank = GetProfessionInfo(entry.idx)
				if name then
					profs[entry.key] = { name = name, icon = icon, rank = rank or 0, maxRank = maxRank or 0 }
				end
			end
		end
	elseif type(GetNumSkillLines) == "function" then
		local num = GetNumSkillLines() or 0
		local inProf, inSec = false, false
		local pCount = 0
		for i = 1, num do
			local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
			if isHeader then
				inProf = (name == TRADE_SKILLS or name == "Professions")
				inSec = (name == SECONDARY_SKILLS or name == "Secondary Skills")
			elseif name and (inProf or inSec) then
				if inProf and pCount < 2 then
					pCount = pCount + 1
					profs["prof" .. pCount] = { name = name, rank = rank or 0, maxRank = maxRank or 0 }
				elseif inSec then
					local lower = name:lower()
					if lower:find("cook") then
						profs.cooking = { name = name, rank = rank or 0, maxRank = maxRank or 0 }
					elseif lower:find("first") then
						profs.firstAid = { name = name, rank = rank or 0, maxRank = maxRank or 0 }
					elseif lower:find("fish") then
						profs.fishing = { name = name, rank = rank or 0, maxRank = maxRank or 0 }
					end
				end
			end
		end
	end
	char.professions = profs
end

function NS:ScanReputations()
	local char = EnsureChar()
	if not char then return end

	local reps = {}
	if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
		local num = C_Reputation.GetNumFactions() or 0
		local currentHeader = OTHER or "Other"
		for i = 1, num do
			local info = C_Reputation.GetFactionDataByIndex(i)
			if info and info.name then
				if info.isHeader and not info.isChild then
					currentHeader = info.name
				elseif not info.isHeader then
					reps[info.name] = {
						name = info.name,
						factionID = info.factionID,
						header = currentHeader,
						standing = info.reaction or 4,
						current = (info.currentStanding or 0) - (info.currentReactionThreshold or 0),
						max = math.max(1, (info.nextReactionThreshold or 1) - (info.currentReactionThreshold or 0)),
					}
				end
			end
		end
	elseif type(GetNumFactions) == "function" then
		local num = GetNumFactions() or 0
		local currentHeader = OTHER or "Other"
		for i = 1, num do
			local name, _, standingID, barMin, barMax, barValue, _, _, isHeader, _, _, _, _, factionID = GetFactionInfo(i)
			if name then
				if isHeader then
					currentHeader = name
				else
					reps[name] = {
						name = name,
						factionID = factionID,
						header = currentHeader,
						standing = standingID or 4,
						current = (barValue or 0) - (barMin or 0),
						max = math.max(1, (barMax or 1) - (barMin or 0)),
					}
				end
			end
		end
	end

	if next(reps) then
		char.reputations = reps
	end
end

function NS:ScanMail()
	local char = EnsureChar()
	if not char then return end

	local mails = {}
	local num = GetInboxNumItems() or 0
	for i = 1, num do
		local _, _, sender, subject, money, _, daysLeft, hasItem, _, wasReturned = GetInboxHeaderInfo(i)
		local expiresAt = time() + math.floor((daysLeft or 0) * 86400)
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
	char.mailLastChecked = time()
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

function NS:ScanProfessionCooldowns()
	local char = EnsureChar()
	if not char then return end
	char.cooldowns = char.cooldowns or {}

	local now = time()

	-- Modern C_TradeSkillUI API (10.0-12.x / Forever engine)
	if C_TradeSkillUI and C_TradeSkillUI.IsTradeSkillReady and C_TradeSkillUI.IsTradeSkillReady() and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeCooldown then
		local baseInfo = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
		local profName = (baseInfo and baseInfo.professionName) or "Profession"
		local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs()
		if recipeIDs then
			for _, recipeID in ipairs(recipeIDs) do
				local info = C_TradeSkillUI.GetRecipeInfo and C_TradeSkillUI.GetRecipeInfo(recipeID)
				if info and info.learned and info.name then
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
		end
	-- Classic fallback
	elseif type(GetNumTradeSkills) == "function" and type(GetTradeSkillCooldown) == "function" then
		local profName = (type(GetTradeSkillLine) == "function" and GetTradeSkillLine()) or "Profession"
		local num = GetNumTradeSkills() or 0
		for i = 1, num do
			local name, skillType = GetTradeSkillInfo(i)
			if name and skillType ~= "header" then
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
	end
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
		char.talents = {
			trees = trees,
			unspent = math.max(classicUnspent, traitsUnspent),
			lastUpdated = time(),
		}
	end
end

function NS:ScanLegacyTalents()
	local char = EnsureChar()
	if not char then return end

	local nodes = {}
	local totalSpent = 0
	local totalUnspent = 0
	local seenCurrencies = {}
	local source = nil

	-- 1. Try C_Traits generic configs (used by modern 12.x engine custom/legacy trees)
	if C_Traits and C_Traits.GetConfigsByType and Enum and Enum.TraitConfigType and Enum.TraitConfigType.Generic then
		local ok, configs = pcall(C_Traits.GetConfigsByType, Enum.TraitConfigType.Generic)
		if ok and configs then
			for _, configID in ipairs(configs) do
				local cfgInfo = C_Traits.GetConfigInfo and C_Traits.GetConfigInfo(configID)
				if cfgInfo and cfgInfo.treeIDs then
					for _, treeID in ipairs(cfgInfo.treeIDs) do
						local treeNodes = C_Traits.GetTreeNodes and C_Traits.GetTreeNodes(treeID)
						if treeNodes and #treeNodes > 0 then
							source = "C_Traits"
							if C_Traits.GetTreeCurrencyInfo then
								local okCur, curList = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, true)
								if okCur and curList then
									for _, cur in ipairs(curList) do
										local cid = cur.traitCurrencyID or treeID
										if not seenCurrencies[cid] then
											seenCurrencies[cid] = true
											-- Use maxQuantity - spent if available, else quantity (some trees report total earned in quantity)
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
									local entryID = (nodeInfo.activeEntry and nodeInfo.activeEntry.entryID) or (nodeInfo.entryIDs and nodeInfo.entryIDs[1])
									local entryInfo = entryID and C_Traits.GetEntryInfo and C_Traits.GetEntryInfo(configID, entryID)
									local defInfo = entryInfo and entryInfo.definitionID and C_Traits.GetDefinitionInfo and C_Traits.GetDefinitionInfo(entryInfo.definitionID)
									local spellID = defInfo and defInfo.spellID
									local rank = nodeInfo.currentRank or nodeInfo.ranksPurchased or 0
									local maxRank = nodeInfo.maxRanks or 1
									local name = (defInfo and defInfo.overrideName) or (spellID and C_Spell and C_Spell.GetSpellName(spellID))
									local icon = (defInfo and defInfo.overrideIcon) or (spellID and C_Spell and C_Spell.GetSpellTexture(spellID))
									local desc
									if entryID and C_Traits.GetTraitDescription then
										local okDesc, traitDesc = pcall(C_Traits.GetTraitDescription, entryID, math.max(1, rank))
										if okDesc and traitDesc and traitDesc ~= "" then
											desc = traitDesc
										end
									end
									if not desc or desc == "" then
										desc = (defInfo and defInfo.overrideDescription) or (spellID and C_Spell and C_Spell.GetSpellDescription(spellID))
									end
									if name and name ~= "" then
										totalSpent = totalSpent + rank
										table.insert(nodes, {
											id = nodeID,
											entryID = entryID,
											name = name,
											icon = icon,
											desc = desc or "",
											spellID = spellID,
											rank = rank,
											maxRank = maxRank,
											posX = nodeInfo.posX or 0,
											posY = nodeInfo.posY or 0,
											treeName = cfgInfo.name or "Legacy",
										})
									end
								end
							end
						end
					end
				end
			end
		end
	end

	-- 2. Sort legacy talents: active/invested first, then by vertical/horizontal position or name
	if #nodes > 0 then
		table.sort(nodes, function(a, b)
			if (a.rank > 0) ~= (b.rank > 0) then return a.rank > 0 end
			if a.posY ~= b.posY then return a.posY < b.posY end
			if a.posX ~= b.posX then return a.posX < b.posX end
			return (a.name or "") < (b.name or "")
		end)
		char.legacyTalents = {
			nodes = nodes,
			totalSpent = totalSpent,
			unspent = totalUnspent,
			source = source,
			lastUpdated = time(),
		}
	end
end

local PROFESSION_COOLDOWN_ITEMS = {
	[15846] = { name = "Salt Shaker",    profession = "Leatherworking" },
	[17716] = { name = "Snowmaster 9000", profession = "Engineering" },
}

function NS:ScanItemCooldowns()
	local char = EnsureChar()
	if not char then return end
	char.cooldowns = char.cooldowns or {}

	local now = time()
	local uptime = GetTime()

	for bagID = 0, 5 do
		local numSlots = C_Container.GetContainerNumSlots(bagID) or 0
		for slot = 1, numSlots do
			local info = C_Container.GetContainerItemInfo(bagID, slot)
			local meta = info and info.itemID and PROFESSION_COOLDOWN_ITEMS[info.itemID]
			if meta then
				local startTime, duration, enable = C_Container.GetContainerItemCooldown(bagID, slot)
				local remaining = 0
				if enable == 1 and startTime and startTime > 0 and duration and duration > 60 then
					remaining = (startTime + duration) - uptime
				end
				if remaining > 0 then
					char.cooldowns[meta.name] = {
						name = meta.name,
						profession = meta.profession,
						itemID = info.itemID,
						expiresAt = now + math.floor(remaining),
					}
				elseif char.cooldowns[meta.name] then
					char.cooldowns[meta.name].expiresAt = now
				end
			end
		end
	end
end

function NS:ScanAll()
	NS:ScanCharacterInfo()
	NS:ScanEquipment(false)
	NS:ScanBags()
	NS:ScanProfessions()
	NS:ScanReputations()
	NS:ScanQuests()
	NS:ScanLockouts()
	NS:ScanTalents()
	NS:ScanLegacyTalents()
	NS:ScanItemCooldowns()
	NS:Fire("DATA_UPDATED")
end

-- Event hooks
NS:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	C_Timer.After(1, function() NS:ScanAll() end)
	C_Timer.After(5, function()
		NS:ScanEquipment(false)
		NS:ScanBags()
		NS:Fire("DATA_UPDATED")
	end)
end)

-- On PLAYER_LOGOUT, WoW can return 0/nil for GetMoney() and GetXPExhaustion(),
-- so only stamp lastSeen here without overwriting gold, rested XP, or bags!
NS:RegisterEvent("PLAYER_LOGOUT", function()
	local char = EnsureChar()
	if char then
		char.lastSeen = time()
	end
end)

NS:RegisterEvent("PLAYER_UPDATE_RESTING", function()
	NS:ScanCharacterInfo()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("UPDATE_EXHAUSTION", function()
	NS:ScanCharacterInfo()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("PLAYER_MONEY", function()
	NS:ScanCharacterInfo()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("PLAYER_XP_UPDATE", function()
	NS:ScanCharacterInfo()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("PLAYER_LEVEL_UP", function()
	C_Timer.After(0.5, function()
		NS:ScanCharacterInfo()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
	NS:ScanCharacterInfo()
end)

NS:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function()
	NS:ScanEquipment(true)
	NS:Fire("DATA_UPDATED")
end)

local bagScanPending = false
NS:RegisterEvent("BAG_UPDATE_DELAYED", function()
	if bagScanPending then return end
	bagScanPending = true
	C_Timer.After(0.25, function()
		bagScanPending = false
		NS:ScanBags()
		NS:ScanItemCooldowns()
		if bankOpen then NS:ScanBank() end
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("BAG_UPDATE_COOLDOWN", function()
	NS:ScanItemCooldowns()
	NS:Fire("DATA_UPDATED")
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
	if bankOpen then
		NS:ScanBank()
		NS:Fire("DATA_UPDATED")
	end
end)

NS:RegisterEvent("MAIL_SHOW", function()
	C_Timer.After(0.3, function()
		NS:ScanMail()
		NS:Fire("DATA_UPDATED")
	end)
end)

NS:RegisterEvent("MAIL_INBOX_UPDATE", function()
	NS:ScanMail()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("UPDATE_FACTION", function()
	NS:ScanReputations()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("QUEST_LOG_UPDATE", function()
	NS:ScanQuests()
end)

NS:RegisterEvent("UPDATE_INSTANCE_INFO", function()
	NS:ScanLockouts()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("TIME_PLAYED_MSG", function(_, totalPlayed)
	local char = EnsureChar()
	if char and totalPlayed then
		char.played = totalPlayed
		NS:Fire("DATA_UPDATED")
	end
end)

NS:RegisterEvent("CHARACTER_POINTS_CHANGED", function()
	NS:ScanTalents()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("PLAYER_TALENT_UPDATE", function()
	NS:ScanTalents()
	NS:ScanLegacyTalents()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("TRAIT_CONFIG_UPDATED", function()
	NS:ScanTalents()
	NS:ScanLegacyTalents()
	NS:Fire("DATA_UPDATED")
end)

NS:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED", function()
	NS:ScanTalents()
	NS:Fire("DATA_UPDATED")
end)

local function OnTradeSkillScan()
	C_Timer.After(0.3, function()
		NS:ScanProfessionCooldowns()
		NS:Fire("DATA_UPDATED")
	end)
end

NS:RegisterEvent("TRADE_SKILL_SHOW", OnTradeSkillScan)
NS:RegisterEvent("TRADE_SKILL_LIST_UPDATE", OnTradeSkillScan)
NS:RegisterEvent("TRADE_SKILL_ITEM_CRAFTED_RESULT", OnTradeSkillScan)
