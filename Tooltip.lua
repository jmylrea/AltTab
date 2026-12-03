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
	local bags, bank, keyring, equipped, mail = 0, 0, 0, 0, 0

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

	return bags, bank, keyring, equipped, mail, (bags + bank + keyring + equipped + mail)
end

local function ExtractRecipeInfo(targetID, data)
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

local function GetCharProfessionRank(char, profKey)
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

local function CharKnowsRecipe(char, recipeInfo, currentGUID)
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

local function AddItemCountsToTooltip(tooltip, data)
	if not AltTabDB or not AltTabDB.settings or not AltTabDB.settings.showTooltips then return end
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

	for _, char in ipairs(chars) do
		local bags, bank, keyring, equipped, mail, total = CountItemOnCharacter(char, targetID)
		if total > 0 then
			grandTotal = grandTotal + total
			local parts = {}
			if bags > 0 then table.insert(parts, "Bags: |cff00d99b" .. bags .. "|r") end
			if bank > 0 then table.insert(parts, "Bank: |cff00d99b" .. bank .. "|r") end
			if keyring > 0 then table.insert(parts, "Keyring: |cff00d99b" .. keyring .. "|r") end
			if equipped > 0 then table.insert(parts, "Equipped: |cff00d99b" .. equipped .. "|r") end
			if mail > 0 then table.insert(parts, "Mail: |cff00d99b" .. mail .. "|r") end
			table.insert(lines, {
				left = NS:ColorizeClass(char.name, char.classFile),
				right = string.format("|cffffb347%d|r |cff99a5b8(%s)|r", total, table.concat(parts, ", ")),
			})
		end
	end

	-- Recipe learning status across other alts (skip current character & already-known)
	local recipeInfo = ExtractRecipeInfo(targetID, data)
	local canLearnNow, canLearnLater = {}, {}
	local hasRecipeStatus = false

	if recipeInfo then
		local currentGUID = NS:GetCurrentGUID()
		for _, char in ipairs(chars) do
			if char.guid ~= currentGUID then
				local rank = GetCharProfessionRank(char, recipeInfo.profKey)
				if rank ~= nil and not CharKnowsRecipe(char, recipeInfo, currentGUID) then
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

	if #lines == 0 and not hasRecipeStatus then return end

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
