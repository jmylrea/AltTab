local _, NS = ...
local Theme = NS.Theme

local Page = {}
local selectedGUID = nil
local currentSubTab = "containers"
local showBags = true
local showBank = true
local showKeyring = true
local investedOnly = true
local showUntrained = true

-- Classic / WoW Forever trainable weapon skills per class
local CLASS_WEAPONS = {
	WARRIOR = { "Axes", "Two-Handed Axes", "Bows", "Crossbows", "Daggers", "Fist Weapons", "Guns", "Maces", "Two-Handed Maces", "Polearms", "Staves", "Swords", "Two-Handed Swords", "Thrown" },
	PALADIN = { "Axes", "Two-Handed Axes", "Maces", "Two-Handed Maces", "Polearms", "Swords", "Two-Handed Swords" },
	HUNTER  = { "Axes", "Two-Handed Axes", "Bows", "Crossbows", "Daggers", "Fist Weapons", "Guns", "Polearms", "Staves", "Swords", "Two-Handed Swords", "Thrown" },
	ROGUE   = { "Bows", "Crossbows", "Daggers", "Fist Weapons", "Guns", "Maces", "Swords", "Thrown" },
	PRIEST  = { "Daggers", "Maces", "Staves", "Wands" },
	SHAMAN  = { "Axes", "Two-Handed Axes", "Daggers", "Fist Weapons", "Maces", "Two-Handed Maces", "Staves" },
	MAGE    = { "Daggers", "Staves", "Swords", "Wands" },
	WARLOCK = { "Daggers", "Staves", "Swords", "Wands" },
	DRUID   = { "Daggers", "Fist Weapons", "Maces", "Two-Handed Maces", "Polearms", "Staves" },
}

local WEAPON_TRAINERS = {
	Alliance = {
		["Axes"]              = "Ironforge (Buliwyf)",
		["Two-Handed Axes"]   = "Ironforge (Buliwyf)",
		["Maces"]             = "Ironforge (Buliwyf)",
		["Two-Handed Maces"]  = "Ironforge (Buliwyf)",
		["Guns"]              = "Ironforge (Buliwyf)",
		["Fist Weapons"]      = "Ironforge / Darnassus",
		["Swords"]            = "Stormwind (Woo Ping)",
		["Two-Handed Swords"] = "Stormwind (Woo Ping)",
		["Crossbows"]         = "Stormwind (Woo Ping)",
		["Polearms"]          = "Stormwind (Woo Ping)",
		["Staves"]            = "Stormwind / Darnassus",
		["Daggers"]           = "Stormwind / Darnassus",
		["Bows"]              = "Darnassus (Ilyenia)",
		["Thrown"]            = "Darnassus (Ilyenia)",
		["Wands"]             = "Class Default",
	},
	Horde = {
		["Axes"]              = "Orgrimmar (Hanashi)",
		["Two-Handed Axes"]   = "Orgrimmar (Hanashi)",
		["Bows"]              = "Orgrimmar (Hanashi)",
		["Thrown"]            = "Orgrimmar (Hanashi)",
		["Fist Weapons"]      = "Orgrimmar (Sayoc)",
		["Daggers"]           = "Orgrimmar / Undercity",
		["Maces"]             = "Thunder Bluff (Ansekhwa)",
		["Two-Handed Maces"]  = "Thunder Bluff (Ansekhwa)",
		["Guns"]              = "Thunder Bluff (Ansekhwa)",
		["Staves"]            = "Thunder Bluff (Ansekhwa)",
		["Swords"]            = "Undercity (Archibald)",
		["Two-Handed Swords"] = "Undercity (Archibald)",
		["Crossbows"]         = "Undercity (Archibald)",
		["Polearms"]          = "Undercity (Archibald)",
		["Wands"]             = "Class Default",
	},
}

local function NormalizeWeaponKey(name)
	if type(name) ~= "string" then return "" end
	local l = name:lower():gsub("^one%-handed%s+", "")
	return l
end

local function FormatSkillProgress(rank, maxRank, modifier)
	rank = rank or 0
	maxRank = maxRank or 0
	if maxRank <= 1 then
		return "|cff7a998cLearned|r"
	end
	local pct = (maxRank > 0) and (rank / maxRank) or 0
	local col
	if rank >= maxRank or (maxRank - rank) <= 5 then
		col = "|cff00d99b"
	elseif pct >= 0.70 then
		col = "|cffffd740"
	elseif pct >= 0.40 then
		col = "|cffff9b42"
	else
		col = "|cffeb4f4f"
	end
	local modStr = (modifier and modifier > 0) and string.format(" |cff00d99b+%d|r", modifier) or ""
	return string.format("%s%d|r|cff666d7a/%d|r%s", col, rank, maxRank, modStr)
end

local PROF_TIER_NAMES = {
	[75]  = "Apprentice (75)",
	[150] = "Journeyman (150)",
	[225] = "Expert (225)",
	[300] = "Artisan (300)",
}

local function MatchesCharSlotItem(it, itemID, namePattern)
	if not it then return false end
	if itemID and it.id == itemID then return true end
	if namePattern then
		local lbl = NS:GetCachedItemName(it.id, it.link):lower()
		if lbl ~= "" and lbl:find(namePattern, 1, true) then return true end
	end
	return false
end

local function FindItemWhereOnChar(char, itemID, namePattern)
	if not char or (not itemID and not namePattern) then return nil end
	if char.keyring and char.keyring.slots then
		for _, it in pairs(char.keyring.slots) do
			if MatchesCharSlotItem(it, itemID, namePattern) then return "Keyring" end
		end
	end
	if char.bags then
		for _, bag in pairs(char.bags) do
			if bag.slots then
				for _, it in pairs(bag.slots) do
					if MatchesCharSlotItem(it, itemID, namePattern) then return "Bags" end
				end
			end
		end
	end
	if char.bank then
		for _, bag in pairs(char.bank) do
			if bag.slots then
				for _, it in pairs(bag.slots) do
					if MatchesCharSlotItem(it, itemID, namePattern) then return "Bank" end
				end
			end
		end
	end
	if char.equipment then
		for _, it in pairs(char.equipment) do
			if MatchesCharSlotItem(it, itemID, namePattern) then return "Equipped" end
		end
	end
	return nil
end

local function GetMilestoneTierHex(rank)
	rank = tonumber(rank) or 0
	if rank >= 300 then return "|cff00d99b"
	elseif rank >= 225 then return "|cffffd740"
	elseif rank >= 150 then return "|cffff9b42"
	elseif rank >= 75 then return "|cffeb4f4f"
	else return "|cff99a5b8" end
end

local function BuildProfMilestoneRow(prof, slotLabel)
	if not prof or not prof.name then
		return {
			icon = "Interface\\Icons\\INV_Misc_Book_09",
			name = slotLabel,
			sub  = "No primary profession learned yet",
			done = false,
			status = "|cff666d7aNot Chosen|r",
		}
	end
	local rank = prof.rank or 0
	local maxRank = prof.maxRank or 75
	local tierLabel = PROF_TIER_NAMES[maxRank] or (tostring(maxRank) .. " cap")
	local isMaxed = (rank >= 300)
	local needsTrainer = (maxRank < 300) and ((maxRank - rank) <= 15)
	local col = GetMilestoneTierHex(rank)
	local status
	if isMaxed then
		status = string.format("%sMaxed (300/300)|r", col)
	elseif needsTrainer then
		status = string.format("%sTrain Next Tier! (%d/%d)|r", col, rank, maxRank)
	else
		status = string.format("%s%s (%d/%d)|r", col, tierLabel, rank, maxRank)
	end
	return {
		icon = prof.icon or "Interface\\Icons\\INV_Misc_Book_09",
		name = prof.name,
		sub  = "Reach 300 skill",
		done = isMaxed,
		status = status,
	}
end

local function EvaluateMilestones(char)
	local mQuests = (char.milestones and char.milestones.quests) or {}
	local mSpells = (char.milestones and char.milestones.spells) or {}
	local scanned = char.milestones and char.milestones.scannedAt ~= nil
	local lvl = char.level or 1

	-- 1. Riding & Mounts
	local ridingRank = 0
	local hasRacialRiding = false
	if char.skills then
		for _, sk in ipairs(char.skills) do
			local lower = (sk.name or ""):lower()
			if lower == "riding" then
				ridingRank = math.max(ridingRank, sk.rank or 0)
			elseif lower:find("riding") or lower:find("piloting") or lower:find("horsemanship") then
				if (sk.rank or 0) > 0 then hasRacialRiding = true end
			end
		end
	end
	local has60 = (ridingRank >= 75) or hasRacialRiding or mSpells[33388] or mSpells[5784] or mSpells[13819] or mSpells[33391] or mSpells[23161] or mSpells[23214]
	local has100 = (ridingRank >= 150) or mSpells[33391] or mSpells[23161] or mSpells[23214]

	local ridingRows = {
		{
			icon = "Interface\\Icons\\Spell_Nature_Swiftness",
			name = "Apprentice Riding (60% Ground)",
			sub  = "Unlocks standard ground mounts at Level 40",
			done = has60 and true or false,
			status = has60 and "|cff00d99bTrained|r"
				or ((lvl >= 40) and "|cffffd740Available (Lvl 40+)|r" or string.format("|cff666d7aRequires Lvl 40 (Lvl %d)|r", lvl)),
		},
		{
			icon = "Interface\\Icons\\Ability_Mount_RidingHorse",
			name = "Journeyman Riding (100% Epic Ground)",
			sub  = "Unlocks epic 100% speed ground mounts at Level 60",
			done = has100 and true or false,
			status = has100 and "|cff00d99bTrained|r"
				or ((lvl >= 60) and "|cffffd740Available (Lvl 60)|r" or string.format("|cff666d7aRequires Lvl 60 (Lvl %d)|r", lvl)),
		},
	}

	-- 2. Inventory & Profession Tier Unlocks
	local equippedBags = 0
	for bagID = 1, 4 do
		if char.bags and char.bags[bagID] and (char.bags[bagID].size or 0) > 0 then
			equippedBags = equippedBags + 1
		end
	end
	local reagentSize = (char.bags and char.bags[5] and char.bags[5].size) or 0
	local hasReagentBag = reagentSize > 0

	local unlockedBankBags = 0
	if char.bankVisited and char.bank then
		for bagID = 7, 12 do
			if char.bank[bagID] and (char.bank[bagID].size or 0) > 0 then
				unlockedBankBags = unlockedBankBags + 1
			end
		end
	end

	local unlockRows = {
		{
			icon = "Interface\\Icons\\INV_Misc_Bag_08",
			name = "Character Bag Slots",
			sub  = "Equip bags in all 4 inventory bag slots",
			done = (equippedBags >= 4),
			status = (equippedBags >= 4) and "|cff00d99b4 / 4 Equipped|r" or string.format("|cffffb347%d / 4 Equipped|r", equippedBags),
		},
		{
			icon = "Interface\\Icons\\INV_Misc_Bag_HerbPouch",
			name = "Reagent Bag Slot",
			sub  = "Equip a reagent bag in the dedicated reagent slot",
			done = hasReagentBag,
			status = hasReagentBag and string.format("|cff00d99bEquipped (%d slots)|r", reagentSize) or "|cff666d7aEmpty|r",
		},
		{
			icon = "Interface\\Icons\\INV_Misc_EngGizmos_17",
			name = "Bank Bag Slots",
			sub  = "Purchase and equip all 6 extra bank bag slots",
			done = char.bankVisited and (unlockedBankBags >= 6) or false,
			status = (not char.bankVisited) and "|cff666d7aVisit banker to scan|r"
				or ((unlockedBankBags >= 6) and "|cff00d99b6 / 6 Unlocked|r" or string.format("|cffffb347%d / 6 Unlocked|r", unlockedBankBags)),
		},
		BuildProfMilestoneRow(char.professions and char.professions.prof1, "Primary Profession 1"),
		BuildProfMilestoneRow(char.professions and char.professions.prof2, "Primary Profession 2"),
	}

	-- 3. Raid Attunements (confirmed on WoW Forever)
	local onyAmuletLoc = FindItemWhereOnChar(char, 16309)
	local onyDone = (onyAmuletLoc ~= nil) or mQuests[6502] or mQuests[6602]
	local onyProgress = nil
	if not onyDone then
		if char.faction == "Horde" then
			local step = (mQuests[6566] and 3) or (mQuests[4941] and 2) or (mQuests[4903] and 1) or 0
			if step > 0 then onyProgress = string.format("|cffffb347In Progress (%d/4)|r", step) end
		else
			local step = (mQuests[6403] and 2) or (mQuests[4182] and 1) or 0
			if step > 0 then onyProgress = string.format("|cffffb347In Progress (%d/3)|r", step) end
		end
	end

	local broochLoc = FindItemWhereOnChar(char, nil, "brooch of the wardens")
	local raidRows = {
		{
			icon = "Interface\\Icons\\INV_Jewelry_Talisman_11",
			name = "Onyxia's Lair",
			sub  = "Drakefire Amulet (" .. ((char.faction == "Horde") and "Rexxar Chain" or "Marshal Windsor Chain") .. ")",
			done = onyDone and true or false,
			status = onyDone and (onyAmuletLoc and ("|cff00d99bAttuned (" .. onyAmuletLoc .. ")|r") or "|cff00d99bAttuned|r")
				or onyProgress
				or (scanned and "|cff8892a4Not Attuned|r" or "|cff666d7aLog in to scan|r"),
		},
		{
			icon = "Interface\\Icons\\INV_Jewelry_Necklace_11",
			name = "Brooch of the Wardens",
			sub  = "Barrow Deeps (Vord'anaar Prison)",
			done = broochLoc ~= nil,
			status = broochLoc and ("|cff00d99bCollected (" .. broochLoc .. ")|r") or "|cff666d7aMissing|r",
		},
	}

	-- 4. Dungeon Keys & Access Items (ordered by dungeon level)
	local keyDefs = {
		{ id = 6893,  q = {},             icon = "Interface\\Icons\\INV_Misc_Key_06",     name = "Workshop Key",         sub = "Gnomeregan (Back Entrance)" },
		{ id = nil,   q = {}, nameMatch = "dalaran sewer key", icon = "Interface\\Icons\\INV_Misc_Key_04", name = "Dalaran Sewer Key", sub = "City of Dalaran (Sewer Grate Entrance)" },
		{ id = 7146,  q = {},             icon = "Interface\\Icons\\INV_Misc_Key_01",     name = "The Scarlet Key",      sub = "Scarlet Monastery (Armory & Cathedral) & Stratholme Live" },
		{ id = nil,   q = { 94981, 94974 }, nameMatch = "krol'dok compound key", icon = "Interface\\Icons\\INV_Misc_Key_07", name = "Krol'dok Compound Key", sub = "Krol'dok Stronghold (Shortcut Gates)" },
		{ id = 9240,  q = {}, partialID = 9241, icon = "Interface\\Icons\\INV_Hammer_19", name = "Mallet of Zul'Farrak", sub = "Zul'Farrak (Summons Gahz'rilla)" },
		{ id = 17191, q = { 7046 },       icon = "Interface\\Icons\\INV_Staff_16",        name = "Scepter of Celebras",  sub = "Maraudon (Inner Falls Portal)" },
		{ id = 5396,  q = { 3201 }, faction = "Alliance", nameMatch = "key to searing gorge", icon = "Interface\\Icons\\INV_Misc_Key_14", name = "Key to Searing Gorge", sub = "Loch Modan to Searing Gorge (Mountain Pass Gate)" },
		{ id = 11000, q = { 3802 },       icon = "Interface\\Icons\\INV_Misc_Key_08",     name = "Shadowforge Key",      sub = "Blackrock Depths (Gates & Shadowforge Lock)" },
		{ id = 11140, q = {},             icon = "Interface\\Icons\\INV_Misc_Key_03",     name = "Prison Cell Key",      sub = "Blackrock Depths (Detention Block)" },
		{ id = 18249, q = {},             icon = "Interface\\Icons\\INV_Misc_Key_10",     name = "Crescent Key",         sub = "Dire Maul (West & North Wings)" },
		{ id = 12382, q = {},             icon = "Interface\\Icons\\INV_Misc_Key_13",     name = "Key to the City",      sub = "Stratholme (Service Entrance)" },
		{ id = 13704, q = { 5505, 5511 }, icon = "Interface\\Icons\\INV_Misc_Key_11",     name = "Skeleton Key",         sub = "Scholomance (Main Entrance)" },
		{ id = 12344, q = { 4743 },       icon = "Interface\\Icons\\INV_Jewelry_Ring_01", name = "Seal of Ascension",    sub = "Upper Blackrock Spire (Door Seal)" },
	}
	local keyRows = {}
	for _, kd in ipairs(keyDefs) do
		if not kd.faction or kd.faction == char.faction then
			local loc = FindItemWhereOnChar(char, kd.id, kd.nameMatch)
			local qDone = false
			for _, qID in ipairs(kd.q) do
				if mQuests[qID] then qDone = true; break end
			end
			local partialLoc = (not loc and not qDone and kd.partialID) and FindItemWhereOnChar(char, kd.partialID) or nil
			local done = (loc ~= nil) or qDone
			local status
			if loc then
				status = "|cff00d99bCollected (" .. loc .. ")|r"
			elseif qDone then
				status = "|cff00d99bQuest Completed|r"
			elseif partialLoc then
				status = "|cffffb347Sacred Mallet (" .. partialLoc .. ")|r"
			else
				status = "|cff666d7aMissing|r"
			end
			table.insert(keyRows, {
				icon = kd.icon,
				name = kd.name,
				sub  = kd.sub,
				done = done,
				status = status,
			})
		end
	end

	return {
		{ title = "Riding & Mounts",                rows = ridingRows },
		{ title = "Inventory & Profession Unlocks", rows = unlockRows },
		{ title = "Dungeon Keys & Access",          rows = keyRows },
		{ title = "Raid Attunements",               rows = raidRows },
	}
end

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
		NS:HandleItemClick(self.itemLink, self.itemID)
	end)

	return btn
end

function Page:Create(parent)
	local f = CreateFrame("Frame", nil, parent)

	-- Scrollable Character Selector Strip (with < / > buttons + mouse wheel when overflowing)
	local charBar = CreateFrame("Frame", nil, f)
	charBar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	charBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	charBar:SetHeight(40)

	local leftBtn = NS:CreatePillButton(charBar, "<", 22, 36)
	leftBtn:SetPoint("LEFT", charBar, "LEFT", 0, 0)
	leftBtn:Hide()

	local rightBtn = NS:CreatePillButton(charBar, ">", 22, 36)
	rightBtn:SetPoint("RIGHT", charBar, "RIGHT", 0, 0)
	rightBtn:Hide()

	local charScroll = CreateFrame("ScrollFrame", nil, charBar)
	charScroll:SetPoint("TOPLEFT", charBar, "TOPLEFT", 0, 0)
	charScroll:SetPoint("BOTTOMRIGHT", charBar, "BOTTOMRIGHT", 0, 0)
	charScroll:EnableMouseWheel(true)

	local charStrip = CreateFrame("Frame", nil, charScroll)
	charStrip:SetSize(1, 40)
	charScroll:SetScrollChild(charStrip)

	local function ScrollCharsBy(delta)
		local viewW = math.max(1, charScroll:GetWidth())
		local maxScroll = math.max(0, charStrip:GetWidth() - viewW)
		local cur = charScroll:GetHorizontalScroll() or 0
		local nxt = math.max(0, math.min(maxScroll, cur + delta))
		charScroll:SetHorizontalScroll(nxt)
	end

	leftBtn:SetScript("OnClick", function() ScrollCharsBy(-140) end)
	rightBtn:SetScript("OnClick", function() ScrollCharsBy(140) end)
	charScroll:SetScript("OnMouseWheel", function(_, delta)
		ScrollCharsBy(-delta * 100)
	end)

	f.charBar = charBar
	f.charScroll = charScroll
	f.charStrip = charStrip
	f.charLeftBtn = leftBtn
	f.charRightBtn = rightBtn
	f.charButtons = {}

	-- Sub-tab & Filter Row
	local subBar = CreateFrame("Frame", nil, f)
	subBar:SetPoint("TOPLEFT", charBar, "BOTTOMLEFT", 0, -8)
	subBar:SetPoint("TOPRIGHT", charBar, "BOTTOMRIGHT", 0, -8)
	subBar:SetHeight(28)
	f.subBar = subBar

	f.subButtons = {}
	local subTabs = {
		{ id = "containers", label = "Bags & Bank",    w = 80 },
		{ id = "skills",     label = "Weapons",        w = 64 },
		{ id = "talents",    label = "Talents",        w = 58 },
		{ id = "legacy",     label = "Legacy Talents", w = 92 },
		{ id = "milestones", label = "Milestones",     w = 72 },
		{ id = "quests",     label = "Quests",         w = 54 },
		{ id = "mails",      label = "Mailbox",        w = 58 },
		{ id = "auctions",   label = "Auctions",       w = 60 },
	}
	local sx = 0
	for _, st in ipairs(subTabs) do
		local btn = NS:CreatePillButton(subBar, st.label, st.w, 26, function()
			currentSubTab = st.id
			Page:Refresh()
		end)
		btn:SetPoint("TOPLEFT", subBar, "TOPLEFT", sx, 0)
		f.subButtons[st.id] = btn
		sx = sx + st.w + 3
	end

	f.bagsToggle = NS:CreatePillButton(subBar, "Bags", 56, 26, function()
		showBags = not showBags
		Page:Refresh()
	end)
	f.bagsToggle:SetPoint("TOPRIGHT", subBar, "TOPRIGHT", -136, 0)

	f.bankToggle = NS:CreatePillButton(subBar, "Bank", 56, 26, function()
		showBank = not showBank
		Page:Refresh()
	end)
	f.bankToggle:SetPoint("TOPRIGHT", subBar, "TOPRIGHT", -74, 0)

	f.keyringToggle = NS:CreatePillButton(subBar, "Keyring", 68, 26, function()
		showKeyring = not showKeyring
		Page:Refresh()
	end)
	f.keyringToggle:SetPoint("TOPRIGHT", subBar, "TOPRIGHT", 0, 0)

	f.investedToggle = NS:CreatePillButton(subBar, "Invested Only", 104, 26, function()
		investedOnly = not investedOnly
		Page:Refresh()
	end)
	f.investedToggle:SetPoint("TOPRIGHT", subBar, "TOPRIGHT", 0, 0)

	f.untrainedToggle = NS:CreatePillButton(subBar, "Show Untrained", 114, 26, function()
		showUntrained = not showUntrained
		Page:Refresh()
	end)
	f.untrainedToggle:SetPoint("TOPRIGHT", subBar, "TOPRIGHT", 0, 0)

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
	local fs = f.headerPool[idx]
	fs:SetTextColor(Theme.ACCENT[1], Theme.ACCENT[2], Theme.ACCENT[3], Theme.ACCENT[4] or 1)
	return fs
end

local function GetSlotBtn(f, idx)
	if not f.slotPool[idx] then
		f.slotPool[idx] = CreateItemSlotButton(f.scrollWrap.content)
	end
	return f.slotPool[idx]
end

local function GetListRow(f, idx)
	if not f.rowPool[idx] then
		local r = CreateFrame("Button", nil, f.scrollWrap.content)
		r:SetHeight(26)
		r.bg = NS:ApplySolidBG(r, Theme.BG_ROW_ALT)
		r.left = NS:CreateText(r, 11, Theme.TEXT_PRIMARY, "LEFT")
		r.left:SetPoint("LEFT", 10, 0)
		r.right = NS:CreateText(r, 11, Theme.TEXT_MUTED, "RIGHT")
		r.right:SetPoint("RIGHT", -10, 0)
		f.rowPool[idx] = r
	end
	local row = f.rowPool[idx]
	row:SetScript("OnEnter", nil)
	row:SetScript("OnLeave", nil)
	row:SetScript("OnClick", nil)
	return row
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
	local selectedChar = selectedGUID and AltTabDB and AltTabDB.characters and AltTabDB.characters[selectedGUID]
	if not selectedChar or not NS:MatchesActiveScope(selectedChar) then
		local curGUID = NS:GetCurrentGUID()
		local curChar = curGUID and AltTabDB and AltTabDB.characters and AltTabDB.characters[curGUID]
		if curChar and NS:MatchesActiveScope(curChar) then
			selectedGUID = curGUID
		elseif chars[1] then
			selectedGUID = chars[1].guid
		end
	end

	-- Character Strip (2-line pills + horizontal scroll when overflowing)
	for _, b in ipairs(f.charButtons) do b:Hide() end
	local cx = 0
	local selectedLeft, selectedRight
	for i, c in ipairs(chars) do
		local btn = f.charButtons[i]
		if not btn then
			btn = NS:CreatePillButton(f.charStrip, "", 96, 36)
			btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			btn.line1 = NS:CreateText(btn, 11, Theme.TEXT_PRIMARY, "CENTER")
			btn.line1:SetPoint("TOP", btn, "TOP", 0, -5)
			btn.line2 = NS:CreateText(btn, 10, Theme.TEXT_PRIMARY, "CENTER")
			btn.line2:SetPoint("BOTTOM", btn, "BOTTOM", 0, 5)
			btn:HookScript("OnEnter", function(self)
				local ch = self.charData
				if not ch then return end
				GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
				GameTooltip:AddDoubleLine(NS:ColorizeClass(ch.name, ch.classFile), string.format("Level %d %s", ch.level or 1, ch.className or ""))
				if ch.zone and ch.zone ~= "" then
					GameTooltip:AddDoubleLine("Location:", ch.zone, 0.65, 0.70, 0.78, 0.90, 0.93, 0.97)
				end
				if ch.bindLocation and ch.bindLocation ~= "" then
					local hRem = (ch.hearthExpiresAt or 0) - time()
					local cdNote = (hRem > 0) and (" |cffffd740(" .. NS:FormatDuration(hRem) .. ")|r") or " |cff00d99b(Ready)|r"
					GameTooltip:AddDoubleLine("Hearthstone:", "|cffffffff" .. ch.bindLocation .. "|r" .. cdNote, 0.65, 0.70, 0.78, 1, 1, 1)
				end
				if ch.durability ~= nil then
					local broken = ch.brokenCount or 0
					local dCol = NS:GetDurabilityColorHex(ch.durability, broken)
					local brokenNote = (broken > 0) and string.format(" |cffeb4f4f(%d broken!)|r", broken) or ""
					GameTooltip:AddDoubleLine("Durability:", string.format("%s%d%%|r%s", dCol, ch.durability, brokenNote), 0.65, 0.70, 0.78, 1, 1, 1)
				end
				if ch.guid ~= NS:GetCurrentGUID() then
					GameTooltip:AddLine(" ")
					GameTooltip:AddLine("Right-click to remove character", 0.60, 0.65, 0.72)
				end
				GameTooltip:Show()
			end)
			btn:HookScript("OnLeave", function() GameTooltip:Hide() end)
			f.charButtons[i] = btn
		end
		btn.charData = c
		btn:ClearAllPoints()
		btn:SetPoint("LEFT", f.charStrip, "LEFT", cx, 0)

		local first, rest = (c.name or "?"):match("^(%S+)%s+(.+)$")
		local pillW
		if rest then
			btn.label:Hide()
			btn.line1:SetText(NS:ColorizeClass(first, c.classFile))
			btn.line2:SetText(NS:ColorizeClass(rest, c.classFile))
			btn.line1:Show()
			btn.line2:Show()
			pillW = math.max(78, math.ceil(math.max(btn.line1:GetStringWidth(), btn.line2:GetStringWidth())) + 20)
		else
			btn.line1:Hide()
			btn.line2:Hide()
			btn.label:SetText(NS:ColorizeClass(c.name or "?", c.classFile))
			btn.label:Show()
			pillW = math.max(78, math.ceil(btn.label:GetStringWidth()) + 20)
		end

		btn:SetWidth(pillW)
		btn:SetActive(c.guid == selectedGUID)
		btn:SetScript("OnClick", function(_, mouseBtn)
			if mouseBtn == "RightButton" then
				NS:PromptDeleteCharacter(c)
			else
				selectedGUID = c.guid
				Page:Refresh()
			end
		end)
		btn:Show()

		if c.guid == selectedGUID then
			selectedLeft = cx
			selectedRight = cx + pillW
		end
		cx = cx + pillW + 6
	end

	local totalStripW = math.max(1, cx - 6)
	f.charStrip:SetWidth(totalStripW)

	local barW = math.max(1, f.charBar:GetWidth())
	local needsScroll = totalStripW > barW
	f.charLeftBtn:SetShown(needsScroll)
	f.charRightBtn:SetShown(needsScroll)
	f.charScroll:ClearAllPoints()
	if needsScroll then
		f.charScroll:SetPoint("TOPLEFT", f.charBar, "TOPLEFT", 28, 0)
		f.charScroll:SetPoint("BOTTOMRIGHT", f.charBar, "BOTTOMRIGHT", -28, 0)
	else
		f.charScroll:SetPoint("TOPLEFT", f.charBar, "TOPLEFT", 0, 0)
		f.charScroll:SetPoint("BOTTOMRIGHT", f.charBar, "BOTTOMRIGHT", 0, 0)
		f.charScroll:SetHorizontalScroll(0)
	end

	if needsScroll and selectedLeft and selectedRight then
		local viewW = math.max(1, barW - 56)
		local cur = f.charScroll:GetHorizontalScroll() or 0
		local maxScroll = math.max(0, totalStripW - viewW)
		if selectedLeft < cur then
			f.charScroll:SetHorizontalScroll(math.max(0, selectedLeft))
		elseif selectedRight > (cur + viewW) then
			f.charScroll:SetHorizontalScroll(math.min(maxScroll, selectedRight - viewW))
		end
	end

	for id, btn in pairs(f.subButtons) do
		btn:SetActive(id == currentSubTab)
	end
	f.bagsToggle:SetShown(currentSubTab == "containers")
	f.bankToggle:SetShown(currentSubTab == "containers")
	f.keyringToggle:SetShown(currentSubTab == "containers")
	f.bagsToggle:SetActive(showBags)
	f.bankToggle:SetActive(showBank)
	f.keyringToggle:SetActive(showKeyring)

	local isTalentTab = (currentSubTab == "talents" or currentSubTab == "legacy")
	f.investedToggle:SetShown(isTalentTab)
	f.investedToggle:SetActive(investedOnly)
	f.investedToggle.label:SetText(investedOnly and "Invested Only" or "Show All")

	f.untrainedToggle:SetShown(currentSubTab == "skills")
	f.untrainedToggle:SetActive(showUntrained)
	f.untrainedToggle.label:SetText(showUntrained and "Show Untrained" or "Hide Untrained")

	local subW = f.subBar:GetWidth() or f:GetWidth() or 800
	local neededSubW = (currentSubTab == "containers" and 765)
		or (isTalentTab and 680)
		or (currentSubTab == "skills" and 690)
		or 0
	local wrapSubFilters = (neededSubW > 0) and (subW > 0 and subW < neededSubW)
	f.bagsToggle:ClearAllPoints()
	f.bankToggle:ClearAllPoints()
	f.keyringToggle:ClearAllPoints()
	f.investedToggle:ClearAllPoints()
	f.untrainedToggle:ClearAllPoints()
	if wrapSubFilters then
		f.subBar:SetHeight(58)
		f.bagsToggle:SetPoint("BOTTOMLEFT", f.subBar, "BOTTOMLEFT", 0, 0)
		f.bankToggle:SetPoint("BOTTOMLEFT", f.subBar, "BOTTOMLEFT", 62, 0)
		f.keyringToggle:SetPoint("BOTTOMLEFT", f.subBar, "BOTTOMLEFT", 124, 0)
		f.investedToggle:SetPoint("BOTTOMLEFT", f.subBar, "BOTTOMLEFT", 0, 0)
		f.untrainedToggle:SetPoint("BOTTOMLEFT", f.subBar, "BOTTOMLEFT", 0, 0)
	else
		f.subBar:SetHeight(28)
		f.bagsToggle:SetPoint("TOPRIGHT", f.subBar, "TOPRIGHT", -136, 0)
		f.bankToggle:SetPoint("TOPRIGHT", f.subBar, "TOPRIGHT", -74, 0)
		f.keyringToggle:SetPoint("TOPRIGHT", f.subBar, "TOPRIGHT", 0, 0)
		f.investedToggle:SetPoint("TOPRIGHT", f.subBar, "TOPRIGHT", 0, 0)
		f.untrainedToggle:SetPoint("TOPRIGHT", f.subBar, "TOPRIGHT", 0, 0)
	end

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
			local bankOrder = { 6, 7, 8, 9, 10, 11, 12, 13, 14 }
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
		if showKeyring then
			local items = {}
			local kr = char.keyring
			if kr and kr.slots then
				for slot = 1, (kr.size or 32) do
					if kr.slots[slot] then table.insert(items, kr.slots[slot]) end
				end
			end
			local sub
			if kr and (kr.size or 0) > 0 then
				sub = (#items > 0)
					and string.format("(%d %s, %d / %d slots free)", #items, #items == 1 and "key" or "keys", kr.free or 0, kr.size or 0)
					or string.format("(No keys collected, %d / %d slots free)", kr.free or 0, kr.size or 0)
			else
				sub = "(No keys collected)"
			end
			table.insert(sections, {
				title = "Keyring  |cff99a5b8" .. sub .. "|r",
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

				local quality = NS:GetCachedItemQuality(item.id, item.link, item.quality)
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

	elseif currentSubTab == "skills" then
		local skills = char.skills or {}
		if #skills == 0 then
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText("No weapon skills recorded yet. Log into this character to scan them.")
			h:Show()
			y = y + 28
		else
			local trainedWeapons = {}
			local trainedWeaponKeys = {}

			for _, sk in ipairs(skills) do
				local hdr = (sk.header or ""):lower()
				if hdr:find("weapon") then
					table.insert(trainedWeapons, sk)
					trainedWeaponKeys[NormalizeWeaponKey(sk.name)] = true
				end
			end

			table.sort(trainedWeapons, function(a, b)
				if (a.rank or 0) ~= (b.rank or 0) then return (a.rank or 0) > (b.rank or 0) end
				return (a.name or "") < (b.name or "")
			end)

			-- Find untrained class weapon proficiencies (shown first at the top)
			local untrainedWeapons = {}
			local classList = char.classFile and CLASS_WEAPONS[char.classFile]
			if showUntrained and classList then
				local trainers = WEAPON_TRAINERS[char.faction or "Alliance"] or WEAPON_TRAINERS.Alliance
				for _, wName in ipairs(classList) do
					if not trainedWeaponKeys[NormalizeWeaponKey(wName)] then
						table.insert(untrainedWeapons, {
							name = wName,
							trainer = trainers[wName] or "Weapon Master",
						})
					end
				end
			end

			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			if #untrainedWeapons > 0 then
				h:SetText(string.format("Weapon Skills  |cff99a5b8(|cffffb347%d untrained|r|cff99a5b8, %d trained)|r", #untrainedWeapons, #trainedWeapons))
			else
				h:SetText(string.format("Weapon Skills  |cff99a5b8(%d trained)|r", #trainedWeapons))
			end
			h:Show()
			y = y + 22

			local rowNum = 0
			for _, uw in ipairs(untrainedWeapons) do
				rowNum = rowNum + 1
				rIdx = rIdx + 1
				local r = GetListRow(f, rIdx)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
				r:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
				r.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (rowNum % 2 == 0) and 0.45 or 0.16)
				r.left:SetText(string.format("|cff99a5b8%s|r  |cffffb347[Untrained]|r", uw.name))
				r.right:SetText("|cff8892a4Train: " .. uw.trainer .. "|r")
				r:Show()
				y = y + 26
			end

			for _, sk in ipairs(trainedWeapons) do
				rowNum = rowNum + 1
				rIdx = rIdx + 1
				local r = GetListRow(f, rIdx)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
				r:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
				r.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (rowNum % 2 == 0) and 0.5 or 0.2)
				r.left:SetText(sk.name or "Weapon")
				r.right:SetText(FormatSkillProgress(sk.rank, sk.maxRank, sk.modifier))
				r:Show()
				y = y + 26
			end

			y = y + 10
		end

	elseif currentSubTab == "talents" then
		local tData = char.talents
		local trees = NS:GetCharacterTalentTrees(char)
		if not trees or #trees == 0 then
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText("No talent data scanned yet. Log into this character (level 10+) to scan their talents.")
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
		local visible = NS:GetCharacterLegacyNodes(char, investedOnly)
		if not lData or not visible then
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
			h2:SetText("Log into this character once to scan their Legacy Talents automatically.")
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

	elseif currentSubTab == "milestones" then
		local groups = EvaluateMilestones(char)
		for _, grp in ipairs(groups) do
			local doneCount = 0
			for _, m in ipairs(grp.rows) do
				if m.done then doneCount = doneCount + 1 end
			end

			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			h:SetText(string.format("%s  |cff99a5b8(%d / %d)|r", grp.title, doneCount, #grp.rows))
			h:Show()
			y = y + 22

			for i, m in ipairs(grp.rows) do
				rIdx = rIdx + 1
				local r = GetListRow(f, rIdx)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
				r:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
				r.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (i % 2 == 0) and 0.50 or 0.20)

				local iconTag = m.icon and string.format("|T%s:15:15:0:0:64:64:4:60:4:60|t  ", m.icon) or ""
				local nameCol = m.done and "|cffffffff" or "|cffb8c2d1"
				r.left:SetText(string.format("%s%s%s|r  |cff666d7a— %s|r", iconTag, nameCol, m.name, m.sub))
				r.right:SetText(m.status)
				r:Show()
				y = y + 27
			end

			y = y + 10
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
				local transitTag = m.inTransit and "|cff00d99b[In Transit]|r " or ""
				local moneyStr = (m.money and m.money > 0) and ("  " .. NS:FormatMoney(m.money)) or ""
				local attStr = (m.attachments and #m.attachments > 0) and ("  |cff00d99b[" .. #m.attachments .. " items]|r") or ""
				r.left:SetText(string.format("%s%s |cff666d7afrom %s|r%s%s", transitTag, m.subject, m.sender, moneyStr, attStr))
				local rem = (m.expiresAt or 0) - time()
				r.right:SetText(rem > 0 and ("Expires: " .. NS:FormatDuration(rem)) or "|cffeb4f4fExpired|r")
				local firstAtt = m.attachments and m.attachments[1]
				if firstAtt then
					r:SetScript("OnEnter", function(self)
						GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
						if #m.attachments == 1 and (firstAtt.link or firstAtt.id) then
							if firstAtt.link then
								GameTooltip:SetHyperlink(firstAtt.link)
							else
								GameTooltip:SetHyperlink("item:" .. firstAtt.id .. ":0:0:0:0:0:0:0")
							end
						else
							GameTooltip:AddLine(m.subject or "Mail Attachments", 1, 0.82, 0)
							for _, att in ipairs(m.attachments) do
								local label = att.link or att.name or ("Item #" .. tostring(att.id))
								GameTooltip:AddDoubleLine(label, "x" .. tostring(att.count or 1), 1, 1, 1, 0.8, 0.85, 0.9)
							end
						end
						GameTooltip:Show()
					end)
					r:SetScript("OnLeave", function() GameTooltip:Hide() end)
					r:SetScript("OnClick", function()
						NS:HandleItemClick(firstAtt.link, firstAtt.id)
					end)
				end
				r:Show()
				y = y + 27
			end
		end

	elseif currentSubTab == "auctions" then
		local auctions = char.auctions or {}
		if #auctions == 0 then
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			if char.auctionsLastChecked then
				h:SetText("No active auctions posted on this character.")
			else
				h:SetText("No auctions recorded yet. Open the Auction House on this character to scan posted listings.")
			end
			h:Show()
			y = y + 28
		else
			hIdx = hIdx + 1
			local h = GetHeaderFS(f, hIdx)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 2, -y)
			local checkedNote = char.auctionsLastChecked and ("  |cff99a5b8(checked " .. NS:FormatTimeAgo(char.auctionsLastChecked) .. ")|r") or ""
			h:SetText(string.format("Posted Auctions  |cff99a5b8(%d active)|r%s", #auctions, checkedNote))
			h:Show()
			y = y + 24

			local now = time()
			for i, auc in ipairs(auctions) do
				rIdx = rIdx + 1
				local r = GetListRow(f, rIdx)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", f.scrollWrap.content, "TOPLEFT", 0, -y)
				r:SetPoint("TOPRIGHT", f.scrollWrap.content, "TOPRIGHT", 0, -y)
				r.bg:SetVertexColor(Theme.BG_ROW_ALT[1], Theme.BG_ROW_ALT[2], Theme.BG_ROW_ALT[3], (i % 2 == 0) and 0.50 or 0.20)

				local name, fullLink, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(auc.link or auc.id)
				name = name or auc.name or (auc.id and C_Item.GetItemNameByID and C_Item.GetItemNameByID(auc.id)) or ("Item #" .. tostring(auc.id or "?"))
				fullLink = auc.link or fullLink
				quality = quality or auc.quality or 1
				icon = auc.icon or icon or (auc.id and C_Item.GetItemIconByID and C_Item.GetItemIconByID(auc.id))

				local _, _, _, qHex = C_Item.GetItemQualityColor(quality)
				local iconTag = icon and string.format("|T%s:15:15:0:0:64:64:4:60:4:60|t  ", tostring(icon)) or ""
				local countTag = ((auc.count or 1) > 1) and string.format("  |cff99a5b8x%d|r", auc.count) or ""
				local coloredName = qHex and ("|c" .. qHex .. name .. "|r") or ("|cffffffff" .. name .. "|r")
				r.left:SetText(iconTag .. coloredName .. countTag)

				local price = (auc.buyout and auc.buyout > 0 and auc.buyout) or (auc.bid and auc.bid > 0 and auc.bid) or 0
				local priceStr = (price > 0) and (NS:FormatMoney(price) .. "  |cff666d7a·|r  ") or ""
				local rem = (auc.expiresAt or 0) - now
				local timeStr = (rem > 0) and ("|cff99a5b8<" .. NS:FormatDuration(rem) .. "|r") or "|cffff9b42Check Mail|r"
				r.right:SetText(priceStr .. timeStr)

				r:SetScript("OnEnter", function(self)
					if fullLink or auc.id then
						GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
						if fullLink then
							GameTooltip:SetHyperlink(fullLink)
						else
							GameTooltip:SetHyperlink("item:" .. auc.id .. ":0:0:0:0:0:0:0")
						end
						GameTooltip:Show()
					end
				end)
				r:SetScript("OnLeave", function() GameTooltip:Hide() end)
				r:SetScript("OnClick", function()
					NS:HandleItemClick(fullLink, auc.id)
				end)

				r:Show()
				y = y + 27
			end
		end
	end

	f.scrollWrap:UpdateScroll(y + 10)
end

NS:RegisterPage("characters", Page)
