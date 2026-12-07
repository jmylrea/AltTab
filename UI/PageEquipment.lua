local _, NS = ...
local Theme = NS.Theme

local Page = {}

local SLOTS = {
	{ id = 1,  name = "Head",      icon = "Head" },
	{ id = 2,  name = "Neck",      icon = "Neck" },
	{ id = 3,  name = "Shoulder",  icon = "Shoulder" },
	{ id = 15, name = "Back",      icon = "Chest" },
	{ id = 5,  name = "Chest",     icon = "Chest" },
	{ id = 9,  name = "Wrist",     icon = "Wrists" },
	{ id = 10, name = "Hands",     icon = "Hands" },
	{ id = 6,  name = "Waist",     icon = "Waist" },
	{ id = 7,  name = "Legs",      icon = "Legs" },
	{ id = 8,  name = "Feet",      icon = "Feet" },
	{ id = 11, name = "Finger 1",  icon = "Finger" },
	{ id = 12, name = "Finger 2",  icon = "Finger" },
	{ id = 13, name = "Trinket 1", icon = "Trinket" },
	{ id = 14, name = "Trinket 2", icon = "Trinket" },
	{ id = 16, name = "Main Hand", icon = "MainHand" },
	{ id = 17, name = "Off Hand",  icon = "SecondaryHand" },
	{ id = 18, name = "Ranged",    icon = "Ranged" },
	{ id = 4,  name = "Shirt",     icon = "Shirt" },
	{ id = 19, name = "Tabard",    icon = "Tabard" },
}

local LABEL_W = 96
local COL_W   = 68
local ROW_H   = 38

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	local card = CreateFrame("Frame", nil, f)
	card:SetAllPoints(f)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)

	-- Synced Horizontal Character Header Clip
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

	local slotTitle = NS:CreateText(headerBar, 11, Theme.TEXT_DIM, "LEFT")
	slotTitle:SetPoint("LEFT", headerBar, "LEFT", 12, 0)
	slotTitle:SetText("SLOT")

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

	-- Column headers (all characters automatically shown)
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
			h.ilvl = NS:CreateText(h, 10, Theme.GOLD, "CENTER")
			h.ilvl:SetPoint("BOTTOM", 0, 4)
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
		h.ilvl:SetText((char.avgItemLevel and char.avgItemLevel > 0) and string.format("%.0f", char.avgItemLevel) or "--")
		h:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:AddLine(NS:ColorizeClass(char.name, char.classFile))
			GameTooltip:AddLine(string.format("Level %d %s %s", char.level or 1, char.raceName or "", char.className or ""), 0.85, 0.88, 0.92)
			if char.avgItemLevel and char.avgItemLevel > 0 then
				GameTooltip:AddDoubleLine("Avg iLvl:", string.format("%.1f", char.avgItemLevel), 0.65, 0.70, 0.78, 1, 0.84, 0.25)
			end
			if char.durability ~= nil then
				local broken = char.brokenCount or 0
				local dCol = NS:GetDurabilityColorHex(char.durability, broken)
				local brokenNote = (broken > 0) and string.format(" |cffeb4f4f(%d broken!)|r", broken) or ""
				GameTooltip:AddDoubleLine("Durability:", string.format("%s%d%%|r%s", dCol, char.durability, brokenNote), 0.65, 0.70, 0.78, 1, 1, 1)
			end
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Click to inspect character", 0.60, 0.65, 0.72)
			GameTooltip:Show()
		end)
		h:SetScript("OnLeave", function() GameTooltip:Hide() end)
		h:SetScript("OnClick", function() NS:InspectCharacter(char.guid, "containers") end)
		h:Show()
	end

	local totalW = LABEL_W + (#chars * COL_W) + 12
	f.headerBar:SetWidth(math.max(totalW, math.max(1, f.headerClip:GetWidth())))

	-- Equipment Matrix Rows
	local y = 0
	for rIdx, slotInfo in ipairs(SLOTS) do
		local row = f.rows[rIdx]
		if not row then
			row = CreateFrame("Frame", nil, f.scrollWrap.content)
			row:SetHeight(ROW_H)
			row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
			row.label = NS:CreateText(row, 11, Theme.TEXT_MUTED, "LEFT")
			row.label:SetPoint("LEFT", row, "LEFT", 12, 0)
			row.label:SetWidth(LABEL_W - 16)
			row.cells = {}
			f.rows[rIdx] = row
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
		row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
		row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (rIdx % 2 == 0) and 0.45 or 0.14)
		row.label:SetText(slotInfo.name)

		for cIdx, char in ipairs(chars) do
			local btn = row.cells[cIdx]
			if not btn then
				btn = CreateFrame("Button", nil, row)
				btn:SetSize(32, 32)
				btn.bg = NS:ApplySolidBG(btn, Theme.BG_INPUT)
				btn.border = NS:ApplyBorder(btn, Theme.BORDER_SUBTLE)
				btn.icon = btn:CreateTexture(nil, "ARTWORK")
				btn.icon:SetPoint("TOPLEFT", 2, -2)
				btn.icon:SetPoint("BOTTOMRIGHT", -2, 2)
				btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				btn.ilvl = NS:CreateText(btn, 9, Theme.TEXT_PRIMARY, "RIGHT")
				btn.ilvl:SetPoint("BOTTOMRIGHT", -2, 2)
				btn.brokenTag = NS:CreateText(btn, 10, Theme.DANGER, "LEFT")
				btn.brokenTag:SetPoint("TOPLEFT", 3, -2)
				btn.brokenTag:SetText("!")
				btn.brokenTag:Hide()

				btn:SetScript("OnEnter", function(self)
					if not self.itemLink and not self.itemID then return end
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					if self.itemLink then
						GameTooltip:SetHyperlink(self.itemLink)
					else
						GameTooltip:SetHyperlink("item:" .. self.itemID .. ":0:0:0:0:0:0:0")
					end
					if self.durMax and self.durMax > 0 then
						local cur = self.durCur or 0
						local pct = math.floor((cur / self.durMax) * 100 + 0.5)
						local col = NS:GetDurabilityColorHex(pct, (cur == 0) and 1 or 0)
						local stateStr = (cur == 0) and " |cffeb4f4f(BROKEN)|r" or ""
						GameTooltip:AddLine(" ")
						GameTooltip:AddDoubleLine("Saved Durability:", string.format("%s%d / %d (%d%%)|r%s", col, cur, self.durMax, pct, stateStr), 0.75, 0.80, 0.86, 1, 1, 1)
					end
					GameTooltip:Show()
				end)
				btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
				btn:SetScript("OnClick", function(self, mouseBtn)
					if mouseBtn ~= "LeftButton" then return end
					NS:HandleItemClick(self.itemLink, self.itemID)
				end)
				row.cells[cIdx] = btn
			end

			btn:ClearAllPoints()
			btn:SetPoint("LEFT", row, "LEFT", LABEL_W + (cIdx - 1) * COL_W + 8, 0)

			local item = char.equipment and char.equipment[slotInfo.id]
			if item and (item.link or item.id) then
				btn.itemID = item.id
				btn.itemLink = item.link
				btn.durCur = item.durCur
				btn.durMax = item.durMax
				local isBroken = item.durMax and item.durMax > 0 and (item.durCur or 0) == 0
				local tex = item.icon or C_Item.GetItemIconByID(item.id or item.link) or select(5, C_Item.GetItemInfoInstant(item.id or item.link))
				btn.icon:SetTexture(tex or ("Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. slotInfo.icon))
				btn.icon:SetAlpha(1)

				local _, _, q, ilvl = C_Item.GetItemInfo(item.link or item.id)
				q = q or item.quality or 1
				ilvl = (item.link and C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(item.link)) or ilvl or item.ilvl or 0
				btn.ilvl:SetText(ilvl > 0 and tostring(ilvl) or "")
				if isBroken then
					btn.bg:SetVertexColor(0.36, 0.06, 0.06, 0.85)
					btn.border:SetColor(Theme.DANGER)
					btn.brokenTag:Show()
				else
					btn.bg:SetVertexColor(Theme.BG_INPUT[1], Theme.BG_INPUT[2], Theme.BG_INPUT[3], Theme.BG_INPUT[4])
					btn.brokenTag:Hide()
					if q >= 2 then
						local r, g, b = C_Item.GetItemQualityColor(q)
						btn.border:SetColor({ r, g, b, 0.9 })
					else
						btn.border:SetColor(Theme.BORDER)
					end
				end
			else
				btn.itemID = nil
				btn.itemLink = nil
				btn.durCur = nil
				btn.durMax = nil
				btn.bg:SetVertexColor(Theme.BG_INPUT[1], Theme.BG_INPUT[2], Theme.BG_INPUT[3], Theme.BG_INPUT[4])
				btn.brokenTag:Hide()
				btn.icon:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. slotInfo.icon)
				btn.icon:SetAlpha(0.28)
				btn.ilvl:SetText("")
				btn.border:SetColor(Theme.BORDER_SUBTLE)
			end
			btn:Show()
		end

		for cIdx = #chars + 1, #row.cells do
			row.cells[cIdx]:Hide()
		end
		row:Show()
		y = y + ROW_H
	end

	f.scrollWrap:UpdateScroll(y + 8, totalW)
end

-- Live refresh when uncached alt items finish loading from the server
local pendingRefresh = false
NS:RegisterEvent("GET_ITEM_INFO_RECEIVED", function()
	if pendingRefresh or not Page.ui or not Page.ui:IsShown() then return end
	pendingRefresh = true
	C_Timer.After(0.25, function()
		pendingRefresh = false
		if Page.ui and Page.ui:IsShown() then
			Page:Refresh()
		end
	end)
end)

NS:RegisterPage("equipment", Page)
