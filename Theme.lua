local _, NS = ...

-- Dual Theme Palettes: Modern Dark (Ellesmere-inspired) & Blizzard Default (WoW Forever UI)
NS.Themes = {
	modern = {
		BG_MAIN       = { 0.067, 0.075, 0.094, 0.97 }, -- deep obsidian charcoal
		BG_SIDEBAR    = { 0.051, 0.059, 0.075, 0.99 }, -- darker left navigation rail
		BG_HEADER     = { 0.082, 0.094, 0.118, 0.98 }, -- subtle elevated top band
		BG_CARD       = { 0.098, 0.110, 0.137, 0.95 }, -- card / table container
		BG_ROW_ALT    = { 0.082, 0.094, 0.118, 0.70 }, -- alternating table row
		BG_ROW_HOVER  = { 0.137, 0.165, 0.208, 0.85 }, -- hover highlight
		BG_INPUT      = { 0.043, 0.051, 0.067, 0.98 }, -- search / input fill

		BORDER        = { 0.173, 0.196, 0.243, 0.90 }, -- crisp 1px structural border
		BORDER_SUBTLE = { 0.125, 0.145, 0.184, 0.70 }, -- soft divider
		BORDER_FOCUS  = { 0.000, 0.851, 0.608, 0.95 }, -- emerald accent border

		ACCENT        = { 0.000, 0.851, 0.608, 1.00 }, -- Ellesmere-style emerald/mint
		ACCENT_SOFT   = { 0.000, 0.851, 0.608, 0.16 }, -- subtle active pill fill
		ACCENT_HEX    = "00d99b",

		TEXT_PRIMARY  = { 0.941, 0.953, 0.973, 1.00 },
		TEXT_MUTED    = { 0.600, 0.647, 0.725, 1.00 },
		TEXT_DIM      = { 0.420, 0.463, 0.533, 1.00 },

		GOLD          = { 1.000, 0.843, 0.250, 1.00 },
		ALLIANCE      = { 0.290, 0.565, 0.949, 1.00 },
		HORDE         = { 0.898, 0.278, 0.278, 1.00 },
		SUCCESS       = { 0.200, 0.839, 0.541, 1.00 },
		WARNING       = { 0.961, 0.733, 0.255, 1.00 },
		DANGER        = { 0.922, 0.310, 0.310, 1.00 },

		FONT          = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
	},
	blizzard = {
		BG_MAIN       = { 0.095, 0.085, 0.075, 0.95 }, -- warm WoW dark stone
		BG_SIDEBAR    = { 0.075, 0.065, 0.055, 0.96 }, -- deep recessed stone rail
		BG_HEADER     = { 0.130, 0.112, 0.092, 0.96 }, -- warm bronze-tinted header
		BG_CARD       = { 0.080, 0.072, 0.062, 0.92 }, -- recessed inset panel
		BG_ROW_ALT    = { 0.135, 0.118, 0.098, 0.65 }, -- subtle warm zebra stripe
		BG_ROW_HOVER  = { 0.280, 0.215, 0.110, 0.65 }, -- warm gold hover glow
		BG_INPUT      = { 0.045, 0.040, 0.035, 0.98 }, -- dark sunken input box

		BORDER        = { 0.480, 0.390, 0.230, 0.90 }, -- Blizzard metallic bronze-gold
		BORDER_SUBTLE = { 0.300, 0.245, 0.155, 0.75 }, -- muted bronze divider
		BORDER_FOCUS  = { 1.000, 0.820, 0.000, 0.98 }, -- WoW bright gold focus

		ACCENT        = { 1.000, 0.820, 0.000, 1.00 }, -- WoW Classic gold
		ACCENT_SOFT   = { 0.460, 0.090, 0.070, 0.68 }, -- Blizzard crimson button fill
		ACCENT_HEX    = "ffd100",

		TEXT_PRIMARY  = { 1.000, 0.960, 0.860, 1.00 }, -- warm parchment white
		TEXT_MUTED    = { 0.780, 0.720, 0.580, 1.00 }, -- soft gold-tinted muted text
		TEXT_DIM      = { 0.550, 0.500, 0.410, 1.00 }, -- dim warm stone text

		GOLD          = { 1.000, 0.820, 0.000, 1.00 },
		ALLIANCE      = { 0.290, 0.565, 0.949, 1.00 },
		HORDE         = { 0.898, 0.278, 0.278, 1.00 },
		SUCCESS       = { 0.200, 0.839, 0.541, 1.00 },
		WARNING       = { 0.961, 0.733, 0.255, 1.00 },
		DANGER        = { 0.922, 0.310, 0.310, 1.00 },

		FONT          = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
	},
}

local Theme = {}
NS.Theme = Theme
NS.ActiveThemeKey = "blizzard"

function NS:ApplyTheme(key)
	local src = NS.Themes[key] or NS.Themes.blizzard
	NS.ActiveThemeKey = NS.Themes[key] and key or "blizzard"
	for k, v in pairs(src) do
		Theme[k] = v
	end
end

function NS:IsBlizzardTheme()
	return NS.ActiveThemeKey == "blizzard"
end

-- Initialize default palette immediately at load time
NS:ApplyTheme("blizzard")

local WHITE_TEX = "Interface\\Buttons\\WHITE8x8"

function NS:ApplySolidBG(frame, color, layer, sublevel)
	local tex = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
	tex:SetAllPoints(frame)
	tex:SetTexture(WHITE_TEX)
	tex:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
	return tex
end

function NS:ApplyBorder(frame, color, thickness)
	color = color or Theme.BORDER
	thickness = thickness or 1
	local borders = {}

	local top = frame:CreateTexture(nil, "BORDER")
	top:SetTexture(WHITE_TEX)
	top:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
	top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	top:SetHeight(thickness)
	borders.top = top

	local bottom = frame:CreateTexture(nil, "BORDER")
	bottom:SetTexture(WHITE_TEX)
	bottom:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
	bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	bottom:SetHeight(thickness)
	borders.bottom = bottom

	local left = frame:CreateTexture(nil, "BORDER")
	left:SetTexture(WHITE_TEX)
	left:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
	left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	left:SetWidth(thickness)
	borders.left = left

	local right = frame:CreateTexture(nil, "BORDER")
	right:SetTexture(WHITE_TEX)
	right:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
	right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	right:SetWidth(thickness)
	borders.right = right

	function borders:SetColor(c)
		for _, edge in pairs({ top, bottom, left, right }) do
			edge:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
		end
	end

	return borders
end

function NS:CreateText(parent, size, color, justifyH)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(Theme.FONT, size or 12, "")
	local c = color or Theme.TEXT_PRIMARY
	fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
	if justifyH then fs:SetJustifyH(justifyH) end
	fs:SetWordWrap(false)
	return fs
end

function NS:CreatePillButton(parent, text, width, height, onClick)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetSize(width or 90, height or 26)
	btn.bg = NS:ApplySolidBG(btn, Theme.BG_CARD)
	btn.border = NS:ApplyBorder(btn, Theme.BORDER)
	btn.label = NS:CreateText(btn, 11, Theme.TEXT_MUTED, "CENTER")
	btn.label:SetPoint("CENTER")
	btn.label:SetText(text or "")

	btn.SetActive = function(self, active)
		self.isActive = active
		if active then
			self.bg:SetVertexColor(Theme.ACCENT_SOFT[1], Theme.ACCENT_SOFT[2], Theme.ACCENT_SOFT[3], Theme.ACCENT_SOFT[4])
			self.border:SetColor(Theme.ACCENT)
			self.label:SetTextColor(Theme.TEXT_PRIMARY[1], Theme.TEXT_PRIMARY[2], Theme.TEXT_PRIMARY[3], 1)
		else
			self.bg:SetVertexColor(Theme.BG_CARD[1], Theme.BG_CARD[2], Theme.BG_CARD[3], Theme.BG_CARD[4])
			self.border:SetColor(Theme.BORDER)
			self.label:SetTextColor(Theme.TEXT_MUTED[1], Theme.TEXT_MUTED[2], Theme.TEXT_MUTED[3], 1)
		end
	end

	btn:SetScript("OnEnter", function(self)
		if not self.isActive then
			self.bg:SetVertexColor(Theme.BG_ROW_HOVER[1], Theme.BG_ROW_HOVER[2], Theme.BG_ROW_HOVER[3], Theme.BG_ROW_HOVER[4])
			self.label:SetTextColor(Theme.TEXT_PRIMARY[1], Theme.TEXT_PRIMARY[2], Theme.TEXT_PRIMARY[3], 1)
		end
	end)
	btn:SetScript("OnLeave", function(self)
		self:SetActive(self.isActive)
	end)
	if onClick then
		btn:SetScript("OnClick", onClick)
	end
	return btn
end

function NS:CreateScrollContainer(parent, enableHorizontal)
	local container = CreateFrame("Frame", nil, parent)
	local scroll = CreateFrame("ScrollFrame", nil, container)
	scroll:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
	scroll:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -10, enableHorizontal and 10 or 0)
	scroll:EnableMouseWheel(true)

	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)

	local minContentW = 1

	-- Vertical scrollbar track + draggable thumb
	local vTrack = CreateFrame("Frame", nil, container)
	vTrack:SetPoint("TOPRIGHT", container, "TOPRIGHT", -1, -2)
	vTrack:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -1, enableHorizontal and 12 or 2)
	vTrack:SetWidth(6)
	NS:ApplySolidBG(vTrack, { 0.04, 0.05, 0.06, 0.85 })

	local vThumb = CreateFrame("Button", nil, vTrack)
	vThumb:SetWidth(6)
	vThumb:SetHeight(40)
	vThumb:SetPoint("TOP", vTrack, "TOP", 0, 0)
	vThumb.tex = NS:ApplySolidBG(vThumb, { 0.28, 0.33, 0.41, 0.95 })

	-- Horizontal scrollbar track + draggable thumb (when enabled)
	local hTrack, hThumb
	if enableHorizontal then
		hTrack = CreateFrame("Frame", nil, container)
		hTrack:SetPoint("BOTTOMLEFT", container, "BOTTOMLEFT", 2, 1)
		hTrack:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -12, 1)
		hTrack:SetHeight(6)
		NS:ApplySolidBG(hTrack, { 0.04, 0.05, 0.06, 0.85 })

		hThumb = CreateFrame("Button", nil, hTrack)
		hThumb:SetHeight(6)
		hThumb:SetWidth(40)
		hThumb:SetPoint("LEFT", hTrack, "LEFT", 0, 0)
		hThumb.tex = NS:ApplySolidBG(hThumb, { 0.28, 0.33, 0.41, 0.95 })
	end

	local function UpdateThumbs()
		local scrollW = math.max(1, scroll:GetWidth())
		local scrollH = math.max(1, scroll:GetHeight())

		-- Vertical thumb
		local maxV = math.max(0, content:GetHeight() - scrollH)
		local curV = math.max(0, math.min(maxV, scroll:GetVerticalScroll()))
		scroll:SetVerticalScroll(curV)
		if maxV <= 1 then
			vTrack:Hide()
		else
			vTrack:Show()
			local trackH = math.max(1, vTrack:GetHeight())
			local thumbH = math.max(24, math.floor(trackH * (scrollH / math.max(1, content:GetHeight()))))
			vThumb:SetHeight(thumbH)
			local offset = math.floor((trackH - thumbH) * (curV / maxV))
			vThumb:ClearAllPoints()
			vThumb:SetPoint("TOP", vTrack, "TOP", 0, -offset)
		end

		-- Horizontal thumb
		if enableHorizontal and hTrack and hThumb then
			local maxH = math.max(0, content:GetWidth() - scrollW)
			local curH = math.max(0, math.min(maxH, scroll:GetHorizontalScroll()))
			scroll:SetHorizontalScroll(curH)
			if container.onHorizontalScroll then
				container.onHorizontalScroll(curH)
			end
			if maxH <= 1 then
				hTrack:Hide()
			else
				hTrack:Show()
				local trackW = math.max(1, hTrack:GetWidth())
				local thumbW = math.max(28, math.floor(trackW * (scrollW / math.max(1, content:GetWidth()))))
				hThumb:SetWidth(thumbW)
				local offset = math.floor((trackW - thumbW) * (curH / maxH))
				hThumb:ClearAllPoints()
				hThumb:SetPoint("LEFT", hTrack, "LEFT", offset, 0)
			end
		end
	end

	-- Vertical thumb drag
	vThumb:SetScript("OnMouseDown", function(self)
		local _, startY = GetCursorPosition()
		local scale = self:GetEffectiveScale()
		local startScroll = scroll:GetVerticalScroll()
		self:SetScript("OnUpdate", function()
			local _, curY = GetCursorPosition()
			local dy = (startY - curY) / scale
			local trackH = math.max(1, vTrack:GetHeight() - vThumb:GetHeight())
			local maxV = math.max(0, content:GetHeight() - scroll:GetHeight())
			scroll:SetVerticalScroll(math.max(0, math.min(maxV, startScroll + (dy / trackH) * maxV)))
			UpdateThumbs()
		end)
	end)
	vThumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)

	-- Horizontal thumb drag
	if enableHorizontal and hThumb then
		hThumb:SetScript("OnMouseDown", function(self)
			local startX = GetCursorPosition()
			local scale = self:GetEffectiveScale()
			local startScroll = scroll:GetHorizontalScroll()
			self:SetScript("OnUpdate", function()
				local curX = GetCursorPosition()
				local dx = (curX - startX) / scale
				local trackW = math.max(1, hTrack:GetWidth() - hThumb:GetWidth())
				local maxH = math.max(0, content:GetWidth() - scroll:GetWidth())
				scroll:SetHorizontalScroll(math.max(0, math.min(maxH, startScroll + (dx / trackW) * maxH)))
				UpdateThumbs()
			end)
		end)
		hThumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
	end

	scroll:SetScript("OnMouseWheel", function(self, delta)
		if enableHorizontal and IsShiftKeyDown() then
			local maxH = math.max(0, content:GetWidth() - self:GetWidth())
			local curH = self:GetHorizontalScroll()
			self:SetHorizontalScroll(math.max(0, math.min(maxH, curH - delta * 48)))
		else
			local maxV = math.max(0, content:GetHeight() - self:GetHeight())
			local curV = self:GetVerticalScroll()
			self:SetVerticalScroll(math.max(0, math.min(maxV, curV - delta * 42)))
		end
		UpdateThumbs()
	end)

	scroll:SetScript("OnSizeChanged", function(self, w)
		content:SetWidth(math.max(minContentW, math.max(1, w)))
		UpdateThumbs()
	end)

	container.scroll = scroll
	container.content = content
	container.UpdateScroll = function(_, contentHeight, contentWidth)
		minContentW = contentWidth or 1
		content:SetWidth(math.max(minContentW, math.max(1, scroll:GetWidth())))
		content:SetHeight(math.max(1, contentHeight or 1))
		UpdateThumbs()
	end
	container.ResetScroll = function()
		scroll:SetVerticalScroll(0)
		if enableHorizontal then scroll:SetHorizontalScroll(0) end
		UpdateThumbs()
	end

	return container
end
