local _, NS = ...
local Theme = NS.Theme

local Page = {}

local LABEL_W = 216
local COL_W   = 68
local ROW_H   = 28
local CAT_H   = 22

local currentFilter = "all"

-- 5-tier progression color scheme matching Milestones & Overview -> Professions
local TIER_HEX = {
	[0] = "|cff99a5b8",
	[1] = "|cffeb4f4f",
	[2] = "|cffff9b42",
	[3] = "|cffffd740",
	[4] = "|cff00d99b",
}

local TIER_CELL_STYLE = {
	[1] = { bg = { 0.25, 0.07, 0.08, 0.56 }, border = { 0.72, 0.22, 0.22, 0.65 } }, -- Red (1-49%)
	[2] = { bg = { 0.28, 0.14, 0.05, 0.58 }, border = { 0.80, 0.44, 0.15, 0.65 } }, -- Orange (50-74%)
	[3] = { bg = { 0.28, 0.22, 0.05, 0.60 }, border = { 0.78, 0.65, 0.16, 0.68 } }, -- Yellow (75-99%)
	[4] = { bg = { 0.04, 0.34, 0.22, 0.82 }, border = { 0.12, 0.78, 0.50, 0.85 } }, -- Emerald Green (100%)
}

local FILTER_TABS = {
	{ id = "all",        label = "All",       w = 42 },
	{ id = "raids",      label = "Raids",     w = 54 },
	{ id = "keys",       label = "Keys",      w = 50 },
	{ id = "dungeons",   label = "Dungeons",  w = 74 },
	{ id = "dungeonset", label = "Tier 0.5",  w = 62 },
	{ id = "character",  label = "Character", w = 74 },
	{ id = "class",      label = "Class",     w = 54 },
	{ id = "misc",       label = "Misc",      w = 48 },
}

local function ClassifyAttuneGroup(a)
	local L = _G.AttuneLang or {}
	local grp = a.GROUP or ""
	if L["RAIDS"] and grp == L["RAIDS"] then
		return "raids", grp, 1
	elseif L["KEYS"] and grp == L["KEYS"] then
		return "keys", grp, 2
	elseif L["DUNGEONS"] and grp == L["DUNGEONS"] then
		return "dungeons", grp, 3
	elseif L["DUNGEONSET"] and grp == L["DUNGEONSET"] then
		return "dungeonset", grp, 4
	elseif L["CHARACTER"] and grp == L["CHARACTER"] then
		return "character", grp, 5
	elseif a.CLASS and a.CLASS ~= "" then
		return "class", "CLASS QUESTS — " .. grp, 6
	elseif L["MISC"] and grp == L["MISC"] then
		return "misc", grp, 7
	else
		return "misc", (grp ~= "" and grp) or "OTHER", 8
	end
end

local function FindAttuneToon(char)
	if not char or not char.name or type(_G.Attune_DB) ~= "table" or type(_G.Attune_DB.toons) ~= "table" then
		return nil
	end
	local toons = _G.Attune_DB.toons
	local name = char.name
	if toons[name] then return toons[name] end
	if char.realm and char.realm ~= "" then
		local k1 = name .. "-" .. char.realm
		if toons[k1] then return toons[k1] end
		local k2 = name .. "-" .. char.realm:gsub("%s+", "")
		if toons[k2] then return toons[k2] end
	end
	local nameLower = name:lower()
	for k, t in pairs(toons) do
		if type(k) == "string" then
			local kl = k:lower()
			if kl == nameLower or kl:match("^([^%-]+)") == nameLower then
				return t
			end
		end
	end
	return nil
end

local function CountAttuneSteps(attuneID, toon)
	local data = _G.Attune_Data
	if not data or not data.stepsByAttune then return nil, nil end
	local steps = data.stepsByAttune[attuneID]
	if not steps or #steps == 0 then return nil, nil end
	local doneMap = (toon and toon.done) or {}
	local total, completed = 0, 0
	for _, s in ipairs(steps) do
		if s.TYPE ~= "Spacer" and not s.FOLLOW then
			total = total + 1
			if doneMap[attuneID .. "-" .. s.ID] then
				completed = completed + 1
			end
		end
	end
	return completed, total
end

local function BuildGroupedRows(chars)
	if not NS:IsAttuneAvailable() then return {}, {} end
	local attunes = _G.Attune_Data.attunes or {}

	-- Track which classes/factions exist among the visible characters
	local presentClasses = {}
	local presentFactions = {}
	for _, c in ipairs(chars) do
		if c.classFile then presentClasses[c.classFile] = true end
		if c.faction then presentFactions[c.faction] = true end
	end

	local sectionsByKey = {}
	local sectionList = {}
	local presentFilters = { all = true }

	for idx, a in ipairs(attunes) do
		if a and a.ID and a.NAME then
			local filterID, sectionTitle, sortOrder = ClassifyAttuneGroup(a)
			presentFilters[filterID] = true

			local secKey = tostring(sortOrder) .. "|" .. sectionTitle
			local sec = sectionsByKey[secKey]
			if not sec then
				sec = {
					key = secKey,
					filterID = filterID,
					title = sectionTitle,
					order = sortOrder,
					rows = {},
					rowMap = {},
				}
				sectionsByKey[secKey] = sec
				table.insert(sectionList, sec)
			end

			local isDungeonSet = (filterID == "dungeonset" and a.PART and a.PART ~= "")
			local rowKey, displayName
			if isDungeonSet then
				rowKey = "part|" .. a.PART
				displayName = a.PART
			elseif filterID == "class" then
				rowKey = "class|" .. tostring(a.CLASS or "") .. "|" .. a.NAME
				displayName = a.NAME
			else
				rowKey = "std|" .. a.NAME
				displayName = a.NAME
			end

			local row = sec.rowMap[rowKey]
			if not row then
				row = {
					name = displayName,
					short = a.SHORT,
					icon = a.ICON,
					levels = a.LEVELS,
					desc = a.DESC,
					filterID = filterID,
					isDungeonSet = isDungeonSet,
					classFile = (not isDungeonSet) and a.CLASS or nil,
					variants = {},
					firstIndex = idx,
				}
				sec.rowMap[rowKey] = row
				table.insert(sec.rows, row)
			end
			table.insert(row.variants, a)
		end
	end

	table.sort(sectionList, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.title < b.title
	end)

	-- Filter sections/rows to those applicable to at least one displayed character
	local filteredSections = {}
	for _, sec in ipairs(sectionList) do
		if currentFilter == "all" or sec.filterID == currentFilter then
			local keptRows = {}
			for _, row in ipairs(sec.rows) do
				local applicable = (#chars == 0)
				if not applicable then
					if row.classFile and not presentClasses[row.classFile] then
						applicable = false
					else
						for _, v in ipairs(row.variants) do
							local facOk = (not v.FACTION or v.FACTION == "Both" or presentFactions[v.FACTION])
							local clsOk = (not v.CLASS or v.CLASS == "" or presentClasses[v.CLASS])
							if facOk and clsOk then
								applicable = true
								break
							end
						end
					end
				end
				if applicable then
					table.insert(keptRows, row)
				end
			end
			if #keptRows > 0 then
				table.insert(filteredSections, {
					title = sec.title,
					filterID = sec.filterID,
					rows = keptRows,
				})
			end
		end
	end

	return filteredSections, presentFilters
end

local function MatchVariantForChar(row, char)
	if not char then return nil end
	local fallback = nil
	for _, v in ipairs(row.variants) do
		local clsOk = (not v.CLASS or v.CLASS == "" or v.CLASS == char.classFile)
		if clsOk then
			if v.FACTION == char.faction then
				return v
			elseif not v.FACTION or v.FACTION == "Both" then
				fallback = v
			end
		end
	end
	return fallback
end

local function EvalAttuneCell(row, char, toon)
	local variant = MatchVariantForChar(row, char)
	if not variant then
		return -1, "|cff3d4450--|r", nil, nil
	end
	if not toon then
		return 0, "|cff555d6b?|r", "Log into this character once with Attune enabled to record progress.", variant
	end
	if toon.skip and toon.skip[variant.ID] then
		return -2, "|cff666d7aSKIP|r", "Marked as 'Will not do' in Attune.", variant
	end

	local pct = tonumber(toon.attuned and toon.attuned[variant.ID]) or 0
	if pct > 100 then pct = 100 end
	if pct < 0 then pct = 0 end

	local doneSteps, totalSteps = CountAttuneSteps(variant.ID, toon)
	local stepStr = (totalSteps and totalSteps > 0) and string.format(" (%d / %d steps)", doneSteps or 0, totalSteps) or ""

	if pct >= 100 then
		return 4, TIER_HEX[4] .. "DONE|r", "Completed (100%)" .. stepStr, variant
	elseif pct >= 75 then
		return 3, string.format("%s%d%%|r", TIER_HEX[3], pct), string.format("Progress: %d%%%s", pct, stepStr), variant
	elseif pct >= 50 then
		return 2, string.format("%s%d%%|r", TIER_HEX[2], pct), string.format("Progress: %d%%%s", pct, stepStr), variant
	elseif pct > 0 then
		return 1, string.format("%s%d%%|r", TIER_HEX[1], pct), string.format("Progress: %d%%%s", pct, stepStr), variant
	else
		return 0, "|cff555d6b--|r", string.format("Not started (0%%%s)", stepStr), variant
	end
end

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	-- Category filter pill bar
	f.filterButtons = {}
	for _, ft in ipairs(FILTER_TABS) do
		local btn = NS:CreatePillButton(f, ft.label, ft.w, 26, function()
			currentFilter = ft.id
			Page:Refresh()
		end)
		f.filterButtons[ft.id] = btn
	end

	-- Main grid card
	local card = CreateFrame("Frame", nil, f)
	card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -34)
	card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)
	f.card = card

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
	title:SetText("ATTUNE MILESTONE")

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

	f.emptyText = NS:CreateText(card, 12, Theme.TEXT_MUTED, "CENTER")
	f.emptyText:SetPoint("CENTER")
	f.emptyText:SetText("No Attune milestones available for the selected filter.")
	f.emptyText:Hide()

	self.ui = f
	return f
end

function Page:Refresh()
	local f = self.ui
	if not f then return end

	local chars = NS:GetSortedCharacters("level", false)
	local sections, presentFilters = BuildGroupedRows(chars)

	-- Lay out visible filter pills
	if not presentFilters[currentFilter] then
		currentFilter = "all"
		sections, presentFilters = BuildGroupedRows(chars)
	end
	local fx = 0
	for _, ft in ipairs(FILTER_TABS) do
		local btn = f.filterButtons[ft.id]
		if btn then
			if presentFilters[ft.id] then
				btn:ClearAllPoints()
				btn:SetPoint("TOPLEFT", f, "TOPLEFT", fx, 0)
				btn:SetActive(ft.id == currentFilter)
				btn:Show()
				fx = fx + ft.w + 4
			else
				btn:Hide()
			end
		end
	end

	-- Resolve Attune toon records once per character
	local attuneToons = {}
	local doneByChar, totalByChar = {}, {}
	for cIdx, char in ipairs(chars) do
		attuneToons[cIdx] = FindAttuneToon(char)
		doneByChar[cIdx] = 0
		totalByChar[cIdx] = 0
	end

	-- Pre-evaluate cells so character headers show accurate [done/total]
	local evalCache = {}
	local flatRowIdx = 0
	for sIdx, sec in ipairs(sections) do
		evalCache[sIdx] = {}
		for rIdx, rowDef in ipairs(sec.rows) do
			flatRowIdx = flatRowIdx + 1
			evalCache[sIdx][rIdx] = {}
			for cIdx, char in ipairs(chars) do
				local state, text, detail, variant = EvalAttuneCell(rowDef, char, attuneToons[cIdx])
				evalCache[sIdx][rIdx][cIdx] = {
					state = state,
					text = text,
					detail = detail,
					variant = variant,
				}
				if state >= 0 then
					totalByChar[cIdx] = totalByChar[cIdx] + 1
					if state == 4 then
						doneByChar[cIdx] = doneByChar[cIdx] + 1
					end
				end
			end
		end
	end

	-- Character Column Headers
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

		local hasToon = attuneToons[cIdx] ~= nil
		h:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:AddLine(NS:ColorizeClass(char.name, char.classFile))
			GameTooltip:AddLine(string.format("Level %d %s %s", char.level or 1, char.raceName or "", char.className or ""), 0.85, 0.88, 0.92)
			if hasToon then
				GameTooltip:AddLine(string.format("Attune Completed: %d / %d", done, totalForChar), 0.22, 0.94, 0.61)
			else
				GameTooltip:AddLine("No Attune data recorded yet", 0.95, 0.65, 0.25)
			end
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Click to inspect character", 0.65, 0.70, 0.78)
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

	for sIdx, sec in ipairs(sections) do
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
		ch.label:SetText(sec.title)
		ch:Show()
		y = y + CAT_H

		for rIdx, rowDef in ipairs(sec.rows) do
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
				row.label:SetWordWrap(false)
				row.cells = {}
				f.rows[rowIdx] = row
			end

			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
			row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (rowIdx % 2 == 0) and 0.45 or 0.14)
			row.icon:SetTexture(rowDef.icon or "Interface\\Icons\\inv_scroll_03")

			local labelText = rowDef.name
			if rowDef.levels and rowDef.levels ~= "" then
				labelText = labelText .. " |cff666d7a(" .. rowDef.levels .. ")|r"
			end
			row.label:SetText(labelText)

			local rowEvals = evalCache[sIdx][rIdx] or {}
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

				local ev = rowEvals[cIdx] or { state = -1, text = "|cff3d4450--|r" }
				local style = TIER_CELL_STYLE[ev.state]
				if style then
					cell.bg:SetVertexColor(style.bg[1], style.bg[2], style.bg[3], style.bg[4])
					cell.border:SetColor(style.border)
				elseif ev.state == -1 then
					cell.bg:SetVertexColor(Theme.BG_INPUT[1], Theme.BG_INPUT[2], Theme.BG_INPUT[3], 0.35)
					cell.border:SetColor(Theme.BORDER_SUBTLE)
				else
					cell.bg:SetVertexColor(Theme.BG_INPUT[1], Theme.BG_INPUT[2], Theme.BG_INPUT[3], 0.85)
					cell.border:SetColor(Theme.BORDER_SUBTLE)
				end
				cell.text:SetText(ev.text)

				cell:SetScript("OnEnter", function(self)
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:AddLine(NS:ColorizeClass(char.name, char.classFile))
					local titleLine = rowDef.name
					if rowDef.levels and rowDef.levels ~= "" then
						titleLine = titleLine .. " (Lv " .. rowDef.levels .. ")"
					end
					GameTooltip:AddLine(titleLine, 1, 0.82, 0)
					if ev.state == -1 then
						GameTooltip:AddLine("Not applicable to this character's class or faction.", 0.55, 0.60, 0.68, true)
					elseif ev.detail and ev.detail ~= "" then
						GameTooltip:AddLine(ev.detail, 0.88, 0.91, 0.95, true)
					end
					local desc = (ev.variant and ev.variant.DESC) or rowDef.desc
					if desc and desc ~= "" then
						GameTooltip:AddLine(" ")
						GameTooltip:AddLine(desc, 0.68, 0.73, 0.80, true)
					end
					if type(_G.Attune_SlashCommandHandler) == "function" then
						GameTooltip:AddLine(" ")
						GameTooltip:AddLine("Click to open Attune", 0.0, 0.85, 0.61)
					end
					GameTooltip:Show()
				end)
				cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
				cell:SetScript("OnClick", function()
					if type(_G.Attune_SlashCommandHandler) == "function" then
						pcall(_G.Attune_SlashCommandHandler, "")
					end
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

	f.emptyText:SetShown(flatRowIdx == 0)
	f.scrollWrap:UpdateScroll(y + 8, totalW)
end

NS:RegisterPage("attune", Page)
