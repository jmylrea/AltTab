local _, NS = ...
local Theme = NS.Theme

local Page = {}
local searchMode = "items" -- "items" or "recipes"
local currentQuery = ""
local minRarity = 0
local craftableOnly = false
local selectedProfKey = "all"

local PROF_ICONS = {
	["alchemy"]        = "Interface\\Icons\\Trade_Alchemy",
	["blacksmithing"]  = "Interface\\Icons\\Trade_BlackSmithing",
	["enchanting"]     = "Interface\\Icons\\Trade_Engraving",
	["engineering"]    = "Interface\\Icons\\Trade_Engineering",
	["leatherworking"] = "Interface\\Icons\\Trade_LeatherWorking",
	["tailoring"]      = "Interface\\Icons\\Trade_Tailoring",
	["cooking"]        = "Interface\\Icons\\INV_Misc_Food_15",
	["first aid"]      = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
}

local function TitleCase(str)
	if type(str) ~= "string" or str == "" then return "" end
	return (str:gsub("(%a)([%w']*)", function(first, rest)
		return first:upper() .. rest
	end))
end

local function FindCharProfRank(char, profKey)
	if not char or not char.professions or not profKey then return nil, nil end
	for _, p in pairs(char.professions) do
		if p and p.name and p.name:lower() == profKey then
			return p.rank or 0, p.maxRank or 300, p.name
		end
	end
	return nil, nil, nil
end

local function CollectItemMatches(query, rarityFilter)
	local results = {}
	local q = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if q == "" and rarityFilter == 0 then return results end

	local chars = NS:GetSortedCharacters("name", true)

	local function TestItem(char, item, location)
		if not item or (not item.link and not item.id) then return end
		local name, link, quality, ilvl = C_Item.GetItemInfo(item.link or item.id)
		name = name or NS:GetCachedItemName(item.id, item.link, item.name)
		quality = quality or NS:GetCachedItemQuality(item.id, item.link, item.quality)
		if rarityFilter > 0 and quality < rarityFilter then return end
		if q ~= "" and not name:lower():find(q, 1, true) then return end

		table.insert(results, {
			char = char,
			id = item.id,
			link = link or item.link,
			name = name,
			quality = quality,
			ilvl = ilvl or item.ilvl or 0,
			count = item.count or 1,
			icon = item.icon or C_Item.GetItemIconByID(item.id or item.link) or select(5, C_Item.GetItemInfoInstant(item.id or item.link)),
			location = location,
		})
	end

	for _, char in ipairs(chars) do
		if char.bags then
			for _, bag in pairs(char.bags) do
				if bag.slots then
					for _, item in pairs(bag.slots) do TestItem(char, item, "Bags") end
				end
			end
		end
		if char.bank then
			for _, bag in pairs(char.bank) do
				if bag.slots then
					for _, item in pairs(bag.slots) do TestItem(char, item, "Bank") end
				end
			end
		end
		if char.keyring and char.keyring.slots then
			for _, item in pairs(char.keyring.slots) do TestItem(char, item, "Keyring") end
		end
		if char.equipment then
			for _, item in pairs(char.equipment) do TestItem(char, item, "Equipped") end
		end
		if char.mails then
			for _, m in ipairs(char.mails) do
				if m.attachments then
					for _, att in ipairs(m.attachments) do TestItem(char, att, "Mail") end
				end
			end
		end
		if char.auctions then
			for _, auc in ipairs(char.auctions) do
				TestItem(char, auc, "Auction")
			end
		end
	end

	table.sort(results, function(a, b)
		if a.quality ~= b.quality then return a.quality > b.quality end
		return (a.name or "") < (b.name or "")
	end)
	return results
end

local function CollectAvailableProfessions(chars)
	local profMap = {}
	local list = {}
	for _, char in ipairs(chars) do
		if char.knownRecipes then
			for profKey, set in pairs(char.knownRecipes) do
				if profKey ~= "_any" and type(set) == "table" and next(set) ~= nil then
					if not profMap[profKey] then
						local _, _, displayName = FindCharProfRank(char, profKey)
						profMap[profKey] = displayName or TitleCase(profKey)
						table.insert(list, { key = profKey, label = profMap[profKey] })
					end
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.label < b.label end)
	return list
end

local function CollectRecipeMatches(query, profFilter, onlyCraftable)
	local results = {}
	local q = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local chars = NS:GetSortedCharacters("name", true)
	local catRecipes = (AltTabDB and AltTabDB.catalog and AltTabDB.catalog.recipes) or {}

	-- Build quick fallback lookup from char.skillUpRecipes for characters not yet rescanned into cat.recipes
	local skillUpLookup = {}
	for _, char in ipairs(chars) do
		if char.skillUpRecipes then
			for profKey, recData in pairs(char.skillUpRecipes) do
				if type(recData) == "table" and type(recData.list) == "table" then
					for _, rec in ipairs(recData.list) do
						if rec.name then
							local rk = profKey .. ":" .. rec.name:lower():gsub("^%s+", ""):gsub("%s+$", "")
							if not skillUpLookup[rk] then
								skillUpLookup[rk] = {
									name = rec.name,
									prof = recData.profession or TitleCase(profKey),
									id = rec.id,
									reagents = rec.reagents,
								}
							end
						end
					end
				end
			end
		end
	end

	-- Group matching recipes across all alts in scope
	local grouped = {}
	local groupList = {}

	for _, char in ipairs(chars) do
		if char.knownRecipes then
			for profKey, recipeSet in pairs(char.knownRecipes) do
				if profKey ~= "_any" and type(recipeSet) == "table" and (profFilter == "all" or profKey == profFilter) then
					local rank, maxRank, profDisplay = FindCharProfRank(char, profKey)
					for normName, isKnown in pairs(recipeSet) do
						if isKnown then
							local rKey = profKey .. ":" .. normName
							local entry = grouped[rKey]
							if not entry then
								local catRec = catRecipes[rKey]
								local suRec = skillUpLookup[rKey]
								local displayName = (catRec and catRec.name) or (suRec and suRec.name) or TitleCase(normName)
								local profLabel = (catRec and catRec.prof) or (suRec and suRec.prof) or profDisplay or TitleCase(profKey)
								local reagents = (catRec and catRec.reagents) or (suRec and suRec.reagents) or nil
								local outputID = catRec and catRec.outputID or nil
								local tag = catRec and catRec.tag or nil
								local icon = (catRec and catRec.icon)
									or (outputID and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(outputID))
									or PROF_ICONS[profKey]
									or "Interface\\Icons\\INV_Scroll_03"

								-- Match query against recipe name, profession, bag-slot tag, or reagent names
								local matched = (q == "")
								if not matched then
									if displayName:lower():find(q, 1, true) then
										matched = true
									elseif profLabel:lower():find(q, 1, true) then
										matched = true
									elseif tag and tag:lower():find(q, 1, true) then
										matched = true
									elseif reagents then
										for i = 1, #reagents do
											local rn = reagents[i].name
											if rn and rn:lower():find(q, 1, true) then
												matched = true
												break
											end
										end
									end
								end

								if matched then
									entry = {
										key = rKey,
										name = displayName,
										profKey = profKey,
										prof = profLabel,
										icon = icon,
										outputID = outputID,
										tag = tag,
										reagents = reagents,
										crafters = {},
									}
									grouped[rKey] = entry
									table.insert(groupList, entry)
								else
									grouped[rKey] = false
								end
							end

							if entry then
								table.insert(entry.crafters, {
									char = char,
									rank = rank,
									maxRank = maxRank,
								})
							end
						end
					end
				end
			end
		end
	end

	-- Compute combined account craftable counts for each matched recipe
	local poolCache = {}
	local function GetPool(char)
		local k = (char.faction or "") .. "|" .. tostring(char.ruleset or "")
		if not poolCache[k] then
			poolCache[k] = NS:GetSameMailPoolChars(char)
		end
		return poolCache[k]
	end

	for _, entry in ipairs(groupList) do
		table.sort(entry.crafters, function(a, b)
			if (a.rank or 0) ~= (b.rank or 0) then return (a.rank or 0) > (b.rank or 0) end
			return (a.char.name or "") < (b.char.name or "")
		end)

		local primary = entry.crafters[1]
		local totalCraftable, hereCrafts, altCrafts = nil, nil, nil
		if entry.reagents and #entry.reagents > 0 and primary then
			local poolChars = GetPool(primary.char)
			hereCrafts, altCrafts = NS:ComputeRecipeCraftSupply(primary.char, entry.reagents, poolChars)
			if hereCrafts ~= nil then
				totalCraftable = hereCrafts + (altCrafts or 0)
			end
			entry.poolChars = poolChars
		end

		entry.hereCrafts = hereCrafts
		entry.altCrafts = altCrafts
		entry.totalCraftable = totalCraftable

		if not onlyCraftable or (totalCraftable and totalCraftable > 0) then
			table.insert(results, entry)
		end
	end

	table.sort(results, function(a, b)
		local ac = a.totalCraftable or -1
		local bc = b.totalCraftable or -1
		if (ac > 0) ~= (bc > 0) then return ac > 0 end
		if ac ~= bc then return ac > bc end
		if a.prof ~= b.prof then return a.prof < b.prof end
		return (a.name or "") < (b.name or "")
	end)

	return results
end

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	-- Mode Toggle: Items | Recipes
	f.modeItemsBtn = NS:CreatePillButton(f, "Items", 64, 26, function()
		searchMode = "items"
		Page:Refresh()
	end)
	f.modeItemsBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)

	f.modeRecipesBtn = NS:CreatePillButton(f, "Recipes", 72, 26, function()
		searchMode = "recipes"
		Page:Refresh()
	end)
	f.modeRecipesBtn:SetPoint("LEFT", f.modeItemsBtn, "RIGHT", 4, 0)

	-- Divider dot/spacer between mode toggle and filters
	local filterStartX = 152

	-- Items Mode: Quality Filters
	local filters = {
		{ id = 0, label = "All Quality", w = 82 },
		{ id = 2, label = "Uncommon+",   w = 84 },
		{ id = 3, label = "Rare+",       w = 60 },
		{ id = 4, label = "Epic+",       w = 56 },
	}
	f.filterBtns = {}
	local fx = filterStartX
	for _, flt in ipairs(filters) do
		local btn = NS:CreatePillButton(f, flt.label, flt.w, 26, function()
			minRarity = flt.id
			Page:Refresh()
		end)
		btn:SetPoint("TOPLEFT", f, "TOPLEFT", fx, 0)
		f.filterBtns[flt.id] = btn
		fx = fx + flt.w + 4
	end

	-- Recipes Mode: Craftable Only toggle & Profession cycle filter
	f.craftableBtn = NS:CreatePillButton(f, "Craftable Now", 104, 26, function()
		craftableOnly = not craftableOnly
		Page:Refresh()
	end)
	f.craftableBtn:SetPoint("TOPLEFT", f, "TOPLEFT", filterStartX, 0)
	f.craftableBtn:Hide()

	f.profFilterBtn = NS:CreatePillButton(f, "All Professions", 118, 26, function()
		local chars = NS:GetSortedCharacters("name", true)
		local profs = CollectAvailableProfessions(chars)
		if #profs == 0 then
			selectedProfKey = "all"
		elseif selectedProfKey == "all" then
			selectedProfKey = profs[1].key
		else
			local nextKey = "all"
			for i, p in ipairs(profs) do
				if p.key == selectedProfKey then
					nextKey = (profs[i + 1] and profs[i + 1].key) or "all"
					break
				end
			end
			selectedProfKey = nextKey
		end
		Page:Refresh()
	end)
	f.profFilterBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f.profFilterBtn:SetScript("OnMouseUp", function(_, mouseBtn)
		if mouseBtn == "RightButton" then
			selectedProfKey = "all"
			Page:Refresh()
		end
	end)
	f.profFilterBtn:SetPoint("LEFT", f.craftableBtn, "RIGHT", 4, 0)
	f.profFilterBtn:Hide()

	f.statusText = NS:CreateText(f, 11, Theme.TEXT_MUTED, "RIGHT")
	f.statusText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -6)
	f.statusText:SetPoint("LEFT", f, "TOPLEFT", 448, -6)
	f.statusText:SetWordWrap(false)

	local card = CreateFrame("Frame", nil, f)
	card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -36)
	card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)

	f.emptyHint = NS:CreateText(card, 12, Theme.TEXT_MUTED, "CENTER")
	f.emptyHint:SetPoint("LEFT", card, "LEFT", 24, 0)
	f.emptyHint:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	f.emptyHint:Hide()

	local scrollWrap = NS:CreateScrollContainer(card)
	scrollWrap:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -4)
	scrollWrap:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -2, 4)
	f.scrollWrap = scrollWrap
	f.rows = {}
	f.recipeRows = {}

	self.ui = f
	return f
end

function Page:Refresh(queryArg)
	local f = self.ui
	if not f then return end

	if type(queryArg) == "string" then
		currentQuery = queryArg
	end

	f.modeItemsBtn:SetActive(searchMode == "items")
	f.modeRecipesBtn:SetActive(searchMode == "recipes")

	for id, btn in pairs(f.filterBtns) do
		btn:SetShown(searchMode == "items")
		btn:SetActive(id == minRarity)
	end
	f.craftableBtn:SetShown(searchMode == "recipes")
	f.craftableBtn:SetActive(craftableOnly)
	f.profFilterBtn:SetShown(searchMode == "recipes")

	if searchMode == "recipes" then
		for _, r in ipairs(f.rows) do r:Hide() end

		local chars = NS:GetSortedCharacters("name", true)
		local profs = CollectAvailableProfessions(chars)
		local profLabel = "All Professions"
		local foundSelected = (selectedProfKey == "all")
		for _, p in ipairs(profs) do
			if p.key == selectedProfKey then
				profLabel = p.label
				foundSelected = true
				break
			end
		end
		if not foundSelected then
			selectedProfKey = "all"
		end
		f.profFilterBtn.label:SetText(profLabel)
		f.profFilterBtn:SetActive(selectedProfKey ~= "all")

		local qTrim = (currentQuery or ""):gsub("^%s+", ""):gsub("%s+$", "")
		local results = {}
		if qTrim ~= "" or craftableOnly or selectedProfKey ~= "all" then
			results = CollectRecipeMatches(currentQuery, selectedProfKey, craftableOnly)
		end

		if qTrim == "" and not craftableOnly and selectedProfKey == "all" then
			f.statusText:SetText("")
			f.emptyHint:SetText("Type a recipe, enchant, reagent, or bag size (e.g. \"14 Slot\", \"Mithril\", \"Elixir\", \"Fiery\"), or filter by Craftable Now / Profession.")
			f.emptyHint:Show()
		else
			f.statusText:SetText(string.format("|cff%s%d|r %s found", Theme.ACCENT_HEX, #results, #results == 1 and "recipe" or "recipes"))
			if #results == 0 then
				f.emptyHint:SetText("No matching learned recipes found. Open each alt's profession window once to scan their full recipe & reagent list.")
				f.emptyHint:Show()
			else
				f.emptyHint:Hide()
			end
		end

		local rowH = 42
		local y = 0
		for i, res in ipairs(results) do
			local row = f.recipeRows[i]
			if not row then
				row = CreateFrame("Button", nil, f.scrollWrap.content)
				row:SetHeight(rowH)
				row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)

				row.icon = row:CreateTexture(nil, "ARTWORK")
				row.icon:SetSize(26, 26)
				row.icon:SetPoint("LEFT", 10, 0)
				row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

				row.supply = NS:CreateText(row, 11, Theme.ACCENT, "RIGHT")
				row.supply:SetPoint("RIGHT", row, "RIGHT", -12, 0)
				row.supply:SetWidth(94)
				row.supply:SetWordWrap(false)

				row.crafter = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.crafter:SetPoint("RIGHT", row.supply, "LEFT", -10, 0)
				row.crafter:SetWidth(148)
				row.crafter:SetWordWrap(false)

				row.title = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 1)
				row.title:SetPoint("RIGHT", row.crafter, "LEFT", -10, 0)
				row.title:SetWordWrap(false)

				row.reagents = NS:CreateText(row, 10, Theme.TEXT_MUTED, "LEFT")
				row.reagents:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, -1)
				row.reagents:SetPoint("RIGHT", row.crafter, "LEFT", -10, 0)
				row.reagents:SetWordWrap(false)

				f.recipeRows[i] = row
			end

			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
			local baseAlpha = (i % 2 == 0) and 0.50 or 0.16
			row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)

			row.icon:SetTexture(res.icon or "Interface\\Icons\\INV_Scroll_03")

			local tagStr = res.tag and (" |cff4fc3f7[" .. res.tag .. "]|r") or ""
			row.title:SetText(string.format("|cffffffff%s|r%s |cff666d7a· %s|r", res.name or "Recipe", tagStr, res.prof or ""))

			if res.reagents and #res.reagents > 0 then
				row.reagents:SetText(NS:FormatReagentSummary(res.reagents, 3))
			else
				row.reagents:SetText("|cff555d6bOpen profession window once to scan reagents|r")
			end

			local primary = res.crafters[1]
			if primary then
				local extra = (#res.crafters > 1) and string.format(" |cff8892a4+%d|r", #res.crafters - 1) or ""
				row.crafter:SetText(NS:ColorizeClass(primary.char.name, primary.char.classFile) .. extra)
			else
				row.crafter:SetText("|cff555d6b--|r")
			end

			if res.totalCraftable == nil then
				row.supply:SetText("|cff555d6b--|r")
			elseif res.totalCraftable > 0 then
				row.supply:SetText(string.format("|cff00d99b%d craftable|r", res.totalCraftable))
			else
				row.supply:SetText("|cff666d7a0 mats|r")
			end

			row:SetScript("OnEnter", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddDoubleLine("|cffffd100" .. (res.name or "Recipe") .. "|r", "|cff99a5b8" .. (res.prof or "") .. "|r")
				if res.tag then
					GameTooltip:AddLine(res.tag, 0.31, 0.76, 0.97)
				end

				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Known By:", 0.0, 0.85, 0.61)
				for _, cr in ipairs(res.crafters) do
					local rStr = cr.rank and string.format("|cff99a5b8%d/%d|r", cr.rank, cr.maxRank or 300) or ""
					GameTooltip:AddDoubleLine("  " .. NS:ColorizeClass(cr.char.name, cr.char.classFile), rStr, 1, 1, 1, 1, 1, 1)
				end

				if res.reagents and #res.reagents > 0 and primary then
					local poolChars = res.poolChars or NS:GetSameMailPoolChars(primary.char)
					GameTooltip:AddLine(" ")
					GameTooltip:AddDoubleLine("Required Reagents:", "|cff8892a4Account Supply|r", 0.0, 0.85, 0.61, 1, 1, 1)
					for _, rg in ipairs(res.reagents) do
						local rName = rg.name or (rg.id and NS:GetCachedItemName(rg.id)) or ("Item #" .. tostring(rg.id or "?"))
						local need = math.max(1, rg.count or 1)
						local left = string.format("  %dx %s", need, rName)
						if rg.id then
							local here, others = NS:GetEffectiveReagentCounts(primary.char, rg.id, poolChars)
							local totalHave = here + others
							local col = (totalHave >= need) and "|cff00d99b" or "|cffeb4f4f"
							local right = string.format("%s%d|r", col, totalHave)
							if others > 0 then
								right = right .. string.format(" |cff8892a4(%d here, +%d alts)|r", here, others)
							end
							GameTooltip:AddDoubleLine(left, right, 0.90, 0.93, 0.97, 1, 1, 1)
						else
							GameTooltip:AddLine(left, 0.90, 0.93, 0.97)
						end
					end

					if res.totalCraftable ~= nil then
						GameTooltip:AddLine(" ")
						local supplyStr
						if res.totalCraftable > 0 then
							if (res.hereCrafts or 0) > 0 and (res.altCrafts or 0) > 0 then
								supplyStr = string.format("|cff00d99b%d total|r |cff8892a4(%d on %s, +%d from alts)|r", res.totalCraftable, res.hereCrafts, primary.char.name, res.altCrafts)
							elseif (res.hereCrafts or 0) > 0 then
								supplyStr = string.format("|cff00d99b%d total|r |cff8892a4(on %s)|r", res.totalCraftable, primary.char.name)
							else
								supplyStr = string.format("|cffffd740%d total|r |cff8892a4(from combined alt mats)|r", res.totalCraftable)
							end
						else
							supplyStr = "|cffeb4f4f0 (missing materials)|r"
						end
						GameTooltip:AddDoubleLine("Craftable Now:", supplyStr, 0.75, 0.80, 0.88, 1, 1, 1)
					end
				else
					GameTooltip:AddLine(" ")
					GameTooltip:AddLine("Open this profession once on an alt to record reagents & craftable counts.", 0.65, 0.70, 0.78, true)
				end

				if primary then
					GameTooltip:AddLine(" ")
					GameTooltip:AddLine("Click to inspect " .. primary.char.name, 0.0, 0.85, 0.61)
				end
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
				GameTooltip:Hide()
			end)
			row:SetScript("OnClick", function()
				if res.outputID and NS:HandleItemClick(nil, res.outputID) then return end
				if primary then
					NS:InspectCharacter(primary.char.guid, "containers")
				end
			end)

			row:Show()
			y = y + rowH
		end

		for i = #results + 1, #f.recipeRows do
			f.recipeRows[i]:Hide()
		end

		f.scrollWrap:UpdateScroll(y + 10)
		return
	end

	-- Items Mode
	for _, r in ipairs(f.recipeRows) do r:Hide() end

	local results = CollectItemMatches(currentQuery, minRarity)
	if currentQuery == "" and minRarity == 0 then
		f.statusText:SetText("")
		f.emptyHint:SetText("Start typing in the search box above, or pick a quality filter.")
		f.emptyHint:Show()
	else
		f.statusText:SetText(string.format("|cff%s%d|r matches found", Theme.ACCENT_HEX, #results))
		if #results == 0 then
			f.emptyHint:SetText("No matching items found across your characters.")
			f.emptyHint:Show()
		else
			f.emptyHint:Hide()
		end
	end

	local rowH = 34
	local y = 0
	for i, res in ipairs(results) do
		local row = f.rows[i]
		if not row then
			row = CreateFrame("Button", nil, f.scrollWrap.content)
			row:SetHeight(rowH)
			row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
			row.icon = row:CreateTexture(nil, "ARTWORK")
			row.icon:SetSize(24, 24)
			row.icon:SetPoint("LEFT", 10, 0)
			row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

			row.loc = NS:CreateText(row, 11, Theme.ACCENT, "RIGHT")
			row.loc:SetPoint("RIGHT", row, "RIGHT", -12, 0)
			row.loc:SetWidth(74)
			row.loc:SetWordWrap(false)

			row.owner = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
			row.owner:SetPoint("RIGHT", row.loc, "LEFT", -8, 0)
			row.owner:SetWidth(136)
			row.owner:SetWordWrap(false)

			row.count = NS:CreateText(row, 11, Theme.TEXT_MUTED, "CENTER")
			row.count:SetPoint("RIGHT", row.owner, "LEFT", -8, 0)
			row.count:SetWidth(46)
			row.count:SetWordWrap(false)

			row.name = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
			row.name:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
			row.name:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
			row.name:SetWordWrap(false)

			f.rows[i] = row
		end

		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
		row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
		local baseAlpha = (i % 2 == 0) and 0.50 or 0.16
		row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)

		row.icon:SetTexture(res.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		local r, g, b = C_Item.GetItemQualityColor(res.quality or 1)
		row.name:SetTextColor(r, g, b, 1)
		row.name:SetText(res.name ~= "" and res.name or ("Item #" .. tostring(res.id)))
		row.count:SetText("x" .. tostring(res.count))
		row.owner:SetText(NS:ColorizeClass(res.char.name, res.char.classFile))
		row.loc:SetText(res.location)

		row:SetScript("OnEnter", function(self)
			self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
			if res.link or res.id then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				if res.link then GameTooltip:SetHyperlink(res.link) else GameTooltip:SetHyperlink("item:" .. res.id .. ":0:0:0:0:0:0:0") end
				GameTooltip:Show()
			end
		end)
		row:SetScript("OnLeave", function(self)
			self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
			GameTooltip:Hide()
		end)
		row:SetScript("OnClick", function()
			if not NS:HandleItemClick(res.link, res.id) then
				local targetTab = (res.location == "Mail" and "mails")
					or (res.location == "Auction" and "auctions")
					or "containers"
				NS:InspectCharacter(res.char.guid, targetTab)
			end
		end)

		row:Show()
		y = y + rowH
	end

	for i = #results + 1, #f.rows do
		f.rows[i]:Hide()
	end

	f.scrollWrap:UpdateScroll(y + 10)
end

NS:RegisterPage("search", Page)
