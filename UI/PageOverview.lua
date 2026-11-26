local _, NS = ...
local Theme = NS.Theme

local Page = {}
local currentSubTab = "summary"
local sortKey = "level"
local sortAsc = false

local COLUMNS = {
	summary = {
		{ key = "name",         label = "Character",  w = 175, align = "LEFT" },
		{ key = "level",        label = "Lvl",        w = 48,  align = "CENTER" },
		{ key = "avgItemLevel", label = "iLvl",       w = 58,  align = "CENTER" },
		{ key = "restXP",       label = "Rested",     w = 72,  align = "CENTER" },
		{ key = "money",        label = "Gold",       w = 140, align = "RIGHT" },
		{ key = "zone",         label = "Location",   w = 155, align = "LEFT" },
		{ key = "lastSeen",     label = "Last Seen",  w = 88,  align = "RIGHT" },
	},
	bags = {
		{ key = "name",      label = "Character",  w = 185, align = "LEFT" },
		{ key = "bagSlots",  label = "Bags",       w = 150, align = "CENTER" },
		{ key = "bagFree",   label = "Free Bags",  w = 100, align = "CENTER" },
		{ key = "bankSlots", label = "Bank",       w = 190, align = "CENTER" },
		{ key = "bankFree",  label = "Free Bank",  w = 100, align = "CENTER" },
	},
	professions = {
		{ key = "name",     label = "Character",    w = 185, align = "LEFT" },
		{ key = "prof1",    label = "Profession 1", w = 155, align = "LEFT" },
		{ key = "prof2",    label = "Profession 2", w = 155, align = "LEFT" },
		{ key = "cooking",  label = "Cooking",      w = 85,  align = "CENTER" },
		{ key = "firstAid", label = "First Aid",    w = 85,  align = "CENTER" },
		{ key = "fishing",  label = "Fishing",      w = 85,  align = "CENTER" },
	},
	activity = {
		{ key = "name",     label = "Character",   w = 185, align = "LEFT" },
		{ key = "mails",    label = "Mail",        w = 80,  align = "CENTER" },
		{ key = "quests",   label = "Quests",      w = 80,  align = "CENTER" },
		{ key = "lockouts", label = "Lockouts",    w = 90,  align = "CENTER" },
		{ key = "played",   label = "Played",      w = 110, align = "RIGHT" },
		{ key = "guildName",label = "Guild",       w = 180, align = "LEFT" },
	},
}

local function FormatProf(p)
	if not p or not p.name then return "|cff555d6b--|r" end
	return string.format("%s |cff00d99b%d|r|cff666d7a/%d|r", p.name, p.rank or 0, p.maxRank or 0)
end

local function FormatProfShort(p)
	if not p or not p.rank or p.rank == 0 then return "|cff555d6b--|r" end
	return string.format("|cff00d99b%d|r|cff666d7a/%d|r", p.rank, p.maxRank or 0)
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
	elseif key == "restXP" then
		local maxLevel = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 60
		if (char.level or 1) >= maxLevel then
			return "|cff555d6bMax|r"
		end
		local pct, _, _, _, _, isFull = NS:GetCharacterRestedInfo(char)
		local col = isFull and "|cff00d99b" or (pct >= 50 and "|cffffd740" or "|cff99a5b8")
		local warn = (not char.isResting and not isFull) and " |cffffd740!|r" or ""
		return col .. pct .. "%|r" .. warn
	elseif key == "money" then
		return NS:FormatMoney(char.money)
	elseif key == "zone" then
		return (char.zone and char.zone ~= "") and char.zone or "|cff555d6b--|r"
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
		local col = free <= 4 and "|cffeb4f4f" or "|cff00d99b"
		return string.format("%s%d|r|cff666d7a / %d|r", col, free, total)
	elseif key == "bankSlots" then
		if not char.bankVisited then return "|cff555d6bNot visited|r" end
		local parts = {}
		local order = { -1, 6, 7, 8, 9, 10, 11, 12 }
		for _, bagID in ipairs(order) do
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
		local col = free <= 4 and "|cffeb4f4f" or "|cff00d99b"
		return string.format("%s%d|r|cff666d7a / %d|r", col, free, total)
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
	elseif key == "quests" then
		local n = char.quests and #char.quests or 0
		return tostring(n)
	elseif key == "lockouts" then
		local n = char.lockouts and #char.lockouts or 0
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
		{ id = "summary",     label = "Summary",     w = 88 },
		{ id = "bags",        label = "Bags & Bank", w = 98 },
		{ id = "professions", label = "Professions", w = 94 },
		{ id = "cooldowns",   label = "Cooldowns",   w = 92 },
		{ id = "activity",    label = "Activity",    w = 82 },
		{ id = "alerts",      label = "Alerts",      w = 94 },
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
		x = x + st.w + 6
	end

	-- Table Card Container
	local card = CreateFrame("Frame", nil, f)
	card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -36)
	card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)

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

	f.emptyAlerts = NS:CreateText(card, 12, Theme.TEXT_MUTED, "CENTER")
	f.emptyAlerts:SetPoint("CENTER")
	f.emptyAlerts:SetText("All clear — no active alerts across your characters.")
	f.emptyAlerts:Hide()

	f.emptyCooldowns = NS:CreateText(card, 12, Theme.TEXT_MUTED, "CENTER")
	f.emptyCooldowns:SetPoint("CENTER")
	f.emptyCooldowns:SetText("No profession cooldowns recorded yet. Open a profession window on an alt with a cooldown to track it.")
	f.emptyCooldowns:Hide()

	self.ui = f
	return f
end

function Page:Refresh()
	local f = self.ui
	if not f then return end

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

	-- Cooldowns view
	if currentSubTab == "cooldowns" then
		for _, b in ipairs(f.headerButtons) do b:Hide() end
		for _, r in ipairs(f.rows) do r:Hide() end
		for _, r in ipairs(f.alertRows) do r:Hide() end
		f.emptyAlerts:Hide()
		f.headerClip:Show()
		f.scrollWrap:ClearAllPoints()
		f.scrollWrap:SetPoint("TOPLEFT", f.headerClip, "BOTTOMLEFT", 0, -2)
		f.scrollWrap:SetPoint("BOTTOMRIGHT", f.scrollWrap:GetParent(), "BOTTOMRIGHT", -2, 2)

		local cdCols = {
			{ label = "Character",          w = 175, align = "LEFT" },
			{ label = "Profession",         w = 135, align = "LEFT" },
			{ label = "Recipe / Cooldown",  w = 240, align = "LEFT" },
			{ label = "Status / Time Left", w = 150, align = "RIGHT" },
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
				row.owner:SetWidth(175)

				row.prof = NS:CreateText(row, 11, Theme.TEXT_MUTED, "LEFT")
				row.prof:SetPoint("LEFT", row.owner, "RIGHT", 8, 0)
				row.prof:SetWidth(135)

				row.recipe = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.recipe:SetPoint("LEFT", row.prof, "RIGHT", 8, 0)
				row.recipe:SetWidth(240)

				row.status = NS:CreateText(row, 11, Theme.ACCENT, "RIGHT")
				row.status:SetPoint("LEFT", row.recipe, "RIGHT", 8, 0)
				row.status:SetWidth(150)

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
				NS:InspectCharacter(item.char.guid, "containers")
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
		f.emptyCooldowns:Hide()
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
				NS:InspectCharacter(al.char.guid, al.targetSubTab or "containers")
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
	for _, r in ipairs(f.alertRows) do r:Hide() end
	for _, r in ipairs(f.cdRows) do r:Hide() end
	f.headerClip:Show()
	f.scrollWrap:ClearAllPoints()
	f.scrollWrap:SetPoint("TOPLEFT", f.headerClip, "BOTTOMLEFT", 0, -2)
	f.scrollWrap:SetPoint("BOTTOMRIGHT", f.scrollWrap:GetParent(), "BOTTOMRIGHT", -2, 2)

	local cols = COLUMNS[currentSubTab] or COLUMNS.summary

	-- Rebuild column headers
	for _, b in ipairs(f.headerButtons) do b:Hide() end
	local x = 10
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
				sortAsc = (col.key == "name" or col.key == "zone")
			end
			Page:Refresh()
		end)
		btn:Show()
		x = x + col.w + 8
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
				GameTooltip:AddLine("Location: " .. char.zone, 0.75, 0.80, 0.86)
			end
			if maxRest > 0 then
				GameTooltip:AddLine(" ")
				GameTooltip:AddDoubleLine("Rested XP:", string.format("|cff00d99b%d%%|r (%s / %s)", pct, BreakUpLargeNumbers(math.floor(totalRest)), BreakUpLargeNumbers(maxRest)), 0.85, 0.88, 0.92, 1, 1, 1)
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
			if char.cooldowns and next(char.cooldowns) then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Profession Cooldowns:", 0.0, 0.85, 0.61)
				local now = time()
				for _, cd in pairs(char.cooldowns) do
					local rem = (cd.expiresAt or 0) - now
					local right = (rem <= 0) and "|cff00d99bREADY|r" or ("|cffffd740" .. NS:FormatDuration(rem) .. "|r")
					GameTooltip:AddDoubleLine(cd.name or "Cooldown", right, 0.85, 0.88, 0.92, 1, 1, 1)
				end
			end
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Left-click to inspect character", 0.0, 0.85, 0.61)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function(self)
			self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], self.baseAlpha)
			GameTooltip:Hide()
		end)
		row:SetScript("OnClick", function(_, mouseBtn)
			if mouseBtn == "LeftButton" then
				NS:InspectCharacter(char.guid, "containers")
			end
		end)

		local cx = 10
		for cIdx, col in ipairs(cols) do
			local fs = row.cells[cIdx]
			if not fs then
				fs = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.cells[cIdx] = fs
			end
			fs:ClearAllPoints()
			fs:SetPoint("LEFT", row, "LEFT", cx, 0)
			fs:SetSize(col.w, rowH)
			fs:SetJustifyH(col.align or "LEFT")
			fs:SetText(GetCellValue(char, col.key))
			fs:Show()
			cx = cx + col.w + 8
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
