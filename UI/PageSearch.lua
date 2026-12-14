local _, NS = ...
local Theme = NS.Theme

local Page = {}
local currentQuery = ""
local minRarity = 0

local function CollectMatches(query, rarityFilter)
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

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	-- Filter Bar
	local filters = {
		{ id = 0, label = "All Quality" },
		{ id = 2, label = "Uncommon+" },
		{ id = 3, label = "Rare+" },
		{ id = 4, label = "Epic+" },
	}
	f.filterBtns = {}
	local fx = 0
	for _, flt in ipairs(filters) do
		local btn = NS:CreatePillButton(f, flt.label, 96, 26, function()
			minRarity = flt.id
			Page:Refresh()
		end)
		btn:SetPoint("TOPLEFT", f, "TOPLEFT", fx, 0)
		f.filterBtns[flt.id] = btn
		fx = fx + 102
	end

	f.statusText = NS:CreateText(f, 11, Theme.TEXT_MUTED, "RIGHT")
	f.statusText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -6)
	f.statusText:SetPoint("LEFT", f, "TOPLEFT", 408, -6)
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

	self.ui = f
	return f
end

function Page:Refresh(queryArg)
	local f = self.ui
	if not f then return end

	if type(queryArg) == "string" then
		currentQuery = queryArg
	end

	for id, btn in pairs(f.filterBtns) do
		btn:SetActive(id == minRarity)
	end

	local results = CollectMatches(currentQuery, minRarity)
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
