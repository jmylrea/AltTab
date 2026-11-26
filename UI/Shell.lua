local _, NS = ...
local Theme = NS.Theme

local SIDEBAR_W = 206
local HEADER_H  = 56
local FOOTER_H  = 34

local NAV_ITEMS = {
	{ id = "overview",    label = "Overview",    desc = "Account-wide character summary, bags, professions & activity" },
	{ id = "characters",  label = "Characters",  desc = "Inspect any character's bags, bank, quests & mailbox" },
	{ id = "equipment",   label = "Equipment",   desc = "Side-by-side equipped gear and item levels across all alts" },
	{ id = "reputations", label = "Reputations", desc = "Faction standings across all characters" },
	{ id = "lockouts",    label = "Lockouts",    desc = "Active raid and dungeon lockouts for each character" },
	{ id = "search",      label = "Search",      desc = "Instant item search across bags, bank, equipped & mail" },
}

local mainFrame
local navButtons = {}
local activePageID = "overview"

function NS:RegisterPage(id, pageDef)
	NS.Pages[id] = pageDef
end

local function UpdateFooter()
	if not mainFrame then return end
	local chars = NS:GetSortedCharacters("name", true)
	local totalGold, totalPlayed = 0, 0
	for _, c in ipairs(chars) do
		totalGold = totalGold + (c.money or 0)
		totalPlayed = totalPlayed + (c.played or 0)
	end
	mainFrame.footerChars:SetText(string.format("|cff%s%d|r Characters", Theme.ACCENT_HEX, #chars))
	mainFrame.footerGold:SetText("Total Gold: " .. NS:FormatMoney(totalGold))
	mainFrame.footerPlayed:SetText("Total Played: |cffffffff" .. NS:FormatDuration(totalPlayed) .. "|r")
end

function NS:SelectPage(pageID, arg)
	if not mainFrame then NS:CreateShell() end
	activePageID = pageID

	for _, item in ipairs(NAV_ITEMS) do
		local btn = navButtons[item.id]
		if btn then
			local isActive = (item.id == pageID)
			btn.isActive = isActive
			if isActive then
				btn.bg:SetVertexColor(Theme.ACCENT_SOFT[1], Theme.ACCENT_SOFT[2], Theme.ACCENT_SOFT[3], Theme.ACCENT_SOFT[4])
				btn.indicator:Show()
				btn.label:SetTextColor(Theme.TEXT_PRIMARY[1], Theme.TEXT_PRIMARY[2], Theme.TEXT_PRIMARY[3], 1)
				mainFrame.headerTitle:SetText(item.label)
				mainFrame.headerDesc:SetText(item.desc)
			else
				btn.bg:SetVertexColor(0, 0, 0, 0)
				btn.indicator:Hide()
				btn.label:SetTextColor(Theme.TEXT_MUTED[1], Theme.TEXT_MUTED[2], Theme.TEXT_MUTED[3], 1)
			end
		end
	end

	for id, pageDef in pairs(NS.Pages) do
		if pageDef.frame then
			if id == pageID then
				pageDef.frame:Show()
			else
				pageDef.frame:Hide()
			end
		end
	end

	local pageDef = NS.Pages[pageID]
	if pageDef then
		if not pageDef.frame then
			pageDef.frame = pageDef:Create(mainFrame.viewport)
			pageDef.frame:SetAllPoints(mainFrame.viewport)
		end
		pageDef.frame:Show()
		if pageDef.Refresh then
			pageDef:Refresh(arg)
		end
	end

	UpdateFooter()
end

function NS:InspectCharacter(guid, subTab)
	if not mainFrame then NS:CreateShell() end
	mainFrame:Show()
	NS:SelectPage("characters", { guid = guid, subTab = subTab })
end

function NS:OpenToSearch(query)
	if not mainFrame then NS:CreateShell() end
	mainFrame:Show()
	if mainFrame.searchBox then
		mainFrame.searchBox:SetText(query or "")
	end
	NS:SelectPage("search", query)
end

function NS:CreateShell()
	if mainFrame then return mainFrame end

	local w = (AltTabDB and AltTabDB.settings and AltTabDB.settings.windowWidth) or 1040
	local h = (AltTabDB and AltTabDB.settings and AltTabDB.settings.windowHeight) or 660

	local f = CreateFrame("Frame", "AltTabMainFrame", UIParent)
	f:SetSize(w, h)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:SetResizable(true)
	if f.SetResizeBounds then
		f:SetResizeBounds(860, 520, 1400, 920)
	end
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	f:Hide()

	table.insert(UISpecialFrames, "AltTabMainFrame")

	NS:ApplySolidBG(f, Theme.BG_MAIN, "BACKGROUND", 0)
	NS:ApplyBorder(f, Theme.BORDER, 1)

	-- Left Navigation Sidebar
	local sidebar = CreateFrame("Frame", nil, f)
	sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
	sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
	sidebar:SetWidth(SIDEBAR_W)
	NS:ApplySolidBG(sidebar, Theme.BG_SIDEBAR)

	local sideDiv = sidebar:CreateTexture(nil, "BORDER")
	sideDiv:SetTexture("Interface\\Buttons\\WHITE8x8")
	sideDiv:SetVertexColor(Theme.BORDER[1], Theme.BORDER[2], Theme.BORDER[3], Theme.BORDER[4])
	sideDiv:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", 0, 0)
	sideDiv:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", 0, 0)
	sideDiv:SetWidth(1)

	-- Brand Header with App Icon
	local brandIconWrap = CreateFrame("Frame", nil, sidebar)
	brandIconWrap:SetSize(28, 28)
	brandIconWrap:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 14, -14)
	NS:ApplySolidBG(brandIconWrap, Theme.BG_INPUT)
	NS:ApplyBorder(brandIconWrap, Theme.ACCENT, 1)

	local brandIcon = brandIconWrap:CreateTexture(nil, "ARTWORK")
	brandIcon:SetPoint("TOPLEFT", 2, -2)
	brandIcon:SetPoint("BOTTOMRIGHT", -2, 2)
	brandIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
	brandIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	local brandTitle = NS:CreateText(sidebar, 16, Theme.TEXT_PRIMARY, "LEFT")
	brandTitle:SetPoint("LEFT", brandIconWrap, "RIGHT", 10, 5)
	brandTitle:SetText("AltTab")

	local brandSub = NS:CreateText(sidebar, 9, Theme.TEXT_DIM, "LEFT")
	brandSub:SetPoint("TOPLEFT", brandTitle, "BOTTOMLEFT", 0, -2)
	brandSub:SetText("FOREVER ALT MANAGER")

	-- Nav buttons
	local navY = -68
	for _, item in ipairs(NAV_ITEMS) do
		local btn = CreateFrame("Button", nil, sidebar)
		btn:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 10, navY)
		btn:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", -10, navY)
		btn:SetHeight(34)

		btn.bg = NS:ApplySolidBG(btn, { 0, 0, 0, 0 })
		btn.indicator = btn:CreateTexture(nil, "ARTWORK")
		btn.indicator:SetTexture("Interface\\Buttons\\WHITE8x8")
		btn.indicator:SetVertexColor(Theme.ACCENT[1], Theme.ACCENT[2], Theme.ACCENT[3], 1)
		btn.indicator:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, -5)
		btn.indicator:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 5)
		btn.indicator:SetWidth(3)
		btn.indicator:Hide()

		btn.label = NS:CreateText(btn, 12, Theme.TEXT_MUTED, "LEFT")
		btn.label:SetPoint("LEFT", btn, "LEFT", 14, 0)
		btn.label:SetText(item.label)

		btn:SetScript("OnEnter", function(self)
			if not self.isActive then
				self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.55)
				self.label:SetTextColor(Theme.TEXT_PRIMARY[1], Theme.TEXT_PRIMARY[2], Theme.TEXT_PRIMARY[3], 1)
			end
		end)
		btn:SetScript("OnLeave", function(self)
			if not self.isActive then
				self.bg:SetVertexColor(0, 0, 0, 0)
				self.label:SetTextColor(Theme.TEXT_MUTED[1], Theme.TEXT_MUTED[2], Theme.TEXT_MUTED[3], 1)
			end
		end)
		btn:SetScript("OnClick", function()
			NS:SelectPage(item.id)
		end)

		navButtons[item.id] = btn
		navY = navY - 38
	end

	-- Sidebar Footer Controls
	local rescanBtn = NS:CreatePillButton(sidebar, "Rescan Character", SIDEBAR_W - 24, 28, function()
		NS:ScanAll()
		NS:Print("Current character rescanned.")
	end)
	rescanBtn:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 12, 46)

	local ttBtn = NS:CreatePillButton(sidebar, "Tooltips: ON", SIDEBAR_W - 24, 26, function(self)
		AltTabDB.settings.showTooltips = not AltTabDB.settings.showTooltips
		self.label:SetText(AltTabDB.settings.showTooltips and "Tooltips: ON" or "Tooltips: OFF")
		self:SetActive(AltTabDB.settings.showTooltips)
	end)
	ttBtn:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 12, 12)
	ttBtn:SetActive(AltTabDB and AltTabDB.settings and AltTabDB.settings.showTooltips)
	ttBtn.label:SetText((AltTabDB and AltTabDB.settings and AltTabDB.settings.showTooltips) and "Tooltips: ON" or "Tooltips: OFF")

	-- Top Header Band
	local header = CreateFrame("Frame", nil, f)
	header:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 0, 0)
	header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
	header:SetHeight(HEADER_H)
	NS:ApplySolidBG(header, Theme.BG_HEADER)

	local headerDiv = header:CreateTexture(nil, "BORDER")
	headerDiv:SetTexture("Interface\\Buttons\\WHITE8x8")
	headerDiv:SetVertexColor(Theme.BORDER[1], Theme.BORDER[2], Theme.BORDER[3], Theme.BORDER[4])
	headerDiv:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
	headerDiv:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
	headerDiv:SetHeight(1)

	f.headerTitle = NS:CreateText(header, 16, Theme.TEXT_PRIMARY, "LEFT")
	f.headerTitle:SetPoint("TOPLEFT", header, "TOPLEFT", 18, -11)

	f.headerDesc = NS:CreateText(header, 11, Theme.TEXT_DIM, "LEFT")
	f.headerDesc:SetPoint("TOPLEFT", f.headerTitle, "BOTTOMLEFT", 0, -3)

	-- Close Button
	local closeBtn = CreateFrame("Button", nil, header)
	closeBtn:SetSize(28, 28)
	closeBtn:SetPoint("RIGHT", header, "RIGHT", -12, 0)
	closeBtn.bg = NS:ApplySolidBG(closeBtn, Theme.BG_CARD)
	closeBtn.border = NS:ApplyBorder(closeBtn, Theme.BORDER)
	closeBtn.label = NS:CreateText(closeBtn, 13, Theme.TEXT_MUTED, "CENTER")
	closeBtn.label:SetPoint("CENTER", 0, 1)
	closeBtn.label:SetText("x")
	closeBtn:SetScript("OnEnter", function(self)
		self.bg:SetVertexColor(Theme.DANGER[1], Theme.DANGER[2], Theme.DANGER[3], 0.35)
		self.border:SetColor(Theme.DANGER)
		self.label:SetTextColor(1, 1, 1, 1)
	end)
	closeBtn:SetScript("OnLeave", function(self)
		self.bg:SetVertexColor(Theme.BG_CARD[1], Theme.BG_CARD[2], Theme.BG_CARD[3], Theme.BG_CARD[4])
		self.border:SetColor(Theme.BORDER)
		self.label:SetTextColor(Theme.TEXT_MUTED[1], Theme.TEXT_MUTED[2], Theme.TEXT_MUTED[3], 1)
	end)
	closeBtn:SetScript("OnClick", function() f:Hide() end)

	-- Global Inline Search Input
	local searchWrap = CreateFrame("Frame", nil, header)
	searchWrap:SetSize(220, 28)
	searchWrap:SetPoint("RIGHT", closeBtn, "LEFT", -10, 0)
	NS:ApplySolidBG(searchWrap, Theme.BG_INPUT)
	searchWrap.border = NS:ApplyBorder(searchWrap, Theme.BORDER)

	local searchBox = CreateFrame("EditBox", nil, searchWrap)
	searchBox:SetPoint("TOPLEFT", searchWrap, "TOPLEFT", 10, -2)
	searchBox:SetPoint("BOTTOMRIGHT", searchWrap, "BOTTOMRIGHT", -10, 2)
	searchBox:SetFont(Theme.FONT, 11, "")
	searchBox:SetTextColor(Theme.TEXT_PRIMARY[1], Theme.TEXT_PRIMARY[2], Theme.TEXT_PRIMARY[3], 1)
	searchBox:SetAutoFocus(false)

	local placeholder = NS:CreateText(searchWrap, 11, Theme.TEXT_DIM, "LEFT")
	placeholder:SetPoint("LEFT", searchWrap, "LEFT", 10, 0)
	placeholder:SetText("Search items across alts...")

	searchBox:SetScript("OnTextChanged", function(self)
		local txt = self:GetText() or ""
		placeholder:SetShown(txt == "")
	end)
	searchBox:SetScript("OnEditFocusGained", function()
		searchWrap.border:SetColor(Theme.BORDER_FOCUS)
	end)
	searchBox:SetScript("OnEditFocusLost", function()
		searchWrap.border:SetColor(Theme.BORDER)
	end)
	searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	searchBox:SetScript("OnEnterPressed", function(self)
		local txt = self:GetText() or ""
		self:ClearFocus()
		NS:SelectPage("search", txt)
	end)
	f.searchBox = searchBox

	-- Footer Totals Bar
	local footer = CreateFrame("Frame", nil, f)
	footer:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMRIGHT", 0, 0)
	footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
	footer:SetHeight(FOOTER_H)
	NS:ApplySolidBG(footer, Theme.BG_HEADER)

	local footerDiv = footer:CreateTexture(nil, "BORDER")
	footerDiv:SetTexture("Interface\\Buttons\\WHITE8x8")
	footerDiv:SetVertexColor(Theme.BORDER[1], Theme.BORDER[2], Theme.BORDER[3], Theme.BORDER[4])
	footerDiv:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
	footerDiv:SetPoint("TOPRIGHT", footer, "TOPRIGHT", 0, 0)
	footerDiv:SetHeight(1)

	f.footerChars = NS:CreateText(footer, 11, Theme.TEXT_MUTED, "LEFT")
	f.footerChars:SetPoint("LEFT", footer, "LEFT", 16, 0)

	f.footerGold = NS:CreateText(footer, 11, Theme.TEXT_MUTED, "LEFT")
	f.footerGold:SetPoint("LEFT", f.footerChars, "RIGHT", 24, 0)

	f.footerPlayed = NS:CreateText(footer, 11, Theme.TEXT_MUTED, "LEFT")
	f.footerPlayed:SetPoint("LEFT", f.footerGold, "RIGHT", 24, 0)

	-- Resize Grip
	local grip = CreateFrame("Button", nil, footer)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", footer, "BOTTOMRIGHT", -2, 2)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", function()
		f:StopMovingOrSizing()
		if AltTabDB and AltTabDB.settings then
			AltTabDB.settings.windowWidth = math.floor(f:GetWidth())
			AltTabDB.settings.windowHeight = math.floor(f:GetHeight())
		end
	end)

	-- Content Viewport
	local viewport = CreateFrame("Frame", nil, f)
	viewport:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 14, -12)
	viewport:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", -14, 12)
	viewport:SetScript("OnSizeChanged", function()
		if not f:IsShown() then return end
		local pageDef = NS.Pages[activePageID]
		if pageDef and pageDef.Refresh then
			pageDef:Refresh()
		end
	end)
	f.viewport = viewport

	mainFrame = f
	NS:SelectPage(activePageID)
	return mainFrame
end

function NS:ToggleUI()
	if not mainFrame then NS:CreateShell() end
	if mainFrame:IsShown() then
		mainFrame:Hide()
	else
		mainFrame:Show()
		NS:SelectPage(activePageID)
	end
end

-- Refresh active page on data updates
NS:On("DATA_UPDATED", function()
	if mainFrame and mainFrame:IsShown() then
		local pageDef = NS.Pages[activePageID]
		if pageDef and pageDef.Refresh then
			pageDef:Refresh()
		end
		UpdateFooter()
	end
end)

-- Minimap Launcher Button
local function CreateMinimapButton()
	local btn = CreateFrame("Button", "AltTabMinimapButton", Minimap)
	btn:SetSize(30, 30)
	btn:SetFrameStrata("MEDIUM")
	btn:SetFrameLevel(8)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	btn:RegisterForDrag("RightButton")

	NS:ApplySolidBG(btn, Theme.BG_MAIN)
	NS:ApplyBorder(btn, Theme.ACCENT, 1)

	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", -2, 2)
	icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	local function UpdatePos()
		local angle = math.rad((AltTabDB and AltTabDB.settings and AltTabDB.settings.minimapAngle) or 215)
		local radius = 82
		btn:ClearAllPoints()
		btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
	end

	btn:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local scale = Minimap:GetEffectiveScale()
			local deg = math.deg(math.atan2((cy / scale) - my, (cx / scale) - mx))
			AltTabDB.settings.minimapAngle = deg
			UpdatePos()
		end)
	end)
	btn:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
	end)
	btn:SetScript("OnClick", function(_, mouseBtn)
		if mouseBtn == "LeftButton" then
			NS:ToggleUI()
		end
	end)
	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("|cff00d99bAltTab|r", 1, 1, 1)
		GameTooltip:AddLine("Left-click: Toggle window", 0.8, 0.85, 0.9)
		GameTooltip:AddLine("Right-drag: Move button", 0.6, 0.65, 0.72)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	UpdatePos()
end

NS:On("DB_READY", function()
	CreateMinimapButton()
end)
