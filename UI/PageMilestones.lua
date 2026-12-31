local _, NS = ...
local Theme = NS.Theme

local Page = {}

local LABEL_W = 196
local COL_W   = 68
local ROW_H   = 28
local CAT_H   = 22

-- 5-tier progression color scheme matching Overview -> Professions:
-- 0 = Grey, 1 = Red, 2 = Orange, 3 = Yellow, 4 = Emerald Green
local TIER_HEX = {
	[0] = "|cff99a5b8",
	[1] = "|cffeb4f4f",
	[2] = "|cffff9b42",
	[3] = "|cffffd740",
	[4] = "|cff00d99b",
}

local TIER_CELL_STYLE = {
	[1] = { bg = { 0.25, 0.07, 0.08, 0.56 }, border = { 0.72, 0.22, 0.22, 0.65 } }, -- Red
	[2] = { bg = { 0.28, 0.14, 0.05, 0.58 }, border = { 0.80, 0.44, 0.15, 0.65 } }, -- Orange
	[3] = { bg = { 0.28, 0.22, 0.05, 0.60 }, border = { 0.78, 0.65, 0.16, 0.68 } }, -- Yellow
	[4] = { bg = { 0.04, 0.34, 0.22, 0.82 }, border = { 0.12, 0.78, 0.50, 0.85 } }, -- Emerald Green
}

local function MatchesSlotItem(it, itemID, namePattern)
	if not it then return false end
	if itemID and it.id == itemID then return true end
	if namePattern then
		local lbl = NS:GetCachedItemName(it.id, it.link):lower()
		if lbl ~= "" and lbl:find(namePattern, 1, true) then return true end
	end
	return false
end

local function FindItemWhere(char, itemID, namePattern)
	if not char or (not itemID and not namePattern) then return nil end
	if char.keyring and char.keyring.slots then
		for _, it in pairs(char.keyring.slots) do
			if MatchesSlotItem(it, itemID, namePattern) then return "Keyring" end
		end
	end
	if char.bags then
		for _, bag in pairs(char.bags) do
			if bag.slots then
				for _, it in pairs(bag.slots) do
					if MatchesSlotItem(it, itemID, namePattern) then return "Bags" end
				end
			end
		end
	end
	if char.bank then
		for _, bag in pairs(char.bank) do
			if bag.slots then
				for _, it in pairs(bag.slots) do
					if MatchesSlotItem(it, itemID, namePattern) then return "Bank" end
				end
			end
		end
	end
	if char.equipment then
		for _, it in pairs(char.equipment) do
			if MatchesSlotItem(it, itemID, namePattern) then return "Equipped" end
		end
	end
	return nil
end

local function GetRidingFlags(char)
	local mSpells = (char.milestones and char.milestones.spells) or {}
	local ridingRank = 0
	local hasRacial = false
	if char.skills then
		for _, sk in ipairs(char.skills) do
			local lower = (sk.name or ""):lower()
			if lower == "riding" then
				ridingRank = math.max(ridingRank, sk.rank or 0)
			elseif lower:find("riding") or lower:find("piloting") or lower:find("horsemanship") then
				if (sk.rank or 0) > 0 then hasRacial = true end
			end
		end
	end
	local has60 = (ridingRank >= 75) or hasRacial or mSpells[33388] or mSpells[5784] or mSpells[13819] or mSpells[33391] or mSpells[23161] or mSpells[23214]
	local has100 = (ridingRank >= 150) or mSpells[33391] or mSpells[23161] or mSpells[23214]
	return has60 and true or false, has100 and true or false
end

local function EvalProfCell(prof, emptyDetail)
	if not prof or not prof.name or (prof.rank or 0) == 0 then
		return 0, "|cff555d6b--|r", emptyDetail
	end
	local rank = prof.rank or 0
	local maxRank = prof.maxRank or 75
	if rank >= 300 then
		return 4, TIER_HEX[4] .. "300|r", string.format("%s: 300 / 300 (Maxed!)", prof.name)
	end
	local tier = (rank >= 225 and 3) or (rank >= 150 and 2) or (rank >= 75 and 1) or 0
	local warn = (maxRank < 300 and (maxRank - rank) <= 15) and "!" or ""
	local detail = string.format("%s: %d / %d%s", prof.name, rank, maxRank, (warn ~= "") and " (Train next tier!)" or "")
	return tier, string.format("%s%d%s|r", TIER_HEX[tier], rank, warn), detail
end

local function EvalKeyCell(char, itemID, questIDs, subDesc, namePattern, partialID, partialNote)
	local loc = FindItemWhere(char, itemID, namePattern)
	if loc then
		return 4, TIER_HEX[4] .. "DONE|r", string.format("Collected (%s) — %s", loc, subDesc)
	end
	local mQuests = (char.milestones and char.milestones.quests) or {}
	if questIDs then
		for _, qID in ipairs(questIDs) do
			if mQuests[qID] then
				return 4, TIER_HEX[4] .. "DONE|r", "Quest completed — " .. subDesc
			end
		end
	end
	if partialID then
		local pLoc = FindItemWhere(char, partialID)
		if pLoc then
			return 2, TIER_HEX[2] .. "1/2|r", string.format("%s (%s) — %s", partialNote or "In progress", pLoc, subDesc)
		end
	end
	return 0, "|cff555d6b--|r", "Not yet collected — " .. subDesc
end

-- Returns tier (0 = grey, 1 = red, 2 = orange, 3 = yellow, 4 = green done), shortCellText, tooltipDetail
local MILESTONE_DEFS = {
	{ category = "PROGRESSION & RIDING" },
	{
		id = "level60",
		name = "Level 60",
		icon = "Interface\\Icons\\Spell_Holy_BlessingOfStrength",
		eval = function(char)
			local maxLvl = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 60
			local lvl = char.level or 1
			if lvl >= maxLvl then
				return 4, string.format("%s%d|r", TIER_HEX[4], lvl), string.format("Max Level (%d) reached!", maxLvl)
			end
			local tier = (lvl >= 45 and 3) or (lvl >= 30 and 2) or (lvl >= 15 and 1) or 0
			return tier, string.format("%s%d|r", TIER_HEX[tier], lvl), string.format("Level %d / %d", lvl, maxLvl)
		end,
	},
	{
		id = "riding60",
		name = "60% Ground Riding",
		icon = "Interface\\Icons\\Spell_Nature_Swiftness",
		eval = function(char)
			local has60 = GetRidingFlags(char)
			local lvl = char.level or 1
			if has60 then
				return 4, TIER_HEX[4] .. "DONE|r", "Apprentice Riding (60% ground speed) trained"
			elseif lvl >= 40 then
				return 3, TIER_HEX[3] .. "AVAIL|r", "Eligible now (Level 40+) — visit riding trainer"
			else
				return 0, "|cff555d6b--|r", string.format("Requires Level 40 (currently Level %d)", lvl)
			end
		end,
	},
	{
		id = "riding100",
		name = "100% Epic Riding",
		icon = "Interface\\Icons\\Ability_Mount_RidingHorse",
		eval = function(char)
			local _, has100 = GetRidingFlags(char)
			local lvl = char.level or 1
			if has100 then
				return 4, TIER_HEX[4] .. "DONE|r", "Journeyman Riding (100% epic ground speed) trained"
			elseif lvl >= 60 then
				return 3, TIER_HEX[3] .. "AVAIL|r", "Eligible now (Level 60) — visit riding trainer"
			else
				return 0, "|cff555d6b--|r", string.format("Requires Level 60 (currently Level %d)", lvl)
			end
		end,
	},

	{ category = "INVENTORY & PROFESSIONS" },
	{
		id = "bags4",
		name = "4 Bag Slots Equipped",
		icon = "Interface\\Icons\\INV_Misc_Bag_08",
		eval = function(char)
			local n = 0
			for bagID = 1, 4 do
				if char.bags and char.bags[bagID] and (char.bags[bagID].size or 0) > 0 then n = n + 1 end
			end
			if n >= 4 then
				return 4, TIER_HEX[4] .. "4/4|r", "All 4 character bag slots equipped"
			elseif n == 0 then
				return 0, TIER_HEX[0] .. "0/4|r", "No extra character bags equipped"
			else
				return n, string.format("%s%d/4|r", TIER_HEX[n], n), string.format("%d of 4 character bag slots equipped", n)
			end
		end,
	},
	{
		id = "reagentBag",
		name = "Reagent Bag Equipped",
		icon = "Interface\\Icons\\INV_Misc_Bag_HerbPouch",
		eval = function(char)
			local sz = (char.bags and char.bags[5] and char.bags[5].size) or 0
			if sz > 0 then
				return 4, string.format("%s%d|r", TIER_HEX[4], sz), string.format("Reagent bag equipped (%d slots)", sz)
			end
			return 0, "|cff555d6b--|r", "No reagent bag equipped"
		end,
	},
	{
		id = "bankBags6",
		name = "6 Bank Bag Slots",
		icon = "Interface\\Icons\\INV_Misc_EngGizmos_17",
		eval = function(char)
			if not char.bankVisited then
				return 0, "|cff555d6b?|r", "Bank not yet visited on this character"
			end
			local n = 0
			for bagID = 7, 12 do
				if char.bank and char.bank[bagID] and (char.bank[bagID].size or 0) > 0 then n = n + 1 end
			end
			if n >= 6 then
				return 4, TIER_HEX[4] .. "6/6|r", "All 6 extra bank bag slots unlocked & equipped"
			elseif n == 0 then
				return 0, TIER_HEX[0] .. "0/6|r", "No extra bank bag slots unlocked yet"
			else
				local tier = (n >= 5 and 3) or (n >= 3 and 2) or 1
				return tier, string.format("%s%d/6|r", TIER_HEX[tier], n), string.format("%d of 6 extra bank bag slots unlocked", n)
			end
		end,
	},
	{
		id = "prof1",
		name = "Profession 1 (300)",
		icon = "Interface\\Icons\\Trade_BlackSmithing",
		eval = function(char)
			return EvalProfCell(char.professions and char.professions.prof1, "Primary Profession 1 not chosen")
		end,
	},
	{
		id = "prof2",
		name = "Profession 2 (300)",
		icon = "Interface\\Icons\\Trade_Alchemy",
		eval = function(char)
			return EvalProfCell(char.professions and char.professions.prof2, "Primary Profession 2 not chosen")
		end,
	},
	{
		id = "cooking",
		name = "Cooking (300)",
		icon = "Interface\\Icons\\INV_Misc_Food_15",
		eval = function(char)
			return EvalProfCell(char.professions and char.professions.cooking, "Cooking not learned")
		end,
	},
	{
		id = "firstAid",
		name = "First Aid (300)",
		icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
		eval = function(char)
			return EvalProfCell(char.professions and char.professions.firstAid, "First Aid not learned")
		end,
	},
	{
		id = "fishing",
		name = "Fishing (300)",
		icon = "Interface\\Icons\\Trade_Fishing",
		eval = function(char)
			return EvalProfCell(char.professions and char.professions.fishing, "Fishing not learned")
		end,
	},

	{ category = "ATTUNEMENTS & DUNGEON KEYS" },
	{
		id = "workshopKey",
		name = "Workshop Key",
		icon = "Interface\\Icons\\INV_Misc_Key_06",
		eval = function(char) return EvalKeyCell(char, 6893, nil, "Gnomeregan Back Entrance") end,
	},
	{
		id = "dalaranKey",
		name = "Dalaran Sewer Key",
		icon = "Interface\\Icons\\INV_Misc_Key_04",
		eval = function(char) return EvalKeyCell(char, nil, nil, "City of Dalaran Sewer Entrance", "dalaran sewer key") end,
	},
	{
		id = "scarletKey",
		name = "The Scarlet Key",
		icon = "Interface\\Icons\\INV_Misc_Key_01",
		eval = function(char) return EvalKeyCell(char, 7146, nil, "Scarlet Monastery & Stratholme Live") end,
	},
	{
		id = "kroldokKey",
		name = "Krol'dok Compound Key",
		icon = "Interface\\Icons\\INV_Misc_Key_07",
		eval = function(char) return EvalKeyCell(char, nil, { 94981, 94974 }, "Krol'dok Stronghold Shortcut Gates", "krol'dok compound key") end,
	},
	{
		id = "zfMallet",
		name = "Mallet of Zul'Farrak",
		icon = "Interface\\Icons\\INV_Hammer_19",
		eval = function(char) return EvalKeyCell(char, 9240, nil, "Summons Gahz'rilla in Zul'Farrak", nil, 9241, "Sacred Mallet acquired; consecrate at Altar of Zul") end,
	},
	{
		id = "scepterCelebras",
		name = "Scepter of Celebras",
		icon = "Interface\\Icons\\INV_Staff_16",
		eval = function(char) return EvalKeyCell(char, 17191, { 7046 }, "Maraudon Inner Portal") end,
	},
	{
		id = "searingGorgeKey",
		name = "Key to Searing Gorge",
		faction = "Alliance",
		icon = "Interface\\Icons\\INV_Misc_Key_14",
		eval = function(char)
			if char.faction and char.faction ~= "Alliance" then
				return -1, "|cff3d4450--|r", "Alliance only — Loch Modan to Searing Gorge Pass"
			end
			return EvalKeyCell(char, 5396, { 3201 }, "Loch Modan to Searing Gorge Pass Gate", "key to searing gorge")
		end,
	},
	{
		id = "shadowforgeKey",
		name = "Shadowforge Key",
		icon = "Interface\\Icons\\INV_Misc_Key_08",
		eval = function(char) return EvalKeyCell(char, 11000, { 3802 }, "Blackrock Depths") end,
	},
	{
		id = "prisonCellKey",
		name = "Prison Cell Key",
		icon = "Interface\\Icons\\INV_Misc_Key_03",
		eval = function(char) return EvalKeyCell(char, 11140, nil, "Blackrock Depths Detention Block") end,
	},
	{
		id = "crescentKey",
		name = "Crescent Key",
		icon = "Interface\\Icons\\INV_Misc_Key_10",
		eval = function(char) return EvalKeyCell(char, 18249, nil, "Dire Maul West & North") end,
	},
	{
		id = "keyToCity",
		name = "Key to the City",
		icon = "Interface\\Icons\\INV_Misc_Key_13",
		eval = function(char) return EvalKeyCell(char, 12382, nil, "Stratholme Service Entrance") end,
	},
	{
		id = "skeletonKey",
		name = "Skeleton Key",
		icon = "Interface\\Icons\\INV_Misc_Key_11",
		eval = function(char) return EvalKeyCell(char, 13704, { 5505, 5511 }, "Scholomance") end,
	},
	{
		id = "sealAscension",
		name = "Seal of Ascension",
		icon = "Interface\\Icons\\INV_Jewelry_Ring_01",
		eval = function(char) return EvalKeyCell(char, 12344, { 4743 }, "Upper Blackrock Spire") end,
	},
	{
		id = "onyxia",
		name = "Onyxia's Lair",
		icon = "Interface\\Icons\\INV_Jewelry_Talisman_11",
		eval = function(char)
			local mQuests = (char.milestones and char.milestones.quests) or {}
			local scanned = char.milestones and char.milestones.scannedAt ~= nil
			local loc = FindItemWhere(char, 16309)
			if loc or mQuests[6502] or mQuests[6602] then
				local where = loc and (" (" .. loc .. ")") or ""
				return 4, TIER_HEX[4] .. "DONE|r", "Attuned — Drakefire Amulet" .. where
			end
			if char.faction == "Horde" then
				local step = (mQuests[6566] and 3) or (mQuests[4941] and 2) or (mQuests[4903] and 1) or 0
				if step > 0 then
					return step, string.format("%s%d/4|r", TIER_HEX[step], step), string.format("Rexxar chain in progress (Step %d of 4)", step)
				end
			else
				local step = (mQuests[6403] and 2) or (mQuests[4182] and 1) or 0
				if step > 0 then
					local tier = (step >= 2) and 3 or 1
					return tier, string.format("%s%d/3|r", TIER_HEX[tier], step), string.format("Marshal Windsor chain in progress (Step %d of 3)", step)
				end
			end
			return 0, scanned and "|cff555d6b--|r" or "|cff555d6b?|r", scanned and "Not yet attuned" or "Log into this character once to scan quest progress"
		end,
	},
	{
		id = "barrowDeeps",
		name = "Brooch of the Wardens",
		icon = "Interface\\Icons\\INV_Jewelry_Necklace_11",
		eval = function(char) return EvalKeyCell(char, nil, nil, "Barrow Deeps (Vord'anaar Prison)", "brooch of the wardens") end,
	},
}

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	local card = CreateFrame("Frame", nil, f)
	card:SetAllPoints(f)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)

	-- Synced Horizontal Header Clip
	local headerClip = CreateFrame("ScrollFrame", nil, card)
	headerClip:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
	headerClip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -11, -1)
	headerClip:SetHeight(54)
	NS:ApplySolidBG(headerClip, Theme.BG_HEADER)

	local headerBar = CreateFrame("Frame", nil, headerClip)
	headerBar:SetSize(800, 54)
	headerClip:SetScrollChild(headerBar)

	local hDiv = card:CreateTexture(nil, "BORDER")
	hDiv:SetTexture("Interface\\Buttons\\WHITE8x8")
	hDiv:SetVertexColor(Theme.BORDER[1], Theme.BORDER[2], Theme.BORDER[3], Theme.BORDER[4])
	hDiv:SetPoint("TOPLEFT", headerClip, "BOTTOMLEFT", 0, 0)
	hDiv:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -55)
	hDiv:SetHeight(1)

	local title = NS:CreateText(headerBar, 11, Theme.TEXT_DIM, "LEFT")
	title:SetPoint("LEFT", headerBar, "LEFT", 12, 0)
	title:SetText("MILESTONE")

	f.headerClip = headerClip
	f.headerBar = headerBar
	f.charHeaders = {}

	local scrollWrap = NS:CreateScrollContainer(card, true)
	scrollWrap:SetPoint("TOPLEFT", headerClip, "BOTTOMLEFT", 0, -2)
	scrollWrap:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -2, 2)
	scrollWrap.onHorizontalScroll = function(offset)
		headerClip:SetHorizontalScroll(offset)
	end
	f.scrollWrap = scrollWrap
	f.catHeaders = {}
	f.rows = {}

	self.ui = f
	return f
end

function Page:Refresh()
	local f = self.ui
	if not f then return end

	local chars = NS:GetSortedCharacters("level", false)

	-- Count per-character applicable milestones & pre-evaluate matrix so headers show [done/total]
	local doneByChar, totalByChar = {}, {}
	for cIdx = 1, #chars do
		doneByChar[cIdx] = 0
		totalByChar[cIdx] = 0
	end

	local evalCache = {}
	local rowApplicable = {}
	for dIdx, def in ipairs(MILESTONE_DEFS) do
		if not def.category then
			evalCache[dIdx] = {}
			local anyApplicable = false
			for cIdx, char in ipairs(chars) do
				if not def.faction or def.faction == char.faction then
					anyApplicable = true
				end
				local state, text, detail = def.eval(char)
				evalCache[dIdx][cIdx] = { state = state, text = text, detail = detail }
				if state >= 0 then
					totalByChar[cIdx] = totalByChar[cIdx] + 1
					if state == 4 then
						doneByChar[cIdx] = doneByChar[cIdx] + 1
					end
				end
			end
			rowApplicable[dIdx] = anyApplicable or (#chars == 0)
		end
	end

	-- Character Column Headers (2-line name + [done/total] badge)
	for _, h in ipairs(f.charHeaders) do h:Hide() end
	for cIdx, char in ipairs(chars) do
		local h = f.charHeaders[cIdx]
		if not h then
			h = CreateFrame("Button", nil, f.headerBar)
			h:SetSize(COL_W, 50)
			h.line1 = NS:CreateText(h, 10, Theme.TEXT_PRIMARY, "CENTER")
			h.line1:SetPoint("TOP", 0, -4)
			h.line1:SetWidth(COL_W - 4)
			h.line2 = NS:CreateText(h, 9, Theme.TEXT_PRIMARY, "CENTER")
			h.line2:SetPoint("TOP", h.line1, "BOTTOM", 0, -1)
			h.line2:SetWidth(COL_W - 4)
			h.score = NS:CreateText(h, 10, Theme.TEXT_MUTED, "CENTER")
			h.score:SetPoint("BOTTOM", 0, 4)
			f.charHeaders[cIdx] = h
		end
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", f.headerBar, "TOPLEFT", LABEL_W + (cIdx - 1) * COL_W, -2)

		local first, rest = (char.name or "?"):match("^(%S+)%s+(.+)$")
		if rest then
			h.line1:SetText(NS:ColorizeClass(first, char.classFile))
			h.line2:SetText(NS:ColorizeClass(rest, char.classFile))
			h.line2:Show()
		else
			h.line1:SetText(NS:ColorizeClass(char.name or "?", char.classFile))
			h.line2:SetText("")
			h.line2:Hide()
		end

		local done = doneByChar[cIdx] or 0
		local totalForChar = totalByChar[cIdx] or 0
		local ratio = (totalForChar > 0) and (done / totalForChar) or 0
		local scoreTier = (ratio >= 1 and 4) or (ratio >= 0.75 and 3) or (ratio >= 0.50 and 2) or (ratio >= 0.25 and 1) or 0
		h.score:SetText(string.format("%s%d/%d|r", TIER_HEX[scoreTier], done, totalForChar))

		h:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:AddLine(NS:ColorizeClass(char.name, char.classFile))
			GameTooltip:AddLine(string.format("Level %d %s %s", char.level or 1, char.raceName or "", char.className or ""), 0.85, 0.88, 0.92)
			GameTooltip:AddLine(string.format("Milestones Completed: %d / %d", done, totalForChar), 0.22, 0.94, 0.61)
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Click to open character Milestones", 0.65, 0.70, 0.78)
			GameTooltip:Show()
		end)
		h:SetScript("OnLeave", function() GameTooltip:Hide() end)
		h:SetScript("OnClick", function() NS:InspectCharacter(char.guid, "milestones") end)
		h:Show()
	end

	local totalW = LABEL_W + (#chars * COL_W) + 12
	f.headerBar:SetWidth(math.max(totalW, math.max(1, f.headerClip:GetWidth())))

	for _, ch in ipairs(f.catHeaders) do ch:Hide() end
	for _, r in ipairs(f.rows) do r:Hide() end

	local y = 0
	local catIdx, rowIdx = 0, 0

	for dIdx, def in ipairs(MILESTONE_DEFS) do
		if def.category then
			catIdx = catIdx + 1
			local ch = f.catHeaders[catIdx]
			if not ch then
				ch = CreateFrame("Frame", nil, f.scrollWrap.content)
				ch:SetHeight(CAT_H)
				ch.bg = NS:ApplySolidBG(ch, Theme.BG_HEADER)
				ch.label = NS:CreateText(ch, 10, Theme.ACCENT, "LEFT")
				ch.label:SetPoint("LEFT", ch, "LEFT", 12, 0)
				f.catHeaders[catIdx] = ch
			end
			ch:ClearAllPoints()
			ch:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
			ch:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
			ch.label:SetText(def.category)
			ch:Show()
			y = y + CAT_H
		elseif rowApplicable[dIdx] then
			rowIdx = rowIdx + 1
			local row = f.rows[rowIdx]
			if not row then
				row = CreateFrame("Frame", nil, f.scrollWrap.content)
				row:SetHeight(ROW_H)
				row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
				row.icon = row:CreateTexture(nil, "ARTWORK")
				row.icon:SetSize(16, 16)
				row.icon:SetPoint("LEFT", row, "LEFT", 12, 0)
				row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				row.label = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.label:SetPoint("LEFT", row.icon, "RIGHT", 7, 0)
				row.label:SetWidth(LABEL_W - 40)
				row.cells = {}
				f.rows[rowIdx] = row
			end

			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
			row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (rowIdx % 2 == 0) and 0.45 or 0.14)
			row.icon:SetTexture(def.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			row.label:SetText(def.name)

			local rowEvals = evalCache[dIdx] or {}
			for cIdx, char in ipairs(chars) do
				local cell = row.cells[cIdx]
				if not cell then
					cell = CreateFrame("Button", nil, row)
					cell:SetSize(COL_W - 6, 21)
					cell.bg = NS:ApplySolidBG(cell, Theme.BG_INPUT)
					cell.border = NS:ApplyBorder(cell, Theme.BORDER_SUBTLE)
					cell.text = NS:CreateText(cell, 10, Theme.TEXT_PRIMARY, "CENTER")
					cell.text:SetAllPoints(cell)
					row.cells[cIdx] = cell
				end

				cell:ClearAllPoints()
				cell:SetPoint("LEFT", row, "LEFT", LABEL_W + (cIdx - 1) * COL_W + 3, 0)

				local ev = rowEvals[cIdx] or { state = 0, text = "|cff555d6b--|r", detail = "" }
				local style = TIER_CELL_STYLE[ev.state]
				if style then
					cell.bg:SetVertexColor(style.bg[1], style.bg[2], style.bg[3], style.bg[4])
					cell.border:SetColor(style.border)
				else
					cell.bg:SetVertexColor(Theme.BG_INPUT[1], Theme.BG_INPUT[2], Theme.BG_INPUT[3], 0.85)
					cell.border:SetColor(Theme.BORDER_SUBTLE)
				end
				cell.text:SetText(ev.text)

				local isProfRow = (def.id == "prof1" or def.id == "prof2" or def.id == "cooking" or def.id == "firstAid" or def.id == "fishing")
				cell:SetScript("OnEnter", function(self)
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:AddLine(NS:ColorizeClass(char.name, char.classFile))
					local prof = isProfRow and char.professions and char.professions[def.id]
					if prof and prof.name and (prof.rank or 0) > 0 then
						NS:AddProfessionProgressionToTooltip(GameTooltip, char, prof, false)
					else
						GameTooltip:AddLine(def.name, 1, 0.82, 0)
						if ev.detail and ev.detail ~= "" then
							GameTooltip:AddLine(ev.detail, 0.88, 0.91, 0.95, true)
						end
					end
					GameTooltip:AddLine(" ")
					GameTooltip:AddLine("Click to inspect character milestones", 0.60, 0.65, 0.72)
					GameTooltip:Show()
				end)
				cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
				cell:SetScript("OnClick", function()
					NS:InspectCharacter(char.guid, "milestones")
				end)
				cell:Show()
			end

			for cIdx = #chars + 1, #row.cells do
				row.cells[cIdx]:Hide()
			end

			row:Show()
			y = y + ROW_H
		end
	end

	f.scrollWrap:UpdateScroll(y + 8, totalW)
end

NS:RegisterPage("milestones", Page)
