local _, NS = ...
local Theme = NS.Theme

local Page = {}
local currentSubTab = "summary"
local sortKey = "level"
local sortAsc = false
local showZeroCurrencies = false

local function SyncSortFromSettings()
	if AltTabDB and AltTabDB.settings then
		if AltTabDB.settings.sortKey then sortKey = AltTabDB.settings.sortKey end
		if AltTabDB.settings.sortAsc ~= nil then sortAsc = AltTabDB.settings.sortAsc end
	end
end

local function SaveSortToSettings()
	if AltTabDB and AltTabDB.settings then
		AltTabDB.settings.sortKey = sortKey
		AltTabDB.settings.sortAsc = sortAsc
	end
end

local COLUMNS = {
	summary = {
		{ key = "name",         label = "Character",  w = 142, align = "LEFT" },
		{ key = "level",        label = "Lvl",        w = 38,  align = "CENTER" },
		{ key = "avgItemLevel", label = "iLvl",       w = 40,  align = "CENTER" },
		{ key = "durability",   label = "Dur",        w = 42,  align = "CENTER" },
		{ key = "restXP",       label = "Rested",     w = 50,  align = "CENTER" },
		{ key = "worldBuffs",   label = "Buffs",      w = 94,  align = "LEFT" },
		{ key = "money",        label = "Gold",       w = 104, align = "RIGHT" },
		{ key = "zone",         label = "Location",   w = 104, align = "LEFT" },
		{ key = "bindLocation", label = "Hearth",     w = 98,  align = "LEFT" },
		{ key = "lastSeen",     label = "Last Seen",  w = 62,  align = "RIGHT" },
	},
	bags = {
		{ key = "name",      label = "Character",  w = 155, align = "LEFT" },
		{ key = "bagSlots",  label = "Bags",       w = 128, align = "CENTER" },
		{ key = "bagFree",   label = "Free Bags",  w = 76,  align = "CENTER" },
		{ key = "bankSlots", label = "Bank",       w = 155, align = "CENTER" },
		{ key = "bankFree",  label = "Free Bank",  w = 76,  align = "CENTER" },
	},
	professions = {
		{ key = "name",     label = "Character", w = 155, align = "LEFT" },
		{ key = "prof1",    label = "Prof 1",    w = 96,  align = "LEFT" },
		{ key = "prof2",    label = "Prof 2",    w = 96,  align = "LEFT" },
		{ key = "cooking",  label = "Cooking",   w = 70,  align = "CENTER" },
		{ key = "firstAid", label = "First Aid", w = 70,  align = "CENTER" },
		{ key = "fishing",  label = "Fishing",   w = 70,  align = "CENTER" },
	},
	activity = {
		{ key = "name",     label = "Character",   w = 155, align = "LEFT" },
		{ key = "mails",    label = "Mail",        w = 52,  align = "CENTER" },
		{ key = "auctions", label = "Auctions",    w = 62,  align = "CENTER" },
		{ key = "quests",   label = "Quests",      w = 58,  align = "CENTER" },
		{ key = "lockouts", label = "Lockouts",    w = 66,  align = "CENTER" },
		{ key = "played",   label = "Played",      w = 88,  align = "RIGHT" },
		{ key = "guildName",label = "Guild",       w = 155, align = "LEFT" },
	},
}

local function GetProfRankColorHex(rank)
	rank = tonumber(rank) or 0
	if rank >= 300 then
		return "|cff00d99b" -- Emerald (300+)
	elseif rank >= 225 then
		return "|cffffd740" -- Yellow (225-299)
	elseif rank >= 150 then
		return "|cffff9b42" -- Orange (150-224)
	elseif rank >= 75 then
		return "|cffeb4f4f" -- Red (75-149)
	else
		return "|cff99a5b8" -- Grey (0-74)
	end
end

local PROF_ICONS = {
	["alchemy"]        = "Interface\\Icons\\Trade_Alchemy",
	["blacksmithing"]  = "Interface\\Icons\\Trade_BlackSmithing",
	["enchanting"]     = "Interface\\Icons\\Trade_Engraving",
	["engineering"]    = "Interface\\Icons\\Trade_Engineering",
	["herbalism"]      = "Interface\\Icons\\Trade_Herbalism",
	["leatherworking"] = "Interface\\Icons\\Trade_LeatherWorking",
	["mining"]         = "Interface\\Icons\\Trade_Mining",
	["skinning"]       = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
	["tailoring"]      = "Interface\\Icons\\Trade_Tailoring",
	["cooking"]        = "Interface\\Icons\\INV_Misc_Food_15",
	["first aid"]      = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
	["fishing"]        = "Interface\\Icons\\Trade_Fishing",
}

local function FormatProf(p)
	if not p or not p.name then return "|cff555d6b--|r" end
	local rank = p.rank or 0
	local icon = p.icon or PROF_ICONS[p.name:lower()] or "Interface\\Icons\\INV_Misc_QuestionMark"
	local iconTag = string.format("|T%s:15:15:0:0:64:64:4:60:4:60|t", tostring(icon))
	return string.format("%s  %s%d|r|cff666d7a/%d|r", iconTag, GetProfRankColorHex(rank), rank, p.maxRank or 0)
end

local function FormatProfShort(p)
	if not p or not p.rank or p.rank == 0 then return "|cff555d6b--|r" end
	return string.format("%s%d|r|cff666d7a/%d|r", GetProfRankColorHex(p.rank), p.rank, p.maxRank or 0)
end

local function GetRestedColorHex(pct, totalRest, maxRest, isFull)
	pct = tonumber(pct) or 0
	if isFull or pct >= 150 then
		return "|cff00d99b" -- Green (150%+ or at cap)
	elseif pct >= 100 then
		return "|cffffd740" -- Yellow (100-149%)
	elseif pct >= 50 then
		return "|cffff9b42" -- Orange (50-99%)
	elseif pct >= 10 then
		return "|cffeb4f4f" -- Red (10-49%)
	else
		return "|cff99a5b8" -- Grey (0-9%)
	end
end

local function GetFreeSlotColorHex(free)
	free = tonumber(free) or 0
	if free <= 4 then
		return "|cffeb4f4f" -- Red (0-4 free)
	elseif free <= 10 then
		return "|cffff9b42" -- Orange (5-10 free)
	elseif free <= 20 then
		return "|cffffd740" -- Yellow (11-20 free)
	else
		return "|cff00d99b" -- Green (21+ free)
	end
end

local function GetCellValue(char, key)
	if key == "name" then
		local dot = (char.faction == "Alliance") and "|cff4a90f2*|r " or "|cffe54747*|r "
		return dot .. NS:ColorizeClass(char.name, char.classFile)
	elseif key == "level" then
		local lvl = char.level or 1
		local maxLevel = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 60
		if lvl >= maxLevel then
			return string.format("|cffffffff%d|r", lvl)
		end
		local frac = math.min(0.99, (char.xp or 0) / math.max(1, char.xpMax or 1))
		return string.format("|cffffffff%.1f|r", lvl + frac)
	elseif key == "avgItemLevel" then
		return (char.avgItemLevel and char.avgItemLevel > 0) and string.format("|cffffd740%.1f|r", char.avgItemLevel) or "|cff555d6b--|r"
	elseif key == "durability" then
		if char.durability == nil then
			return "|cff555d6b--|r"
		end
		local broken = char.brokenCount or 0
		local col = NS:GetDurabilityColorHex(char.durability, broken)
		local warn = (broken > 0) and "!" or ""
		return string.format("%s%d%%%s|r", col, char.durability, warn)
	elseif key == "restXP" then
		local maxLevel = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 60
		if (char.level or 1) >= maxLevel then
			return "|cff555d6bMax|r"
		end
		local pct, totalRest, maxRest, _, _, isFull = NS:GetCharacterRestedInfo(char)
		local col = GetRestedColorHex(pct, totalRest, maxRest, isFull)
		local warn = (not char.isResting and not isFull) and " |cffffd740!|r" or ""
		return col .. pct .. "%|r" .. warn
	elseif key == "worldBuffs" then
		local buffs, minRem, allBooned = NS:GetCharacterWorldBuffs(char)
		if #buffs == 0 then
			return "|cff555d6b--|r"
		end
		local maxIcons = (#buffs <= 3) and #buffs or 2
		local parts = {}
		for i = 1, maxIcons do
			local ic = buffs[i].icon or "Interface\\Icons\\INV_Misc_QuestionMark"
			parts[#parts + 1] = string.format("|T%s:14:14:0:0:64:64:4:60:4:60|t", tostring(ic))
		end
		if #buffs > maxIcons then
			parts[#parts + 1] = string.format("|cff99a5b8+%d|r", #buffs - maxIcons)
		end
		local col = NS:GetWorldBuffColorHex(minRem, allBooned)
		local timerStr
		if minRem and minRem > 0 then
			timerStr = col .. NS:FormatBuffTimerCompact(minRem) .. "|r"
		elseif allBooned then
			timerStr = "|cff4fc3f7Boon|r"
		else
			timerStr = ""
		end
		if timerStr ~= "" then
			return table.concat(parts, "") .. " " .. timerStr
		end
		return table.concat(parts, "")
	elseif key == "money" then
		return NS:FormatMoney(char.money)
	elseif key == "zone" then
		return (char.zone and char.zone ~= "") and char.zone or "|cff555d6b--|r"
	elseif key == "bindLocation" then
		if not char.bindLocation or char.bindLocation == "" then
			return "|cff555d6b--|r"
		end
		local rem = (char.hearthExpiresAt or 0) - time()
		if rem > 0 then
			return char.bindLocation .. " |cffffd740[CD]|r"
		end
		return char.bindLocation
	elseif key == "lastSeen" then
		if char.guid == NS:GetCurrentGUID() then
			return "|cff00d99bOnline|r"
		end
		return NS:FormatTimeAgo(char.lastSeen)
	elseif key == "bagSlots" then
		local parts = {}
		local lastBag = (char.bags and char.bags[5] and (char.bags[5].size or 0) > 0) and 5 or 4
		for bagID = 0, lastBag do
			local sz = (char.bags and char.bags[bagID] and char.bags[bagID].size) or 0
			if sz > 0 then
				table.insert(parts, "|cffffffff" .. sz .. "|r")
			else
				table.insert(parts, "|cff555d6b0|r")
			end
		end
		return table.concat(parts, "|cff666d7a/|r")
	elseif key == "bagFree" then
		local free = char.bagFree or 0
		local total = char.bagSlots or 0
		return string.format("%s%d|r|cff666d7a / %d|r", GetFreeSlotColorHex(free), free, total)
	elseif key == "bankSlots" then
		if not char.bankVisited then return "|cff555d6bNot visited|r" end
		local lastBank = 12
		if char.bank then
			if char.bank[14] and (char.bank[14].size or 0) > 0 then lastBank = 14
			elseif char.bank[13] and (char.bank[13].size or 0) > 0 then lastBank = 13 end
		end
		local parts = {}
		for bagID = 6, lastBank do
			local sz = (char.bank and char.bank[bagID] and char.bank[bagID].size) or 0
			if sz > 0 then
				table.insert(parts, "|cffffffff" .. sz .. "|r")
			else
				table.insert(parts, "|cff555d6b0|r")
			end
		end
		return table.concat(parts, "|cff666d7a/|r")
	elseif key == "bankFree" then
		if not char.bankVisited then return "|cff555d6b--|r" end
		local free = char.bankFree or 0
		local total = char.bankSlots or 0
		return string.format("%s%d|r|cff666d7a / %d|r", GetFreeSlotColorHex(free), free, total)
	elseif key == "prof1" then
		return FormatProf(char.professions and char.professions.prof1)
	elseif key == "prof2" then
		return FormatProf(char.professions and char.professions.prof2)
	elseif key == "cooking" then
		return FormatProfShort(char.professions and char.professions.cooking)
	elseif key == "firstAid" then
		return FormatProfShort(char.professions and char.professions.firstAid)
	elseif key == "fishing" then
		return FormatProfShort(char.professions and char.professions.fishing)
	elseif key == "mails" then
		local n = char.mails and #char.mails or 0
		return n > 0 and ("|cff00d99b" .. n .. "|r") or "|cff555d6b0|r"
	elseif key == "auctions" then
		local n = NS:GetActiveAuctionCount(char)
		return n > 0 and ("|cffffd740" .. n .. "|r") or "|cff555d6b0|r"
	elseif key == "quests" then
		local n = char.quests and #char.quests or 0
		return tostring(n)
	elseif key == "lockouts" then
		local n = NS:GetActiveLockoutCount(char)
		return n > 0 and ("|cffffd740" .. n .. "|r") or "|cff555d6b0|r"
	elseif key == "played" then
		return NS:FormatDuration(char.played)
	elseif key == "guildName" then
		return char.guildName and ("|cff00d99b" .. char.guildName .. "|r") or "|cff555d6b--|r"
	end
	return "--"
end

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	-- Sub-tab bar
	local subTabs = {
		{ id = "summary",     label = "Summary",     w = 72 },
		{ id = "bags",        label = "Bags & Bank", w = 84 },
		{ id = "professions", label = "Professions", w = 80 },
		{ id = "currencies",  label = "Currencies",  w = 78 },
		{ id = "activity",    label = "Activity",    w = 66 },
		{ id = "cooldowns",   label = "Cooldowns",   w = 78 },
		{ id = "alerts",      label = "Alerts",      w = 80 },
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

	f.zeroCurrToggle = NS:CreatePillButton(f, "Show Zeroes", 96, 26, function()
		showZeroCurrencies = not showZeroCurrencies
		Page:Refresh()
	end)
	f.zeroCurrToggle:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.zeroCurrToggle:Hide()

	-- Table Card Container
	local card = CreateFrame("Frame", nil, f)
	card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -36)
	card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)
	f.card = card

	-- Column Header Row (clips cleanly & scrolls horizontally in sync with body)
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

	-- Scrollable Rows (vertical + horizontal scrollbars)
	local scrollWrap = NS:CreateScrollContainer(card, true)
	scrollWrap:SetPoint("TOPLEFT", headerClip, "BOTTOMLEFT", 0, -2)
	scrollWrap:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -2, 2)
	scrollWrap.onHorizontalScroll = function(offset)
		headerClip:SetHorizontalScroll(offset)
	end
	f.scrollWrap = scrollWrap
	f.rows = {}
	f.alertRows = {}
	f.cdRows = {}
	f.currRows = {}

	f.emptyAlerts = NS:CreateText(card, 12, Theme.TEXT_MUTED, "CENTER")
	f.emptyAlerts:SetPoint("CENTER")
	f.emptyAlerts:SetText("All clear — no active alerts across your characters.")
	f.emptyAlerts:Hide()

	f.emptyCooldowns = NS:CreateText(card, 12, Theme.TEXT_MUTED, "CENTER")
	f.emptyCooldowns:SetPoint("LEFT", card, "LEFT", 24, 0)
	f.emptyCooldowns:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	f.emptyCooldowns:SetText("No cooldowns recorded yet. Open a profession window or log in on an alt with a tracked cooldown (such as Dedicated Study) to track it.")
	f.emptyCooldowns:Hide()

	f.emptyCurrencies = NS:CreateText(card, 12, Theme.TEXT_MUTED, "CENTER")
	f.emptyCurrencies:SetPoint("CENTER")
	f.emptyCurrencies:SetText("No currencies earned across your characters yet.")
	f.emptyCurrencies:Hide()

	self.ui = f

	-- Refresh live timers (such as online World Buff countdowns) while Overview is visible
	f:SetScript("OnShow", function(self)
		if self.liveTicker then self.liveTicker:Cancel() end
		self.liveTicker = C_Timer.NewTicker(15, function()
			if self:IsShown() then
				Page:Refresh()
			end
		end)
	end)
	f:SetScript("OnHide", function(self)
		if self.liveTicker then
			self.liveTicker:Cancel()
			self.liveTicker = nil
		end
	end)

	return f
end

local function AddWorldBuffLinesToTooltip(tooltip, char, standalone)
	local buffs, _, _, isOnline = NS:GetCharacterWorldBuffs(char)
	if #buffs == 0 then return false end

	if standalone then
		tooltip:AddDoubleLine(
			NS:ColorizeClass(char.name, char.classFile),
			string.format("|cff00d99bWorld Buffs (%d)|r", #buffs)
		)
		if isOnline then
			tooltip:AddLine("Online — timers ticking live", 0.0, 0.85, 0.61)
		else
			tooltip:AddLine("Offline — buff timers paused until login", 0.62, 0.68, 0.76)
		end
		tooltip:AddLine(" ")
	else
		tooltip:AddLine(" ")
		local stateNote = isOnline and "|cff00d99b(Live)|r" or "|cff8892a4(Paused Offline)|r"
		tooltip:AddDoubleLine("World Buffs:", stateNote, 0.0, 0.85, 0.61, 1, 1, 1)
	end

	for i = 1, #buffs do
		local wb = buffs[i]
		local iconTag = string.format("|T%s:15:15:0:0:64:64:4:60:4:60|t ", tostring(wb.icon or "Interface\\Icons\\INV_Misc_QuestionMark"))
		local boonTag = wb.booned and " |cff4fc3f7[Booned]|r" or ""
		local col = NS:GetWorldBuffColorHex(wb.remaining, wb.booned)
		local right
		if wb.remaining and wb.remaining > 0 then
			right = col .. NS:FormatDuration(wb.remaining) .. "|r"
		elseif wb.booned then
			right = "|cff4fc3f7Stored|r"
		else
			right = "|cff666d7a--|r"
		end
		tooltip:AddDoubleLine(iconTag .. "|cffffffff" .. (wb.name or "World Buff") .. "|r" .. boonTag, right, 1, 1, 1, 1, 1, 1)
	end
	return true
end

function Page:Refresh(subTabArg)
	local f = self.ui
	if not f then return end
	if type(subTabArg) == "string" and subTabArg ~= "" and f.subButtons and f.subButtons[subTabArg] then
		currentSubTab = subTabArg
	end
	SyncSortFromSettings()

	local alerts = NS:CollectAlerts()
	local alertBtn = f.subButtons["alerts"]
	if alertBtn then
		if #alerts > 0 then
			alertBtn.label:SetText(string.format("Alerts |cffffd740(%d)|r", #alerts))
		else
			alertBtn.label:SetText("Alerts")
		end
	end

	for id, btn in pairs(f.subButtons) do
		btn:SetActive(id == currentSubTab)
	end
	f.zeroCurrToggle:SetShown(currentSubTab == "currencies")
	f.zeroCurrToggle:SetActive(showZeroCurrencies)
	f.zeroCurrToggle.label:SetText(showZeroCurrencies and "Hide Zeroes" or "Show Zeroes")

	local availW = f:GetWidth() or 800
	local wrapCurrToggle = (currentSubTab == "currencies") and (availW > 0 and availW < 670)
	f.zeroCurrToggle:ClearAllPoints()
	f.card:ClearAllPoints()
	if wrapCurrToggle then
		f.zeroCurrToggle:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -30)
		f.card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -64)
	else
		f.zeroCurrToggle:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
		f.card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -36)
	end
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)

	-- Currencies matrix view (Rows = Characters + Total row, Columns = Currency icons)
	if currentSubTab == "currencies" then
		for _, b in ipairs(f.headerButtons) do
			b:Hide()
			if b.icon then b.icon:Hide() end
			b:SetScript("OnEnter", nil)
			b:SetScript("OnLeave", nil)
		end
		for _, r in ipairs(f.rows) do r:Hide() end
		for _, r in ipairs(f.alertRows) do r:Hide() end
		for _, r in ipairs(f.cdRows) do r:Hide() end
		for _, r in ipairs(f.currRows) do r:Hide() end
		f.emptyAlerts:Hide()
		f.emptyCooldowns:Hide()
		f.headerClip:Show()
		f.scrollWrap:ClearAllPoints()
		f.scrollWrap:SetPoint("TOPLEFT", f.headerClip, "BOTTOMLEFT", 0, -2)
		f.scrollWrap:SetPoint("BOTTOMRIGHT", f.scrollWrap:GetParent(), "BOTTOMRIGHT", -2, 2)

		local chars = NS:GetSortedCharacters(sortKey, sortAsc)

		-- Aggregate all currencies across visible characters (backed by shared catalog metadata)
		local catCurr = (AltTabDB and AltTabDB.catalog and AltTabDB.catalog.currencies) or {}
		local currMap = {}
		local currList = {}

		local function EnsureCurrEntry(key, meta)
			local entry = currMap[key]
			if not entry then
				local src = meta or catCurr[key]
				local cid = (src and src.id) or (type(key) == "number" and key) or nil
				entry = {
					key = key,
					id = cid,
					name = (src and src.name) or tostring(key),
					header = (src and src.header) or "Miscellaneous",
					icon = src and src.icon,
					total = 0,
					byChar = {},
				}
				currMap[key] = entry
				table.insert(currList, entry)
			elseif meta and not entry.icon and meta.icon then
				entry.icon = meta.icon
			end
			return entry
		end

		for key, meta in pairs(catCurr) do
			EnsureCurrEntry(key, meta)
		end

		for _, char in ipairs(chars) do
			if char.currencies then
				for key, c in pairs(char.currencies) do
					local isTbl = (type(c) == "table")
					local entry = EnsureCurrEntry(key, isTbl and c or nil)
					local qty = isTbl and (c.count or 0) or (tonumber(c) or 0)
					if qty > 0 then
						entry.byChar[char.guid] = qty
						entry.total = entry.total + qty
					end
				end
			end
		end

		local visible = {}
		for _, entry in ipairs(currList) do
			if showZeroCurrencies or entry.total > 0 then
				table.insert(visible, entry)
			end
		end
		table.sort(visible, function(a, b)
			if a.header ~= b.header then return a.header < b.header end
			if a.total ~= b.total then return a.total > b.total end
			return a.name < b.name
		end)

		local nameColW = 155
		local currColW = 48

		-- Column 1 header: Character
		local hx = 8
		local hBtn1 = f.headerButtons[1]
		if not hBtn1 then
			hBtn1 = CreateFrame("Button", nil, f.headerRow)
			hBtn1.label = NS:CreateText(hBtn1, 11, Theme.TEXT_MUTED, "LEFT")
			hBtn1.label:SetAllPoints(hBtn1)
			f.headerButtons[1] = hBtn1
		end
		hBtn1:ClearAllPoints()
		hBtn1:SetPoint("TOPLEFT", f.headerRow, "TOPLEFT", hx, 0)
		hBtn1:SetSize(nameColW, 30)
		hBtn1.label:SetJustifyH("LEFT")
		local arrow = (sortKey == "name") and (sortAsc and " ^" or " v") or ""
		hBtn1.label:SetText("Character" .. arrow)
		hBtn1.label:Show()
		if hBtn1.icon then hBtn1.icon:Hide() end
		hBtn1:SetScript("OnClick", function()
			if sortKey == "name" then sortAsc = not sortAsc else sortKey = "name"; sortAsc = true end
			SaveSortToSettings()
			Page:Refresh()
		end)
		hBtn1:SetScript("OnEnter", nil)
		hBtn1:SetScript("OnLeave", nil)
		hBtn1:Show()
		hx = hx + nameColW + 6

		-- Currency icon column headers
		for idx, entry in ipairs(visible) do
			local btn = f.headerButtons[idx + 1]
			if not btn then
				btn = CreateFrame("Button", nil, f.headerRow)
				btn.label = NS:CreateText(btn, 11, Theme.TEXT_MUTED, "CENTER")
				btn.label:SetAllPoints(btn)
				f.headerButtons[idx + 1] = btn
			end
			if not btn.icon then
				btn.icon = btn:CreateTexture(nil, "ARTWORK")
				btn.icon:SetSize(20, 20)
				btn.icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
				btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			end
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", f.headerRow, "TOPLEFT", hx, 0)
			btn:SetSize(currColW, 30)
			if entry.icon then
				btn.icon:SetTexture(entry.icon)
				btn.icon:Show()
				btn.label:SetText("")
			else
				btn.icon:Hide()
				btn.label:SetJustifyH("CENTER")
				btn.label:SetText((entry.name or "?"):sub(1, 5))
			end
			btn:SetScript("OnClick", nil)
			btn:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				if entry.id and GameTooltip.SetCurrencyByID then
					GameTooltip:SetCurrencyByID(entry.id)
				else
					GameTooltip:AddLine(entry.name, 0.0, 0.85, 0.61)
				end
				GameTooltip:AddLine(" ")
				GameTooltip:AddDoubleLine(string.format("|cff%sAccount Total|r", Theme.ACCENT_HEX), "|cffffffff" .. BreakUpLargeNumbers(entry.total) .. "|r")
				GameTooltip:Show()
			end)
			btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
			btn:Show()
			hx = hx + currColW + 4
		end

		local totalW = hx + 6
		f.headerRow:SetWidth(math.max(totalW, math.max(1, f.headerClip:GetWidth())))

		f.emptyCurrencies:SetShown(#visible == 0)
		if #visible == 0 then
			f.scrollWrap:UpdateScroll(40, totalW)
			return
		end

		local rowH = 30
		local y = 0

		for i, char in ipairs(chars) do
			local row = f.currRows[i]
			if not row then
				row = CreateFrame("Button", nil, f.scrollWrap.content)
				row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
				row.nameFS = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.cells = {}
				f.currRows[i] = row
			end
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
			row:SetHeight(rowH)

			local baseAlpha = (i % 2 == 0) and 0.55 or 0.18
			row.baseAlpha = baseAlpha
			row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)

			row.nameFS:ClearAllPoints()
			row.nameFS:SetPoint("LEFT", row, "LEFT", 8, 0)
			row.nameFS:SetSize(nameColW, rowH)
			row.nameFS:SetText(GetCellValue(char, "name"))

			local cx = 8 + nameColW + 6
			for cIdx, entry in ipairs(visible) do
				local fs = row.cells[cIdx]
				if not fs then
					fs = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "CENTER")
					row.cells[cIdx] = fs
				end
				fs:ClearAllPoints()
				fs:SetPoint("LEFT", row, "LEFT", cx, 0)
				fs:SetSize(currColW, rowH)
				local qty = entry.byChar[char.guid] or 0
				fs:SetText(qty > 0 and ("|cffffffff" .. BreakUpLargeNumbers(qty) .. "|r") or "|cff555d6b--|r")
				fs:Show()
				cx = cx + currColW + 4
			end
			for cIdx = #visible + 1, #row.cells do
				row.cells[cIdx]:Hide()
			end

			row:SetScript("OnEnter", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
			end)
			row:SetScript("OnLeave", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], self.baseAlpha)
			end)
			row:SetScript("OnClick", function()
				NS:InspectCharacter(char.guid, "containers")
			end)

			row:Show()
			y = y + rowH
		end

		-- Bottom Account Total row
		local totIdx = #chars + 1
		local totRow = f.currRows[totIdx]
		if not totRow then
			totRow = CreateFrame("Button", nil, f.scrollWrap.content)
			totRow.bg = NS:ApplySolidBG(totRow, Theme.BG_HEADER)
			totRow.nameFS = NS:CreateText(totRow, 11, Theme.ACCENT, "LEFT")
			totRow.cells = {}
			f.currRows[totIdx] = totRow
		end
		totRow:ClearAllPoints()
		totRow:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
		totRow:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
		totRow:SetHeight(rowH)
		totRow.bg:SetVertexColor(Theme.BG_HEADER[1], Theme.BG_HEADER[2], Theme.BG_HEADER[3], 0.9)

		totRow.nameFS:ClearAllPoints()
		totRow.nameFS:SetPoint("LEFT", totRow, "LEFT", 8, 0)
		totRow.nameFS:SetSize(nameColW, rowH)
		totRow.nameFS:SetText(string.format("|cff%sTotal|r", Theme.ACCENT_HEX))

		local cx = 8 + nameColW + 6
		for cIdx, entry in ipairs(visible) do
			local fs = totRow.cells[cIdx]
			if not fs then
				fs = NS:CreateText(totRow, 11, Theme.ACCENT, "CENTER")
				totRow.cells[cIdx] = fs
			end
			fs:ClearAllPoints()
			fs:SetPoint("LEFT", totRow, "LEFT", cx, 0)
			fs:SetSize(currColW, rowH)
			fs:SetText(entry.total > 0 and string.format("|cff%s%s|r", Theme.ACCENT_HEX, BreakUpLargeNumbers(entry.total)) or "|cff555d6b0|r")
			fs:Show()
			cx = cx + currColW + 4
		end
		for cIdx = #visible + 1, #totRow.cells do
			totRow.cells[cIdx]:Hide()
		end
		totRow:SetScript("OnEnter", nil)
		totRow:SetScript("OnLeave", nil)
		totRow:SetScript("OnClick", nil)
		totRow:Show()
		y = y + rowH

		f.scrollWrap:UpdateScroll(y + 8, totalW)
		return
	end

	-- Cooldowns view
	if currentSubTab == "cooldowns" then
		for _, b in ipairs(f.headerButtons) do
			b:Hide()
			if b.icon then b.icon:Hide() end
			b:SetScript("OnEnter", nil)
			b:SetScript("OnLeave", nil)
		end
		for _, r in ipairs(f.rows) do r:Hide() end
		for _, r in ipairs(f.alertRows) do r:Hide() end
		for _, r in ipairs(f.currRows) do r:Hide() end
		f.emptyAlerts:Hide()
		f.emptyCurrencies:Hide()
		f.headerClip:Show()
		f.scrollWrap:ClearAllPoints()
		f.scrollWrap:SetPoint("TOPLEFT", f.headerClip, "BOTTOMLEFT", 0, -2)
		f.scrollWrap:SetPoint("BOTTOMRIGHT", f.scrollWrap:GetParent(), "BOTTOMRIGHT", -2, 2)

		local cdCols = {
			{ label = "Character",          w = 155, align = "LEFT" },
			{ label = "Source",             w = 115, align = "LEFT" },
			{ label = "Skill / Cooldown",   w = 210, align = "LEFT" },
			{ label = "Status / Time Left", w = 125, align = "RIGHT" },
		}
		local hx = 14
		for i, col in ipairs(cdCols) do
			local btn = f.headerButtons[i]
			if not btn then
				btn = CreateFrame("Button", nil, f.headerRow)
				btn.label = NS:CreateText(btn, 11, Theme.TEXT_MUTED, "LEFT")
				btn.label:SetAllPoints(btn)
				f.headerButtons[i] = btn
			end
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", f.headerRow, "TOPLEFT", hx, 0)
			btn:SetSize(col.w, 30)
			btn.label:SetJustifyH(col.align)
			btn.label:SetText(col.label)
			btn:SetScript("OnClick", nil)
			btn:Show()
			hx = hx + col.w + 8
		end
		local totalW = hx + 6
		f.headerRow:SetWidth(math.max(totalW, math.max(1, f.headerClip:GetWidth())))

		local now = time()
		local list = {}
		for _, char in ipairs(NS:GetSortedCharacters("name", true)) do
			if char.cooldowns then
				for _, cd in pairs(char.cooldowns) do
					local rem = (cd.expiresAt or 0) - now
					table.insert(list, {
						char = char,
						profession = cd.profession or "Profession",
						name = cd.name or "Cooldown",
						remaining = rem,
						isReady = rem <= 0,
						targetSubTab = (cd.category == "legacy") and "legacy" or "containers",
					})
				end
			end
		end

		table.sort(list, function(a, b)
			if a.isReady ~= b.isReady then return a.isReady end
			if a.remaining ~= b.remaining then return a.remaining < b.remaining end
			return (a.char.name or "") < (b.char.name or "")
		end)

		f.emptyCooldowns:SetShown(#list == 0)

		local rowH = 32
		local y = 2
		for i, item in ipairs(list) do
			local row = f.cdRows[i]
			if not row then
				row = CreateFrame("Button", nil, f.scrollWrap.content)
				row:SetHeight(rowH)
				row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
				row.bar = row:CreateTexture(nil, "ARTWORK")
				row.bar:SetTexture("Interface\\Buttons\\WHITE8x8")
				row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
				row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 2)
				row.bar:SetWidth(3)

				row.owner = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.owner:SetPoint("LEFT", 14, 0)
				row.owner:SetWidth(155)

				row.prof = NS:CreateText(row, 11, Theme.TEXT_MUTED, "LEFT")
				row.prof:SetPoint("LEFT", row.owner, "RIGHT", 8, 0)
				row.prof:SetWidth(115)

				row.recipe = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.recipe:SetPoint("LEFT", row.prof, "RIGHT", 8, 0)
				row.recipe:SetWidth(210)

				row.status = NS:CreateText(row, 11, Theme.ACCENT, "RIGHT")
				row.status:SetPoint("LEFT", row.recipe, "RIGHT", 8, 0)
				row.status:SetWidth(125)

				f.cdRows[i] = row
			end

			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
			local baseAlpha = (i % 2 == 0) and 0.50 or 0.18
			row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)

			local barCol = item.isReady and Theme.ACCENT or Theme.GOLD
			row.bar:SetVertexColor(barCol[1], barCol[2], barCol[3], 1)
			row.owner:SetText(NS:ColorizeClass(item.char.name, item.char.classFile))
			row.prof:SetText(item.profession)
			row.recipe:SetText(item.name)

			if item.isReady then
				row.status:SetTextColor(Theme.ACCENT[1], Theme.ACCENT[2], Theme.ACCENT[3], 1)
				row.status:SetText("READY")
			else
				row.status:SetTextColor(Theme.GOLD[1], Theme.GOLD[2], Theme.GOLD[3], 1)
				row.status:SetText("Ready in " .. NS:FormatDuration(item.remaining))
			end

			row:SetScript("OnEnter", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
			end)
			row:SetScript("OnLeave", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
			end)
			row:SetScript("OnClick", function()
				NS:InspectCharacter(item.char.guid, item.targetSubTab or "containers")
			end)

			row:Show()
			y = y + rowH
		end

		for i = #list + 1, #f.cdRows do
			f.cdRows[i]:Hide()
		end

		f.scrollWrap:UpdateScroll(y + 8, totalW)
		return
	end

	-- Alerts view
	if currentSubTab == "alerts" then
		for _, b in ipairs(f.headerButtons) do b:Hide() end
		for _, r in ipairs(f.rows) do r:Hide() end
		for _, r in ipairs(f.cdRows) do r:Hide() end
		for _, r in ipairs(f.currRows) do r:Hide() end
		f.emptyCooldowns:Hide()
		f.emptyCurrencies:Hide()
		f.headerClip:Hide()
		f.scrollWrap:ClearAllPoints()
		f.scrollWrap:SetPoint("TOPLEFT", f.headerClip, "TOPLEFT", 0, -4)
		f.scrollWrap:SetPoint("BOTTOMRIGHT", f.scrollWrap:GetParent(), "BOTTOMRIGHT", -2, 4)

		f.emptyAlerts:SetShown(#alerts == 0)

		local SEV_COLORS = {
			[1] = Theme.DANGER,
			[2] = Theme.WARNING,
			[3] = Theme.ACCENT,
		}

		local rowH = 36
		local y = 4
		for i, al in ipairs(alerts) do
			local row = f.alertRows[i]
			if not row then
				row = CreateFrame("Button", nil, f.scrollWrap.content)
				row:SetHeight(rowH)
				row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
				row.bar = row:CreateTexture(nil, "ARTWORK")
				row.bar:SetTexture("Interface\\Buttons\\WHITE8x8")
				row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
				row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 2)
				row.bar:SetWidth(3)

				row.tag = NS:CreateText(row, 10, Theme.WARNING, "LEFT")
				row.tag:SetPoint("LEFT", row, "LEFT", 12, 0)
				row.tag:SetWidth(68)

				row.owner = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.owner:SetPoint("LEFT", row.tag, "RIGHT", 6, 0)
				row.owner:SetWidth(155)

				row.msg = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.msg:SetPoint("LEFT", row.owner, "RIGHT", 8, 0)
				row.msg:SetPoint("RIGHT", row, "RIGHT", -12, 0)

				f.alertRows[i] = row
			end

			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 4, -y)
			row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", -4, -y)
			local baseAlpha = (i % 2 == 0) and 0.50 or 0.18
			row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)

			local sc = SEV_COLORS[al.severity] or Theme.ACCENT
			row.bar:SetVertexColor(sc[1], sc[2], sc[3], 1)
			row.tag:SetTextColor(sc[1], sc[2], sc[3], 1)
			row.tag:SetText("[" .. al.tag .. "]")
			row.owner:SetText(NS:ColorizeClass(al.char.name, al.char.classFile))
			row.msg:SetText(al.message)

			row:SetScript("OnEnter", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
			end)
			row:SetScript("OnLeave", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
			end)
			row:SetScript("OnClick", function()
				if al.targetPage then
					NS:SelectPage(al.targetPage)
				else
					NS:InspectCharacter(al.char.guid, al.targetSubTab or "containers")
				end
			end)

			row:Show()
			y = y + rowH + 2
		end

		for i = #alerts + 1, #f.alertRows do
			f.alertRows[i]:Hide()
		end

		f.scrollWrap:UpdateScroll(y + 8, 1)
		return
	end

	-- Standard table views
	f.emptyAlerts:Hide()
	f.emptyCooldowns:Hide()
	f.emptyCurrencies:Hide()
	for _, r in ipairs(f.alertRows) do r:Hide() end
	for _, r in ipairs(f.cdRows) do r:Hide() end
	for _, r in ipairs(f.currRows) do r:Hide() end
	f.headerClip:Show()
	f.scrollWrap:ClearAllPoints()
	f.scrollWrap:SetPoint("TOPLEFT", f.headerClip, "BOTTOMLEFT", 0, -2)
	f.scrollWrap:SetPoint("BOTTOMRIGHT", f.scrollWrap:GetParent(), "BOTTOMRIGHT", -2, 2)

	local cols = COLUMNS[currentSubTab] or COLUMNS.summary

	-- Rebuild column headers
	for _, b in ipairs(f.headerButtons) do
		b:Hide()
		if b.icon then b.icon:Hide() end
		b:SetScript("OnEnter", nil)
		b:SetScript("OnLeave", nil)
	end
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
		local arrow = (sortKey == col.key) and (sortAsc and " ^" or " v") or ""
		btn.label:SetText(col.label .. arrow)
		btn:SetScript("OnClick", function()
			if sortKey == col.key then
				sortAsc = not sortAsc
			else
				sortKey = col.key
				sortAsc = (col.key == "name" or col.key == "zone" or col.key == "bindLocation" or col.key == "guildName" or col.key == "durability")
			end
			SaveSortToSettings()
			Page:Refresh()
		end)
		btn:Show()
		x = x + col.w + 6
	end

	local totalWidth = x + 6
	f.headerRow:SetWidth(math.max(totalWidth, math.max(1, f.headerClip:GetWidth())))

	local chars = NS:GetSortedCharacters(sortKey, sortAsc)
	local rowH = 30
	local y = 0

	for i, char in ipairs(chars) do
		local row = f.rows[i]
		if not row then
			row = CreateFrame("Button", nil, f.scrollWrap.content)
			row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
			row.cells = {}
			row.profHitBtns = {}
			f.rows[i] = row
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
		row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
		row:SetHeight(rowH)

		local baseAlpha = (i % 2 == 0) and 0.55 or 0.18
		row.baseAlpha = baseAlpha
		row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)

		row:SetScript("OnEnter", function(self)
			self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
			local pct, totalRest, maxRest, savedRest, offlineRest, isFull, timeUntilFull = NS:GetCharacterRestedInfo(char)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddDoubleLine(NS:ColorizeClass(char.name, char.classFile), string.format("Level %d %s", char.level or 1, char.className or ""))
			if char.zone and char.zone ~= "" then
				GameTooltip:AddDoubleLine("Location:", char.zone, 0.65, 0.70, 0.78, 0.90, 0.93, 0.97)
			end
			if char.bindLocation and char.bindLocation ~= "" then
				local hRem = (char.hearthExpiresAt or 0) - time()
				local cdNote = (hRem > 0) and (" |cffffd740(" .. NS:FormatDuration(hRem) .. ")|r") or " |cff00d99b(Ready)|r"
				GameTooltip:AddDoubleLine("Hearthstone:", "|cffffffff" .. char.bindLocation .. "|r" .. cdNote, 0.65, 0.70, 0.78, 1, 1, 1)
			end
			if char.durability ~= nil then
				local broken = char.brokenCount or 0
				local dCol = NS:GetDurabilityColorHex(char.durability, broken)
				local brokenNote = (broken > 0) and string.format(" |cffeb4f4f(%d broken!)|r", broken) or ""
				GameTooltip:AddDoubleLine("Durability:", string.format("%s%d%%|r%s", dCol, char.durability, brokenNote), 0.65, 0.70, 0.78, 1, 1, 1)
			end
			if maxRest > 0 then
				local rCol = GetRestedColorHex(pct, totalRest, maxRest, isFull)
				GameTooltip:AddLine(" ")
				GameTooltip:AddDoubleLine("Rested XP:", string.format("%s%d%%|r (%s / %s)", rCol, pct, BreakUpLargeNumbers(math.floor(totalRest)), BreakUpLargeNumbers(maxRest)), 0.85, 0.88, 0.92, 1, 1, 1)
				if offlineRest > 0 then
					GameTooltip:AddDoubleLine("Earned Offline:", "+" .. BreakUpLargeNumbers(offlineRest) .. " XP", 0.65, 0.70, 0.78, 0.0, 0.85, 0.61)
				end
				if isFull then
					GameTooltip:AddLine("Fully rested!", 0.0, 0.85, 0.61)
				else
					GameTooltip:AddDoubleLine("Fully rested in:", NS:FormatDuration(timeUntilFull), 0.65, 0.70, 0.78, 1, 0.84, 0.25)
				end
				if not char.isResting then
					GameTooltip:AddLine("Not in a rested area (1/4 offline rate)", 0.95, 0.45, 0.35)
				end
			end
			AddWorldBuffLinesToTooltip(GameTooltip, char, false)
			if char.professions and (char.professions.prof1 or char.professions.prof2) then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Professions:", 0.0, 0.85, 0.61)
				for _, pKey in ipairs({ "prof1", "prof2", "cooking", "firstAid", "fishing" }) do
					local p = char.professions[pKey]
					if p and p.name then
						GameTooltip:AddDoubleLine(p.name, string.format("%s%d|r/%d", GetProfRankColorHex(p.rank or 0), p.rank or 0, p.maxRank or 0), 0.85, 0.88, 0.92, 0.6, 0.65, 0.72)
					end
				end
			end
			if char.cooldowns and next(char.cooldowns) then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Cooldowns:", 0.0, 0.85, 0.61)
				local now = time()
				for _, cd in pairs(char.cooldowns) do
					local rem = (cd.expiresAt or 0) - now
					local right = (rem <= 0) and "|cff00d99bREADY|r" or ("|cffffd740" .. NS:FormatDuration(rem) .. "|r")
					GameTooltip:AddDoubleLine(cd.name or "Cooldown", right, 0.85, 0.88, 0.92, 1, 1, 1)
				end
			end
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Left-click to inspect character", 0.0, 0.85, 0.61)
			if char.guid ~= NS:GetCurrentGUID() then
				GameTooltip:AddLine("Right-click to remove character", 0.65, 0.70, 0.78)
			end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function(self)
			self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], self.baseAlpha)
			GameTooltip:Hide()
		end)
		row:SetScript("OnClick", function(_, mouseBtn)
			if mouseBtn == "LeftButton" then
				NS:InspectCharacter(char.guid, "containers")
			elseif mouseBtn == "RightButton" then
				NS:PromptDeleteCharacter(char)
			end
		end)

		local cx = 8
		for _, hb in pairs(row.profHitBtns) do hb:Hide() end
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
			fs:SetText(GetCellValue(char, col.key))
			fs:Show()

			if currentSubTab == "summary" and col.key == "worldBuffs" then
				local wbList = NS:GetCharacterWorldBuffs(char)
				if #wbList > 0 then
					local hb = row.profHitBtns[cIdx]
					if not hb then
						hb = CreateFrame("Button", nil, row)
						hb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
						row.profHitBtns[cIdx] = hb
					end
					hb:ClearAllPoints()
					hb:SetPoint("LEFT", row, "LEFT", cx, 0)
					hb:SetSize(col.w, rowH)
					hb:SetScript("OnEnter", function(self)
						row.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
						GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
						AddWorldBuffLinesToTooltip(GameTooltip, char, true)
						GameTooltip:AddLine(" ")
						GameTooltip:AddLine("Left-click to inspect character", 0.0, 0.85, 0.61)
						GameTooltip:Show()
					end)
					hb:SetScript("OnLeave", function()
						row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], row.baseAlpha)
						GameTooltip:Hide()
					end)
					hb:SetScript("OnClick", function(_, mouseBtn)
						if mouseBtn == "LeftButton" then
							NS:InspectCharacter(char.guid, "containers")
						elseif mouseBtn == "RightButton" then
							NS:PromptDeleteCharacter(char)
						end
					end)
					hb:Show()
				end
			elseif currentSubTab == "professions" and col.key ~= "name" then
				local prof = char.professions and char.professions[col.key]
				local hasProf = prof and prof.name and (col.key == "prof1" or col.key == "prof2" or (prof.rank or 0) > 0)
				if hasProf then
					local hb = row.profHitBtns[cIdx]
					if not hb then
						hb = CreateFrame("Button", nil, row)
						hb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
						row.profHitBtns[cIdx] = hb
					end
					hb:ClearAllPoints()
					hb:SetPoint("LEFT", row, "LEFT", cx, 0)
					hb:SetSize(col.w, rowH)
					hb:SetScript("OnEnter", function(self)
						row.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
						GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
						GameTooltip:AddLine(NS:ColorizeClass(char.name, char.classFile))
						NS:AddProfessionProgressionToTooltip(GameTooltip, char, prof, false)
						GameTooltip:AddLine(" ")
						GameTooltip:AddLine("Left-click to inspect character", 0.0, 0.85, 0.61)
						GameTooltip:Show()
					end)
					hb:SetScript("OnLeave", function()
						row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], row.baseAlpha)
						GameTooltip:Hide()
					end)
					hb:SetScript("OnClick", function(_, mouseBtn)
						if mouseBtn == "LeftButton" then
							NS:InspectCharacter(char.guid, "containers")
						elseif mouseBtn == "RightButton" then
							NS:PromptDeleteCharacter(char)
						end
					end)
					hb:Show()
				end
			end

			cx = cx + col.w + 6
		end
		for cIdx = #cols + 1, #row.cells do
			row.cells[cIdx]:Hide()
		end

		row:Show()
		y = y + rowH
	end

	for i = #chars + 1, #f.rows do
		f.rows[i]:Hide()
	end

	f.scrollWrap:UpdateScroll(y + 8, totalWidth)
end

NS:RegisterPage("overview", Page)
