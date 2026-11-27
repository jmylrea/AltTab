local _, NS = ...
local Theme = NS.Theme

local Page = {}

local function CreateSectionCard(parent, title, subtitle)
	local card = CreateFrame("Frame", nil, parent)
	NS:ApplySolidBG(card, Theme.BG_CARD)
	NS:ApplyBorder(card, Theme.BORDER)

	card.title = NS:CreateText(card, 13, Theme.ACCENT, "LEFT")
	card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -14)
	card.title:SetText(title)

	card.sub = NS:CreateText(card, 10, Theme.TEXT_DIM, "LEFT")
	card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
	card.sub:SetText(subtitle)

	local div = card:CreateTexture(nil, "BORDER")
	div:SetTexture("Interface\\Buttons\\WHITE8x8")
	div:SetVertexColor(Theme.BORDER_SUBTLE[1], Theme.BORDER_SUBTLE[2], Theme.BORDER_SUBTLE[3], Theme.BORDER_SUBTLE[4])
	div:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -46)
	div:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -46)
	div:SetHeight(1)

	return card
end

local function CreateThemeChoiceCard(parent, title, desc, onClick)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetHeight(64)
	btn.bg = NS:ApplySolidBG(btn, Theme.BG_INPUT)
	btn.border = NS:ApplyBorder(btn, Theme.BORDER)

	btn.title = NS:CreateText(btn, 12, Theme.TEXT_PRIMARY, "LEFT")
	btn.title:SetPoint("TOPLEFT", btn, "TOPLEFT", 14, -12)
	btn.title:SetText(title)

	btn.badge = NS:CreateText(btn, 10, Theme.ACCENT, "RIGHT")
	btn.badge:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -14, -13)

	btn.desc = NS:CreateText(btn, 10, Theme.TEXT_MUTED, "LEFT")
	btn.desc:SetPoint("TOPLEFT", btn.title, "BOTTOMLEFT", 0, -5)
	btn.desc:SetPoint("RIGHT", btn, "RIGHT", -14, 0)
	btn.desc:SetText(desc)

	btn.SetSelected = function(self, selected)
		self.isSelected = selected
		if selected then
			self.bg:SetVertexColor(Theme.ACCENT_SOFT[1], Theme.ACCENT_SOFT[2], Theme.ACCENT_SOFT[3], Theme.ACCENT_SOFT[4])
			self.border:SetColor(Theme.ACCENT)
			self.badge:SetText("ACTIVE")
		else
			self.bg:SetVertexColor(Theme.BG_INPUT[1], Theme.BG_INPUT[2], Theme.BG_INPUT[3], Theme.BG_INPUT[4])
			self.border:SetColor(Theme.BORDER)
			self.badge:SetText("")
		end
	end

	btn:SetScript("OnEnter", function(self)
		if not self.isSelected then
			self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.75)
			self.border:SetColor(Theme.BORDER_FOCUS)
		end
	end)
	btn:SetScript("OnLeave", function(self)
		self:SetSelected(self.isSelected)
	end)
	btn:SetScript("OnClick", onClick)
	return btn
end

local function CreateSettingRow(parent, yOffset, title, desc, btnLabel, btnWidth, onClick)
	local row = CreateFrame("Frame", nil, parent)
	row:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, yOffset)
	row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -16, yOffset)
	row:SetHeight(44)

	row.title = NS:CreateText(row, 12, Theme.TEXT_PRIMARY, "LEFT")
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -4)
	row.title:SetText(title)

	row.desc = NS:CreateText(row, 10, Theme.TEXT_DIM, "LEFT")
	row.desc:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
	row.desc:SetText(desc)

	row.btn = NS:CreatePillButton(row, btnLabel, btnWidth or 110, 26, onClick)
	row.btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)

	return row
end

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	-- 1. Appearance / Theme Card
	local themeCard = CreateSectionCard(f, "Appearance & Theme", "Choose between AltTab's modern dark look and WoW Forever's native Blizzard portrait frame")
	themeCard:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	themeCard:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	themeCard:SetHeight(178)

	f.blizzBtn = CreateThemeChoiceCard(
		themeCard,
		"Blizzard Default",
		"Native WoW portrait frame, metallic borders, crimson & gold accents",
		function()
			AltTabDB.settings.theme = "blizzard"
			Page:Refresh()
		end
	)
	f.blizzBtn:SetPoint("TOPLEFT", themeCard, "TOPLEFT", 16, -60)
	f.blizzBtn:SetPoint("RIGHT", themeCard, "CENTER", -6, 0)

	f.modernBtn = CreateThemeChoiceCard(
		themeCard,
		"Modern Dark",
		"Obsidian charcoal panels with crisp 1px borders and emerald highlights",
		function()
			AltTabDB.settings.theme = "modern"
			Page:Refresh()
		end
	)
	f.modernBtn:SetPoint("TOPRIGHT", themeCard, "TOPRIGHT", -16, -60)
	f.modernBtn:SetPoint("LEFT", themeCard, "CENTER", 6, 0)

	f.reloadNotice = NS:CreateText(themeCard, 11, Theme.GOLD, "LEFT")
	f.reloadNotice:SetPoint("BOTTOMLEFT", themeCard, "BOTTOMLEFT", 16, 18)
	f.reloadNotice:SetText("Theme changed — reload UI to apply the new window frame.")
	f.reloadNotice:Hide()

	f.reloadBtn = NS:CreatePillButton(themeCard, "Reload UI Now", 124, 26, function()
		ReloadUI()
	end)
	f.reloadBtn:SetPoint("BOTTOMRIGHT", themeCard, "BOTTOMRIGHT", -16, 12)
	f.reloadBtn:SetActive(true)
	f.reloadBtn:Hide()

	-- 2. Interface & Behavior Card
	local uiCard = CreateSectionCard(f, "Interface & Behavior", "Toggle minimap icon, item tooltips, and window layout")
	uiCard:SetPoint("TOPLEFT", themeCard, "BOTTOMLEFT", 0, -12)
	uiCard:SetPoint("TOPRIGHT", themeCard, "BOTTOMRIGHT", 0, -12)
	uiCard:SetHeight(206)

	f.minimapRow = CreateSettingRow(
		uiCard, -58,
		"Minimap Button",
		"Show or hide the AltTab launcher icon around your minimap (use /at or /alttab anytime)",
		"Shown", 110,
		function()
			AltTabDB.settings.showMinimap = not AltTabDB.settings.showMinimap
			if NS.UpdateMinimapVisibility then NS:UpdateMinimapVisibility() end
			Page:Refresh()
		end
	)

	f.tooltipRow = CreateSettingRow(
		uiCard, -108,
		"Item & Recipe Tooltips",
		"Show alt item counts and recipe learning status when hovering items",
		"Enabled", 110,
		function()
			AltTabDB.settings.showTooltips = not AltTabDB.settings.showTooltips
			if NS.SyncTooltipButton then NS:SyncTooltipButton() end
			Page:Refresh()
		end
	)

	f.resetPosRow = CreateSettingRow(
		uiCard, -158,
		"Window Position & Size",
		"Re-center the AltTab window and restore default dimensions (1040 x 660)",
		"Reset Window", 110,
		function()
			if NS.ResetWindowLayout then NS:ResetWindowLayout() end
			NS:Print("Window position and size reset to default.")
		end
	)

	self.ui = f
	return f
end

function Page:Refresh()
	local f = self.ui
	if not f or not AltTabDB or not AltTabDB.settings then return end

	local selectedTheme = AltTabDB.settings.theme or "blizzard"
	f.modernBtn:SetSelected(selectedTheme == "modern")
	f.blizzBtn:SetSelected(selectedTheme == "blizzard")

	local pendingReload = (selectedTheme ~= NS.ActiveThemeKey)
	f.reloadNotice:SetShown(pendingReload)
	f.reloadBtn:SetShown(pendingReload)

	local showMap = AltTabDB.settings.showMinimap ~= false
	f.minimapRow.btn:SetActive(showMap)
	f.minimapRow.btn.label:SetText(showMap and "Shown" or "Hidden")

	local showTT = AltTabDB.settings.showTooltips ~= false
	f.tooltipRow.btn:SetActive(showTT)
	f.tooltipRow.btn.label:SetText(showTT and "Enabled" or "Disabled")
end

NS:RegisterPage("settings", Page)
