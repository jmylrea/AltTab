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

	row.btn = NS:CreatePillButton(row, btnLabel, btnWidth or 110, 26, onClick)
	row.btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)

	row.desc = NS:CreateText(row, 10, Theme.TEXT_DIM, "LEFT")
	row.desc:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
	row.desc:SetPoint("RIGHT", row.btn, "LEFT", -12, 0)
	row.desc:SetWordWrap(false)
	row.desc:SetText(desc)

	return row
end

local function CreateSliderControl(parent, title, desc, minVal, maxVal, step, formatFn, onDragPreview, onCommit)
	local ctrl = CreateFrame("Frame", nil, parent)
	ctrl:SetHeight(56)
	ctrl.minVal = minVal
	ctrl.maxVal = maxVal
	ctrl.step = step
	ctrl.value = minVal

	ctrl.title = NS:CreateText(ctrl, 12, Theme.TEXT_PRIMARY, "LEFT")
	ctrl.title:SetPoint("TOPLEFT", ctrl, "TOPLEFT", 0, -2)
	ctrl.title:SetText(title)

	ctrl.valText = NS:CreateText(ctrl, 12, Theme.ACCENT, "RIGHT")
	ctrl.valText:SetPoint("TOPRIGHT", ctrl, "TOPRIGHT", 0, -2)

	ctrl.desc = NS:CreateText(ctrl, 10, Theme.TEXT_DIM, "LEFT")
	ctrl.desc:SetPoint("TOPLEFT", ctrl.title, "BOTTOMLEFT", 0, -2)
	ctrl.desc:SetPoint("RIGHT", ctrl, "RIGHT", 0, 0)
	ctrl.desc:SetWordWrap(false)
	ctrl.desc:SetText(desc)

	local hit = CreateFrame("Button", nil, ctrl)
	hit:SetPoint("BOTTOMLEFT", ctrl, "BOTTOMLEFT", 0, 2)
	hit:SetPoint("BOTTOMRIGHT", ctrl, "BOTTOMRIGHT", 0, 2)
	hit:SetHeight(18)
	hit:EnableMouse(true)
	hit:EnableMouseWheel(true)

	local track = CreateFrame("Frame", nil, hit)
	track:SetPoint("LEFT", hit, "LEFT", 0, 0)
	track:SetPoint("RIGHT", hit, "RIGHT", 0, 0)
	track:SetHeight(8)
	NS:ApplySolidBG(track, Theme.BG_INPUT)
	track.border = NS:ApplyBorder(track, Theme.BORDER)

	local fill = track:CreateTexture(nil, "ARTWORK")
	fill:SetTexture("Interface\\Buttons\\WHITE8x8")
	fill:SetVertexColor(Theme.ACCENT[1], Theme.ACCENT[2], Theme.ACCENT[3], 0.72)
	fill:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
	fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 1, 1)
	fill:SetWidth(1)

	local thumb = CreateFrame("Frame", nil, hit)
	thumb:SetSize(12, 16)
	thumb.bg = NS:ApplySolidBG(thumb, Theme.ACCENT)
	thumb.border = NS:ApplyBorder(thumb, Theme.BORDER_FOCUS or Theme.BORDER)

	local function SnapValue(v)
		local steps = math.floor(((v - minVal) / step) + 0.5)
		local snapped = minVal + (steps * step)
		snapped = math.max(minVal, math.min(maxVal, snapped))
		return tonumber(string.format("%.4f", snapped))
	end

	function ctrl:UpdateVisuals()
		local span = math.max(0.0001, maxVal - minVal)
		local ratio = math.max(0, math.min(1, (self.value - minVal) / span))
		local trackW = track:GetWidth() or 0
		local travel = math.max(0, trackW - 14)
		local x = 1 + (ratio * travel)
		thumb:ClearAllPoints()
		thumb:SetPoint("LEFT", track, "LEFT", x, 0)
		fill:SetWidth(math.max(1, x + 5))
		self.valText:SetText(formatFn and formatFn(self.value) or tostring(self.value))
	end

	function ctrl:SetValue(v)
		if self.dragging then return end
		self.value = SnapValue(tonumber(v) or minVal)
		self:UpdateVisuals()
	end

	local function UpdateFromCursor()
		local scale = track:GetEffectiveScale() or 1
		if scale <= 0 then scale = 1 end
		local cx = GetCursorPosition() / scale
		local left = (track:GetLeft() or 0) + 7
		local travel = math.max(1, (track:GetWidth() or 1) - 14)
		local ratio = math.max(0, math.min(1, (cx - left) / travel))
		local nextVal = SnapValue(minVal + ratio * (maxVal - minVal))
		if nextVal ~= ctrl.value then
			ctrl.value = nextVal
			ctrl:UpdateVisuals()
			if onDragPreview then onDragPreview(nextVal) end
		end
	end

	hit:SetScript("OnEnter", function()
		track.border:SetColor(Theme.BORDER_FOCUS or Theme.ACCENT)
	end)
	hit:SetScript("OnLeave", function()
		if not ctrl.dragging then
			track.border:SetColor(Theme.BORDER)
		end
	end)
	hit:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then return end
		ctrl.dragging = true
		UpdateFromCursor()
		self:SetScript("OnUpdate", function()
			if not IsMouseButtonDown("LeftButton") then
				self:SetScript("OnUpdate", nil)
				ctrl.dragging = false
				if not self:IsMouseOver() then
					track.border:SetColor(Theme.BORDER)
				end
				if onCommit then onCommit(ctrl.value) end
				return
			end
			UpdateFromCursor()
		end)
	end)
	hit:SetScript("OnMouseUp", function(self, button)
		if button ~= "LeftButton" or not ctrl.dragging then return end
		self:SetScript("OnUpdate", nil)
		ctrl.dragging = false
		if not self:IsMouseOver() then
			track.border:SetColor(Theme.BORDER)
		end
		if onCommit then onCommit(ctrl.value) end
	end)
	hit:SetScript("OnMouseWheel", function(_, delta)
		local nextVal = SnapValue(ctrl.value + ((delta > 0) and step or -step))
		if nextVal ~= ctrl.value then
			ctrl.value = nextVal
			ctrl:UpdateVisuals()
			if onCommit then onCommit(nextVal) end
		end
	end)
	track:SetScript("OnSizeChanged", function()
		ctrl:UpdateVisuals()
	end)

	ctrl:UpdateVisuals()
	return ctrl
end

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	local scrollWrap = NS:CreateScrollContainer(f)
	scrollWrap:SetAllPoints(f)
	local content = scrollWrap.content
	f.scrollWrap = scrollWrap

	-- 1. Appearance / Theme Card
	local themeCard = CreateSectionCard(content, "Appearance & Theme", "Choose a visual theme and adjust window scale or background transparency for your display")
	themeCard:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
	themeCard:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, 0)
	themeCard:SetHeight(208)
	f.themeCard = themeCard

	f.blizzBtn = CreateThemeChoiceCard(
		themeCard,
		"Blizzard Default",
		"Native WoW portrait frame, metallic borders, crimson & gold accents",
		function()
			AltTabDB.settings.theme = "blizzard"
			Page:Refresh()
		end
	)
	f.blizzBtn:SetPoint("TOPLEFT", themeCard, "TOPLEFT", 16, -58)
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
	f.modernBtn:SetPoint("TOPRIGHT", themeCard, "TOPRIGHT", -16, -58)
	f.modernBtn:SetPoint("LEFT", themeCard, "CENTER", 6, 0)

	local function FormatPct(v)
		return string.format("%d%%", math.floor((v * 100) + 0.5))
	end

	f.scaleSlider = CreateSliderControl(
		themeCard,
		"Window Scale",
		"Resize UI panels & text (70% - 125%; applies on release)",
		0.70, 1.25, 0.05,
		FormatPct,
		nil,
		function(val)
			if NS.ApplyWindowScale then
				NS:ApplyWindowScale(val)
			else
				AltTabDB.settings.windowScale = val
			end
		end
	)
	f.scaleSlider:SetPoint("TOPLEFT", themeCard, "TOPLEFT", 16, -136)
	f.scaleSlider:SetPoint("RIGHT", themeCard, "CENTER", -8, 0)

	f.opacitySlider = CreateSliderControl(
		themeCard,
		"Window Opacity",
		"Adjust window transparency (35% - 100%)",
		0.35, 1.00, 0.05,
		FormatPct,
		function(val)
			if NS.ApplyWindowOpacity then NS:ApplyWindowOpacity(val) end
		end,
		function(val)
			AltTabDB.settings.windowOpacity = val
			if NS.ApplyWindowOpacity then NS:ApplyWindowOpacity() end
		end
	)
	f.opacitySlider:SetPoint("TOPRIGHT", themeCard, "TOPRIGHT", -16, -136)
	f.opacitySlider:SetPoint("LEFT", themeCard, "CENTER", 8, 0)

	f.reloadNotice = NS:CreateText(themeCard, 11, Theme.GOLD, "LEFT")
	f.reloadNotice:SetPoint("BOTTOMLEFT", themeCard, "BOTTOMLEFT", 16, 16)
	f.reloadNotice:SetText("Theme changed — reload UI to apply the new window frame.")
	f.reloadNotice:Hide()

	f.reloadBtn = NS:CreatePillButton(themeCard, "Reload UI Now", 124, 26, function()
		ReloadUI()
	end)
	f.reloadBtn:SetPoint("BOTTOMRIGHT", themeCard, "BOTTOMRIGHT", -16, 10)
	f.reloadBtn:SetActive(true)
	f.reloadBtn:Hide()

	-- 2. Interface & Behavior Card
	local uiCard = CreateSectionCard(content, "Interface & Behavior", "Configure DataBar broker display, minimap icon, movement fade, combat behavior, and tooltips")
	uiCard:SetPoint("TOPLEFT", themeCard, "BOTTOMLEFT", 0, -12)
	uiCard:SetPoint("TOPRIGHT", themeCard, "BOTTOMRIGHT", 0, -12)
	uiCard:SetHeight(516)

	f.brokerRow = CreateSettingRow(
		uiCard, -58,
		"DataBar / Broker Text",
		"Choose what AltTab displays inline on EllesmereUI DataBars and LibDataBroker bars",
		"Gold + Alerts", 124,
		function()
			if NS.CycleBrokerTextMode then NS:CycleBrokerTextMode() end
			Page:Refresh()
		end
	)

	f.minimapRow = CreateSettingRow(
		uiCard, -108,
		"Minimap Button",
		"Show or hide the AltTab launcher icon around your minimap (use /at or DataBar anytime)",
		"Shown", 124,
		function()
			AltTabDB.settings.showMinimap = not AltTabDB.settings.showMinimap
			if NS.UpdateMinimapVisibility then NS:UpdateMinimapVisibility() end
			Page:Refresh()
		end
	)

	f.badgeRow = CreateSettingRow(
		uiCard, -158,
		"Minimap Alert Badge",
		"Show a colored badge dot on the minimap icon when expiring mail, repair, or ready cooldown alerts exist",
		"Enabled", 124,
		function()
			AltTabDB.settings.showMinimapBadge = not AltTabDB.settings.showMinimapBadge
			if NS.RefreshMinimapBadge then NS:RefreshMinimapBadge() end
			Page:Refresh()
		end
	)

	f.mailPickerRow = CreateSettingRow(
		uiCard, -208,
		"Mailbox \"Alts\" Picker",
		"Show an Alts recipient dropdown inside WoW's Send Mail \"To:\" box with professions and free bag space",
		"Enabled", 124,
		function()
			AltTabDB.settings.showMailPicker = not AltTabDB.settings.showMailPicker
			if NS.UpdateMailPickerVisibility then NS:UpdateMailPickerVisibility() end
			Page:Refresh()
		end
	)

	f.tooltipRow = CreateSettingRow(
		uiCard, -258,
		"Item & Recipe Tooltips",
		"Show alt item counts and recipe learning status when hovering items",
		"Enabled", 124,
		function()
			AltTabDB.settings.showTooltips = not AltTabDB.settings.showTooltips
			Page:Refresh()
		end
	)

	f.skillUpTooltipRow = CreateSettingRow(
		uiCard, -308,
		"Skill-Up Material Tooltips",
		"Show which alts can gain profession skill-ups when hovering cloth, ore, herbs, and crafting materials",
		"Enabled", 124,
		function()
			AltTabDB.settings.showSkillUpTooltips = not AltTabDB.settings.showSkillUpTooltips
			Page:Refresh()
		end
	)

	f.fadeMoveRow = CreateSettingRow(
		uiCard, -358,
		"Fade While Moving",
		"Dim the AltTab window while your character is moving and the cursor is outside the frame",
		"Enabled", 124,
		function()
			AltTabDB.settings.fadeWhileMoving = not (AltTabDB.settings.fadeWhileMoving ~= false)
			if NS.ApplyWindowOpacity then NS:ApplyWindowOpacity() end
			Page:Refresh()
		end
	)

	f.combatCloseRow = CreateSettingRow(
		uiCard, -408,
		"Auto-Close in Combat",
		"Automatically hide the AltTab window upon entering combat",
		"Enabled", 124,
		function()
			AltTabDB.settings.closeInCombat = not (AltTabDB.settings.closeInCombat ~= false)
			Page:Refresh()
		end
	)

	f.resetPosRow = CreateSettingRow(
		uiCard, -458,
		"Window Layout",
		"Re-center window and restore default size (1040 x 660), 100% scale & 100% opacity",
		"Reset Window", 124,
		function()
			if NS.ResetWindowLayout then NS:ResetWindowLayout() end
			NS:Print("Window position, size, scale, and opacity reset to default.")
		end
	)

	scrollWrap:UpdateScroll(752)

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
	local themeCardH = pendingReload and 246 or 208
	if f.themeCard then
		f.themeCard:SetHeight(themeCardH)
	end

	if f.scaleSlider then
		f.scaleSlider:SetValue(AltTabDB.settings.windowScale or 1.0)
	end
	if f.opacitySlider then
		f.opacitySlider:SetValue(AltTabDB.settings.windowOpacity or 1.0)
	end

	if f.brokerRow then
		f.brokerRow.btn:SetActive(true)
		f.brokerRow.btn.label:SetText((NS.GetBrokerTextModeLabel and NS:GetBrokerTextModeLabel()) or "Gold + Alerts")
	end

	local showMap = AltTabDB.settings.showMinimap ~= false
	f.minimapRow.btn:SetActive(showMap)
	f.minimapRow.btn.label:SetText(showMap and "Shown" or "Hidden")

	if f.badgeRow then
		local showBadge = AltTabDB.settings.showMinimapBadge ~= false
		f.badgeRow.btn:SetActive(showBadge)
		f.badgeRow.btn.label:SetText(showBadge and "Enabled" or "Disabled")
	end

	if f.mailPickerRow then
		local showMailBtn = AltTabDB.settings.showMailPicker ~= false
		f.mailPickerRow.btn:SetActive(showMailBtn)
		f.mailPickerRow.btn.label:SetText(showMailBtn and "Enabled" or "Disabled")
	end

	local showTT = AltTabDB.settings.showTooltips ~= false
	f.tooltipRow.btn:SetActive(showTT)
	f.tooltipRow.btn.label:SetText(showTT and "Enabled" or "Disabled")

	if f.skillUpTooltipRow then
		local showSkillTT = AltTabDB.settings.showSkillUpTooltips ~= false
		f.skillUpTooltipRow.btn:SetActive(showSkillTT)
		f.skillUpTooltipRow.btn.label:SetText(showSkillTT and "Enabled" or "Disabled")
	end

	if f.fadeMoveRow then
		local fadeMove = AltTabDB.settings.fadeWhileMoving ~= false
		f.fadeMoveRow.btn:SetActive(fadeMove)
		f.fadeMoveRow.btn.label:SetText(fadeMove and "Enabled" or "Disabled")
	end

	if f.combatCloseRow then
		local closeCombat = AltTabDB.settings.closeInCombat ~= false
		f.combatCloseRow.btn:SetActive(closeCombat)
		f.combatCloseRow.btn.label:SetText(closeCombat and "Enabled" or "Disabled")
	end

	if f.scrollWrap then
		f.scrollWrap:UpdateScroll(themeCardH + 12 + 516 + 16)
	end
end

NS:RegisterPage("settings", Page)
