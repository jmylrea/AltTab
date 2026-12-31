local _, NS = ...

local KNOWN_PROFESSIONS = {
	["alchemy"] = true,
	["blacksmithing"] = true,
	["cooking"] = true,
	["enchanting"] = true,
	["engineering"] = true,
	["first aid"] = true,
	["fishing"] = true,
	["herbalism"] = true,
	["inscription"] = true,
	["jewelcrafting"] = true,
	["leatherworking"] = true,
	["mining"] = true,
	["skinning"] = true,
	["tailoring"] = true,
}

local function StripColors(text)
	if type(text) ~= "string" then return "" end
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function NormalizeRecipeName(name)
	if type(name) ~= "string" then return nil end
	local clean = StripColors(name)
	-- Strip recipe item prefix ("Recipe: ", "Pattern: ", "Plans: ", "Schematic: ", "Formula: ", "Manual: ", etc.)
	local afterColon = clean:match("^[^:]+:%s*(.+)$")
	if afterColon and afterColon ~= "" then
		clean = afterColon
	end
	clean = clean:gsub("^%s+", ""):gsub("%s+$", ""):lower()
	if clean == "" then return nil end
	return clean
end

local function CountItemOnCharacter(char, targetID)
	local bags, bank, keyring, equipped, mail, auctions = 0, 0, 0, 0, 0, 0

	if char.bags then
		for _, bag in pairs(char.bags) do
			if bag.slots then
				for _, item in pairs(bag.slots) do
					if item.id == targetID then
						bags = bags + (item.count or 1)
					end
				end
			end
		end
	end

	if char.bank then
		for _, bag in pairs(char.bank) do
			if bag.slots then
				for _, item in pairs(bag.slots) do
					if item.id == targetID then
						bank = bank + (item.count or 1)
					end
				end
			end
		end
	end

	if char.keyring and char.keyring.slots then
		for _, item in pairs(char.keyring.slots) do
			if item.id == targetID then
				keyring = keyring + (item.count or 1)
			end
		end
	end

	if char.equipment then
		for _, item in pairs(char.equipment) do
			if item.id == targetID then
				equipped = equipped + 1
			end
		end
	end

	if char.mails then
		for _, m in ipairs(char.mails) do
			if m.attachments then
				for _, att in ipairs(m.attachments) do
					if att.id == targetID then
						mail = mail + (att.count or 1)
					end
				end
			end
		end
	end

	if char.auctions then
		for _, auc in ipairs(char.auctions) do
			if auc.id == targetID then
				auctions = auctions + (auc.count or 1)
			end
		end
	end

	return bags, bank, keyring, equipped, mail, auctions, (bags + bank + keyring + equipped + mail + auctions)
end

function NS:ExtractRecipeInfo(targetID, data)
	local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(targetID)
	local recipeClass = (Enum and Enum.ItemClass and Enum.ItemClass.Recipe) or 9
	if classID ~= recipeClass then return nil end

	local reqProf, reqSkill
	local tooltipAlreadyKnown = false
	local itemName = C_Item.GetItemNameByID and C_Item.GetItemNameByID(targetID)
	local knownText = (ITEM_SPELL_KNOWN or "Already known"):lower()

	if data and data.lines then
		for i, line in ipairs(data.lines) do
			local text = StripColors(line.leftText or "")
			if i == 1 and (not itemName or itemName == "") and text ~= "" then
				itemName = text
			end
			if text ~= "" then
				if text:lower() == knownText then
					tooltipAlreadyKnown = true
				end
				if not reqProf then
					-- Match "Requires Leatherworking (225)"
					local prof, skill = text:match("^Requires%s+(.-)%s*%((%d+)%)")
					if prof and KNOWN_PROFESSIONS[prof:lower()] then
						reqProf = prof
						reqSkill = tonumber(skill) or 1
					else
						-- Match "Requires Cooking" (no numeric skill)
						local profOnly = text:match("^Requires%s+([%a%s]+)$")
						if profOnly then
							profOnly = profOnly:gsub("^%s+", ""):gsub("%s+$", "")
							if KNOWN_PROFESSIONS[profOnly:lower()] then
								reqProf = profOnly
								reqSkill = 1
							end
						end
					end
				end
			end
		end
	end

	if not reqProf then return nil end

	return {
		profession = reqProf,
		profKey = reqProf:lower(),
		reqSkill = reqSkill or 1,
		normName = NormalizeRecipeName(itemName),
		tooltipAlreadyKnown = tooltipAlreadyKnown,
	}
end

function NS:GetCharProfessionRank(char, profKey)
	if not char or not char.professions then return nil end
	for _, prof in pairs(char.professions) do
		if prof and prof.name then
			local pLower = prof.name:lower()
			if pLower == profKey or pLower:find(profKey, 1, true) then
				return prof.rank or 0
			end
		end
	end
	return nil
end

function NS:CharKnowsRecipe(char, recipeInfo, currentGUID)
	if char.guid == currentGUID and recipeInfo.tooltipAlreadyKnown then
		return true
	end
	if not recipeInfo.normName or not char.knownRecipes then
		return false
	end
	local profSet = char.knownRecipes[recipeInfo.profKey]
	if profSet and profSet[recipeInfo.normName] then
		return true
	end
	local anySet = char.knownRecipes._any
	if anySet and anySet[recipeInfo.normName] then
		return true
	end
	return false
end

local function SortByRankDesc(a, b)
	if a.rank ~= b.rank then return a.rank > b.rank end
	return (a.char.name or "") < (b.char.name or "")
end

local PROF_SLOT_ORDER = { "prof1", "prof2", "firstAid", "cooking" }

function NS:CollectMaterialSkillUpUsers(chars, targetID, orangeYellowOnly)
	local results = {}
	if not targetID or (NS.VENDOR_CRAFTING_REAGENTS and NS.VENDOR_CRAFTING_REAGENTS[targetID]) then
		return results
	end

	local boltInfo = NS.RAW_CLOTH_TO_BOLT and NS.RAW_CLOTH_TO_BOLT[targetID]

	for _, char in ipairs(chars) do
		if char.professions and char.skillUpRecipes then
			for _, slotKey in ipairs(PROF_SLOT_ORDER) do
				local prof = char.professions[slotKey]
				local rank = prof and prof.rank or 0
				local maxRank = prof and prof.maxRank or 75
				if prof and prof.name and rank > 0 and rank < 300 then
					local profKey = prof.name:lower()
					local recData = char.skillUpRecipes[profKey]
					local list = recData and recData.list
					if list and #list > 0 then
						-- Only match Green recipes if the character has no Orange/Yellow recipes left in this profession
						local maxAllowedDiff = orangeYellowOnly and 2 or (((list[1].diff or 3) <= 2) and 2 or 3)
						local bestRec, bestQty
						local matchCount = 0

						for i = 1, #list do
							local rec = list[i]
							local diff = rec.diff or 3
							if diff <= maxAllowedDiff and rec.reagents then
								local matchedQty
								for rIdx = 1, #rec.reagents do
									local rg = rec.reagents[rIdx]
									if rg.id == targetID then
										matchedQty = rg.count or 1
										break
									elseif boltInfo and rg.id == boltInfo.boltID then
										matchedQty = (rg.count or 1) * boltInfo.mult
										break
									end
								end
								if matchedQty then
									matchCount = matchCount + 1
									if not bestRec then
										bestRec = rec
										bestQty = matchedQty
									end
								end
							end
						end

						if bestRec then
							table.insert(results, {
								char = char,
								profName = prof.name,
								rank = rank,
								maxRank = maxRank,
								isCapped = (maxRank < 300 and rank >= maxRank),
								recipeName = bestRec.name or "Recipe",
								diff = bestRec.diff or 2,
								qtyNeeded = bestQty or 1,
								extraCount = math.max(0, matchCount - 1),
							})
						end
					end
				end
			end
		end
	end

	table.sort(results, function(a, b)
		if a.isCapped ~= b.isCapped then return not a.isCapped end
		if a.diff ~= b.diff then return a.diff < b.diff end
		if a.rank ~= b.rank then return a.rank > b.rank end
		return (a.char.name or "") < (b.char.name or "")
	end)

	return results
end

local function AddItemCountsToTooltip(tooltip, data)
	if not AltTabDB or not AltTabDB.settings then return end
	local showCounts = AltTabDB.settings.showTooltips ~= false
	local showSkillUps = AltTabDB.settings.showSkillUpTooltips ~= false
	if not showCounts and not showSkillUps then return end
	if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
	if not data or not data.id then return end

	local targetID = data.id
	local allChars = NS:GetSortedCharacters("name", true, true)
	local chars = {}
	for _, char in ipairs(allChars) do
		if NS:IsSameFactionAndRuleset(char) then
			table.insert(chars, char)
		end
	end
	local lines = {}
	local grandTotal = 0

	if showCounts then
		for _, char in ipairs(chars) do
			local bags, bank, keyring, equipped, mail, auctions, total = CountItemOnCharacter(char, targetID)
			if total > 0 then
				grandTotal = grandTotal + total
				local parts = {}
				if bags > 0 then table.insert(parts, "Bags: |cff00d99b" .. bags .. "|r") end
				if bank > 0 then table.insert(parts, "Bank: |cff00d99b" .. bank .. "|r") end
				if keyring > 0 then table.insert(parts, "Keyring: |cff00d99b" .. keyring .. "|r") end
				if equipped > 0 then table.insert(parts, "Equipped: |cff00d99b" .. equipped .. "|r") end
				if mail > 0 then table.insert(parts, "Mail: |cff00d99b" .. mail .. "|r") end
				if auctions > 0 then table.insert(parts, "AH: |cff00d99b" .. auctions .. "|r") end
				table.insert(lines, {
					left = NS:ColorizeClass(char.name, char.classFile),
					right = string.format("|cffffb347%d|r |cff99a5b8(%s)|r", total, table.concat(parts, ", ")),
				})
			end
		end
	end

	-- Recipe learning status across other alts (skip current character & already-known)
	local recipeInfo = NS:ExtractRecipeInfo(targetID, data)
	local canLearnNow, canLearnLater = {}, {}
	local hasRecipeStatus = false

	if showCounts and recipeInfo then
		local currentGUID = NS:GetCurrentGUID()
		for _, char in ipairs(chars) do
			if char.guid ~= currentGUID then
				local rank = NS:GetCharProfessionRank(char, recipeInfo.profKey)
				if rank ~= nil and not NS:CharKnowsRecipe(char, recipeInfo, currentGUID) then
					if rank >= recipeInfo.reqSkill then
						table.insert(canLearnNow, { char = char, rank = rank })
					else
						table.insert(canLearnLater, { char = char, rank = rank })
					end
				end
			end
		end
		table.sort(canLearnNow, SortByRankDesc)
		table.sort(canLearnLater, SortByRankDesc)
		hasRecipeStatus = (#canLearnNow > 0 or #canLearnLater > 0)
	end

	-- Reverse material lookup: which characters can gain profession skill-ups using this material
	local skillUpUsers = (showSkillUps and not recipeInfo) and NS:CollectMaterialSkillUpUsers(chars, targetID, false) or {}

	if #lines == 0 and not hasRecipeStatus and #skillUpUsers == 0 then return end

	local accentHex = (NS.Theme and NS.Theme.ACCENT_HEX) or "ffd100"

	if #lines > 0 then
		tooltip:AddLine(" ")
		for _, entry in ipairs(lines) do
			tooltip:AddDoubleLine(entry.left, entry.right)
		end
		if #lines > 1 then
			tooltip:AddDoubleLine(string.format("|cff%sTotal Owned|r", accentHex), "|cffffffff" .. grandTotal .. "|r")
		end
	end

	if #skillUpUsers > 0 then
		tooltip:AddLine(" ")
		tooltip:AddLine(string.format("|cff%sSkill-Up Material For|r", accentHex))
		for _, u in ipairs(skillUpUsers) do
			local capWarn = u.isCapped and " |cffeb4f4f[Capped]|r" or ""
			local left = string.format("  %s |cff8892a4(%s %d/%d)|r%s", NS:ColorizeClass(u.char.name, u.char.classFile), u.profName, u.rank, u.maxRank, capWarn)
			local dHex = (NS.RECIPE_DIFF_HEX and NS.RECIPE_DIFF_HEX[u.diff]) or "ffd200"
			local extra = (u.extraCount > 0) and string.format(" |cff666d7a+%d|r", u.extraCount) or ""
			local right = string.format("|cff%s%s (%dx)|r%s", dHex, u.recipeName, u.qtyNeeded, extra)
			tooltip:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
		end
	end

	if hasRecipeStatus then
		tooltip:AddLine(" ")
		local reqLabel = (recipeInfo.reqSkill > 1)
			and string.format("%s %d", recipeInfo.profession, recipeInfo.reqSkill)
			or recipeInfo.profession
		tooltip:AddLine(string.format("|cff%sRecipe Status|r |cff8892a4(%s)|r", accentHex, reqLabel))

		if #canLearnNow > 0 then
			tooltip:AddLine("|cff00d99bCan Learn Now:|r")
			for _, e in ipairs(canLearnNow) do
				tooltip:AddDoubleLine(
					"  " .. NS:ColorizeClass(e.char.name, e.char.classFile),
					string.format("|cff00d99b(%d)|r", e.rank)
				)
			end
		end

		if #canLearnLater > 0 then
			tooltip:AddLine("|cffffb347Can Learn Later:|r")
			for _, e in ipairs(canLearnLater) do
				tooltip:AddDoubleLine(
					"  " .. NS:ColorizeClass(e.char.name, e.char.classFile),
					string.format("|cffffb347(%d/%d)|r", e.rank, recipeInfo.reqSkill)
				)
			end
		end
	end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, AddItemCountsToTooltip)
end
