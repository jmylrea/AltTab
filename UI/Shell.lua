local _, NS = ...
local Theme = NS.Theme

local SIDEBAR_W = 156
local HEADER_H  = 56
local FOOTER_H  = 34

local NAV_ITEMS = {
	{ id = "overview",    label = "Overview",    desc = "Account-wide character summary, bags, professions & activity" },
	{ id = "characters",  label = "Characters",  desc = "Inspect any character's bags, bank, quests & mailbox" },
	{ id = "equipment",   label = "Equipment",   desc = "Side-by-side equipped gear and item levels across all alts" },
	{ id = "reputations", label = "Reputations", desc = "Faction standings across all characters" },
	{ id = "milestones",  label = "Milestones",  desc = "Account-wide progression, riding, inventory & dungeon key matrix" },
	{ id = "lockouts",    label = "Lockouts",    desc = "Active raid and dungeon lockouts for each character" },
	{ id = "search",      label = "Search",      desc = "Instant item search across bags, bank, equipped & mail" },
	{ id = "settings",    label = "Settings",    desc = "Customize appearance, minimap icon & addon behavior" },
}

local mainFrame
local minimapButton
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

	if mainFrame.scopeBtn then
		local curID, curLabel = NS:GetActiveScope()
		local defID = NS:GetDefaultScope()
		mainFrame.scopeBtn.label:SetText(curLabel)
		local textW = math.ceil(mainFrame.scopeBtn.label:GetStringWidth() or 90)
		mainFrame.scopeBtn:SetWidth(math.max(106, textW + 22))
		mainFrame.scopeBtn:SetActive(curID ~= defID)
	end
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

	local function SaveWindowPosition(frame)
		if not AltTabDB or not AltTabDB.settings then return end
		local point, _, relPoint, x, y = frame:GetPoint(1)
		if point and relPoint then
			AltTabDB.settings.windowPos = {
				point = point,
				relPoint = relPoint,
				x = math.floor((x or 0) + 0.5),
				y = math.floor((y or 0) + 0.5),
			}
		end
	end

	local isBlizz = NS:IsBlizzardTheme()
	local f
	if isBlizz then
		local ok, created = pcall(CreateFrame, "Frame", "AltTabMainFrame", UIParent, "ButtonFrameTemplate")
		if ok and created then
			f = created
			if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
			if f.Inset then f.Inset:Hide() end
			if f.SetTitle then
				f:SetTitle("AltTab — Alt Manager")
			elseif f.TitleContainer and f.TitleContainer.TitleText then
				f.TitleContainer.TitleText:SetText("AltTab — Alt Manager")
			elseif f.TitleText then
				f.TitleText:SetText("AltTab — Alt Manager")
			end
			local portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
			if portrait then
				if SetPortraitToTexture then
					SetPortraitToTexture(portrait, "Interface\\Icons\\INV_Misc_Book_09")
				else
					portrait:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
				end
			end
		else
			isBlizz = false
		end
	end
	if not f then
		f = CreateFrame("Frame", "AltTabMainFrame", UIParent)
	end
	f.isBlizzardChrome = isBlizz

	f:SetSize(w, h)
	local pos = AltTabDB and AltTabDB.settings and AltTabDB.settings.windowPos
	if pos and pos.point and pos.relPoint then
		f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x or 0, pos.y or 0)
	else
		f:SetPoint("CENTER")
	end
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:SetResizable(true)
	if f.SetResizeBounds then
		f:SetResizeBounds(880, 520, 1400, 920)
	end
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SaveWindowPosition(self)
	end)
	f:Hide()

	table.insert(UISpecialFrames, "AltTabMainFrame")

	if not isBlizz then
		NS:ApplySolidBG(f, Theme.BG_MAIN, "BACKGROUND", 0)
		NS:ApplyBorder(f, Theme.BORDER, 1)
	end

	-- Left Navigation Sidebar
	local sidebar = CreateFrame("Frame", nil, f)
	if isBlizz then
		sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -60)
		sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 6, 6)
	else
		sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
		sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
	end
	sidebar:SetWidth(SIDEBAR_W)
	NS:ApplySolidBG(sidebar, Theme.BG_SIDEBAR)

	local sideDiv = sidebar:CreateTexture(nil, "BORDER")
	sideDiv:SetTexture("Interface\\Buttons\\WHITE8x8")
	sideDiv:SetVertexColor(Theme.BORDER[1], Theme.BORDER[2], Theme.BORDER[3], Theme.BORDER[4])
	sideDiv:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", 0, 0)
	sideDiv:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", 0, 0)
	sideDiv:SetWidth(1)

	-- Brand Header with App Icon (shown in Modern mode; Blizzard mode uses the native portrait & title bar)
	if not isBlizz then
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
		brandSub:SetText("ALT MANAGER")
	end

	-- Nav buttons (Settings pinned to the bottom of the sidebar)
	local navY = isBlizz and -10 or -68
	for _, item in ipairs(NAV_ITEMS) do
		local btn = CreateFrame("Button", nil, sidebar)
		if item.id == "settings" then
			local sep = sidebar:CreateTexture(nil, "BORDER")
			sep:SetTexture("Interface\\Buttons\\WHITE8x8")
			sep:SetVertexColor(Theme.BORDER_SUBTLE[1], Theme.BORDER_SUBTLE[2], Theme.BORDER_SUBTLE[3], Theme.BORDER_SUBTLE[4])
			sep:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 12, 52)
			sep:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -12, 52)
			sep:SetHeight(1)

			btn:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 10, 10)
			btn:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -10, 10)
		else
			btn:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 10, navY)
			btn:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", -10, navY)
			navY = navY - 38
		end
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
	end

	-- Top Header Band
	local header = CreateFrame("Frame", nil, f)
	if isBlizz then
		header:SetPoint("TOPLEFT", f, "TOPLEFT", SIDEBAR_W + 6, -24)
		header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -24)
	else
		header:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 0, 0)
		header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
	end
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

	-- Close Button (Modern mode only; Blizzard mode uses ButtonFrameTemplate's native red X)
	local closeBtn
	if not isBlizz then
		closeBtn = CreateFrame("Button", nil, header)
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
	end

	-- Global Inline Search Input
	local searchWrap = CreateFrame("Frame", nil, header)
	searchWrap:SetSize(205, 28)
	if closeBtn then
		searchWrap:SetPoint("RIGHT", closeBtn, "LEFT", -10, 0)
	else
		searchWrap:SetPoint("RIGHT", header, "RIGHT", -12, 0)
	end
	NS:ApplySolidBG(searchWrap, Theme.BG_INPUT)
	searchWrap.border = NS:ApplyBorder(searchWrap, Theme.BORDER)

	-- Faction / Ruleset Scope Switcher Pill
	local scopeBtn = NS:CreatePillButton(header, "", 116, 28)
	scopeBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	scopeBtn:SetPoint("RIGHT", searchWrap, "LEFT", -8, 0)
	scopeBtn:SetScript("OnClick", function(_, mouseBtn)
		if mouseBtn == "RightButton" then
			NS:SetActiveScope(nil)
		else
			NS:CycleActiveScope()
		end
	end)
	scopeBtn:HookScript("OnEnter", function(self)
		local scopes = NS:GetAvailableScopes()
		local curID = NS:GetActiveScope()
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("Faction & Ruleset Filter", 1, 0.82, 0)
		GameTooltip:AddLine(" ")
		for _, s in ipairs(scopes) do
			local prefix = (s.id == curID) and string.format("|cff%s> |r", Theme.ACCENT_HEX) or "   "
			GameTooltip:AddDoubleLine(prefix .. s.label, string.format("|cff99a5b8%d|r", s.count or 0))
		end
		if #scopes > 1 then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Left-click: Switch faction / ruleset", 0.75, 0.80, 0.86)
			GameTooltip:AddLine("Right-click: Reset to active character", 0.60, 0.65, 0.72)
		end
		GameTooltip:Show()
	end)
	scopeBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
	f.scopeBtn = scopeBtn

	local searchBox = CreateFrame("EditBox", nil, searchWrap)
	searchBox:SetPoint("TOPLEFT", searchWrap, "TOPLEFT", 10, -2)
	searchBox:SetPoint("BOTTOMRIGHT", searchWrap, "BOTTOMRIGHT", -26, 2)
	searchBox:SetFont(Theme.FONT, 11, "")
	searchBox:SetTextColor(Theme.TEXT_PRIMARY[1], Theme.TEXT_PRIMARY[2], Theme.TEXT_PRIMARY[3], 1)
	searchBox:SetAutoFocus(false)

	local placeholder = NS:CreateText(searchWrap, 11, Theme.TEXT_DIM, "LEFT")
	placeholder:SetPoint("LEFT", searchWrap, "LEFT", 10, 0)
	placeholder:SetText("Search items across alts...")

	local clearBtn = CreateFrame("Button", nil, searchWrap)
	clearBtn:SetSize(20, 20)
	clearBtn:SetPoint("RIGHT", searchWrap, "RIGHT", -4, 0)
	clearBtn.label = NS:CreateText(clearBtn, 12, Theme.TEXT_DIM, "CENTER")
	clearBtn.label:SetPoint("CENTER", 0, 1)
	clearBtn.label:SetText("x")
	clearBtn:SetScript("OnEnter", function(self)
		self.label:SetTextColor(Theme.TEXT_PRIMARY[1], Theme.TEXT_PRIMARY[2], Theme.TEXT_PRIMARY[3], 1)
	end)
	clearBtn:SetScript("OnLeave", function(self)
		self.label:SetTextColor(Theme.TEXT_DIM[1], Theme.TEXT_DIM[2], Theme.TEXT_DIM[3], 1)
	end)
	clearBtn:SetScript("OnClick", function()
		searchBox:SetText("")
		searchBox:ClearFocus()
		if activePageID == "search" and NS.Pages.search and NS.Pages.search.Refresh then
			NS.Pages.search:Refresh("")
		end
	end)
	clearBtn:Hide()

	searchBox:SetScript("OnTextChanged", function(self)
		local txt = self:GetText() or ""
		placeholder:SetShown(txt == "")
		clearBtn:SetShown(txt ~= "")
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
	footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", isBlizz and -6 or -1, isBlizz and 6 or 1)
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
		SaveWindowPosition(f)
	end)

	-- Content Viewport
	local viewport = CreateFrame("Frame", nil, f)
	viewport:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 10, -8)
	viewport:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", -10, 8)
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
		NS:ScanCharacterInfo()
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

function NS:SyncTooltipButton()
	if mainFrame and mainFrame.ttBtn and AltTabDB and AltTabDB.settings then
		local on = AltTabDB.settings.showTooltips ~= false
		mainFrame.ttBtn.label:SetText(on and "Tooltips: ON" or "Tooltips: OFF")
		mainFrame.ttBtn:SetActive(on)
	end
end

function NS:ResetWindowLayout()
	if AltTabDB and AltTabDB.settings then
		AltTabDB.settings.windowWidth = 1040
		AltTabDB.settings.windowHeight = 660
		AltTabDB.settings.windowPos = nil
	end
	if mainFrame then
		mainFrame:SetSize(1040, 660)
		mainFrame:ClearAllPoints()
		mainFrame:SetPoint("CENTER")
	end
end

function NS:UpdateMinimapVisibility()
	if not minimapButton then return end
	local show = not (AltTabDB and AltTabDB.settings and AltTabDB.settings.showMinimap == false)
	minimapButton:SetShown(show)
end

-- Minimap Launcher Button
local function CreateMinimapButton()
	local isBlizz = NS:IsBlizzardTheme()
	local btn = CreateFrame("Button", "AltTabMinimapButton", Minimap)
	btn:SetSize(isBlizz and 32 or 30, isBlizz and 32 or 30)
	btn:SetFrameStrata("MEDIUM")
	btn:SetFrameLevel(8)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	btn:RegisterForDrag("RightButton")

	if isBlizz then
		local bg = btn:CreateTexture(nil, "BACKGROUND")
		bg:SetSize(22, 22)
		bg:SetPoint("CENTER")
		bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

		local icon = btn:CreateTexture(nil, "ARTWORK")
		icon:SetSize(20, 20)
		icon:SetPoint("CENTER")
		icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
		if SetPortraitToTexture then
			SetPortraitToTexture(icon, "Interface\\Icons\\INV_Misc_Book_09")
		else
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end

		local border = btn:CreateTexture(nil, "OVERLAY")
		border:SetSize(54, 54)
		border:SetPoint("TOPLEFT")
		border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

		btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	else
		NS:ApplySolidBG(btn, Theme.BG_MAIN)
		NS:ApplyBorder(btn, Theme.ACCENT, 1)

		local icon = btn:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 2, -2)
		icon:SetPoint("BOTTOMRIGHT", -2, 2)
		icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end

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
		GameTooltip:AddLine(string.format("|cff%sAltTab|r", Theme.ACCENT_HEX), 1, 1, 1)
		GameTooltip:AddLine("Left-click: Toggle window", 0.8, 0.85, 0.9)
		GameTooltip:AddLine("Right-drag: Move button", 0.6, 0.65, 0.72)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	minimapButton = btn
	UpdatePos()
	NS:UpdateMinimapVisibility()
end

NS:On("DB_READY", function()
	CreateMinimapButton()
end)
