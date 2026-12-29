local _, NS = ...
local Theme = NS.Theme

local Page = {}

local currentSubTab = "summary" -- "summary" or "ledger"
local summarySortKey = "catches"
local summarySortAsc = false
local ledgerSortKey = "total"
local ledgerSortAsc = false
local ledgerSourceFilter = "all" -- "all", "open", "pool"

local KNOWN_POLES = {
	[6256]  = true, -- Fishing Pole
	[6365]  = true, -- Strong Fishing Pole
	[6366]  = true, -- Darkwood Fishing Pole
	[6367]  = true, -- Big Iron Fishing Pole
	[12225] = true, -- Blump Family Fishing Pole
	[19022] = true, -- Nat Pagle's Extreme Angler FC-5000
	[19970] = true, -- Arcanite Fishing Pole
}

local KNOWN_LURES = {
	[6529]  = true, -- Shiny Bauble
	[6530]  = true, -- Nightcrawlers
	[6532]  = true, -- Bright Baubles
	[6533]  = true, -- Aquadynamic Fish Attractor
	[6811]  = true, -- Aquadynamic Fish Lens
	[7307]  = true, -- Flesh Eating Worm
	[34861] = true, -- Sharpened Fish Hook
}

local QUALITY_HEX = {
	[0] = "9d9d9d",
	[1] = "ffffff",
	[2] = "1eff00",
	[3] = "0070dd",
	[4] = "a335ee",
	[5] = "ff8000",
}

local SUMMARY_COLS = {
	{ key = "name",       label = "Character",   w = 142, align = "LEFT" },
	{ key = "skill",      label = "Fishing",     w = 72,  align = "CENTER" },
	{ key = "gear",       label = "Gear",        w = 74,  align = "CENTER" },
	{ key = "catches",    label = "Catches",     w = 62,  align = "RIGHT" },
	{ key = "split",      label = "Open / Pool", w = 82,  align = "CENTER" },
	{ key = "missPct",    label = "Miss %",      w = 54,  align = "RIGHT" },
	{ key = "zones",      label = "Zones",       w = 48,  align = "CENTER" },
	{ key = "topCatch",   label = "Top Catch",   w = 148, align = "LEFT" },
	{ key = "lastFished", label = "Last Fished", w = 70,  align = "RIGHT" },
}

local LEDGER_COLS = {
	{ key = "name",      label = "Fish / Catch", w = 188, align = "LEFT" },
	{ key = "total",     label = "Caught",       w = 56,  align = "RIGHT" },
	{ key = "bestSpot",  label = "Best Spot",    w = 176, align = "LEFT" },
	{ key = "bestRate",  label = "Rate",         w = 56,  align = "RIGHT" },
	{ key = "source",    label = "Source",       w = 60,  align = "CENTER" },
	{ key = "skillReq",  label = "Skill Req",    w = 76,  align = "CENTER" },
	{ key = "readyAlts", label = "Ready Alts",   w = 76,  align = "CENTER" },
}

local function GetSkillColorHex(rank)
	rank = tonumber(rank) or 0
	if rank >= 300 then return "|cff00d99b"
	elseif rank >= 225 then return "|cffffd740"
	elseif rank >= 150 then return "|cffff9b42"
	elseif rank >= 75 then return "|cffeb4f4f"
	else return "|cff99a5b8" end
end

local function GetCharFishingSkill(char)
	local p = char and char.professions and char.professions.fishing
	if not p then return 0, 0 end
	return tonumber(p.rank) or 0, tonumber(p.maxRank) or 0
end

local function InspectCharFishingGear(char)
	local poleName, poleWhere
	local lureCount = 0

	local function CheckItem(it, where)
		if not it then return end
		local id = it.id
		local name = NS:GetCachedItemName(id, it.link)
		local lower = (name or ""):lower()

		if not poleName then
			if (id and KNOWN_POLES[id]) or lower:find("fishing pole", 1, true) or lower:find("fishing rod", 1, true) then
				poleName = (name ~= "" and name) or "Fishing Pole"
				poleWhere = where
			end
		end
		if (id and KNOWN_LURES[id]) or lower:find("bauble", 1, true) or lower:find("nightcrawler", 1, true) or lower:find("fish attractor", 1, true) then
			lureCount = lureCount + (tonumber(it.count) or 1)
		end
	end

	if char.equipment and char.equipment[16] then
		CheckItem(char.equipment[16], "Equipped")
	end
	if char.bags then
		for _, bag in pairs(char.bags) do
			if bag and bag.slots then
				for _, it in pairs(bag.slots) do
					CheckItem(it, "Bags")
				end
			end
		end
	end

	return poleName, poleWhere, lureCount
end

local function GetFishTabLocationsForChar(char)
	if not char or not NS:IsFishTabAvailable() then return nil, nil end
	-- Use live per-character FishTabCharDB for the currently logged-in character so catches reflect immediately
	if char.guid == NS:GetCurrentGUID() and type(_G.FishTabCharDB) == "table" and type(_G.FishTabCharDB.locations) == "table" then
		local entry = _G.FishTabDB.characters[char.guid]
		return _G.FishTabCharDB.locations, (entry and entry.updatedAt) or time()
	end
	local entry = char.guid and _G.FishTabDB.characters[char.guid]
	if entry and type(entry.locations) == "table" then
		return entry.locations, entry.updatedAt
	end
	-- Fallback match by name if GUID key format differs
	local nameLower = (char.name or ""):lower()
	for _, e in pairs(_G.FishTabDB.characters) do
		if type(e) == "table" and type(e.name) == "string" and e.name:lower() == nameLower and type(e.locations) == "table" then
			return e.locations, e.updatedAt
		end
	end
	return nil, nil
end

local function ResolveFishMeta(itemKey, item)
	local cache = (type(_G.FishTabDB) == "table" and _G.FishTabDB.itemCache) or {}
	local cached = cache[itemKey] or (item and item.id and cache[item.id])
	local id = (item and item.id) or (cached and cached.id) or (type(itemKey) == "number" and itemKey) or nil
	local name = (item and item.name and item.name ~= "" and item.name)
		or (cached and cached.name and cached.name ~= "" and cached.name)
		or (id and NS:GetCachedItemName(id, item and item.link))
		or tostring(itemKey)
	local icon = (item and item.icon) or (cached and cached.icon)
		or (id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id))
		or "Interface\\Icons\\Trade_Fishing"
	local quality = (item and item.quality) or (cached and cached.quality) or 1
	return id, name, icon, quality
end

local function SummarizeCharFishing(char)
	local rank, maxRank = GetCharFishingSkill(char)
	local poleName, poleWhere, lureCount = InspectCharFishingGear(char)
	local locs, updatedAt = GetFishTabLocationsForChar(char)

	local totalAll, totalOpen, totalPool, getaways = 0, 0, 0, 0
	local zoneSet = {}
	local zoneCount = 0
	local fishMap = {}
	local uniqueFish = 0

	if locs then
		for _, loc in pairs(locs) do
			if type(loc) == "table" then
				local lAll = tonumber(loc.totalAll) or 0
				local lOpen = tonumber(loc.totalOpen) or 0
				local lPool = tonumber(loc.totalPool) or 0
				local lGet = tonumber(loc.getaways) or 0
				totalAll = totalAll + lAll
				totalOpen = totalOpen + lOpen
				totalPool = totalPool + lPool
				getaways = getaways + lGet

				if (lAll > 0 or lGet > 0) and loc.zone and loc.zone ~= "" and not zoneSet[loc.zone] then
					zoneSet[loc.zone] = true
					zoneCount = zoneCount + 1
				end

				for itemKey, it in pairs(loc.allItems or {}) do
					local cnt = tonumber(it and it.count) or 0
					if cnt > 0 then
						local id, name, icon, quality = ResolveFishMeta(itemKey, it)
						local fk = id or name:lower()
						local entry = fishMap[fk]
						if not entry then
							entry = { id = id, name = name, icon = icon, quality = quality, count = 0 }
							fishMap[fk] = entry
							uniqueFish = uniqueFish + 1
						end
						entry.count = entry.count + cnt
					end
				end
			end
		end
	end

	local topList = {}
	for _, f in pairs(fishMap) do
		table.insert(topList, f)
	end
	table.sort(topList, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.name < b.name
	end)

	local attempts = totalAll + getaways
	local missPct = (attempts > 0) and ((getaways / attempts) * 100) or 0
	local gearScore = (poleName and 2 or 0) + (lureCount > 0 and 1 or 0)

	return {
		char = char,
		name = char.name or "?",
		skill = rank,
		maxSkill = maxRank,
		poleName = poleName,
		poleWhere = poleWhere,
		lureCount = lureCount,
		gearScore = gearScore,
		catches = totalAll,
		openCatches = totalOpen,
		poolCatches = totalPool,
		getaways = getaways,
		missPct = missPct,
		zones = zoneCount,
		uniqueFish = uniqueFish,
		topList = topList,
		topCatch = topList[1],
		lastFished = (totalAll > 0 or getaways > 0) and (updatedAt or 0) or 0,
	}
end

local function QueryZoneSkillInfo(zone, subZone)
	local ft = _G.FishTab
	if ft and type(ft.GetLocationSkillInfo) == "function" then
		local ok, info = pcall(ft.GetLocationSkillInfo, ft, zone, subZone)
		if ok and type(info) == "table" then
			return info
		end
	end
	return { min = nil, noMiss = nil, known = false, minText = "?", noMissText = "?" }
end

local function BuildFishLedger(chars)
	if not NS:IsFishTabAvailable() then return {} end

	-- Aggregate locations across all recorded FishTab characters (using live FishTabCharDB for current char)
	local curGUID = NS:GetCurrentGUID()
	local aggLocs = {}

	local function MergeCharLocations(locs)
		if type(locs) ~= "table" then return end
		for locKey, loc in pairs(locs) do
			if type(loc) == "table" then
				local zone = loc.zone or "Unknown"
				local subZone = loc.subZone or ""
				local k = locKey or (zone .. "|" .. subZone)
				local dst = aggLocs[k]
				if not dst then
					dst = {
						zone = zone,
						subZone = subZone,
						totalAll = 0,
						totalOpen = 0,
						totalPool = 0,
						allItems = {},
						openItems = {},
						poolItems = {},
					}
					aggLocs[k] = dst
				end
				dst.totalAll = dst.totalAll + (tonumber(loc.totalAll) or 0)
				dst.totalOpen = dst.totalOpen + (tonumber(loc.totalOpen) or 0)
				dst.totalPool = dst.totalPool + (tonumber(loc.totalPool) or 0)

				local function MergeBucket(srcB, dstB)
					for itemKey, it in pairs(srcB or {}) do
						local cnt = tonumber(it and it.count) or 0
						if cnt > 0 then
							local id, name, icon, quality = ResolveFishMeta(itemKey, it)
							local fk = id or name:lower()
							local e = dstB[fk]
							if not e then
								e = { id = id, name = name, icon = icon, quality = quality, count = 0 }
								dstB[fk] = e
							end
							e.count = e.count + cnt
						end
					end
				end
				MergeBucket(loc.allItems, dst.allItems)
				MergeBucket(loc.openItems, dst.openItems)
				MergeBucket(loc.poolItems, dst.poolItems)
			end
		end
	end

	local mergedCurrent = false
	for guid, entry in pairs(_G.FishTabDB.characters) do
		if guid == curGUID and type(_G.FishTabCharDB) == "table" and type(_G.FishTabCharDB.locations) == "table" then
			MergeCharLocations(_G.FishTabCharDB.locations)
			mergedCurrent = true
		elseif type(entry) == "table" and type(entry.locations) == "table" then
			MergeCharLocations(entry.locations)
		end
	end
	if not mergedCurrent and type(_G.FishTabCharDB) == "table" and type(_G.FishTabCharDB.locations) == "table" then
		MergeCharLocations(_G.FishTabCharDB.locations)
	end

	-- Invert into per-fish records with ranked spots
	local fishMap = {}
	for _, loc in pairs(aggLocs) do
		local bucket, denom
		if ledgerSourceFilter == "open" then
			bucket = loc.openItems
			denom = loc.totalOpen
		elseif ledgerSourceFilter == "pool" then
			bucket = loc.poolItems
			denom = loc.totalPool
		else
			bucket = loc.allItems
			denom = loc.totalAll
		end

		if denom > 0 then
			local skillInfo = QueryZoneSkillInfo(loc.zone, loc.subZone)
			local spotLabel = (loc.subZone ~= "" and loc.subZone ~= loc.zone)
				and (loc.zone .. " · " .. loc.subZone)
				or loc.zone

			for fk, it in pairs(bucket) do
				local f = fishMap[fk]
				if not f then
					f = {
						id = it.id,
						name = it.name,
						icon = it.icon,
						quality = it.quality or 1,
						total = 0,
						totalOpen = 0,
						totalPool = 0,
						spots = {},
					}
					fishMap[fk] = f
				end
				f.total = f.total + it.count
				f.totalOpen = f.totalOpen + ((loc.openItems[fk] and loc.openItems[fk].count) or 0)
				f.totalPool = f.totalPool + ((loc.poolItems[fk] and loc.poolItems[fk].count) or 0)

				local rate = (it.count / denom) * 100
				table.insert(f.spots, {
					zone = loc.zone,
					subZone = loc.subZone,
					label = spotLabel,
					count = it.count,
					denom = denom,
					rate = rate,
					openCount = (loc.openItems[fk] and loc.openItems[fk].count) or 0,
					poolCount = (loc.poolItems[fk] and loc.poolItems[fk].count) or 0,
					skillInfo = skillInfo,
				})
			end
		end
	end

	local list = {}
	for _, f in pairs(fishMap) do
		table.sort(f.spots, function(a, b)
			if math.abs(a.rate - b.rate) > 0.05 then return a.rate > b.rate end
			if a.count ~= b.count then return a.count > b.count end
			return a.label < b.label
		end)
		local best = f.spots[1]
		f.bestSpot = best and best.label or "--"
		f.bestRate = best and best.rate or 0
		f.bestSkillInfo = best and best.skillInfo or { min = nil, noMiss = nil, minText = "?", noMissText = "?" }

		if f.totalOpen > 0 and f.totalPool > 0 then
			f.source = "Both"
		elseif f.totalPool > 0 then
			f.source = "Pool"
		else
			f.source = "Open"
		end

		-- Evaluate how many visible alts can fish the best spot
		local noMissCount, canFishCount = 0, 0
		local altReadiness = {}
		local reqMin = f.bestSkillInfo.min
		local reqNoMiss = f.bestSkillInfo.noMiss
		for _, char in ipairs(chars) do
			local rank = GetCharFishingSkill(char)
			if rank > 0 then
				local status = "low"
				if reqNoMiss and rank >= reqNoMiss then
					noMissCount = noMissCount + 1
					canFishCount = canFishCount + 1
					status = "nomiss"
				elseif reqMin and rank >= reqMin then
					canFishCount = canFishCount + 1
					status = "canfish"
				elseif not reqMin and not reqNoMiss then
					canFishCount = canFishCount + 1
					status = "unknown"
				end
				table.insert(altReadiness, { char = char, rank = rank, status = status })
			end
		end
		table.sort(altReadiness, function(a, b)
			if a.rank ~= b.rank then return a.rank > b.rank end
			return (a.char.name or "") < (b.char.name or "")
		end)
		f.noMissAlts = noMissCount
		f.canFishAlts = canFishCount
		f.altReadiness = altReadiness

		table.insert(list, f)
	end

	return list
end

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	-- Sub-tab buttons
	local subTabs = {
		{ id = "summary", label = "Alt Summary",   w = 96 },
		{ id = "ledger",  label = "Where to Fish", w = 104 },
	}
	f.subButtons = {}
	local x = 0
	for _, st in ipairs(subTabs) do
		local btn = NS:CreatePillButton(f, st.label, st.w, 26, function()
			currentSubTab = st.id
			Page:Refresh()
		end)
		btn:SetPoint("TOPLEFT", f, "TOPLEFT", x, 0)
		f.subButtons[st.id] = btn
		x = x + st.w + 4
	end

	-- Source filter pills (only shown on "Where to Fish")
	local srcFilters = {
		{ id = "all",  label = "All",        w = 42 },
		{ id = "open", label = "Open Water", w = 82 },
		{ id = "pool", label = "Pools",      w = 52 },
	}
	f.srcButtons = {}
	local rx = 0
	for i = #srcFilters, 1, -1 do
		local sf = srcFilters[i]
		local btn = NS:CreatePillButton(f, sf.label, sf.w, 26, function()
			ledgerSourceFilter = sf.id
			Page:Refresh()
		end)
		btn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -rx, 0)
		btn:Hide()
		f.srcButtons[sf.id] = btn
		rx = rx + sf.w + 4
	end

	-- Table Card Container
	local card = CreateFrame("Frame", nil, f)
	card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -36)
	card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)
	f.card = card

	local headerClip = CreateFrame("ScrollFrame", nil, card)
	headerClip:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
	headerClip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -11, -1)
	headerClip:SetHeight(30)
	NS:ApplySolidBG(headerClip, Theme.BG_HEADER)

	local headerRow = CreateFrame("Frame", nil, headerClip)
	headerRow:SetSize(800, 30)
	headerClip:SetScrollChild(headerRow)

	local hDiv = card:CreateTexture(nil, "BORDER")
	hDiv:SetTexture("Interface\\Buttons\\WHITE8x8")
	hDiv:SetVertexColor(Theme.BORDER[1], Theme.BORDER[2], Theme.BORDER[3], Theme.BORDER[4])
	hDiv:SetPoint("TOPLEFT", headerClip, "BOTTOMLEFT", 0, 0)
	hDiv:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -31)
	hDiv:SetHeight(1)

	f.headerClip = headerClip
	f.headerRow = headerRow
	f.headerButtons = {}

	local scrollWrap = NS:CreateScrollContainer(card, true)
	scrollWrap:SetPoint("TOPLEFT", headerClip, "BOTTOMLEFT", 0, -2)
	scrollWrap:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -2, 2)
	scrollWrap.onHorizontalScroll = function(offset)
		headerClip:SetHorizontalScroll(offset)
	end
	f.scrollWrap = scrollWrap
	f.rows = {}

	f.emptyText = NS:CreateText(card, 12, Theme.TEXT_MUTED, "CENTER")
	f.emptyText:SetPoint("LEFT", card, "LEFT", 24, 0)
	f.emptyText:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	f.emptyText:Hide()

	self.ui = f
	return f
end

local function LayoutHeaders(f, cols, activeKey, isAsc, onSortClick)
	for _, b in ipairs(f.headerButtons) do b:Hide() end
	local x = 8
	for i, col in ipairs(cols) do
		local btn = f.headerButtons[i]
		if not btn then
			btn = CreateFrame("Button", nil, f.headerRow)
			btn.label = NS:CreateText(btn, 11, Theme.TEXT_MUTED, "LEFT")
			btn.label:SetAllPoints(btn)
			f.headerButtons[i] = btn
		end
		btn:ClearAllPoints()
		btn:SetPoint("TOPLEFT", f.headerRow, "TOPLEFT", x, 0)
		btn:SetSize(col.w, 30)
		btn.label:SetJustifyH(col.align or "LEFT")
		local arrow = (activeKey == col.key) and (isAsc and " ^" or " v") or ""
		btn.label:SetText(col.label .. arrow)
		btn:SetScript("OnClick", function() onSortClick(col.key) end)
		btn:Show()
		x = x + col.w + 6
	end
	local totalW = x + 6
	f.headerRow:SetWidth(math.max(totalW, math.max(1, f.headerClip:GetWidth())))
	return totalW
end

local function EnsureTableRow(f, idx, cols, rowH)
	local row = f.rows[idx]
	if not row then
		row = CreateFrame("Button", nil, f.scrollWrap.content)
		row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
		row.cells = {}
		f.rows[idx] = row
	end
	row:SetHeight(rowH)
	local cx = 8
	for cIdx, col in ipairs(cols) do
		local fs = row.cells[cIdx]
		if not fs then
			fs = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
			fs:SetWordWrap(false)
			row.cells[cIdx] = fs
		end
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", row, "LEFT", cx, 0)
		fs:SetSize(col.w, rowH)
		fs:SetJustifyH(col.align or "LEFT")
		fs:Show()
		cx = cx + col.w + 6
	end
	for cIdx = #cols + 1, #row.cells do
		row.cells[cIdx]:Hide()
	end
	return row
end

function Page:Refresh(subTabArg)
	local f = self.ui
	if not f then return end
	if type(subTabArg) == "string" and (subTabArg == "summary" or subTabArg == "ledger") then
		currentSubTab = subTabArg
	end

	for id, btn in pairs(f.subButtons) do
		btn:SetActive(id == currentSubTab)
	end
	for id, btn in pairs(f.srcButtons) do
		btn:SetShown(currentSubTab == "ledger")
		btn:SetActive(id == ledgerSourceFilter)
	end

	local chars = NS:GetSortedCharacters("level", false)
	local rowH = 30

	if currentSubTab == "summary" then
		local totalW = LayoutHeaders(f, SUMMARY_COLS, summarySortKey, summarySortAsc, function(key)
			if summarySortKey == key then
				summarySortAsc = not summarySortAsc
			else
				summarySortKey = key
				summarySortAsc = (key == "name" or key == "topCatch")
			end
			Page:Refresh()
		end)

		local entries = {}
		for _, char in ipairs(chars) do
			table.insert(entries, SummarizeCharFishing(char))
		end

		table.sort(entries, function(a, b)
			local av, bv
			if summarySortKey == "name" then av, bv = a.name:lower(), b.name:lower()
			elseif summarySortKey == "skill" then av, bv = a.skill, b.skill
			elseif summarySortKey == "gear" then av, bv = a.gearScore, b.gearScore
			elseif summarySortKey == "catches" then av, bv = a.catches, b.catches
			elseif summarySortKey == "split" then av, bv = a.poolCatches, b.poolCatches
			elseif summarySortKey == "missPct" then av, bv = a.missPct, b.missPct
			elseif summarySortKey == "zones" then av, bv = a.zones, b.zones
			elseif summarySortKey == "topCatch" then av, bv = (a.topCatch and a.topCatch.name:lower() or ""), (b.topCatch and b.topCatch.name:lower() or "")
			elseif summarySortKey == "lastFished" then av, bv = a.lastFished, b.lastFished
			else av, bv = a.catches, b.catches end
			if av ~= bv then
				if summarySortAsc then return av < bv else return av > bv end
			end
			return a.name:lower() < b.name:lower()
		end)

		f.emptyText:SetText("No characters recorded yet.")
		f.emptyText:SetShown(#entries == 0)

		local y = 0
		for i, e in ipairs(entries) do
			local row = EnsureTableRow(f, i, SUMMARY_COLS, rowH)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
			local baseAlpha = (i % 2 == 0) and 0.55 or 0.18
			row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)

			local dot = (e.char.faction == "Alliance") and "|cff4a90f2*|r " or "|cffe54747*|r "
			row.cells[1]:SetText(dot .. NS:ColorizeClass(e.name, e.char.classFile))

			if e.skill > 0 then
				row.cells[2]:SetText(string.format("%s%d|r|cff666d7a/%d|r", GetSkillColorHex(e.skill), e.skill, e.maxSkill))
			else
				row.cells[2]:SetText("|cff555d6b--|r")
			end

			local gearParts = {}
			if e.poleName then
				table.insert(gearParts, (e.poleWhere == "Equipped") and "|cff00d99bRod|r" or "|cffffd740Rod|r")
			end
			if e.lureCount > 0 then
				table.insert(gearParts, "|cff4fc3f7" .. e.lureCount .. "L|r")
			end
			row.cells[3]:SetText(#gearParts > 0 and table.concat(gearParts, " ") or "|cff555d6b--|r")

			row.cells[4]:SetText(e.catches > 0 and ("|cffffffff" .. BreakUpLargeNumbers(e.catches) .. "|r") or "|cff555d6b0|r")

			if e.catches > 0 then
				row.cells[5]:SetText(string.format("|cffffffff%d|r |cff666d7a/|r |cff4fc3f7%d|r", e.openCatches, e.poolCatches))
			else
				row.cells[5]:SetText("|cff555d6b--|r")
			end

			if (e.catches + e.getaways) > 0 then
				local mCol = (e.missPct == 0 and "|cff00d99b") or (e.missPct < 10 and "|cffffd740") or "|cffeb4f4f"
				row.cells[6]:SetText(string.format("%s%.0f%%|r", mCol, e.missPct))
			else
				row.cells[6]:SetText("|cff555d6b--|r")
			end

			row.cells[7]:SetText(e.zones > 0 and ("|cffffffff" .. e.zones .. "|r") or "|cff555d6b0|r")

			if e.topCatch then
				local qHex = QUALITY_HEX[e.topCatch.quality or 1] or "ffffff"
				local icTag = string.format("|T%s:14:14:0:0:64:64:4:60:4:60|t ", tostring(e.topCatch.icon or "Interface\\Icons\\Trade_Fishing"))
				row.cells[8]:SetText(string.format("%s|cff%s%s|r |cff8892a4(%d)|r", icTag, qHex, e.topCatch.name, e.topCatch.count))
			else
				row.cells[8]:SetText("|cff555d6b--|r")
			end

			row.cells[9]:SetText(e.lastFished > 0 and NS:FormatTimeAgo(e.lastFished) or "|cff555d6b--|r")

			row:SetScript("OnEnter", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddDoubleLine(NS:ColorizeClass(e.name, e.char.classFile), e.skill > 0 and string.format("%sFishing %d/%d|r", GetSkillColorHex(e.skill), e.skill, e.maxSkill) or "|cff666d7aNo Fishing|r")
				if e.poleName then
					GameTooltip:AddDoubleLine("Fishing Pole:", string.format("|cffffffff%s|r |cff8892a4(%s)|r", e.poleName, e.poleWhere or ""), 0.65, 0.70, 0.78, 1, 1, 1)
				end
				if e.lureCount > 0 then
					GameTooltip:AddDoubleLine("Lures in Bags:", "|cff4fc3f7" .. e.lureCount .. "|r", 0.65, 0.70, 0.78, 1, 1, 1)
				end
				if e.catches > 0 or e.getaways > 0 then
					GameTooltip:AddLine(" ")
					GameTooltip:AddDoubleLine("Total Catches:", "|cffffffff" .. BreakUpLargeNumbers(e.catches) .. "|r", 0.65, 0.70, 0.78, 1, 1, 1)
					GameTooltip:AddDoubleLine("Open Water / Pools:", string.format("|cffffffff%d|r / |cff4fc3f7%d|r", e.openCatches, e.poolCatches), 0.65, 0.70, 0.78, 1, 1, 1)
					GameTooltip:AddDoubleLine("Getaways:", string.format("|cffffffff%d|r (%.1f%%)", e.getaways, e.missPct), 0.65, 0.70, 0.78, 1, 1, 1)
					GameTooltip:AddDoubleLine("Zones / Unique Fish:", string.format("|cffffffff%d|r zones · |cffffffff%d|r fish", e.zones, e.uniqueFish), 0.65, 0.70, 0.78, 1, 1, 1)
					if #e.topList > 0 then
						GameTooltip:AddLine(" ")
						GameTooltip:AddLine("Top Catches:", 0.0, 0.85, 0.61)
						local maxTop = math.min(#e.topList, 5)
						for tIdx = 1, maxTop do
							local tf = e.topList[tIdx]
							local qHex = QUALITY_HEX[tf.quality or 1] or "ffffff"
							local pct = (e.catches > 0) and ((tf.count / e.catches) * 100) or 0
							local icTag = string.format("|T%s:14:14:0:0:64:64:4:60:4:60|t ", tostring(tf.icon or "Interface\\Icons\\Trade_Fishing"))
							GameTooltip:AddDoubleLine(icTag .. "|cff" .. qHex .. tf.name .. "|r", string.format("|cffffffff%d|r |cff8892a4(%.1f%%)|r", tf.count, pct), 1, 1, 1, 1, 1, 1)
						end
					end
				else
					GameTooltip:AddLine(" ")
					GameTooltip:AddLine("No FishTab catches recorded on this character yet.", 0.65, 0.70, 0.78)
				end
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Click to inspect character", 0.0, 0.85, 0.61)
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
				GameTooltip:Hide()
			end)
			row:SetScript("OnClick", function()
				NS:InspectCharacter(e.char.guid, "containers")
			end)

			row:Show()
			y = y + rowH
		end

		for i = #entries + 1, #f.rows do
			f.rows[i]:Hide()
		end
		f.scrollWrap:UpdateScroll(y + 8, totalW)
		return
	end

	-- "Where to Fish" account-wide fish & zone ledger
	local totalW = LayoutHeaders(f, LEDGER_COLS, ledgerSortKey, ledgerSortAsc, function(key)
		if ledgerSortKey == key then
			ledgerSortAsc = not ledgerSortAsc
		else
			ledgerSortKey = key
			ledgerSortAsc = (key == "name" or key == "bestSpot" or key == "source")
		end
		Page:Refresh()
	end)

	local fishList = BuildFishLedger(chars)
	table.sort(fishList, function(a, b)
		local av, bv
		if ledgerSortKey == "name" then av, bv = a.name:lower(), b.name:lower()
		elseif ledgerSortKey == "total" then av, bv = a.total, b.total
		elseif ledgerSortKey == "bestSpot" then av, bv = a.bestSpot:lower(), b.bestSpot:lower()
		elseif ledgerSortKey == "bestRate" then av, bv = a.bestRate, b.bestRate
		elseif ledgerSortKey == "source" then av, bv = a.source, b.source
		elseif ledgerSortKey == "skillReq" then av, bv = (a.bestSkillInfo.noMiss or a.bestSkillInfo.min or 0), (b.bestSkillInfo.noMiss or b.bestSkillInfo.min or 0)
		elseif ledgerSortKey == "readyAlts" then av, bv = a.noMissAlts, b.noMissAlts
		else av, bv = a.total, b.total end
		if av ~= bv then
			if ledgerSortAsc then return av < bv else return av > bv end
		end
		return a.name:lower() < b.name:lower()
	end)

	f.emptyText:SetText("No FishTab catches recorded yet for this filter. Go fish with FishTab active to populate your account-wide ledger.")
	f.emptyText:SetShown(#fishList == 0)

	local y = 0
	for i, item in ipairs(fishList) do
		local row = EnsureTableRow(f, i, LEDGER_COLS, rowH)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
		row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
		local baseAlpha = (i % 2 == 0) and 0.55 or 0.18
		row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)

		local qHex = QUALITY_HEX[item.quality or 1] or "ffffff"
		local icTag = string.format("|T%s:15:15:0:0:64:64:4:60:4:60|t ", tostring(item.icon or "Interface\\Icons\\Trade_Fishing"))
		row.cells[1]:SetText(string.format("%s|cff%s%s|r", icTag, qHex, item.name))
		row.cells[2]:SetText("|cffffffff" .. BreakUpLargeNumbers(item.total) .. "|r")
		row.cells[3]:SetText("|cffd9e0eb" .. item.bestSpot .. "|r")

		local rateCol = (item.bestRate >= 30 and "|cff00d99b") or (item.bestRate >= 15 and "|cffffd740") or "|cffd9e0eb"
		row.cells[4]:SetText(string.format("%s%.1f%%|r", rateCol, item.bestRate))

		local srcCol = (item.source == "Pool" and "|cff4fc3f7") or (item.source == "Both" and "|cffffd740") or "|cff99a5b8"
		row.cells[5]:SetText(srcCol .. item.source .. "|r")

		local si = item.bestSkillInfo
		if si and (si.min or si.noMiss) then
			row.cells[6]:SetText(string.format("|cff99a5b8%s|r / |cffffffff%s|r", si.minText or "?", si.noMissText or "?"))
		else
			row.cells[6]:SetText("|cff555d6b?|r")
		end

		if item.noMissAlts > 0 then
			row.cells[7]:SetText(string.format("|cff00d99b%d|r |cff666d7ano-miss|r", item.noMissAlts))
		elseif item.canFishAlts > 0 then
			row.cells[7]:SetText(string.format("|cffffd740%d|r |cff666d7acan fish|r", item.canFishAlts))
		else
			row.cells[7]:SetText("|cff555d6b0|r")
		end

		row:SetScript("OnEnter", function(self)
			self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddDoubleLine(icTag .. "|cff" .. qHex .. item.name .. "|r", "|cffffffff" .. BreakUpLargeNumbers(item.total) .. " caught|r")
			GameTooltip:AddDoubleLine("Open Water / Pools:", string.format("|cffffffff%d|r / |cff4fc3f7%d|r", item.totalOpen, item.totalPool), 0.65, 0.70, 0.78, 1, 1, 1)

			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Best Recorded Spots:", 0.0, 0.85, 0.61)
			local maxSpots = math.min(#item.spots, 5)
			for sIdx = 1, maxSpots do
				local sp = item.spots[sIdx]
				local reqStr = (sp.skillInfo and sp.skillInfo.noMiss) and (" |cff8892a4(No-miss " .. sp.skillInfo.noMissText .. ")|r") or ""
				GameTooltip:AddDoubleLine(
					"  " .. sp.label .. reqStr,
					string.format("|cff00d99b%.1f%%|r |cff8892a4(%d/%d)|r", sp.rate, sp.count, sp.denom),
					0.90, 0.93, 0.97, 1, 1, 1
				)
			end

			if #item.altReadiness > 0 then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Alts for Best Spot (" .. item.bestSpot .. "):", 0.0, 0.85, 0.61)
				local maxAlts = math.min(#item.altReadiness, 6)
				for aIdx = 1, maxAlts do
					local ar = item.altReadiness[aIdx]
					local tag
					if ar.status == "nomiss" then
						tag = "|cff00d99bNo-miss|r"
					elseif ar.status == "canfish" then
						tag = "|cffffd740Needs lure|r"
					elseif ar.status == "low" then
						tag = "|cffeb4f4fToo low|r"
					else
						tag = "|cff99a5b8Skill " .. ar.rank .. "|r"
					end
					GameTooltip:AddDoubleLine(
						"  " .. NS:ColorizeClass(ar.char.name, ar.char.classFile) .. " |cff8892a4(" .. ar.rank .. ")|r",
						tag,
						1, 1, 1, 1, 1, 1
					)
				end
			end

			if _G.FishTab and type(_G.FishTab.ToggleManualWindow) == "function" then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Click to open FishTab HUD", 0.0, 0.85, 0.61)
			end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function(self)
			self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
			GameTooltip:Hide()
		end)
		row:SetScript("OnClick", function()
			if _G.FishTab and type(_G.FishTab.ToggleManualWindow) == "function" then
				pcall(_G.FishTab.ToggleManualWindow, _G.FishTab)
			end
		end)

		row:Show()
		y = y + rowH
	end

	for i = #fishList + 1, #f.rows do
		f.rows[i]:Hide()
	end
	f.scrollWrap:UpdateScroll(y + 8, totalW)
end

NS:RegisterPage("fishtab", Page)
