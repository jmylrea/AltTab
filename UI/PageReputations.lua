local _, NS = ...
local Theme = NS.Theme

local Page = {}

local STANDING_COLORS = {
	[1] = { 0.70, 0.15, 0.15 }, -- Hated
	[2] = { 0.88, 0.22, 0.22 }, -- Hostile
	[3] = { 0.85, 0.50, 0.18 }, -- Unfriendly
	[4] = { 0.85, 0.75, 0.20 }, -- Neutral
	[5] = { 0.15, 0.75, 0.35 }, -- Friendly
	[6] = { 0.00, 0.80, 0.65 }, -- Honored
	[7] = { 0.65, 0.40, 0.95 }, -- Revered
	[8] = { 0.00, 0.85, 0.61 }, -- Exalted
}

local STANDING_SHORT = {
	[1] = "Hat", [2] = "Hos", [3] = "Unf", [4] = "Neu",
	[5] = "Fri", [6] = "Hon", [7] = "Rev", [8] = "Exa",
}

local LABEL_W = 175
local COL_W   = 68
local ROW_H   = 28

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	local card = CreateFrame("Frame", nil, f)
	card:SetAllPoints(f)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)

	local headerClip = CreateFrame("ScrollFrame", nil, card)
	headerClip:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
	headerClip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -11, -1)
	headerClip:SetHeight(38)
	NS:ApplySolidBG(headerClip, Theme.BG_HEADER)

	local headerBar = CreateFrame("Frame", nil, headerClip)
	headerBar:SetSize(800, 38)
	headerClip:SetScrollChild(headerBar)

	local hDiv = card:CreateTexture(nil, "BORDER")
	hDiv:SetTexture("Interface\\Buttons\\WHITE8x8")
	hDiv:SetVertexColor(Theme.BORDER[1], Theme.BORDER[2], Theme.BORDER[3], Theme.BORDER[4])
	hDiv:SetPoint("TOPLEFT", headerClip, "BOTTOMLEFT", 0, 0)
	hDiv:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -39)
	hDiv:SetHeight(1)

	local title = NS:CreateText(headerBar, 11, Theme.TEXT_DIM, "LEFT")
	title:SetPoint("LEFT", headerBar, "LEFT", 12, 0)
	title:SetText("FACTION")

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
	f.rows = {}

	self.ui = f
	return f
end

function Page:Refresh()
	local f = self.ui
	if not f then return end

	local chars = NS:GetSortedCharacters("level", false)

	-- Collect unique factions discovered across all characters
	local factionSet = {}
	local factions = {}
	for _, char in ipairs(chars) do
		if char.reputations then
			for fName in pairs(char.reputations) do
				if not factionSet[fName] then
					factionSet[fName] = true
					table.insert(factions, fName)
				end
			end
		end
	end
	table.sort(factions)

	-- Headers (2-line character names)
	for _, h in ipairs(f.charHeaders) do h:Hide() end
	for cIdx, char in ipairs(chars) do
		local h = f.charHeaders[cIdx]
		if not h then
			h = CreateFrame("Button", nil, f.headerBar)
			h:SetSize(COL_W, 36)
			h.line1 = NS:CreateText(h, 10, Theme.TEXT_PRIMARY, "CENTER")
			h.line1:SetPoint("TOP", 0, -5)
			h.line1:SetWidth(COL_W - 4)
			h.line2 = NS:CreateText(h, 9, Theme.TEXT_PRIMARY, "CENTER")
			h.line2:SetPoint("BOTTOM", 0, 5)
			h.line2:SetWidth(COL_W - 4)
			h.single = NS:CreateText(h, 10, Theme.TEXT_PRIMARY, "CENTER")
			h.single:SetPoint("CENTER", 0, 0)
			h.single:SetWidth(COL_W - 4)
			f.charHeaders[cIdx] = h
		end
		h:ClearAllPoints()
		h:SetPoint("LEFT", f.headerBar, "LEFT", LABEL_W + (cIdx - 1) * COL_W, 0)
		local first, rest = (char.name or "?"):match("^(%S+)%s+(.+)$")
		if rest then
			h.single:Hide()
			h.line1:SetText(NS:ColorizeClass(first, char.classFile))
			h.line2:SetText(NS:ColorizeClass(rest, char.classFile))
			h.line1:Show()
			h.line2:Show()
		else
			h.line1:Hide()
			h.line2:Hide()
			h.single:SetText(NS:ColorizeClass(char.name or "?", char.classFile))
			h.single:Show()
		end
		h:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:AddLine(NS:ColorizeClass(char.name, char.classFile))
			GameTooltip:AddLine(string.format("Level %d %s %s", char.level or 1, char.raceName or "", char.className or ""), 0.85, 0.88, 0.92)
			GameTooltip:Show()
		end)
		h:SetScript("OnLeave", function() GameTooltip:Hide() end)
		h:SetScript("OnClick", function() NS:InspectCharacter(char.guid, "containers") end)
		h:Show()
	end

	local totalW = LABEL_W + (#chars * COL_W) + 12
	f.headerBar:SetWidth(math.max(totalW, math.max(1, f.headerClip:GetWidth())))

	local y = 0
	for rIdx, fName in ipairs(factions) do
		local row = f.rows[rIdx]
		if not row then
			row = CreateFrame("Frame", nil, f.scrollWrap.content)
			row:SetHeight(ROW_H)
			row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
			row.label = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
			row.label:SetPoint("LEFT", row, "LEFT", 12, 0)
			row.label:SetWidth(LABEL_W - 18)
			row.cells = {}
			f.rows[rIdx] = row
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
		row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
		row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (rIdx % 2 == 0) and 0.45 or 0.14)
		row.label:SetText(fName)

		for cIdx, char in ipairs(chars) do
			local cell = row.cells[cIdx]
			if not cell then
				cell = CreateFrame("Button", nil, row)
				cell:SetSize(COL_W - 6, 20)
				cell.bg = NS:ApplySolidBG(cell, Theme.BG_INPUT)
				cell.text = NS:CreateText(cell, 10, Theme.TEXT_PRIMARY, "CENTER")
				cell.text:SetAllPoints(cell)
				row.cells[cIdx] = cell
			end
			cell:ClearAllPoints()
			cell:SetPoint("LEFT", row, "LEFT", LABEL_W + (cIdx - 1) * COL_W + 3, 0)

			local rep = char.reputations and char.reputations[fName]
			if rep then
				local sc = STANDING_COLORS[rep.standing] or STANDING_COLORS[4]
				cell.bg:SetVertexColor(sc[1], sc[2], sc[3], 0.25)
				local label = (rep.standing == 8) and "Exalted" or string.format("%s %d%%", STANDING_SHORT[rep.standing] or "?", math.floor(((rep.current or 0) / math.max(1, rep.max or 1)) * 100))
				cell.text:SetTextColor(sc[1], sc[2], sc[3], 1)
				cell.text:SetText(label)
				cell:SetScript("OnEnter", function(self)
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:AddLine(NS:ColorizeClass(char.name, char.classFile) .. " - " .. fName)
					local standingName = _G["FACTION_STANDING_LABEL" .. (rep.standing or 4)] or "Neutral"
					GameTooltip:AddLine(string.format("%s: %d / %d", standingName, rep.current or 0, rep.max or 1), sc[1], sc[2], sc[3])
					GameTooltip:Show()
				end)
				cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
			else
				cell.bg:SetVertexColor(0, 0, 0, 0)
				cell.text:SetTextColor(Theme.TEXT_DIM[1], Theme.TEXT_DIM[2], Theme.TEXT_DIM[3], 0.6)
				cell.text:SetText("--")
				cell:SetScript("OnEnter", nil)
			end
			cell:Show()
		end
		for cIdx = #chars + 1, #row.cells do
			row.cells[cIdx]:Hide()
		end
		row:Show()
		y = y + ROW_H
	end

	for rIdx = #factions + 1, #f.rows do
		f.rows[rIdx]:Hide()
	end

	f.scrollWrap:UpdateScroll(y + 10, totalW)
end

NS:RegisterPage("reputations", Page)
