local _, NS = ...
local Theme = NS.Theme

local SIDEBAR_W = 156
local HEADER_H  = 56
local FOOTER_H  = 34

local NAV_ITEMS = {
	{ id = "overview",    label = "Overview",    desc = "Account-wide character summary, bags, professions & activity" },
	{ id = "characters",  label = "Characters",  desc = "Inspect any character's bags, bank, quests, mailbox & auctions" },
	{ id = "equipment",   label = "Equipment",   desc = "Side-by-side equipped gear and item levels across all alts" },
	{ id = "reputations", label = "Reputations", desc = "Faction standings across all characters" },
	{ id = "milestones",  label = "Milestones",  desc = "Account-wide progression, riding, inventory & dungeon key matrix" },
	{ id = "attune",      label = "Attune",      desc = "Account-wide Attune progress across raids, dungeons, keys & quests", isVisible = function() return NS:IsAttuneAvailable() end },
	{ id = "fishtab",     label = "FishTab",     desc = "Account-wide fishing ledger, alt stats & best fishing spots", isVisible = function() return NS:IsFishTabAvailable() end },
	{ id = "lockouts",    label = "Lockouts",    desc = "Active raid and dungeon lockouts for each character" },
	{ id = "search",      label = "Search",      desc = "Instant item & recipe search across bags, bank, mail, auctions & crafts" },
	{ id = "settings",    label = "Settings",    desc = "Customize appearance, minimap icon & addon behavior" },
}

local mainFrame
local minimapButton
local ldbIconLib = nil
local usingLibDBIcon = false
local navButtons = {}
local activePageID = "overview"

function NS:RegisterPage(id, pageDef)
	NS.Pages[id] = pageDef
end

local lastMemScanAt = 0
local cachedMemKB = nil

local function ScanAddonMemory(forceScan)
	local now = (type(GetTime) == "function" and GetTime()) or 0
	local inCombat = (type(InCombatLockdown) == "function" and InCombatLockdown()) or false
	if not inCombat and type(UpdateAddOnMemoryUsage) == "function" and type(GetAddOnMemoryUsage) == "function" then
		if forceScan or cachedMemKB == nil or (now - lastMemScanAt) >= 30 then
			lastMemScanAt = now
			pcall(UpdateAddOnMemoryUsage)
			local ok, kb = pcall(GetAddOnMemoryUsage, NS.Name or "AltTab")
			if ok and type(kb) == "number" and kb > 0 then
				cachedMemKB = kb
			end
		end
	end
end

local function FormatCPUMs(ms, includeFramePct)
	ms = tonumber(ms) or 0
	local col = (ms < 0.25 and "|cff00d99b") or (ms < 1.0 and "|cffffd740") or "|cffeb4f4f"
	if includeFramePct then
		local fps = (type(GetFramerate) == "function" and GetFramerate()) or 0
		local pct = (fps > 0) and ((ms / (1000 / fps)) * 100) or 0
		return string.format("%s%.3f ms|r |cff8892a4(%.1f%%)|r", col, ms, pct)
	end
	return string.format("%s%.3f ms|r", col, ms)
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
	local sessionNet = NS.GetSessionMoneyDelta and NS:GetSessionMoneyDelta() or 0
	local sessionStr = ""
	if sessionNet > 0 then
		sessionStr = "  |cff8892a4(|r|cff00d99b+|r" .. NS:FormatMoneyShort(sessionNet) .. "|cff8892a4)|r"
	elseif sessionNet < 0 then
		sessionStr = "  |cff8892a4(|r|cffeb4f4f-|r" .. NS:FormatMoneyShort(math.abs(sessionNet)) .. "|cff8892a4)|r"
	end
	mainFrame.footerGold:SetText("Total Gold: " .. NS:FormatMoney(totalGold) .. sessionStr)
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
	if pageID == "attune" and not NS:IsAttuneAvailable() then
		pageID = "overview"
	elseif pageID == "fishtab" and not NS:IsFishTabAvailable() then
		pageID = "overview"
	end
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

function NS:OpenToOverview(subTab)
	if not mainFrame then NS:CreateShell() end
	NS:ScanCharacterInfo()
	mainFrame:Show()
	NS:SelectPage("overview", subTab or "summary")
end

function NS:OpenToSettings()
	if not mainFrame then NS:CreateShell() end
	mainFrame:Show()
	NS:SelectPage("settings")
end

function NS:OpenToSearch(query, focusInput)
	if not mainFrame then NS:CreateShell() end
	mainFrame:Show()
	if mainFrame.searchBox then
		mainFrame.searchBox:SetText(query or "")
	end
	NS:SelectPage("search", query or "")
	if focusInput and mainFrame.searchBox then
		mainFrame.searchBox:SetFocus()
	end
end

function NS:CreateShell()
	if mainFrame then return mainFrame end

	local w = (AltTabDB and AltTabDB.settings and AltTabDB.settings.windowWidth) or 1040
	local h = (AltTabDB and AltTabDB.settings and AltTabDB.settings.windowHeight) or 660
	local initScale = math.max(0.70, math.min(1.25, (AltTabDB and AltTabDB.settings and AltTabDB.settings.windowScale) or 1.0))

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
	f:SetScale(initScale)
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
		f:SetResizeBounds(760, 460, 1400, 920)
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
	local topNavCount = 0
	for _, item in ipairs(NAV_ITEMS) do
		if item.id ~= "settings" and (not item.isVisible or item.isVisible()) then
			topNavCount = topNavCount + 1
		end
	end
	local navStep = (topNavCount > 8) and 34 or 38
	local navBtnH = (topNavCount > 8) and 30 or 34
	local navY = isBlizz and -10 or -68
	for _, item in ipairs(NAV_ITEMS) do
		if not item.isVisible or item.isVisible() then
		local btn = CreateFrame("Button", nil, sidebar)
		if item.id == "settings" then
			local metaBtn = CreateFrame("Button", nil, sidebar)
			metaBtn:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 10, 57)
			metaBtn:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -10, 57)
			metaBtn:SetHeight(18)

			local metaLabel = NS:CreateText(metaBtn, 10, Theme.TEXT_DIM, "LEFT")
			metaLabel:SetPoint("LEFT", metaBtn, "LEFT", 14, 0)
			metaLabel:SetText("v" .. tostring(NS.Version or "1.0.0"))
			f.sidebarMetaLabel = metaLabel

			local function ShowMetaTooltip(owner, forceScan)
				ScanAddonMemory(forceScan)
				local totalSaved = 0
				if AltTabDB and AltTabDB.characters then
					for _, ch in pairs(AltTabDB.characters) do
						if ch and ch.name and ch.name ~= "Unknown" then
							totalSaved = totalSaved + 1
						end
					end
				end
				GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
				GameTooltip:AddLine(string.format("|cff%sAltTab|r v%s", Theme.ACCENT_HEX, tostring(NS.Version or "1.0.0")), 1, 1, 1)
				GameTooltip:AddLine(" ")
				local detailedMem = cachedMemKB and ((cachedMemKB >= 1024) and string.format("%.2f MB (%.0f KB)", cachedMemKB / 1024, cachedMemKB) or string.format("%.1f KB", cachedMemKB)) or "Pending"
				GameTooltip:AddDoubleLine("Memory Usage:", detailedMem, 0.70, 0.76, 0.84, 1, 1, 1)

				if C_AddOnProfiler and type(C_AddOnProfiler.GetAddOnMetric) == "function" and Enum and Enum.AddOnProfilerMetric then
					local folder = NS.Name or "AltTab"
					local M = Enum.AddOnProfilerMetric
					local recentAvg = M.RecentAverageTime and C_AddOnProfiler.GetAddOnMetric(folder, M.RecentAverageTime)
					local sessionAvg = M.SessionAverageTime and C_AddOnProfiler.GetAddOnMetric(folder, M.SessionAverageTime)
					local encounterAvg = M.EncounterAverageTime and C_AddOnProfiler.GetAddOnMetric(folder, M.EncounterAverageTime)
					local peak = M.PeakTime and C_AddOnProfiler.GetAddOnMetric(folder, M.PeakTime)

					if recentAvg ~= nil then
						GameTooltip:AddDoubleLine("CPU (Recent Avg):", FormatCPUMs(recentAvg, true), 0.70, 0.76, 0.84, 1, 1, 1)
					end
					if sessionAvg ~= nil then
						GameTooltip:AddDoubleLine("CPU (Session Avg):", FormatCPUMs(sessionAvg, false), 0.70, 0.76, 0.84, 1, 1, 1)
					end
					if encounterAvg ~= nil then
						GameTooltip:AddDoubleLine("CPU (Encounter Avg):", FormatCPUMs(encounterAvg, false), 0.70, 0.76, 0.84, 1, 1, 1)
					end
					if peak ~= nil then
						GameTooltip:AddDoubleLine("CPU (Peak Frame):", string.format("|cffd9e0eb%.2f ms|r", tonumber(peak) or 0), 0.70, 0.76, 0.84, 1, 1, 1)
					end
				end

				GameTooltip:AddDoubleLine("Saved Characters:", tostring(totalSaved), 0.70, 0.76, 0.84, 1, 1, 1)
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Click to run garbage collection & refresh", 0.58, 0.64, 0.72)
				GameTooltip:Show()
			end

			metaBtn:SetScript("OnEnter", function(self)
				metaLabel:SetTextColor(Theme.TEXT_MUTED[1], Theme.TEXT_MUTED[2], Theme.TEXT_MUTED[3], 1)
				ShowMetaTooltip(self, false)
			end)
			metaBtn:SetScript("OnLeave", function()
				metaLabel:SetTextColor(Theme.TEXT_DIM[1], Theme.TEXT_DIM[2], Theme.TEXT_DIM[3], 1)
				GameTooltip:Hide()
			end)
			metaBtn:SetScript("OnClick", function(self)
				if not (type(InCombatLockdown) == "function" and InCombatLockdown()) and type(collectgarbage) == "function" then
					collectgarbage("collect")
				end
				ShowMetaTooltip(self, true)
			end)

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
			navY = navY - navStep
		end
		btn:SetHeight(item.id == "settings" and 34 or navBtnH)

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

	-- Clip header title & subtitle cleanly before the scope pill on narrow windows
	f.headerTitle:SetPoint("RIGHT", scopeBtn, "LEFT", -12, 0)
	f.headerDesc:SetPoint("RIGHT", scopeBtn, "LEFT", -12, 0)

	local searchBox = CreateFrame("EditBox", nil, searchWrap)
	searchBox:SetPoint("TOPLEFT", searchWrap, "TOPLEFT", 10, -2)
	searchBox:SetPoint("BOTTOMRIGHT", searchWrap, "BOTTOMRIGHT", -26, 2)
	searchBox:SetFont(Theme.FONT, 11, "")
	searchBox:SetTextColor(Theme.TEXT_PRIMARY[1], Theme.TEXT_PRIMARY[2], Theme.TEXT_PRIMARY[3], 1)
	searchBox:SetAutoFocus(false)

	local placeholder = NS:CreateText(searchWrap, 11, Theme.TEXT_DIM, "LEFT")
	placeholder:SetPoint("LEFT", searchWrap, "LEFT", 10, 0)
	placeholder:SetText("Search items & recipes...")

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

	local searchGen = 0
	searchBox:SetScript("OnTextChanged", function(self, userInput)
		local txt = self:GetText() or ""
		placeholder:SetShown(txt == "")
		clearBtn:SetShown(txt ~= "")
		if userInput then
			searchGen = searchGen + 1
			local myGen = searchGen
			C_Timer.After(0.15, function()
				if myGen ~= searchGen or not mainFrame or not mainFrame:IsShown() then return end
				local curTxt = self:GetText() or ""
				if activePageID == "search" then
					if NS.Pages.search and NS.Pages.search.Refresh then
						NS.Pages.search:Refresh(curTxt)
					end
				elseif curTxt:gsub("%s+", "") ~= "" then
					NS:SelectPage("search", curTxt)
				end
			end)
		end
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
	f.footerChars:SetPoint("LEFT", footer, "LEFT", 14, 0)

	f.footerGold = NS:CreateText(footer, 11, Theme.TEXT_MUTED, "LEFT")
	f.footerGold:SetPoint("LEFT", f.footerChars, "RIGHT", 16, 0)

	f.footerPlayed = NS:CreateText(footer, 11, Theme.TEXT_MUTED, "LEFT")
	f.footerPlayed:SetPoint("LEFT", f.footerGold, "RIGHT", 16, 0)

	-- Resize Grip
	local grip = CreateFrame("Button", nil, footer)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", footer, "BOTTOMRIGHT", -2, 2)
	f.footerPlayed:SetPoint("RIGHT", grip, "LEFT", -6, 0)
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
		NS:RefreshCurrentPage()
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

	f:HookScript("OnShow", function()
		if NS.ApplyWindowOpacity then NS:ApplyWindowOpacity() end
	end)
	f:HookScript("OnHide", function()
		if NS.StopMovementFadeTicker then NS:StopMovementFadeTicker() end
	end)

	mainFrame = f
	NS:ApplyWindowOpacity()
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

local isPlayerMoving = false
local moveFadeTicker = nil

function NS:StopMovementFadeTicker()
	if moveFadeTicker then
		moveFadeTicker:Cancel()
		moveFadeTicker = nil
	end
end

local function StartMovementFadeTicker()
	if moveFadeTicker or not mainFrame or not mainFrame:IsShown() then return end
	if not (AltTabDB and AltTabDB.settings and AltTabDB.settings.fadeWhileMoving ~= false) then return end
	moveFadeTicker = C_Timer.NewTicker(0.12, function()
		if not isPlayerMoving or not mainFrame or not mainFrame:IsShown() then
			NS:StopMovementFadeTicker()
			return
		end
		NS:ApplyWindowOpacity()
	end)
end

function NS:ApplyWindowOpacity(previewAlpha)
	local base = previewAlpha or (AltTabDB and AltTabDB.settings and AltTabDB.settings.windowOpacity) or 1.0
	base = math.max(0.35, math.min(1.0, tonumber(base) or 1.0))
	if not previewAlpha and AltTabDB and AltTabDB.settings then
		AltTabDB.settings.windowOpacity = math.floor(base * 100 + 0.5) / 100
	end
	if not mainFrame then return end

	local moving = isPlayerMoving or (type(IsPlayerMoving) == "function" and IsPlayerMoving()) or false
	local fadeOnMove = AltTabDB and AltTabDB.settings and AltTabDB.settings.fadeWhileMoving ~= false
	local targetAlpha = base
	if not previewAlpha and fadeOnMove and moving and not mainFrame:IsMouseOver() then
		targetAlpha = math.min(base, 0.42)
	end
	mainFrame:SetAlpha(targetAlpha)
end

function NS:ApplyWindowScale(newScale)
	newScale = math.max(0.70, math.min(1.25, tonumber(newScale) or 1.0))
	newScale = math.floor(newScale * 100 + 0.5) / 100
	if AltTabDB and AltTabDB.settings then
		AltTabDB.settings.windowScale = newScale
	end
	if not mainFrame then return end

	local oldScale = mainFrame:GetScale() or 1.0
	if math.abs(oldScale - newScale) > 0.001 then
		local point, _, relPoint, x, y = mainFrame:GetPoint(1)
		mainFrame:SetScale(newScale)
		if point and relPoint then
			local nx = (x or 0) * (oldScale / newScale)
			local ny = (y or 0) * (oldScale / newScale)
			mainFrame:ClearAllPoints()
			mainFrame:SetPoint(point, UIParent, relPoint, nx, ny)
			if AltTabDB and AltTabDB.settings and AltTabDB.settings.windowPos then
				AltTabDB.settings.windowPos = {
					point = point,
					relPoint = relPoint,
					x = math.floor(nx + 0.5),
					y = math.floor(ny + 0.5),
				}
			end
		end
	end
end

NS:RegisterEvent("PLAYER_STARTED_MOVING", function()
	isPlayerMoving = true
	if mainFrame and mainFrame:IsShown() then
		NS:ApplyWindowOpacity()
		StartMovementFadeTicker()
	end
end)

NS:RegisterEvent("PLAYER_STOPPED_MOVING", function()
	isPlayerMoving = false
	NS:StopMovementFadeTicker()
	if mainFrame and mainFrame:IsShown() then
		NS:ApplyWindowOpacity()
	end
end)

NS:RegisterEvent("PLAYER_REGEN_DISABLED", function()
	if AltTabDB and AltTabDB.settings and AltTabDB.settings.closeInCombat ~= false then
		if mainFrame and mainFrame:IsShown() then
			mainFrame:Hide()
		end
	end
end)

function NS:ResetWindowLayout()
	if AltTabDB and AltTabDB.settings then
		AltTabDB.settings.windowWidth = 1040
		AltTabDB.settings.windowHeight = 660
		AltTabDB.settings.windowScale = 1.0
		AltTabDB.settings.windowOpacity = 1.0
		AltTabDB.settings.windowPos = nil
	end
	if mainFrame then
		mainFrame:SetScale(1.0)
		mainFrame:SetSize(1040, 660)
		mainFrame:ClearAllPoints()
		mainFrame:SetPoint("CENTER")
		NS:ApplyWindowOpacity()
		if activePageID == "settings" and NS.Pages.settings and NS.Pages.settings.Refresh then
			NS.Pages.settings:Refresh()
		end
	end
end

function NS:UpdateMinimapVisibility()
	local show = not (AltTabDB and AltTabDB.settings and AltTabDB.settings.showMinimap == false)
	if usingLibDBIcon and ldbIconLib then
		if AltTabDB and AltTabDB.settings and AltTabDB.settings.minimap then
			AltTabDB.settings.minimap.hide = not show
		end
		if show then
			pcall(ldbIconLib.Show, ldbIconLib, "AltTab")
		else
			pcall(ldbIconLib.Hide, ldbIconLib, "AltTab")
		end
		if show and NS.RefreshMinimapBadge then
			NS:RefreshMinimapBadge()
		end
		return
	end
	if not minimapButton then return end
	minimapButton:SetShown(show)
	if show and NS.RefreshMinimapBadge then
		NS:RefreshMinimapBadge()
	end
end

function NS:RefreshMinimapBadge()
	if not minimapButton or not minimapButton.badge then return end
	if not AltTabDB or not AltTabDB.settings or AltTabDB.settings.showMinimapBadge == false then
		minimapButton.badge:Hide()
		return
	end

	local alerts = NS:CollectAlerts()
	local badgeLevel = 0 -- 0 = hidden, 1 = urgent red, 2 = warning amber, 3 = ready emerald
	for i = 1, #alerts do
		local al = alerts[i]
		local tag = al.tag
		local sev = al.severity or 3
		if sev == 1 and (tag == "MAIL" or tag == "REPAIR" or tag == "BAGS") then
			badgeLevel = 1
			break
		elseif (tag == "MAIL" or tag == "REPAIR") and (badgeLevel == 0 or badgeLevel > 2) then
			badgeLevel = 2
		elseif (tag == "CRAFT" or al.isCooldown) and badgeLevel == 0 then
			badgeLevel = 3
		end
	end

	if badgeLevel == 0 then
		minimapButton.badge:Hide()
		return
	end

	if badgeLevel == 1 then
		minimapButton.badge.dot:SetVertexColor(0.95, 0.26, 0.26, 1)
	elseif badgeLevel == 2 then
		minimapButton.badge.dot:SetVertexColor(1.00, 0.65, 0.20, 1)
	else
		minimapButton.badge.dot:SetVertexColor(0.00, 0.88, 0.60, 1)
	end
	minimapButton.badge:Show()
end

-- Minimap Launcher Button (shared alert badge helper)
local function AttachMinimapBadge(btn, isBlizz)
	if not btn or btn.badge then return end
	local badge = CreateFrame("Frame", nil, btn)
	badge:SetSize(11, 11)
	badge:SetFrameLevel(btn:GetFrameLevel() + 5)
	if isBlizz then
		badge:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -1, -1)
	else
		badge:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 3, 3)
	end

	local badgeRing = badge:CreateTexture(nil, "BACKGROUND")
	badgeRing:SetAllPoints(badge)
	badgeRing:SetTexture("Interface\\Buttons\\WHITE8x8")
	badgeRing:SetVertexColor(0.05, 0.06, 0.08, 0.96)

	local badgeDot = badge:CreateTexture(nil, "ARTWORK")
	badgeDot:SetSize(7, 7)
	badgeDot:SetPoint("CENTER", badge, "CENTER", 0, 0)
	badgeDot:SetTexture("Interface\\Buttons\\WHITE8x8")
	badgeDot:SetVertexColor(0.95, 0.26, 0.26, 1)

	if badge.CreateMaskTexture then
		pcall(function()
			local mask = badge:CreateMaskTexture()
			mask:SetAllPoints(badge)
			mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			badgeRing:AddMaskTexture(mask)

			local innerMask = badge:CreateMaskTexture()
			innerMask:SetAllPoints(badgeDot)
			innerMask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			badgeDot:AddMaskTexture(innerMask)
		end)
	end

	badge.dot = badgeDot
	badge:Hide()
	btn.badge = badge
end

local function CreateCustomMinimapButton(dataObj)
	local isBlizz = NS:IsBlizzardTheme()
	local btn = CreateFrame("Button", "AltTabMinimapButton", Minimap)
	btn:SetSize(isBlizz and 32 or 30, isBlizz and 32 or 30)
	btn:SetFrameStrata("MEDIUM")
	btn:SetFrameLevel(8)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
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
		btn.icon = icon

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
		btn.icon = icon
	end

	btn.dataObject = dataObj or {
		type = "launcher",
		label = "AltTab",
		icon = "Interface\\Icons\\INV_Misc_Book_09",
	}

	AttachMinimapBadge(btn, isBlizz)

	local function UpdatePos()
		local angle = math.rad((AltTabDB and AltTabDB.settings and AltTabDB.settings.minimapAngle) or 215)
		local radius = 82
		btn:ClearAllPoints()
		btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
	end

	btn:SetScript("OnDragStart", function(self)
		self.isDragging = true
		GameTooltip:Hide()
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
		C_Timer.After(0, function()
			self.isDragging = false
		end)
	end)
	btn:SetScript("OnClick", function(self, mouseBtn)
		if self.isDragging then return end
		if NS.HandleLauncherClick then
			NS:HandleLauncherClick(mouseBtn, self)
		elseif mouseBtn == "LeftButton" then
			NS:ToggleUI()
		end
	end)
	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		if NS.PopulateLauncherTooltip then
			NS:PopulateLauncherTooltip(GameTooltip, true)
		else
			GameTooltip:AddLine(string.format("|cff%sAltTab|r", Theme.ACCENT_HEX), 1, 1, 1)
			GameTooltip:AddLine("Left-click: Toggle window", 0.8, 0.85, 0.9)
		end
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	minimapButton = btn
	UpdatePos()
	NS:UpdateMinimapVisibility()
end

-- LibDataBroker-1.1 (EllesmereUI DataBars, Titan Panel, Bazooka, etc.) & Shared Launcher Logic
NS.BROKER_TEXT_MODES = {
	{ id = "alerts_gold", label = "Gold + Alerts" },
	{ id = "alerts",      label = "Alerts Only" },
	{ id = "gold",        label = "Account Gold" },
	{ id = "alts_gold",   label = "Alts + Gold" },
	{ id = "label",       label = "Minimal" },
}

local brokerObj = nil

local function GetAlertColorHex(alerts)
	local bestSev = 3
	for i = 1, #alerts do
		local sev = alerts[i].severity or 3
		if sev < bestSev then bestSev = sev end
	end
	if bestSev == 1 then
		return "eb4f4f"
	elseif bestSev == 2 then
		return "ff9b42"
	end
	return (NS.Theme and NS.Theme.ACCENT_HEX) or "00d99b"
end

local function BuildBrokerText()
	if not AltTabDB or not AltTabDB.characters then
		return "AltTab"
	end

	local mode = (AltTabDB.settings and AltTabDB.settings.brokerTextMode) or "alerts_gold"
	local chars = NS:GetSortedCharacters("name", true)
	local totalGold = 0
	for i = 1, #chars do
		totalGold = totalGold + (chars[i].money or 0)
	end

	local alerts = NS:CollectAlerts()
	local alertCount = #alerts
	local goldShort = NS:FormatMoneyShort(totalGold)

	if mode == "gold" then
		return goldShort
	elseif mode == "alts_gold" then
		local altWord = (#chars == 1) and "Alt" or "Alts"
		return string.format("%d %s · %s", #chars, altWord, goldShort)
	elseif mode == "alerts" then
		if alertCount > 0 then
			local col = GetAlertColorHex(alerts)
			return string.format("|cff%s%d %s|r", col, alertCount, alertCount == 1 and "Alert" or "Alerts")
		end
		return "|cff00d99bAll Clear|r"
	elseif mode == "label" then
		if alertCount > 0 then
			local col = GetAlertColorHex(alerts)
			return string.format("AltTab |cff%s(%d)|r", col, alertCount)
		end
		return "AltTab"
	else
		if alertCount > 0 then
			local col = GetAlertColorHex(alerts)
			return string.format("%s · |cff%s%d %s|r", goldShort, col, alertCount, alertCount == 1 and "Alert" or "Alerts")
		end
		return string.format("%s · |cff00d99bClear|r", goldShort)
	end
end

function NS:RefreshBrokerText()
	if not brokerObj then return end
	local nextText = BuildBrokerText()
	if brokerObj.text ~= nextText then
		brokerObj.text = nextText
	end
end

function NS:CycleBrokerTextMode()
	if not AltTabDB or not AltTabDB.settings then return end
	local cur = AltTabDB.settings.brokerTextMode or "alerts_gold"
	local nextIdx = 1
	for i, m in ipairs(NS.BROKER_TEXT_MODES) do
		if m.id == cur then
			nextIdx = (i % #NS.BROKER_TEXT_MODES) + 1
			break
		end
	end
	AltTabDB.settings.brokerTextMode = NS.BROKER_TEXT_MODES[nextIdx].id
	NS:RefreshBrokerText()
end

function NS:GetBrokerTextModeLabel()
	local cur = (AltTabDB and AltTabDB.settings and AltTabDB.settings.brokerTextMode) or "alerts_gold"
	for _, m in ipairs(NS.BROKER_TEXT_MODES) do
		if m.id == cur then
			return m.label
		end
	end
	return "Gold + Alerts"
end

function NS:HandleLauncherClick(mouseBtn, ownerFrame)
	if mouseBtn == "MiddleButton" or (mouseBtn == "LeftButton" and IsShiftKeyDown()) then
		NS:OpenToSearch("", true)
	elseif mouseBtn == "LeftButton" and IsAltKeyDown() then
		NS:ResetSessionMoney()
		NS:Print("Session gold tracker reset.")
		if ownerFrame and GameTooltip:IsOwned(ownerFrame) then
			GameTooltip:ClearLines()
			NS:PopulateLauncherTooltip(GameTooltip, ownerFrame == minimapButton)
			GameTooltip:Show()
		end
	elseif mouseBtn == "RightButton" then
		if IsControlKeyDown() or IsShiftKeyDown() then
			NS:OpenToSettings()
		else
			NS:OpenToOverview("alerts")
		end
	elseif mouseBtn == "LeftButton" then
		NS:ToggleUI()
	end
end

function NS:PopulateLauncherTooltip(tooltip, isMinimap)
	if not tooltip then return end
	local accentHex = (NS.Theme and NS.Theme.ACCENT_HEX) or "ffd100"

	local chars = NS:GetSortedCharacters("name", true)
	local _, scopeLabel = NS:GetActiveScope()
	tooltip:AddDoubleLine(
		string.format("|cff%sAltTab|r", accentHex),
		string.format("%s |cff8892a4(%d)|r", scopeLabel or "", #chars),
		1, 1, 1, 1, 1, 1
	)

	local totalGold, totalPlayed = 0, 0
	for i = 1, #chars do
		totalGold = totalGold + (chars[i].money or 0)
		totalPlayed = totalPlayed + (chars[i].played or 0)
	end

	tooltip:AddLine(" ")
	tooltip:AddDoubleLine("Account Gold:", NS:FormatMoney(totalGold), 0.72, 0.77, 0.84, 1, 1, 1)

	local sessionNet, sessionEarned, sessionSpent = NS:GetSessionMoneyStats()
	if sessionEarned > 0 and sessionSpent > 0 then
		tooltip:AddDoubleLine("Session Earned:", "|cff00d99b+|r" .. NS:FormatMoney(sessionEarned), 0.62, 0.67, 0.75, 1, 1, 1)
		tooltip:AddDoubleLine("Session Spent:", "|cffeb4f4f-|r" .. NS:FormatMoney(sessionSpent), 0.62, 0.67, 0.75, 1, 1, 1)
		if sessionNet >= 0 then
			tooltip:AddDoubleLine("Session Net:", "|cff00d99b+|r" .. NS:FormatMoney(sessionNet), 0.72, 0.77, 0.84, 1, 1, 1)
		else
			tooltip:AddDoubleLine("Session Net:", "|cffeb4f4f-|r" .. NS:FormatMoney(math.abs(sessionNet)), 0.72, 0.77, 0.84, 1, 1, 1)
		end
	elseif sessionNet > 0 then
		tooltip:AddDoubleLine("Session:", "|cff00d99b+|r" .. NS:FormatMoney(sessionNet), 0.72, 0.77, 0.84, 1, 1, 1)
	elseif sessionNet < 0 then
		tooltip:AddDoubleLine("Session:", "|cffeb4f4f-|r" .. NS:FormatMoney(math.abs(sessionNet)), 0.72, 0.77, 0.84, 1, 1, 1)
	else
		tooltip:AddDoubleLine("Session:", "|cff666d7a0c|r", 0.72, 0.77, 0.84, 1, 1, 1)
	end

	if totalPlayed > 0 then
		tooltip:AddDoubleLine("Total Played:", "|cffffffff" .. NS:FormatDuration(totalPlayed) .. "|r", 0.72, 0.77, 0.84, 1, 1, 1)
	end

	local now = time()
	local cdList = {}
	local readyCDCount = 0
	for i = 1, #chars do
		local c = chars[i]
		if c.cooldowns then
			for _, cd in pairs(c.cooldowns) do
				local rem = (cd.expiresAt or 0) - now
				local isReady = rem <= 0
				if isReady then readyCDCount = readyCDCount + 1 end
				table.insert(cdList, {
					char = c,
					name = cd.name or "Cooldown",
					rem = rem,
					ready = isReady,
				})
			end
		end
	end
	if #cdList > 0 then
		table.sort(cdList, function(a, b)
			if a.ready ~= b.ready then return a.ready end
			if a.rem ~= b.rem then return a.rem < b.rem end
			return (a.char.name or "") < (b.char.name or "")
		end)
		tooltip:AddLine(" ")
		local cdBadge = (readyCDCount > 0) and string.format("|cff00d99b%d Ready|r", readyCDCount) or string.format("|cff8892a4%d Tracked|r", #cdList)
		tooltip:AddDoubleLine(string.format("|cff%sCooldowns|r", accentHex), cdBadge, 1, 1, 1, 1, 1, 1)
		local maxCD = math.min(#cdList, 4)
		for i = 1, maxCD do
			local item = cdList[i]
			local left = string.format("  %s |cff8892a4(%s)|r", item.name, NS:ColorizeClass(item.char.name, item.char.classFile))
			local right = item.ready and "|cff00d99bREADY|r" or ("|cffffd740" .. NS:FormatDuration(item.rem) .. "|r")
			tooltip:AddDoubleLine(left, right, 0.90, 0.93, 0.96, 1, 1, 1)
		end
		if #cdList > maxCD then
			tooltip:AddLine(string.format("  |cff666d7a+ %d more...|r", #cdList - maxCD))
		end
	end

	local alerts = NS:CollectAlerts()
	tooltip:AddLine(" ")
	if #alerts == 0 then
		tooltip:AddDoubleLine(string.format("|cff%sAlerts|r", accentHex), "|cff00d99bAll clear|r", 1, 1, 1, 1, 1, 1)
	else
		tooltip:AddDoubleLine(string.format("|cff%sActive Alerts|r", accentHex), string.format("|cffffd740%d|r", #alerts), 1, 1, 1, 1, 1, 1)
		local maxAlerts = math.min(#alerts, 5)
		for i = 1, maxAlerts do
			local al = alerts[i]
			local sevHex = (al.severity == 1 and "eb4f4f") or (al.severity == 2 and "ff9b42") or "00d99b"
			local left = string.format("  |cff%s[%s]|r %s", sevHex, al.tag or "INFO", NS:ColorizeClass(al.char.name, al.char.classFile))
			tooltip:AddDoubleLine(left, al.message or "", 1, 1, 1, 0.82, 0.86, 0.92)
		end
		if #alerts > maxAlerts then
			tooltip:AddLine(string.format("  |cff666d7a+ %d more alerts...|r", #alerts - maxAlerts))
		end
	end

	tooltip:AddLine(" ")
	tooltip:AddDoubleLine("|cffffffffLeft-Click:|r", "Toggle Window", 1, 1, 1, 0.72, 0.78, 0.86)
	tooltip:AddDoubleLine("|cffffffffRight-Click:|r", (#alerts > 0) and string.format("Open Alerts (%d)", #alerts) or "Open Alerts", 1, 1, 1, 0.72, 0.78, 0.86)
	tooltip:AddDoubleLine("|cffffffffMiddle / Shift-Click:|r", "Search Items", 1, 1, 1, 0.72, 0.78, 0.86)
	tooltip:AddDoubleLine("|cffffffffCtrl + Right-Click:|r", "Open Settings", 1, 1, 1, 0.72, 0.78, 0.86)
	if sessionEarned > 0 or sessionSpent > 0 then
		tooltip:AddDoubleLine("|cffffffffAlt + Left-Click:|r", "Reset Session Gold", 1, 1, 1, 0.72, 0.78, 0.86)
	end
	if isMinimap then
		tooltip:AddDoubleLine("|cffffffffRight-Drag:|r", "Move Minimap Button", 1, 1, 1, 0.55, 0.60, 0.68)
	end
end

local function TryRegisterLDB()
	if brokerObj then
		NS:RefreshBrokerText()
		return
	end
	if type(LibStub) ~= "table" or type(LibStub.GetLibrary) ~= "function" then return end

	local LDB = LibStub:GetLibrary("LibDataBroker-1.1", true)
	if not LDB or type(LDB.NewDataObject) ~= "function" then return end

	local existing = LDB.GetDataObjectByName and LDB:GetDataObjectByName("AltTab")
	if existing then
		brokerObj = existing
	else
		local createdOk, obj = pcall(LDB.NewDataObject, LDB, "AltTab", {
			type = "data source",
			label = "AltTab",
			text = "AltTab",
			icon = "Interface\\Icons\\INV_Misc_Book_09",
			iconCoords = { 0.08, 0.92, 0.08, 0.92 },
			OnClick = function(frame, mouseBtn)
				NS:HandleLauncherClick(mouseBtn, frame)
			end,
			OnTooltipShow = function(tooltip)
				NS:PopulateLauncherTooltip(tooltip, false)
			end,
		})
		if createdOk and obj then
			brokerObj = obj
		end
	end

	NS:RefreshBrokerText()
end

local function InitMinimapLauncher()
	if minimapButton then return end
	TryRegisterLDB()

	local dataObj = brokerObj or {
		type = "launcher",
		label = "AltTab",
		icon = "Interface\\Icons\\INV_Misc_Book_09",
		OnClick = function(frame, mouseBtn)
			NS:HandleLauncherClick(mouseBtn, frame)
		end,
		OnTooltipShow = function(tooltip)
			NS:PopulateLauncherTooltip(tooltip, true)
		end,
	}

	-- Prefer LibDBIcon-1.0 when available so minimap button collectors (AllInOne, MBB, SexyMap, etc.) discover AltTab automatically
	if type(LibStub) == "table" and type(LibStub.GetLibrary) == "function" then
		local LDBIcon = LibStub:GetLibrary("LibDBIcon-1.0", true)
		if LDBIcon and type(LDBIcon.Register) == "function" then
			AltTabDB = AltTabDB or {}
			AltTabDB.settings = AltTabDB.settings or {}
			if type(AltTabDB.settings.minimap) ~= "table" then
				AltTabDB.settings.minimap = {
					hide = (AltTabDB.settings.showMinimap == false),
					minimapPos = AltTabDB.settings.minimapAngle or 215,
				}
			else
				AltTabDB.settings.minimap.hide = (AltTabDB.settings.showMinimap == false)
			end

			local alreadyReg = type(LDBIcon.IsRegistered) == "function" and LDBIcon:IsRegistered("AltTab")
			local ok = alreadyReg or pcall(LDBIcon.Register, LDBIcon, "AltTab", dataObj, AltTabDB.settings.minimap)
			if ok then
				local ldbBtn = type(LDBIcon.GetMinimapButton) == "function" and LDBIcon:GetMinimapButton("AltTab") or _G["LibDBIcon10_AltTab"]
				if ldbBtn then
					ldbBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
					AttachMinimapBadge(ldbBtn, true)
					ldbIconLib = LDBIcon
					usingLibDBIcon = true
					minimapButton = ldbBtn
					NS:UpdateMinimapVisibility()
					NS:RefreshMinimapBadge()
					return
				end
			end
		end
	end

	CreateCustomMinimapButton(dataObj)
	NS:RefreshMinimapBadge()
end

-- Blizzard Addon Compartment callbacks (declared in AltTab.toc)
function AltTab_OnAddonCompartmentClick(_, buttonName)
	NS:HandleLauncherClick(buttonName or "LeftButton", Minimap)
end

function AltTab_OnAddonCompartmentEnter(_, menuButtonFrame)
	GameTooltip:SetOwner(menuButtonFrame or Minimap, "ANCHOR_LEFT")
	NS:PopulateLauncherTooltip(GameTooltip, false)
	GameTooltip:Show()
end

function AltTab_OnAddonCompartmentLeave()
	GameTooltip:Hide()
end

-- Wait until PLAYER_LOGIN so LibDataBroker-1.1 / LibDBIcon-1.0 embedded by addons loading after AltTab are already registered
NS:RegisterEvent("PLAYER_LOGIN", InitMinimapLauncher)
NS:On("DB_READY", function()
	if IsLoggedIn and IsLoggedIn() then
		InitMinimapLauncher()
	end
end)

NS:On("DATA_UPDATED", function()
	NS:RefreshMinimapBadge()
	NS:RefreshBrokerText()
end)

-- Catch LibDataBroker-1.1 the moment EllesmereUI (or any LDB provider) finishes loading, including on /reload
NS:RegisterEvent("ADDON_LOADED", function()
	if not brokerObj then
		TryRegisterLDB()
	end
end)

NS:RegisterEvent("PLAYER_LOGIN", function()
	TryRegisterLDB()
end)

NS:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	TryRegisterLDB()
	if NS.TryAttachMailPicker then
		NS:TryAttachMailPicker()
	end
end)

-- Send Mail "Alts" Recipient Dropdown Picker (zero-taint, shows professions & free bag space)
local PROF_SHORT_LABELS = {
	["alchemy"]        = "Alch",
	["blacksmithing"]  = "BS",
	["enchanting"]     = "Ench",
	["engineering"]    = "Eng",
	["herbalism"]      = "Herb",
	["inscription"]    = "Insc",
	["jewelcrafting"]  = "JC",
	["leatherworking"] = "LW",
	["mining"]         = "Mine",
	["skinning"]       = "Skin",
	["tailoring"]      = "Tail",
}

local mailPickerBtn = nil
local mailPickerMenu = nil
local mailSuggestBtn = nil
local mailSuggestMenu = nil

local function FormatAltMailMeta(char)
	local profParts = {}
	if char.professions then
		for _, k in ipairs({ "prof1", "prof2" }) do
			local p = char.professions[k]
			if p and p.name then
				local short = PROF_SHORT_LABELS[p.name:lower()] or p.name:sub(1, 4)
				table.insert(profParts, short)
			end
		end
	end
	local free = char.bagFree
	local freeCol = "|cff99a5b8"
	if free ~= nil then
		if free <= 4 then freeCol = "|cffeb4f4f"
		elseif free <= 10 then freeCol = "|cffff9b42"
		else freeCol = "|cff00d99b" end
	end
	local profStr = (#profParts > 0) and ("|cffb8c2d1" .. table.concat(profParts, "/") .. "|r") or ""
	local freeStr = (free ~= nil and (char.bagSlots or 0) > 0) and string.format("%s%d free|r", freeCol, free) or ""
	if profStr ~= "" and freeStr ~= "" then
		return profStr .. " |cff555d6b·|r " .. freeStr
	end
	return (profStr ~= "") and profStr or freeStr
end

local function GetMailableAlts()
	local all = NS:GetSortedCharacters("name", true, true)
	local curGUID = NS:GetCurrentGUID()
	local out = {}
	for i = 1, #all do
		local c = all[i]
		if c.guid ~= curGUID and NS:IsSameFactionAndRuleset(c) then
			table.insert(out, c)
		end
	end
	return out
end

local function CloseMailSuggestMenu()
	if mailSuggestMenu and mailSuggestMenu:IsShown() then
		mailSuggestMenu:SetScript("OnUpdate", nil)
		mailSuggestMenu:Hide()
	end
end

local function CloseMailPickerMenu()
	if mailPickerMenu and mailPickerMenu:IsShown() then
		mailPickerMenu:SetScript("OnUpdate", nil)
		mailPickerMenu:Hide()
	end
end

local function OpenMailPickerMenu()
	if not mailPickerBtn then return end
	if not mailPickerMenu then
		local m = CreateFrame("Frame", "AltTabMailPickerMenu", UIParent)
		m:SetFrameStrata("FULLSCREEN_DIALOG")
		m:SetFrameLevel(120)
		m:SetClampedToScreen(true)
		m:EnableMouse(true)
		NS:ApplySolidBG(m, Theme.BG_MAIN)
		NS:ApplyBorder(m, Theme.BORDER_FOCUS, 1)

		m.hdr = NS:CreateText(m, 10, Theme.ACCENT, "LEFT")
		m.hdr:SetPoint("TOPLEFT", m, "TOPLEFT", 10, -8)
		m.hdr:SetText("SEND TO ALT")

		local div = m:CreateTexture(nil, "BORDER")
		div:SetTexture("Interface\\Buttons\\WHITE8x8")
		div:SetVertexColor(Theme.BORDER_SUBTLE[1], Theme.BORDER_SUBTLE[2], Theme.BORDER_SUBTLE[3], Theme.BORDER_SUBTLE[4])
		div:SetPoint("TOPLEFT", m, "TOPLEFT", 8, -24)
		div:SetPoint("TOPRIGHT", m, "TOPRIGHT", -8, -24)
		div:SetHeight(1)

		m.emptyFS = NS:CreateText(m, 11, Theme.TEXT_MUTED, "CENTER")
		m.emptyFS:SetPoint("CENTER", m, "CENTER", 0, -8)
		m.emptyFS:SetText("Log onto another same-faction alt once to list them here.")
		m.emptyFS:Hide()

		m.scrollWrap = NS:CreateScrollContainer(m)
		m.scrollWrap:SetPoint("TOPLEFT", m, "TOPLEFT", 4, -27)
		m.scrollWrap:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -2, 4)
		m.rows = {}
		m:Hide()
		mailPickerMenu = m
	end

	local m = mailPickerMenu
	if m:IsShown() then
		CloseMailPickerMenu()
		return
	end
	CloseMailSuggestMenu()

	local alts = GetMailableAlts()
	for _, r in ipairs(m.rows) do r:Hide() end

	local menuW = 290
	local rowH = 24
	if #alts == 0 then
		m.emptyFS:Show()
		m.scrollWrap:Hide()
		m:SetSize(menuW, 74)
	else
		m.emptyFS:Hide()
		m.scrollWrap:Show()
		local y = 0
		for i, alt in ipairs(alts) do
			local row = m.rows[i]
			if not row then
				row = CreateFrame("Button", nil, m.scrollWrap.content)
				row:SetHeight(rowH)
				row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)
				row.nameFS = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.nameFS:SetPoint("LEFT", row, "LEFT", 8, 0)
				row.metaFS = NS:CreateText(row, 10, Theme.TEXT_MUTED, "RIGHT")
				row.metaFS:SetPoint("RIGHT", row, "RIGHT", -8, 0)
				m.rows[i] = row
			end
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", m.scrollWrap.content, "TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", m.scrollWrap.content, "TOPRIGHT", 0, -y)

			local baseAlpha = (i % 2 == 0) and 0.50 or 0.18
			row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
			row.nameFS:SetText(NS:ColorizeClass(alt.name, alt.classFile))
			row.metaFS:SetText(FormatAltMailMeta(alt))

			row:SetScript("OnEnter", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.90)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddDoubleLine(NS:ColorizeClass(alt.name, alt.classFile), string.format("Lv %d %s", alt.level or 1, alt.className or ""))
				if alt.bagSlots and alt.bagSlots > 0 then
					GameTooltip:AddDoubleLine("Free Bag Slots:", string.format("%d / %d", alt.bagFree or 0, alt.bagSlots), 0.70, 0.76, 0.84, 1, 1, 1)
				end
				local mailCount = alt.mails and #alt.mails or 0
				if mailCount > 0 then
					GameTooltip:AddDoubleLine("Current Inbox:", tostring(mailCount) .. (mailCount == 1 and " mail" or " mails"), 0.70, 0.76, 0.84, 0.0, 0.85, 0.61)
				end
				if alt.professions then
					local addedHeader = false
					for _, pKey in ipairs({ "prof1", "prof2", "firstAid", "cooking" }) do
						local p = alt.professions[pKey]
						if p and p.name and (p.rank or 0) > 0 then
							if not addedHeader then
								GameTooltip:AddLine(" ")
								GameTooltip:AddLine("Professions:", 0.0, 0.85, 0.61)
								addedHeader = true
							end
							GameTooltip:AddDoubleLine("  " .. p.name, string.format("%d / %d", p.rank or 0, p.maxRank or 0), 0.88, 0.91, 0.95, 1, 0.84, 0.25)
						end
					end
				end
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
				GameTooltip:Hide()
			end)
			row:SetScript("OnClick", function()
				GameTooltip:Hide()
				CloseMailPickerMenu()
				if _G.SendMailNameEditBox and _G.SendMailNameEditBox.SetText then
					_G.SendMailNameEditBox:SetText(alt.name or "")
				end
			end)

			row:Show()
			y = y + rowH
		end

		local visibleRows = math.min(#alts, 11)
		local listH = visibleRows * rowH
		m:SetSize(menuW, 33 + listH)
		m.scrollWrap:UpdateScroll(y)
	end

	m:ClearAllPoints()
	m:SetPoint("TOPRIGHT", mailPickerBtn, "BOTTOMRIGHT", 0, -3)
	m:SetScript("OnUpdate", function(self)
		if not mailPickerBtn:IsVisible() then
			CloseMailPickerMenu()
			return
		end
		if IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton") then
			if not self:IsMouseOver() and not mailPickerBtn:IsMouseOver() then
				CloseMailPickerMenu()
			end
		end
	end)
	m:Show()
end

-- Smart Mailbox "Suggested Sends" (BoE recipes an alt can learn now + Orange/Yellow skill-up mats)
local function IsBagSlotBound(bagID, slot, info, ttData)
	if info and info.isBound then return true end
	if ttData and type(ttData.lines) == "table" then
		local soulbound = (ITEM_SOULBOUND or "Soulbound"):lower()
		local bop = (ITEM_BIND_ON_PICKUP or "Binds when picked up"):lower()
		local questBind = (ITEM_BIND_QUEST or "Quest Item"):lower()
		for i = 2, math.min(#ttData.lines, 6) do
			local txt = ttData.lines[i] and ttData.lines[i].leftText
			if type(txt) == "string" and txt ~= "" then
				local lower = txt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
				if lower == soulbound or lower == bop or lower == questBind then
					return true
				end
			end
		end
	end
	return false
end

local function CollectMailSuggestions()
	local alts = GetMailableAlts()
	if #alts == 0 then return {} end

	local curGUID = NS:GetCurrentGUID()
	local bagItems = {}
	local bagOrder = {}

	for bagID = 0, 5 do
		local numSlots = C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bagID) or 0
		for slot = 1, numSlots do
			local info = C_Container.GetContainerItemInfo(bagID, slot)
			if info and info.itemID and not info.isLocked and not info.isBound then
				local itemID = info.itemID
				local ttData = (C_TooltipInfo and C_TooltipInfo.GetBagItem) and C_TooltipInfo.GetBagItem(bagID, slot) or nil
				if not IsBagSlotBound(bagID, slot, info, ttData) then
					local bucket = bagItems[itemID]
					if not bucket then
						local name = NS:GetCachedItemName(itemID, info.hyperlink)
						if (not name or name == "") and C_Item and C_Item.GetItemNameByID then
							name = C_Item.GetItemNameByID(itemID)
						end
						local icon = info.iconFileID
							or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID))
							or "Interface\\Icons\\INV_Misc_QuestionMark"
						local recipeInfo = NS.ExtractRecipeInfo and NS:ExtractRecipeInfo(itemID, ttData) or nil
						bucket = {
							id = itemID,
							name = (name and name ~= "") and name or ("Item #" .. tostring(itemID)),
							icon = icon,
							quality = info.quality or 1,
							link = info.hyperlink,
							recipeInfo = recipeInfo,
							totalCount = 0,
							slots = {},
						}
						bagItems[itemID] = bucket
						table.insert(bagOrder, bucket)
					end
					local cnt = info.stackCount or 1
					bucket.totalCount = bucket.totalCount + cnt
					table.insert(bucket.slots, { bagID = bagID, slot = slot, count = cnt })
				end
			end
		end
	end

	local suggestions = {}
	for _, item in ipairs(bagOrder) do
		if item.recipeInfo and NS.GetCharProfessionRank and NS.CharKnowsRecipe then
			local rInfo = item.recipeInfo
			for _, alt in ipairs(alts) do
				local rank = NS:GetCharProfessionRank(alt, rInfo.profKey)
				if rank ~= nil and rank >= rInfo.reqSkill and not NS:CharKnowsRecipe(alt, rInfo, curGUID) then
					table.insert(suggestions, {
						kind = "recipe",
						priority = 1,
						alt = alt,
						item = item,
						profName = rInfo.profession,
						rank = rank,
						reqSkill = rInfo.reqSkill,
						attachSlots = { item.slots[1] },
						attachCount = 1,
						badge = string.format("|cff00d99bLearn|r |cff8892a4(%s %d)|r", rInfo.profession, rank),
						detail = string.format("BoE %s recipe (Req %d) — %s can learn it now at skill %d!", rInfo.profession, rInfo.reqSkill, alt.name, rank),
					})
				end
			end
		elseif not item.recipeInfo and NS.CollectMaterialSkillUpUsers then
			local users = NS:CollectMaterialSkillUpUsers(alts, item.id, true)
			for _, u in ipairs(users) do
				if not u.isCapped then
					local dHex = (NS.RECIPE_DIFF_HEX and NS.RECIPE_DIFF_HEX[u.diff]) or "ffd200"
					local diffWord = (u.diff == 1) and "Orange" or "Yellow"
					table.insert(suggestions, {
						kind = "material",
						priority = (u.diff == 1) and 2 or 3,
						alt = u.char,
						item = item,
						profName = u.profName,
						rank = u.rank,
						diff = u.diff,
						recipeName = u.recipeName,
						attachSlots = item.slots,
						attachCount = item.totalCount,
						badge = string.format("|cff%s%s %d|r", dHex, u.profName, u.rank),
						detail = string.format("%s skill-up for %s (%s %d/%d)", diffWord, u.recipeName or "Recipe", u.profName, u.rank, u.maxRank or 300),
					})
				end
			end
		end
	end

	table.sort(suggestions, function(a, b)
		if a.priority ~= b.priority then return a.priority < b.priority end
		if (a.alt.name or "") ~= (b.alt.name or "") then return (a.alt.name or "") < (b.alt.name or "") end
		return (a.item.name or "") < (b.item.name or "")
	end)

	return suggestions
end

local function UpdateMailSuggestButtonLabel()
	if not mailSuggestBtn or not mailSuggestBtn:IsShown() then return end
	local count = #CollectMailSuggestions()
	if count > 0 then
		mailSuggestBtn.label:SetText(string.format("Suggest |cff00d99b(%d)|r", count))
		mailSuggestBtn:SetWidth(84)
	else
		mailSuggestBtn.label:SetText("|cff8892a4Suggest|r")
		mailSuggestBtn:SetWidth(60)
	end
end

local function ApplyMailSuggestion(sug)
	if not sug or not sug.alt or not sug.item then return end
	if not _G.SendMailFrame or not _G.SendMailFrame:IsShown() then return end

	local nameBox = _G.SendMailNameEditBox
	local curTo = (nameBox and nameBox.GetText and nameBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local hasExistingAtt = false
	for a = 1, (ATTACHMENTS_MAX_SEND or 12) do
		if GetSendMailItem and GetSendMailItem(a) then
			hasExistingAtt = true
			break
		end
	end

	if hasExistingAtt and curTo ~= "" and curTo:lower() ~= (sug.alt.name or ""):lower() then
		NS:Print(string.format("Send or clear your current attachments to %s before prepping mail for %s.", curTo, sug.alt.name))
		return
	end

	if nameBox and nameBox.SetText then
		nameBox:SetText(sug.alt.name or "")
	end

	local attachedStacks = 0
	for _, s in ipairs(sug.attachSlots or {}) do
		local freeSlot = nil
		for a = 1, (ATTACHMENTS_MAX_SEND or 12) do
			if not (GetSendMailItem and GetSendMailItem(a)) then
				freeSlot = a
				break
			end
		end
		if not freeSlot then break end

		local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(s.bagID, s.slot)
		if info and info.itemID == sug.item.id and not info.isLocked then
			if ClearCursor then ClearCursor() end
			C_Container.PickupContainerItem(s.bagID, s.slot)
			if ClickSendMailItemButton then
				ClickSendMailItemButton(freeSlot)
			end
			if ClearCursor then ClearCursor() end
			attachedStacks = attachedStacks + 1
		end
	end

	if attachedStacks > 0 then
		C_Timer.After(0.15, UpdateMailSuggestButtonLabel)
	end
end

local function OpenMailSuggestMenu()
	if not mailSuggestBtn then return end
	if not mailSuggestMenu then
		local m = CreateFrame("Frame", "AltTabMailSuggestMenu", UIParent)
		m:SetFrameStrata("FULLSCREEN_DIALOG")
		m:SetFrameLevel(120)
		m:SetClampedToScreen(true)
		m:EnableMouse(true)
		NS:ApplySolidBG(m, Theme.BG_MAIN)
		NS:ApplyBorder(m, Theme.BORDER_FOCUS, 1)

		m.hdr = NS:CreateText(m, 10, Theme.ACCENT, "LEFT")
		m.hdr:SetPoint("TOPLEFT", m, "TOPLEFT", 10, -8)
		m.hdr:SetText("SUGGESTED SENDS (1-CLICK PREP)")

		local div = m:CreateTexture(nil, "BORDER")
		div:SetTexture("Interface\\Buttons\\WHITE8x8")
		div:SetVertexColor(Theme.BORDER_SUBTLE[1], Theme.BORDER_SUBTLE[2], Theme.BORDER_SUBTLE[3], Theme.BORDER_SUBTLE[4])
		div:SetPoint("TOPLEFT", m, "TOPLEFT", 8, -24)
		div:SetPoint("TOPRIGHT", m, "TOPRIGHT", -8, -24)
		div:SetHeight(1)

		m.emptyFS = NS:CreateText(m, 11, Theme.TEXT_MUTED, "CENTER")
		m.emptyFS:SetPoint("LEFT", m, "LEFT", 14, -10)
		m.emptyFS:SetPoint("RIGHT", m, "RIGHT", -14, -10)
		m.emptyFS:SetText("No BoE recipes or Orange/Yellow skill-up mats in your bags for your alts right now.")
		m.emptyFS:Hide()

		m.scrollWrap = NS:CreateScrollContainer(m)
		m.scrollWrap:SetPoint("TOPLEFT", m, "TOPLEFT", 4, -27)
		m.scrollWrap:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -2, 4)
		m.rows = {}
		m:Hide()
		mailSuggestMenu = m
	end

	local m = mailSuggestMenu
	if m:IsShown() then
		CloseMailSuggestMenu()
		return
	end
	CloseMailPickerMenu()

	local list = CollectMailSuggestions()
	for _, r in ipairs(m.rows) do r:Hide() end

	local menuW = 370
	local rowH = 34
	if #list == 0 then
		m.emptyFS:Show()
		m.scrollWrap:Hide()
		m:SetSize(menuW, 84)
	else
		m.emptyFS:Hide()
		m.scrollWrap:Show()
		local y = 0
		for i, sug in ipairs(list) do
			local row = m.rows[i]
			if not row then
				row = CreateFrame("Button", nil, m.scrollWrap.content)
				row:SetHeight(rowH)
				row.bg = NS:ApplySolidBG(row, Theme.BG_ROW_ALT)

				row.icon = row:CreateTexture(nil, "ARTWORK")
				row.icon:SetSize(22, 22)
				row.icon:SetPoint("LEFT", 8, 0)
				row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

				row.badgeFS = NS:CreateText(row, 10, Theme.ACCENT, "RIGHT")
				row.badgeFS:SetPoint("RIGHT", row, "RIGHT", -8, 0)
				row.badgeFS:SetWidth(116)
				row.badgeFS:SetWordWrap(false)

				row.itemFS = NS:CreateText(row, 11, Theme.TEXT_PRIMARY, "LEFT")
				row.itemFS:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 7, 1)
				row.itemFS:SetPoint("RIGHT", row.badgeFS, "LEFT", -6, 0)
				row.itemFS:SetWordWrap(false)

				row.altFS = NS:CreateText(row, 10, Theme.TEXT_MUTED, "LEFT")
				row.altFS:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 7, -1)
				row.altFS:SetPoint("RIGHT", row.badgeFS, "LEFT", -6, 0)
				row.altFS:SetWordWrap(false)

				m.rows[i] = row
			end

			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", m.scrollWrap.content, "TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", m.scrollWrap.content, "TOPRIGHT", 0, -y)

			local baseAlpha = (i % 2 == 0) and 0.50 or 0.18
			row.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
			row.icon:SetTexture(sug.item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")

			local r, g, b = C_Item.GetItemQualityColor(sug.item.quality or 1)
			local qtyStr = (sug.attachCount and sug.attachCount > 1) and (" |cffffffffx" .. sug.attachCount .. "|r") or ""
			row.itemFS:SetTextColor(r, g, b, 1)
			row.itemFS:SetText((sug.item.name or "Item") .. qtyStr)
			row.altFS:SetText("|cff8892a4->|r " .. NS:ColorizeClass(sug.alt.name, sug.alt.classFile))
			row.badgeFS:SetText(sug.badge or "")

			row:SetScript("OnEnter", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.90)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddDoubleLine(sug.item.name .. ((sug.attachCount > 1) and (" x" .. sug.attachCount) or ""), NS:ColorizeClass(sug.alt.name, sug.alt.classFile))
				if sug.detail then
					GameTooltip:AddLine(sug.detail, 0.88, 0.91, 0.95, true)
				end
				if sug.alt.bagSlots and sug.alt.bagSlots > 0 then
					GameTooltip:AddDoubleLine("Recipient Free Bags:", string.format("%d / %d", sug.alt.bagFree or 0, sug.alt.bagSlots), 0.65, 0.70, 0.78, 1, 1, 1)
				end
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine("Click to fill \"To:\" & attach stack(s)", 0.0, 0.85, 0.61)
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", function(self)
				self.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], baseAlpha)
				GameTooltip:Hide()
			end)
			row:SetScript("OnClick", function()
				GameTooltip:Hide()
				CloseMailSuggestMenu()
				ApplyMailSuggestion(sug)
			end)

			row:Show()
			y = y + rowH
		end

		local visibleRows = math.min(#list, 9)
		m:SetSize(menuW, 33 + visibleRows * rowH)
		m.scrollWrap:UpdateScroll(y)
	end

	m:ClearAllPoints()
	m:SetPoint("TOPLEFT", mailSuggestBtn, "BOTTOMLEFT", 0, -3)
	m:SetScript("OnUpdate", function(self)
		if not mailSuggestBtn:IsVisible() then
			CloseMailSuggestMenu()
			return
		end
		if IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton") then
			if not self:IsMouseOver() and not mailSuggestBtn:IsMouseOver() then
				CloseMailSuggestMenu()
			end
		end
	end)
	m:Show()
end

function NS:UpdateMailPickerVisibility()
	if not mailPickerBtn then
		if AltTabDB and AltTabDB.settings and AltTabDB.settings.showMailPicker ~= false then
			NS:TryAttachMailPicker()
		end
		return
	end
	local show = not (AltTabDB and AltTabDB.settings and AltTabDB.settings.showMailPicker == false)
	mailPickerBtn:SetShown(show)
	if mailSuggestBtn then
		mailSuggestBtn:SetShown(show)
		if show then UpdateMailSuggestButtonLabel() end
	end
	if not show then
		CloseMailPickerMenu()
		CloseMailSuggestMenu()
	end
end

function NS:TryAttachMailPicker()
	if mailPickerBtn then
		NS:UpdateMailPickerVisibility()
		return
	end
	local sendFrame = _G.SendMailFrame
	local nameBox = _G.SendMailNameEditBox
	if not sendFrame or not nameBox then return end

	-- Child of SendMailFrame with zero OnShow/OnHide scripts so Blizzard's secure mail flow is untouched
	local btn = CreateFrame("Button", nil, sendFrame)
	btn:SetSize(44, 18)
	btn:SetPoint("RIGHT", nameBox, "RIGHT", -3, 0)
	btn:SetFrameLevel((nameBox:GetFrameLevel() or 5) + 4)
	btn.bg = NS:ApplySolidBG(btn, Theme.BG_CARD)
	btn.border = NS:ApplyBorder(btn, Theme.BORDER)
	btn.label = NS:CreateText(btn, 10, Theme.ACCENT, "CENTER")
	btn.label:SetPoint("CENTER", 0, 0)
	btn.label:SetText("Alts v")

	btn:SetScript("OnEnter", function(self)
		self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.95)
		self.border:SetColor(Theme.BORDER_FOCUS)
	end)
	btn:SetScript("OnLeave", function(self)
		self.bg:SetVertexColor(Theme.BG_CARD[1], Theme.BG_CARD[2], Theme.BG_CARD[3], Theme.BG_CARD[4])
		self.border:SetColor(Theme.BORDER)
	end)
	btn:SetScript("OnClick", function()
		OpenMailPickerMenu()
	end)

	mailPickerBtn = btn

	-- Smart "Suggest" button placed right next to the recipient box / Alts v button
	local sBtn = CreateFrame("Button", nil, sendFrame)
	sBtn:SetSize(64, 18)
	sBtn:SetPoint("LEFT", nameBox, "RIGHT", 6, 0)
	sBtn:SetFrameLevel((nameBox:GetFrameLevel() or 5) + 4)
	sBtn.bg = NS:ApplySolidBG(sBtn, Theme.BG_CARD)
	sBtn.border = NS:ApplyBorder(sBtn, Theme.BORDER)
	sBtn.label = NS:CreateText(sBtn, 10, Theme.ACCENT, "CENTER")
	sBtn.label:SetPoint("CENTER", 0, 0)
	sBtn.label:SetText("Suggest")

	sBtn:SetScript("OnEnter", function(self)
		self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], 0.95)
		self.border:SetColor(Theme.BORDER_FOCUS)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("AltTab Suggested Sends", 1, 0.82, 0)
		GameTooltip:AddLine("Scans your bags for BoE recipes an alt can learn now or Orange/Yellow skill-up mats. Click any suggestion to auto-fill \"To:\" and attach it.", 0.85, 0.88, 0.92, true)
		GameTooltip:Show()
	end)
	sBtn:SetScript("OnLeave", function(self)
		self.bg:SetVertexColor(Theme.BG_CARD[1], Theme.BG_CARD[2], Theme.BG_CARD[3], Theme.BG_CARD[4])
		self.border:SetColor(Theme.BORDER)
		GameTooltip:Hide()
	end)
	sBtn:SetScript("OnClick", function()
		OpenMailSuggestMenu()
	end)

	mailSuggestBtn = sBtn
	NS:UpdateMailPickerVisibility()
end

NS:RegisterEvent("MAIL_SHOW", function()
	NS:TryAttachMailPicker()
	C_Timer.After(0.2, UpdateMailSuggestButtonLabel)
end)

NS:RegisterEvent("SEND_MAIL_ITEM_CHANGED", function()
	if mailSuggestBtn and mailSuggestBtn:IsShown() then
		UpdateMailSuggestButtonLabel()
	end
end)

NS:RegisterEvent("MAIL_SEND_SUCCESS", function()
	if mailSuggestBtn and mailSuggestBtn:IsShown() then
		C_Timer.After(0.25, UpdateMailSuggestButtonLabel)
	end
end)

NS:RegisterEvent("BAG_UPDATE_DELAYED", function()
	if mailSuggestBtn and mailSuggestBtn:IsShown() then
		UpdateMailSuggestButtonLabel()
	end
end)

NS:RegisterEvent("MAIL_CLOSED", function()
	CloseMailPickerMenu()
	CloseMailSuggestMenu()
end)
