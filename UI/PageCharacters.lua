local _, NS = ...
local Theme = NS.Theme

local Page = {}
local selectedGUID = nil
local currentSubTab = "containers"
local showBags = true
local showBank = true
local investedOnly = true

local function CreateItemSlotButton(parent)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetSize(34, 34)
	btn.bg = NS:ApplySolidBG(btn, Theme.BG_INPUT)
	btn.border = NS:ApplyBorder(btn, Theme.BORDER_SUBTLE)

	btn.icon = btn:CreateTexture(nil, "ARTWORK")
	btn.icon:SetPoint("TOPLEFT", 2, -2)
	btn.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	btn.count = NS:CreateText(btn, 10, Theme.TEXT_PRIMARY, "RIGHT")
	btn.count:SetPoint("BOTTOMRIGHT", -2, 2)

	btn:SetScript("OnEnter", function(self)
		if not self.itemLink and not self.itemID then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.itemLink then
			GameTooltip:SetHyperlink(self.itemLink)
		else
			GameTooltip:SetHyperlink("item:" .. self.itemID .. ":0:0:0:0:0:0:0")
		end
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	btn:SetScript("OnClick", function(self, mouseBtn)
		if mouseBtn ~= "LeftButton" then return end
		local link = self.itemLink or (self.itemID and select(2, C_Item.GetItemInfo(self.itemID)))
		if not link then return end
		if IsControlKeyDown() then
			DressUpItemLink(link)
		elseif IsShiftKeyDown() then
			local chat = ChatEdit_GetLastActiveWindow()
			if chat and chat:IsShown() then chat:Insert(link) end
		end
	end)

	return btn
end

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	-- Character Selector Strip
	local charStrip = CreateFrame("Frame", nil, f)
	charStrip:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	charStrip:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	charStrip:SetHeight(32)
	f.charStrip = charStrip
	f.charButtons = {}

	-- Sub-tab & Filter Row
	local subBar = CreateFrame("Frame", nil, f)
	subBar:SetPoint("TOPLEFT", charStrip, "BOTTOMLEFT", 0, -8)
	subBar:SetPoint("TOPRIGHT", charStrip, "BOTTOMRIGHT", 0, -8)
	subBar:SetHeight(28)

	f.subButtons = {}
	local subTabs = {
		{ id = "containers", label = "Bags & Bank",    w = 96 },
		{ id = "talents",    label = "Talents",        w = 82 },
		{ id = "legacy",     label = "Legacy Talents", w = 112 },
		{ id = "quests",     label = "Quest Log",      w = 88 },
		{ id = "mails",      label = "Mailbox",        w = 78 },
	}
	local sx = 0
	for _, st in ipairs(subTabs) do
		local btn = NS:CreatePillButton(subBar, st.label, st.w, 26, function()
			currentSubTab = st.id
			Page:Refresh()
		end)
		btn:SetPoint("LEFT", subBar, "LEFT", sx, 0)
		f.subButtons[st.id] = btn
		sx = sx + st.w + 6
	end

	f.bagsToggle = NS:CreatePillButton(subBar, "Bags", 62, 26, function()
		showBags = not showBags
		Page:Refresh()
	end)
	f.bagsToggle:SetPoint("RIGHT", subBar, "RIGHT", -68, 0)

	f.bankToggle = NS:CreatePillButton(subBar, "Bank", 62, 26, function()
		showBank = not showBank
		Page:Refresh()
	end)
	f.bankToggle:SetPoint("RIGHT", subBar, "RIGHT", 0, 0)

	f.investedToggle = NS:CreatePillButton(subBar, "Invested Only", 104, 26, function()
		investedOnly = not investedOnly
		Page:Refresh()
	end)
	f.investedToggle:SetPoint("RIGHT", subBar, "RIGHT", 0, 0)

	-- Content Card
	local card = CreateFrame("Frame", nil, f)
	card:SetPoint("TOPLEFT", subBar, "BOTTOMLEFT", 0, -8)
	card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)

	local scrollWrap = NS:CreateScrollContainer(card)
	scrollWrap:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -10)
	scrollWrap:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -4, 10)
	f.scrollWrap = scrollWrap

	f.slotPool = {}
	f.headerPool = {}
	f.rowPool = {}
	f.treeCardPool = {}
	f.talentRowPool = {}
	f.legacyCardPool = {}

	self.ui = f
	return f
end

local function HidePools(f)
	for _, b in ipairs(f.slotPool) do b:Hide() end
	for _, h in ipairs(f.headerPool) do h:Hide() end
	for _, r in ipairs(f.rowPool) do r:Hide() end
	for _, c in ipairs(f.treeCardPool) do c:Hide() end
	for _, t in ipairs(f.talentRowPool) do t:Hide() end
	for _, l in ipairs(f.legacyCardPool) do l:Hide() end
end

local function GetHeaderFS(f, idx)
	if not f.headerPool[idx] then
		f.headerPool[idx] = NS:CreateText(f.scrollWrap.content, 12, Theme.ACCENT, "LEFT")
	end
	return f.headerPool[idx]
end

local function GetSlotBtn(f, idx)
	if not f.slotPool[idx] then
		f.slotPool[idx] = CreateItemSlotButton(f.scrollWrap.content)
	end
	return f.slotPool[idx]
end

local function GetListRow(f, idx)
	if not f.rowPool[idx] then
		local r = CreateFrame("Frame", nil, f.scrollWrap.content)
		r:SetHeight(26)
		r.bg = NS:ApplySolidBG(r, Theme.BG_ROW_ALT)
		r.left = NS:CreateText(r, 11, Theme.TEXT_PRIMARY, "LEFT")
		r.left:SetPoint("LEFT", 10, 0)
		r.right = NS:CreateText(r, 11, Theme.TEXT_MUTED, "RIGHT")
		r.right:SetPoint("RIGHT", -10, 0)
		f.rowPool[idx] = r
	end
	return f.rowPool[idx]
end

local function GetTreeCard(f, idx)
	if not f.treeCardPool[idx] then
		local c = CreateFrame("Frame", nil, f.scrollWrap.content)
		NS:ApplySolidBG(c, Theme.BG_HEADER)
		c.border = NS:ApplyBorder(c, Theme.BORDER)

		local hdr = CreateFrame("Frame", nil, c)
		hdr:SetPoint("TOPLEFT", c, "TOPLEFT", 1, -1)
		hdr:SetPoint("TOPRIGHT", c, "TOPRIGHT", -1, -1)
		hdr:SetHeight(34)
		NS:ApplySolidBG(hdr, Theme.BG_SIDEBAR)

		c.icon = hdr:CreateTexture(nil, "ARTWORK")
		c.icon:SetSize(22, 22)
		c.icon:SetPoint("LEFT", 8, 0)
		c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

		c.title = NS:CreateText(hdr, 12, Theme.TEXT_PRIMARY, "LEFT")
		c.title:SetPoint("LEFT", c.icon, "RIGHT", 8, 0)

		c.points = NS:CreateText(hdr, 12, Theme.ACCENT, "RIGHT")
		c.points:SetPoint("RIGHT", -10, 0)

		f.treeCardPool[idx] = c
	end
	return f.treeCardPool[idx]
end

local function GetTalentRow(f, idx)
	if not f.talentRowPool[idx] then
		local r = CreateFrame("Button", nil, f.scrollWrap.content)
		r:SetHeight(28)
		r.bg = NS:ApplySolidBG(r, Theme.BG_ROW_ALT)

		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(20, 20)
		r.icon:SetPoint("LEFT", 6, 0)
		r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

		r.name = NS:CreateText(r, 11, Theme.TEXT_PRIMARY, "LEFT")
		r.name:SetPoint("LEFT", r.icon, "RIGHT", 7, 0)
		r.name:SetPoint("RIGHT", r, "RIGHT", -38, 0)

		r.rank = NS:CreateText(r, 11, Theme.ACCENT, "RIGHT")
		r.rank:SetPoint("RIGHT", -8, 0)
		r.rank:SetWidth(32)

		f.talentRowPool[idx] = r
	end
	return f.talentRowPool[idx]
end

local function GetLegacyCard(f, idx)
	if not f.legacyCardPool[idx] then
		local c = CreateFrame("Button", nil, f.scrollWrap.content)
		c:SetHeight(54)
		c.bg = NS:ApplySolidBG(c, Theme.BG_HEADER)
		c.border = NS:ApplyBorder(c, Theme.BORDER)

		c.iconWrap = CreateFrame("Frame", nil, c)
		c.iconWrap:SetSize(34, 34)
		c.iconWrap:SetPoint("LEFT", 10, 0)
		NS:ApplySolidBG(c.iconWrap, Theme.BG_INPUT)
		c.iconBorder = NS:ApplyBorder(c.iconWrap, Theme.BORDER_SUBTLE)

		c.icon = c.iconWrap:CreateTexture(nil, "ARTWORK")
		c.icon:SetPoint("TOPLEFT", 2, -2)
		c.icon:SetPoint("BOTTOMRIGHT", -2, 2)
		c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

		c.name = NS:CreateText(c, 12, Theme.TEXT_PRIMARY, "LEFT")
		c.name:SetPoint("TOPLEFT", c.iconWrap, "TOPRIGHT", 10, -2)
		c.name:SetPoint("RIGHT", c, "RIGHT", -48, 0)

		c.desc = NS:CreateText(c, 10, Theme.TEXT_MUTED, "LEFT")
		c.desc:SetPoint("BOTTOMLEFT", c.iconWrap, "BOTTOMRIGHT", 10, 2)
		c.desc:SetPoint("RIGHT", c, "RIGHT", -48, 0)

		c.rank = NS:CreateText(c, 12, Theme.ACCENT, "RIGHT")
		c.rank:SetPoint("RIGHT", -12, 0)
		c.rank:SetWidth(36)

		f.legacyCardPool[idx] = c
	end
	return f.legacyCardPool[idx]
end

function Page:Refresh(arg)
	local f = self.ui
	if not f then return end

	if type(arg) == "table" then
		if arg.guid then selectedGUID = arg.guid end
		if arg.subTab then currentSubTab = arg.subTab end
	end

	local chars = NS:GetSortedCharacters("name", true)
	if not selectedGUID or not (AltTabDB and AltTabDB.characters and AltTabDB.characters[selectedGUID]) then
		selectedGUID = NS:GetCurrentGUID()
		if (not selectedGUID or not AltTabDB.characters[selectedGUID]) and chars[1] then
			selectedGUID = chars[1].guid
		end
	end

	-- Character Strip
	for _, b in ipairs(f.charButtons) do b:Hide() end
	local cx = 0
	for i, c in ipairs(chars) do
		local btn = f.charButtons[i]
		if not btn then
			btn = NS:CreatePillButton(f.charStrip, "", 115, 28)
			f.charButtons[i] = btn
		end
		btn:ClearAllPoints()
		btn:SetPoint("LEFT", f.charStrip, "LEFT", cx, 0)
		local shortName = c.name:match("^(%S+)") or c.name
		btn.label:SetText(NS:ColorizeClass(shortName, c.classFile))
		btn:SetWidth(math.max(82, btn.label:GetStringWidth() + 24))
		btn:SetActive(c.guid == selectedGUID)
		btn:SetScript("OnClick", function()
			selectedGUID = c.guid
			Page:Refresh()
		end)
		btn:Show()
		cx = cx + btn:GetWidth() + 6
	end

	for id, btn in pairs(f.subButtons) do
		btn:SetActive(id == currentSubTab)
	end
	f.bagsToggle:SetShown(currentSubTab == "containers")
	f.bankToggle:SetShown(currentSubTab == "containers")
	f.bagsToggle:SetActive(showBags)
	f.bankToggle:SetActive(showBank)

	local isTalentTab = (currentSubTab == "talents" or currentSubTab == "legacy")
	f.investedToggle:SetShown(isTalentTab)
	f.investedToggle:SetActive(investedOnly)
	f.investedToggle.label:SetText(investedOnly and "Invested Only" or "Show All")

	HidePools(f)
	local char = selectedGUID and AltTabDB.characters[selectedGUID]
	if not char then
		local h = GetHeaderFS(f, 1)
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 4, -4)
		h:SetText("No character data available yet.")
		h:Show()
		f.scrollWrap:UpdateScroll(40)
		return
	end

	local y = 0
	local hIdx, sIdx, rIdx = 0, 0, 0
	local availW = math.max(520, f.scrollWrap.scroll:GetWidth() - 6)
	local colsPerRow = math.max(8, math.floor(availW / 38))

	if currentSubTab == "containers" then
		local sections = {}
		if showBags then
			local items = {}
			for bagID = 0, 5 do
				local bag = char.bags and char.bags[bagID]
				if bag and bag.slots then
					for slot = 1, bag.size do
						if bag.slots[slot] then table.insert(items, bag.slots[slot]) end
					end
				end
			end
			table.insert(sections, {
				title = string.format("Bags  |cff99a5b8(%d items, %d / %d slots free)|r", #items, char.bagFree or 0, char.bagSlots or 0),
				items = items,
			})
		end
		if showBank then
			local items = {}
			local bankOrder = { -1, 6, 7, 8, 9, 10, 11, 12 }
			for _, bagID in ipairs(bankOrder) do
				local bag = char.bank and char.bank[bagID]
				if bag and bag.slots then
					for slot = 1, bag.size do
						if bag.slots[slot] then table.insert(items, bag.slots[slot]) end
					end
				end
			end
			local sub = char.bankVisited
				and string.format("(%d items, %d / %d slots free)", #items, char.bankFree or 0, char.bankSlots or 0)
				or "(Visit a banker on this character to scan)"
			table.insert(sections, {
				title = "Bank  |cff99a5b8" .. sub .. "|r",
				items = items,
			})
		end

		for _, sec in ipairs(sections) do
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText(sec.title)
			h:Show()
			y = y + 22

			for i, item in ipairs(sec.items) do
				sIdx = sIdx + 1
				local btn = GetSlotBtn(f, sIdx)
				local col = (i - 1) % colsPerRow
				local row = math.floor((i - 1) / colsPerRow)
				btn:ClearAllPoints()
				btn:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", col * 38, -(y + row * 38))
				btn.itemID = item.id
				btn.itemLink = item.link
				local tex = item.icon or C_Item.GetItemIconByID(item.id or item.link) or select(5, C_Item.GetItemInfoInstant(item.id or item.link))
				btn.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
				btn.count:SetText((item.count and item.count > 1) and tostring(item.count) or "")

				local quality = item.quality or select(3, C_Item.GetItemInfo(item.link or item.id)) or 1
				if quality >= 2 then
					local r, g, b = C_Item.GetItemQualityColor(quality)
					btn.border:SetColor({ r, g, b, 0.85 })
				else
					btn.border:SetColor(Theme.BORDER_SUBTLE)
				end
				btn:Show()
			end

			local numRows = math.max(1, math.ceil(#sec.items / colsPerRow))
			y = y + numRows * 38 + 14
		end

	elseif currentSubTab == "talents" then
		local tData = char.talents
		local trees = tData and tData.trees
		if not trees or #trees == 0 then
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText("No talent data scanned yet. Log into this character (level 10+) and click Rescan.")
			h:Show()
			y = y + 28
		else
			-- Build summary banner (e.g., Arms 31 / Fury 20 / Protection 0)
			local summaryParts = {}
			for _, tr in ipairs(trees) do
				table.insert(summaryParts, string.format("%s |cff%s%d|r", tr.name, Theme.ACCENT_HEX, tr.points or 0))
			end
			local unspentStr = (tData.unspent and tData.unspent > 0) and ("   |cffffd740(" .. tData.unspent .. " unspent)|r") or ""
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText("Build:  |cffffffff" .. table.concat(summaryParts, "  |cff666d7a/|r  ") .. "|r" .. unspentStr)
			h:Show()
			y = y + 26

			local numTrees = #trees
			local gap = 10
			local cardW = math.floor((availW - gap * (numTrees - 1)) / numTrees)
			local maxCardH = 80
			local tRowIdx = 0

			for tIdx, tr in ipairs(trees) do
				local card = GetTreeCard(f, tIdx)
				card:ClearAllPoints()
				card:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", (tIdx - 1) * (cardW + gap), -y)
				card:SetWidth(cardW)
				card.icon:SetTexture(tr.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
				card.title:SetText(tr.name or ("Tree " .. tIdx))
				card.points:SetText(tostring(tr.points or 0))
				card.border:SetColor((tr.points and tr.points > 0) and Theme.BORDER or Theme.BORDER_SUBTLE)

				local visible = {}
				for _, tal in ipairs(tr.talents or {}) do
					if (not investedOnly) or (tal.rank and tal.rank > 0) then
						table.insert(visible, tal)
					end
				end
				table.sort(visible, function(a, b)
					if (a.tier or 1) ~= (b.tier or 1) then return (a.tier or 1) < (b.tier or 1) end
					return (a.column or 1) < (b.column or 1)
				end)

				local ry = 38
				for i, tal in ipairs(visible) do
					tRowIdx = tRowIdx + 1
					local trRow = GetTalentRow(f, tRowIdx)
					trRow:SetParent(card)
					trRow:ClearAllPoints()
					trRow:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -ry)
					trRow:SetPoint("TOPRIGHT", card, "TOPRIGHT", -4, -ry)

					local isInvested = (tal.rank or 0) > 0
					local isMax = isInvested and (tal.rank >= (tal.maxRank or 1))
					trRow.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (i % 2 == 0) and 0.45 or 0.15)
					trRow.icon:SetTexture(tal.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
					trRow.icon:SetDesaturated(not isInvested)
					trRow.icon:SetAlpha(isInvested and 1 or 0.45)

					if isInvested then
						trRow.name:SetTextColor(Theme.TEXT_PRIMARY[1], Theme.TEXT_PRIMARY[2], Theme.TEXT_PRIMARY[3], 1)
					else
						trRow.name:SetTextColor(Theme.TEXT_DIM[1], Theme.TEXT_DIM[2], Theme.TEXT_DIM[3], 0.8)
					end
					trRow.name:SetText(tal.name or "Talent")

					local rCol = isMax and Theme.ACCENT or (isInvested and Theme.GOLD or Theme.TEXT_DIM)
					trRow.rank:SetTextColor(rCol[1], rCol[2], rCol[3], 1)
					trRow.rank:SetText(string.format("%d/%d", tal.rank or 0, tal.maxRank or 1))

					trRow:SetScript("OnEnter", function(self)
						GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
						if tal.desc and tal.desc ~= "" then
							GameTooltip:AddLine(tal.name or "Talent", 0.0, 0.85, 0.61)
							GameTooltip:AddLine(string.format("Rank %d / %d", tal.rank or 0, tal.maxRank or 1), 1, 0.84, 0.25)
							GameTooltip:AddLine(" ")
							GameTooltip:AddLine(tal.desc, 0.9, 0.92, 0.95, true)
						elseif tal.spellID then
							GameTooltip:SetSpellByID(tal.spellID)
						else
							GameTooltip:AddLine(tal.name or "Talent", 1, 1, 1)
							GameTooltip:AddLine(string.format("Rank %d / %d (Tier %d)", tal.rank or 0, tal.maxRank or 1, tal.tier or 1), 0.7, 0.78, 0.85)
						end
						GameTooltip:Show()
					end)
					trRow:SetScript("OnLeave", function() GameTooltip:Hide() end)
					trRow:Show()
					ry = ry + 29
				end

				local cardH = math.max(66, ry + 6)
				card:SetHeight(cardH)
				card:Show()
				if cardH > maxCardH then maxCardH = cardH end
			end
			y = y + maxCardH + 12
		end

	elseif currentSubTab == "legacy" then
		local lData = char.legacyTalents
		local nodes = lData and lData.nodes
		if not nodes or #nodes == 0 then
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText("No Legacy Talents detected yet.")
			h:Show()
			y = y + 22

			hIdx = hIdx + 1
			local h2 = GetHeaderFS(f, hIdx)
			h2:ClearAllPoints()
			h2:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h2:SetTextColor(Theme.TEXT_MUTED[1], Theme.TEXT_MUTED[2], Theme.TEXT_MUTED[3], 1)
			h2:SetText("Open your Legacy window in-game and click Rescan (or run /alttab legacydebug to inspect Forever's API).")
			h2:Show()
			y = y + 28
		else
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText(string.format("Legacy Talents  |cff99a5b8(%d total points invested)|r", lData.totalSpent or 0))
			h:Show()
			y = y + 26

			local visible = {}
			for _, node in ipairs(nodes) do
				if (not investedOnly) or (node.rank and node.rank > 0) then
					table.insert(visible, node)
				end
			end

			local gap = 10
			local cardW = math.floor((availW - gap) / 2)
			for i, node in ipairs(visible) do
				local c = GetLegacyCard(f, i)
				local col = (i - 1) % 2
				local row = math.floor((i - 1) / 2)
				c:ClearAllPoints()
				c:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", col * (cardW + gap), -(y + row * 62))
				c:SetWidth(cardW)

				local isActive = (node.rank or 0) > 0
				local isMax = isActive and (node.rank >= (node.maxRank or 1))
				c.icon:SetTexture(node.icon or "Interface\\Icons\\INV_Misc_Book_09")
				c.icon:SetDesaturated(not isActive)
				c.iconBorder:SetColor(isActive and Theme.ACCENT or Theme.BORDER_SUBTLE)
				c.border:SetColor(isActive and Theme.BORDER or Theme.BORDER_SUBTLE)

				c.name:SetText(node.name or "Legacy Talent")
				local cleanDesc = (node.desc or ""):gsub("\n", " ")
				c.desc:SetText(cleanDesc ~= "" and cleanDesc or (node.treeName or "Legacy Perk"))

				local rCol = isMax and Theme.ACCENT or (isActive and Theme.GOLD or Theme.TEXT_DIM)
				c.rank:SetTextColor(rCol[1], rCol[2], rCol[3], 1)
				c.rank:SetText(string.format("%d/%d", node.rank or 0, node.maxRank or 1))

				c:SetScript("OnEnter", function(self)
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:AddLine(node.name or "Legacy Talent", 0.0, 0.85, 0.61)
					GameTooltip:AddLine(string.format("Rank %d / %d", node.rank or 0, node.maxRank or 1), 1, 0.84, 0.25)
					if node.desc and node.desc ~= "" then
						GameTooltip:AddLine(" ")
						GameTooltip:AddLine(node.desc, 0.9, 0.92, 0.95, true)
					elseif node.spellID then
						GameTooltip:SetSpellByID(node.spellID)
					end
					GameTooltip:Show()
				end)
				c:SetScript("OnLeave", function() GameTooltip:Hide() end)
				c:Show()
			end

			local numRows = math.max(1, math.ceil(#visible / 2))
			y = y + numRows * 62 + 10
		end

	elseif currentSubTab == "quests" then
		local quests = char.quests or {}
		if #quests == 0 then
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText("No active quests recorded for this character.")
			h:Show()
			y = y + 28
		else
			for i, q in ipairs(quests) do
				rIdx = rIdx + 1
				local r = GetListRow(f, rIdx)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
				r:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
				r.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (i % 2 == 0) and 0.5 or 0.2)
				local status = q.isComplete and " |cff00d99b(Complete)|r" or ""
				r.left:SetText(string.format("|cff666d7a[%d]|r %s%s", q.level or 0, q.title, status))
				r.right:SetText(q.header or "")
				r:Show()
				y = y + 27
			end
		end

	elseif currentSubTab == "mails" then
		local mails = char.mails or {}
		if #mails == 0 then
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText("Mailbox is empty (or not yet visited on this character).")
			h:Show()
			y = y + 28
		else
			for i, m in ipairs(mails) do
				rIdx = rIdx + 1
				local r = GetListRow(f, rIdx)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
				r:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
				r.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (i % 2 == 0) and 0.5 or 0.2)
				local moneyStr = (m.money and m.money > 0) and ("  " .. NS:FormatMoney(m.money)) or ""
				local attStr = (m.attachments and #m.attachments > 0) and ("  |cff00d99b[" .. #m.attachments .. " items]|r") or ""
				r.left:SetText(string.format("%s |cff666d7afrom %s|r%s%s", m.subject, m.sender, moneyStr, attStr))
				r.right:SetText("Expires: " .. NS:FormatDuration((m.expiresAt or 0) - time()))
				r:Show()
				y = y + 27
			end
		end
	end

	f.scrollWrap:UpdateScroll(y + 10)
end

NS:RegisterPage("characters", Page)
