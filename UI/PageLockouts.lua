local _, NS = ...
local Theme = NS.Theme

local Page = {}

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	local card = CreateFrame("Frame", nil, f)
	card:SetAllPoints(f)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)

	local scrollWrap = NS:CreateScrollContainer(card)
	scrollWrap:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -12)
	scrollWrap:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -4, 12)
	f.scrollWrap = scrollWrap
	f.headerPool = {}
	f.rowPool = {}

	f.emptyText = NS:CreateText(card, 12, Theme.TEXT_MUTED, "CENTER")
	f.emptyText:SetPoint("CENTER")
	f.emptyText:SetText("No active raid or dungeon lockouts across any characters.")

	self.ui = f
	return f
end

local function GetCharHeader(f, idx)
	if not f.headerPool[idx] then
		local h = CreateFrame("Button", nil, f.scrollWrap.content)
		h:SetHeight(28)
		h.bg = NS:ApplySolidBG(h, Theme.BG_HEADER)
		h.border = NS:ApplyBorder(h, Theme.BORDER_SUBTLE)

		h.name = NS:CreateText(h, 12, Theme.TEXT_PRIMARY, "LEFT")
		h.name:SetPoint("LEFT", 10, 0)

		h.count = NS:CreateText(h, 11, Theme.TEXT_MUTED, "RIGHT")
		h.count:SetPoint("RIGHT", -10, 0)

		f.headerPool[idx] = h
	end
	return f.headerPool[idx]
end

local function GetLockoutRow(f, idx)
	if not f.rowPool[idx] then
		local r = CreateFrame("Frame", nil, f.scrollWrap.content)
		r:SetHeight(30)
		r.bg = NS:ApplySolidBG(r, Theme.BG_ROW_ALT)

		r.title = NS:CreateText(r, 11, Theme.TEXT_PRIMARY, "LEFT")
		r.title:SetPoint("LEFT", 14, 0)
		r.title:SetWidth(290)

		r.progress = NS:CreateText(r, 11, Theme.ACCENT, "CENTER")
		r.progress:SetPoint("LEFT", r.title, "RIGHT", 12, 0)
		r.progress:SetWidth(110)

		r.idText = NS:CreateText(r, 10, Theme.TEXT_DIM, "CENTER")
		r.idText:SetPoint("LEFT", r.progress, "RIGHT", 10, 0)
		r.idText:SetWidth(90)

		r.reset = NS:CreateText(r, 11, Theme.GOLD, "RIGHT")
		r.reset:SetPoint("RIGHT", -12, 0)

		f.rowPool[idx] = r
	end
	return f.rowPool[idx]
end

function Page:Refresh()
	local f = self.ui
	if not f then return end

	for _, h in ipairs(f.headerPool) do h:Hide() end
	for _, r in ipairs(f.rowPool) do r:Hide() end

	local now = time()
	local chars = NS:GetSortedCharacters("level", false)
	local hIdx, rIdx = 0, 0
	local y = 0
	local totalLockouts = 0

	for _, char in ipairs(chars) do
		local active = {}
		if char.lockouts then
			for _, lock in ipairs(char.lockouts) do
				local rem = (lock.expiresAt or 0) - now
				if rem > 0 then
					table.insert(active, {
						name = lock.name or "Instance",
						diffName = lock.diffName or "",
						id = lock.id,
						numEncounters = lock.numEncounters or 0,
						encounterProgress = lock.encounterProgress or 0,
						remaining = rem,
					})
				end
			end
		end

		if #active > 0 then
			table.sort(active, function(a, b) return a.remaining < b.remaining end)
			totalLockouts = totalLockouts + #active

			hIdx = hIdx + 1
			local hdr = GetCharHeader(f, hIdx)
			hdr:ClearAllPoints()
			hdr:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
			hdr:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
			hdr.name:SetText(NS:ColorizeClass(char.name, char.classFile) .. string.format("  |cff666d7aLv %d|r", char.level or 1))
			hdr.count:SetText(string.format("|cff%s%d|r active %s", Theme.ACCENT_HEX, #active, (#active == 1) and "lockout" or "lockouts"))
			hdr:SetScript("OnEnter", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.85)
				self.border:SetColor(Theme.BORDER_FOCUS)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(NS:ColorizeClass(char.name, char.classFile))
				GameTooltip:AddLine("Click to inspect character", 0.65, 0.70, 0.78)
				GameTooltip:Show()
			end)
			hdr:SetScript("OnLeave", function(self)
				self.bg:SetVertexColor(Theme.BG_HEADER[1], Theme.BG_HEADER[2], Theme.BG_HEADER[3], Theme.BG_HEADER[4])
				self.border:SetColor(Theme.BORDER_SUBTLE)
				GameTooltip:Hide()
			end)
			hdr:SetScript("OnClick", function()
				NS:InspectCharacter(char.guid, "containers")
			end)
			hdr:Show()
			y = y + 30

			for i, lock in ipairs(active) do
				rIdx = rIdx + 1
				local row = GetLockoutRow(f, rIdx)
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
				row:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
				row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (i % 2 == 0) and 0.45 or 0.16)

				local diffStr = (lock.diffName ~= "") and (" |cff666d7a(" .. lock.diffName .. ")|r") or ""
				row.title:SetText(lock.name .. diffStr)

				if lock.numEncounters > 0 then
					row.progress:SetText(string.format("%d / %d bosses", lock.encounterProgress, lock.numEncounters))
				else
					row.progress:SetText("|cff555d6b--|r")
				end

				row.idText:SetText(lock.id and ("ID: " .. tostring(lock.id)) or "")
				row.reset:SetText("Resets in " .. NS:FormatDuration(lock.remaining))
				row:Show()
				y = y + 31
			end

			y = y + 10
		end
	end

	f.emptyText:SetShown(totalLockouts == 0)
	f.scrollWrap:UpdateScroll(y + 10)
end

NS:RegisterPage("lockouts", Page)
