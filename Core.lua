local addonName, NS = ...
_G[addonName] = NS

NS.Version = "1.0.0"
NS.Name = addonName
NS.Pages = {}
NS.Callbacks = {}

-- Native WoW Keybindings menu labels (used by Bindings.xml)
BINDING_HEADER_ALTTAB = "AltTab"
BINDING_NAME_ALTTAB_TOGGLE = "Toggle AltTab Window"
BINDING_NAME_ALTTAB_SEARCH = "Open AltTab Item Search"

-- Event dispatcher
local eventFrame = CreateFrame("Frame")
local listeners = {}

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = listeners[event]
	if not list then return end
	for i = 1, #list do
		list[i](event, ...)
	end
end)

function NS:RegisterEvent(event, handler)
	if not listeners[event] then
		listeners[event] = {}
		if not C_EventUtils or C_EventUtils.IsEventValid(event) then
			eventFrame:RegisterEvent(event)
		end
	end
	table.insert(listeners[event], handler)
end

function NS:Fire(eventName, ...)
	local list = NS.Callbacks[eventName]
	if not list then return end
	for i = 1, #list do
		list[i](...)
	end
end

function NS:On(eventName, fn)
	NS.Callbacks[eventName] = NS.Callbacks[eventName] or {}
	table.insert(NS.Callbacks[eventName], fn)
end

-- WoW Forever-safe identity helpers
function NS:GetPlayerFullName()
	local firstName, lastName = UnitName("player")
	if not firstName or firstName == "" or firstName == "Unknown" or firstName == UNKNOWN then
		return nil
	end
	if lastName and lastName ~= "" then
		return firstName .. " " .. lastName
	end
	return firstName
end

function NS:GetNormalizedRealm()
	local realm = GetRealmName()
	if not realm or realm == "" then
		return "Forever"
	end
	return realm
end

function NS:GetCurrentGUID()
	return UnitGUID("player")
end

local function GetServerIDFromGUID(guid)
	if type(guid) ~= "string" then return nil end
	return guid:match("^Player%-(%d+)")
end

function NS:GetCurrentRuleset()
	local serverID = GetServerIDFromGUID(UnitGUID("player")) or NS:GetNormalizedRealm()
	local recordID, mode = 0, 0
	local isRP, isHC = false, false
	if C_GameRules then
		if type(C_GameRules.GetCurrentGameModeRecordID) == "function" then
			local ok, val = pcall(C_GameRules.GetCurrentGameModeRecordID)
			if ok and val ~= nil then recordID = val end
		end
		if type(C_GameRules.GetActiveGameMode) == "function" then
			local ok, val = pcall(C_GameRules.GetActiveGameMode)
			if ok and val ~= nil then mode = val end
		end
		if type(C_GameRules.IsGameRuleActive) == "function" and Enum and Enum.GameRule then
			if Enum.GameRule.RPRuleset then
				local ok, val = pcall(C_GameRules.IsGameRuleActive, Enum.GameRule.RPRuleset)
				if ok and val then isRP = true end
			end
		end
		if type(C_GameRules.IsHardcoreActive) == "function" then
			local ok, val = pcall(C_GameRules.IsHardcoreActive)
			if ok and val then isHC = true end
		end
	end
	local key = string.format("%s:%s:%s:%s:%s", tostring(serverID), tostring(recordID), tostring(mode), isRP and "RP" or "STD", isHC and "HC" or "N")
	local label = isRP and "RP" or "Normal"
	if isHC then label = label .. " (HC)" end
	return key, label
end

function NS:IsSameFactionAndRuleset(char)
	if not char then return false end
	local curFaction = UnitFactionGroup("player")
	if curFaction and char.faction and char.faction ~= curFaction then
		return false
	end
	-- Always check GUID server ID first (works immediately even for alts scanned before this update)
	local curServerID = GetServerIDFromGUID(UnitGUID("player"))
	local charServerID = GetServerIDFromGUID(char.guid)
	if curServerID and charServerID and curServerID ~= charServerID then
		return false
	end
	local curRuleset = NS:GetCurrentRuleset()
	if curRuleset and char.ruleset and char.ruleset ~= curRuleset then
		return false
	end
	return true
end

-- Session-scoped UI filter (nil = active character's faction & ruleset; "ALL" = every saved character)
local activeScopeID = nil

local function GetCharScopeInfo(char)
	local faction = (char and char.faction) or UnitFactionGroup("player") or "Alliance"
	local serverID = GetServerIDFromGUID(char and char.guid) or GetServerIDFromGUID(UnitGUID("player")) or NS:GetNormalizedRealm()
	local curRulesetKey, curRulesetLabel = NS:GetCurrentRuleset()
	local curServerID = GetServerIDFromGUID(UnitGUID("player")) or NS:GetNormalizedRealm()

	local rKey = char and char.ruleset
	local rLabel = char and char.rulesetName
	if not rKey then
		if tostring(serverID) == tostring(curServerID) then
			rKey = curRulesetKey
			rLabel = curRulesetLabel
		else
			rKey = tostring(serverID)
			rLabel = "Realm " .. tostring(serverID)
		end
	end
	local scopeID = faction .. "|" .. tostring(rKey)
	local fHex = (faction == "Alliance") and "4a90f2" or ((faction == "Horde") and "e54747" or "d9e0eb")
	local label = string.format("|cff%s%s|r · %s", fHex, faction, rLabel or "Normal")
	return scopeID, label, faction, (rLabel or "Normal")
end

function NS:GetDefaultScope()
	local curFaction = UnitFactionGroup("player") or "Alliance"
	local curRulesetKey, curRulesetLabel = NS:GetCurrentRuleset()
	local scopeID = curFaction .. "|" .. tostring(curRulesetKey)
	local fHex = (curFaction == "Alliance") and "4a90f2" or ((curFaction == "Horde") and "e54747" or "d9e0eb")
	local label = string.format("|cff%s%s|r · %s", fHex, curFaction, curRulesetLabel or "Normal")
	return scopeID, label
end

function NS:GetActiveScope()
	if activeScopeID == "ALL" then
		return "ALL", "|cffffffffAll Characters|r"
	end
	if activeScopeID then
		for _, s in ipairs(NS:GetAvailableScopes()) do
			if s.id == activeScopeID then
				return s.id, s.label
			end
		end
	end
	return NS:GetDefaultScope()
end

function NS:SetActiveScope(scopeID)
	local defID = NS:GetDefaultScope()
	if not scopeID or scopeID == defID then
		activeScopeID = nil
	else
		activeScopeID = scopeID
	end
	NS:Fire("DATA_UPDATED")
end

function NS:GetAvailableScopes()
	local map = {}
	local list = {}
	local defID, defLabel = NS:GetDefaultScope()

	local function AddScope(id, label)
		if not map[id] then
			local entry = { id = id, label = label, count = 0 }
			map[id] = entry
			table.insert(list, entry)
		end
		return map[id]
	end

	AddScope(defID, defLabel)

	local totalCount = 0
	if AltTabDB and AltTabDB.characters then
		for _, char in pairs(AltTabDB.characters) do
			if char.name and char.name ~= "Unknown" then
				local sID, sLabel = GetCharScopeInfo(char)
				local entry = AddScope(sID, sLabel)
				entry.count = entry.count + 1
				totalCount = totalCount + 1
			end
		end
	end

	table.sort(list, function(a, b)
		if (a.id == defID) ~= (b.id == defID) then return a.id == defID end
		return a.id < b.id
	end)

	if #list > 1 then
		table.insert(list, { id = "ALL", label = "|cffffffffAll Characters|r", count = totalCount })
	end

	return list
end

function NS:CycleActiveScope()
	local scopes = NS:GetAvailableScopes()
	if #scopes <= 1 then return end
	local curID = NS:GetActiveScope()
	local nextIdx = 1
	for i, s in ipairs(scopes) do
		if s.id == curID then
			nextIdx = (i % #scopes) + 1
			break
		end
	end
	NS:SetActiveScope(scopes[nextIdx].id)
end

function NS:MatchesActiveScope(char)
	if not char then return false end
	local curScope = NS:GetActiveScope()
	if curScope == "ALL" then return true end
	local charScope = GetCharScopeInfo(char)
	return charScope == curScope
end

-- Formatting helpers
function NS:FormatMoney(copper)
	copper = math.floor(copper or 0)
	local gold = math.floor(copper / 10000)
	local silver = math.floor((copper % 10000) / 100)
	local cop = copper % 100
	if gold > 0 then
		return string.format("|cffffd700%s|rg |cffc7c7cf%02d|rs |cffeda55f%02d|rc", BreakUpLargeNumbers(gold), silver, cop)
	elseif silver > 0 then
		return string.format("|cffc7c7cf%d|rs |cffeda55f%02d|rc", silver, cop)
	else
		return string.format("|cffeda55f%d|rc", cop)
	end
end

function NS:RecordSessionMoney(currentMoney)
	if type(currentMoney) ~= "number" then return end
	if NS.sessionLastMoney == nil then
		NS.sessionStartMoney = currentMoney
		NS.sessionLastMoney = currentMoney
		NS.sessionEarned = 0
		NS.sessionSpent = 0
		return
	end
	local diff = currentMoney - NS.sessionLastMoney
	if diff > 0 then
		NS.sessionEarned = (NS.sessionEarned or 0) + diff
	elseif diff < 0 then
		NS.sessionSpent = (NS.sessionSpent or 0) + (-diff)
	end
	NS.sessionLastMoney = currentMoney
end

function NS:ResetSessionMoney()
	local cur = (type(GetMoney) == "function" and GetMoney()) or NS.sessionLastMoney or 0
	NS.sessionStartMoney = cur
	NS.sessionLastMoney = cur
	NS.sessionEarned = 0
	NS.sessionSpent = 0
	NS:Fire("DATA_UPDATED")
end

function NS:GetSessionMoneyStats()
	local earned = NS.sessionEarned or 0
	local spent = NS.sessionSpent or 0
	return (earned - spent), earned, spent
end

function NS:GetSessionMoneyDelta()
	local net = NS:GetSessionMoneyStats()
	return net
end

function NS:FormatMoneyShort(copper)
	copper = math.floor(copper or 0)
	local gold = math.floor(copper / 10000)
	local silver = math.floor((copper % 10000) / 100)
	if gold >= 10000 then
		return string.format("|cffffd700%.1fk|rg", gold / 1000)
	elseif gold >= 100 then
		return string.format("|cffffd700%s|rg", BreakUpLargeNumbers(gold))
	elseif gold > 0 then
		return string.format("|cffffd700%d|rg |cffc7c7cf%d|rs", gold, silver)
	elseif silver > 0 then
		return string.format("|cffc7c7cf%d|rs", silver)
	else
		return string.format("|cffeda55f%d|rc", copper % 100)
	end
end

function NS:FormatMoneyCompact(copper)
	copper = math.floor(copper or 0)
	local gold = math.floor(copper / 10000)
	if gold >= 1000 then
		return string.format("|cffffd700%.1fk|rg", gold / 1000)
	elseif gold > 0 then
		return string.format("|cffffd700%s|rg", BreakUpLargeNumbers(gold))
	end
	return NS:FormatMoney(copper)
end

function NS:FormatDuration(seconds)
	seconds = math.floor(seconds or 0)
	if seconds <= 0 then return "|cff666d7a--|r" end
	local days = math.floor(seconds / 86400)
	local hours = math.floor((seconds % 86400) / 3600)
	local mins = math.floor((seconds % 3600) / 60)
	if days > 0 then
		return string.format("%dd %dh", days, hours)
	elseif hours > 0 then
		return string.format("%dh %dm", hours, mins)
	else
		return string.format("%dm", math.max(1, mins))
	end
end

function NS:FormatTimeAgo(timestamp)
	if not timestamp or timestamp == 0 then return "--" end
	local diff = time() - timestamp
	if diff < 60 then return "Just now" end
	if diff < 3600 then return string.format("%dm ago", math.floor(diff / 60)) end
	if diff < 86400 then return string.format("%dh ago", math.floor(diff / 3600)) end
	return string.format("%dd ago", math.floor(diff / 86400))
end

function NS:GetClassColor(classFile)
	local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
	if c then
		return c.r, c.g, c.b, c.colorStr or string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
	end
	return 0.85, 0.88, 0.92, "ffd9e0eb"
end

function NS:ColorizeClass(text, classFile)
	local _, _, _, hex = NS:GetClassColor(classFile)
	return string.format("|c%s%s|r", hex, text or "?")
end

function NS:GetItemIDFromLink(link)
	if type(link) == "number" then return link end
	if type(link) ~= "string" then return nil end
	local id = link:match("item:(%d+)")
	return id and tonumber(id) or nil
end

function NS:GetDurabilityColorHex(pct, brokenCount)
	if (brokenCount or 0) > 0 or (tonumber(pct) or 0) <= 24 then
		return "|cffeb4f4f" -- Red (0-24% or broken item)
	elseif (tonumber(pct) or 0) <= 49 then
		return "|cffff9b42" -- Orange (25-49%)
	elseif (tonumber(pct) or 0) <= 79 then
		return "|cffffd740" -- Yellow (50-79%)
	else
		return "|cff00d99b" -- Emerald Green (80-100%)
	end
end

function NS:AreSameMailPool(charA, charB)
	if not charA or not charB then return false end
	if charA.faction and charB.faction and charA.faction ~= charB.faction then return false end
	local sA = GetServerIDFromGUID(charA.guid)
	local sB = GetServerIDFromGUID(charB.guid)
	if sA and sB and sA ~= sB then return false end
	if charA.ruleset and charB.ruleset and charA.ruleset ~= charB.ruleset then return false end
	return true
end

-- Common vendor crafting consumables excluded from material tooltips & supply bottlenecks
NS.VENDOR_CRAFTING_REAGENTS = {
	-- Threads
	[2320] = true, [2321] = true, [4291] = true, [8343] = true, [14341] = true,
	-- Dyes & Bleach
	[2324] = true, [2325] = true, [2604] = true, [2605] = true, [4340] = true,
	[4341] = true, [4342] = true, [6260] = true, [6261] = true, [10290] = true,
	-- Vials
	[3371] = true, [3372] = true, [8925] = true, [18256] = true,
	-- Flux & Coal
	[2880] = true, [3466] = true, [3857] = true, [18567] = true,
	-- Spices, Vendor Salt, Wood, Water, Milk
	[2678] = true, [2692] = true, [3713] = true, [4289] = true,
	[4470] = true, [11291] = true, [159] = true, [1179] = true,
}

-- Raw cloth <-> Tailoring bolt equivalence so raw cloth counts toward Tailor bolt recipes
NS.RAW_CLOTH_TO_BOLT = {
	[2589]  = { boltID = 2996,  mult = 2, rawName = "Linen Cloth" },
	[2592]  = { boltID = 2997,  mult = 3, rawName = "Wool Cloth" },
	[4306]  = { boltID = 4305,  mult = 4, rawName = "Silk Cloth" },
	[4338]  = { boltID = 4339,  mult = 5, rawName = "Mageweave Cloth" },
	[14047] = { boltID = 14048, mult = 5, rawName = "Runecloth" },
}

NS.BOLT_TO_RAW_CLOTH = {
	[2996]  = { rawID = 2589,  mult = 2 },
	[2997]  = { rawID = 2592,  mult = 3 },
	[4305]  = { rawID = 4306,  mult = 4 },
	[4339]  = { rawID = 4338,  mult = 5 },
	[14048] = { rawID = 14047, mult = 5 },
}

NS.GATHERING_NO_RECIPES = {
	["herbalism"] = true,
	["skinning"]  = true,
	["fishing"]   = true,
}

NS.RECIPE_DIFF_HEX = {
	[1] = "ff8040", -- Orange (Optimal)
	[2] = "ffd200", -- Yellow (Medium)
	[3] = "40bf40", -- Green (Easy)
}

function NS:CountCraftingItemOnChar(char, targetID)
	if not char or not targetID then return 0 end
	local count = 0
	if char.bags then
		for _, bag in pairs(char.bags) do
			if bag.slots then
				for _, it in pairs(bag.slots) do
					if it.id == targetID then count = count + (it.count or 1) end
				end
			end
		end
	end
	if char.bank then
		for _, bag in pairs(char.bank) do
			if bag.slots then
				for _, it in pairs(bag.slots) do
					if it.id == targetID then count = count + (it.count or 1) end
				end
			end
		end
	end
	if char.mails then
		for _, m in ipairs(char.mails) do
			if m.attachments then
				for _, att in ipairs(m.attachments) do
					if att.id == targetID then count = count + (att.count or 1) end
				end
			end
		end
	end
	return count
end

local function GetEffectiveReagentCounts(targetChar, itemID, poolChars)
	local here = NS:CountCraftingItemOnChar(targetChar, itemID)
	local others = 0
	for i = 1, #poolChars do
		local c = poolChars[i]
		if c.guid ~= targetChar.guid then
			others = others + NS:CountCraftingItemOnChar(c, itemID)
		end
	end
	local boltConv = NS.BOLT_TO_RAW_CLOTH[itemID]
	if boltConv then
		local rawHere = NS:CountCraftingItemOnChar(targetChar, boltConv.rawID)
		local rawOthers = 0
		for i = 1, #poolChars do
			local c = poolChars[i]
			if c.guid ~= targetChar.guid then
				rawOthers = rawOthers + NS:CountCraftingItemOnChar(c, boltConv.rawID)
			end
		end
		here = here + math.floor(rawHere / boltConv.mult)
		local totalEquiv = here + others + math.floor(((rawHere % boltConv.mult) + rawOthers) / boltConv.mult)
		others = math.max(0, totalEquiv - here)
	end
	return here, others
end

local function FormatReagentSummary(reagents)
	if not reagents or #reagents == 0 then return "" end
	local filtered = {}
	for i = 1, #reagents do
		local r = reagents[i]
		if not (r.id and NS.VENDOR_CRAFTING_REAGENTS[r.id]) then
			table.insert(filtered, r)
		end
	end
	local useList = (#filtered > 0) and filtered or reagents
	local parts = {}
	local maxShow = math.min(#useList, 2)
	for i = 1, maxShow do
		local r = useList[i]
		local rName = r.name
		if (not rName or rName == "") and r.id then
			rName = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(r.id))
				or (C_Item and C_Item.GetItemInfo and select(1, C_Item.GetItemInfo(r.id)))
			if rName and rName ~= "" then r.name = rName end
		end
		rName = rName or ("Item #" .. tostring(r.id or "?"))
		table.insert(parts, string.format("%dx %s", r.count or 1, rName))
	end
	if #useList > maxShow then
		table.insert(parts, string.format("+%d", #useList - maxShow))
	end
	return table.concat(parts, ", ")
end

local function ComputeRecipeCraftSupply(targetChar, reagents, poolChars)
	if not reagents or #reagents == 0 then return nil, nil end
	local filtered = {}
	for i = 1, #reagents do
		local r = reagents[i]
		if r.id and not NS.VENDOR_CRAFTING_REAGENTS[r.id] then
			table.insert(filtered, r)
		end
	end
	local useList = (#filtered > 0) and filtered or reagents
	local minHere, minTotal
	for i = 1, #useList do
		local r = useList[i]
		if r.id then
			local need = math.max(1, r.count or 1)
			local here, others = GetEffectiveReagentCounts(targetChar, r.id, poolChars)
			local cHere = math.floor(here / need)
			local cTotal = math.floor((here + others) / need)
			if minHere == nil or cHere < minHere then minHere = cHere end
			if minTotal == nil or cTotal < minTotal then minTotal = cTotal end
		end
	end
	if minHere == nil then return nil, nil end
	return minHere, math.max(0, (minTotal or 0) - minHere)
end

function NS:AddProfessionProgressionToTooltip(tooltip, char, prof, skipHeader)
	if not tooltip or not char or not prof or not prof.name then return false end
	local rank = prof.rank or 0
	local maxRank = prof.maxRank or 75
	local profKey = prof.name:lower()
	local accentHex = (NS.Theme and NS.Theme.ACCENT_HEX) or "ffd100"

	local rankHex = (rank >= 300 and "00d99b")
		or (rank >= 225 and "ffd740")
		or (rank >= 150 and "ff9b42")
		or (rank >= 75 and "eb4f4f")
		or "99a5b8"

	if not skipHeader then
		tooltip:AddDoubleLine(
			string.format("|cff%s%s|r", accentHex, prof.name),
			string.format("|cff%s%d|r |cff8892a4/ %d|r", rankHex, rank, maxRank),
			1, 1, 1, 1, 1, 1
		)
	end

	if rank >= 300 then
		tooltip:AddLine("Profession maxed (300 / 300)!", 0.0, 0.85, 0.61)
		return true
	end

	if maxRank > 0 and maxRank < 300 then
		if rank >= maxRank then
			tooltip:AddLine(string.format("Skill capped (%d / %d) — train next tier / book first!", rank, maxRank), 0.95, 0.32, 0.32)
		elseif (maxRank - rank) <= 15 then
			tooltip:AddLine(string.format("Approaching cap (%d / %d) — train next tier soon", rank, maxRank), 1.0, 0.84, 0.25)
		end
	end

	if NS.GATHERING_NO_RECIPES[profKey] then
		tooltip:AddLine("Gathering skill — advances in skill-appropriate zones.", 0.65, 0.70, 0.78)
		return true
	end

	local recData = char.skillUpRecipes and char.skillUpRecipes[profKey]
	if not recData then
		tooltip:AddLine(" ")
		tooltip:AddLine(string.format("Open %s once on this character to scan skill-up recipes.", prof.name), 0.62, 0.68, 0.76, true)
		return true
	end

	local list = recData.list or {}
	if #list == 0 then
		tooltip:AddLine(" ")
		tooltip:AddLine("No learned skill-up recipes left — visit a trainer or learn new patterns!", 1.0, 0.70, 0.28, true)
		return true
	end

	local allChars = NS:GetSortedCharacters("name", true, true)
	local poolChars = {}
	for i = 1, #allChars do
		if NS:AreSameMailPool(char, allChars[i]) then
			table.insert(poolChars, allChars[i])
		end
	end

	tooltip:AddLine(" ")
	tooltip:AddDoubleLine("Known Skill-Up Recipes", "|cff8892a4Crafts Available|r", 0.75, 0.80, 0.88, 1, 1, 1)

	local maxShow = math.min(#list, 8)
	for i = 1, maxShow do
		local rec = list[i]
		local dHex = NS.RECIPE_DIFF_HEX[rec.diff] or "ffd200"
		local reagText = FormatReagentSummary(rec.reagents)
		local left = string.format("  |cff%s%s|r", dHex, rec.name or "Recipe")
		if reagText ~= "" then
			left = left .. string.format("  |cff8892a4(%s)|r", reagText)
		end

		local hereCrafts, altCrafts = ComputeRecipeCraftSupply(char, rec.reagents, poolChars)
		local right
		if hereCrafts == nil then
			right = "|cff666d7a--|r"
		elseif hereCrafts > 0 and altCrafts > 0 then
			right = string.format("|cff00d99b%d here|r |cff666d7a·|r |cffffd740+%d alts|r", hereCrafts, altCrafts)
		elseif hereCrafts > 0 then
			right = string.format("|cff00d99b%d here|r", hereCrafts)
		elseif altCrafts > 0 then
			right = string.format("|cffffd740%d on alts|r", altCrafts)
		else
			right = "|cff666d7a0 mats|r"
		end

		tooltip:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
	end

	if #list > maxShow then
		tooltip:AddLine(string.format("  |cff666d7a+ %d more skill-up recipes...|r", #list - maxShow))
	end

	return true
end

function NS:GetActiveAuctionCount(char)
	if not char or not char.auctions then return 0 end
	return #char.auctions
end

function NS:GetActiveLockoutCount(char, now)
	if not char or not char.lockouts then return 0 end
	now = now or time()
	local count = 0
	for _, lock in ipairs(char.lockouts) do
		if ((lock.expiresAt or 0) - now) > 0 then
			count = count + 1
		end
	end
	return count
end

local function GetCharacterSortValue(char, sortKey, now, curGUID, maxLevel)
	if sortKey == "name" then
		return char.name or ""
	elseif sortKey == "level" then
		local lvl = char.level or 1
		if lvl >= maxLevel then return lvl end
		local frac = math.min(0.9999, (char.xp or 0) / math.max(1, char.xpMax or 1))
		return lvl + frac
	elseif sortKey == "avgItemLevel" then
		return (char.avgItemLevel and char.avgItemLevel > 0) and char.avgItemLevel or nil
	elseif sortKey == "durability" then
		if char.durability == nil then return nil end
		return (char.durability or 0) - (((char.brokenCount or 0) > 0) and 1000 or 0)
	elseif sortKey == "restXP" then
		if (char.level or 1) >= maxLevel then return nil end
		local _, totalRest = NS:GetCharacterRestedInfo(char)
		return (totalRest or 0) / math.max(1, char.xpMax or 1)
	elseif sortKey == "money" then
		return char.money or 0
	elseif sortKey == "zone" then
		return (char.zone and char.zone ~= "") and char.zone or nil
	elseif sortKey == "bindLocation" then
		return (char.bindLocation and char.bindLocation ~= "") and char.bindLocation or nil
	elseif sortKey == "lastSeen" then
		if char.guid == curGUID then return now + 1 end
		return (char.lastSeen and char.lastSeen > 0) and char.lastSeen or nil
	elseif sortKey == "bagSlots" then
		return char.bagSlots or 0
	elseif sortKey == "bagFree" then
		return char.bagFree or 0
	elseif sortKey == "bankSlots" then
		return char.bankVisited and (char.bankSlots or 0) or nil
	elseif sortKey == "bankFree" then
		return char.bankVisited and (char.bankFree or 0) or nil
	elseif sortKey == "prof1" or sortKey == "prof2" then
		local p = char.professions and char.professions[sortKey]
		if not p or not p.name then return nil end
		return p.rank or 0
	elseif sortKey == "cooking" or sortKey == "firstAid" or sortKey == "fishing" then
		local p = char.professions and char.professions[sortKey]
		if not p or not p.rank or p.rank == 0 then return nil end
		return p.rank
	elseif sortKey == "mails" then
		return char.mails and #char.mails or 0
	elseif sortKey == "auctions" then
		return NS:GetActiveAuctionCount(char)
	elseif sortKey == "quests" then
		return char.quests and #char.quests or 0
	elseif sortKey == "lockouts" then
		return NS:GetActiveLockoutCount(char, now)
	elseif sortKey == "played" then
		return (char.played and char.played > 0) and char.played or nil
	elseif sortKey == "guildName" then
		return (char.guildName and char.guildName ~= "") and char.guildName or nil
	end

	local v = char[sortKey]
	if type(v) == "number" or type(v) == "string" then return v end
	if type(v) == "boolean" then return v and 1 or 0 end
	return nil
end

function NS:GetSortedCharacters(sortKey, ascending, includeAll)
	local list = {}
	if not AltTabDB or not AltTabDB.characters then return list end
	for _, data in pairs(AltTabDB.characters) do
		if data.name and data.name ~= "Unknown" and (includeAll or NS:MatchesActiveScope(data)) then
			table.insert(list, data)
		end
	end
	sortKey = sortKey or "name"
	local now = time()
	local curGUID = NS:GetCurrentGUID()
	local maxLevel = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 60
	local sortVals = {}
	for i = 1, #list do
		local c = list[i]
		sortVals[c] = GetCharacterSortValue(c, sortKey, now, curGUID, maxLevel)
	end
	table.sort(list, function(a, b)
		local va = sortVals[a]
		local vb = sortVals[b]
		if va == vb then
			return (a.name or "") < (b.name or "")
		end
		if va == nil then return false end
		if vb == nil then return true end
		if ascending == false then
			return va > vb
		end
		return va < vb
	end)
	return list
end

function NS:GetCurrentCharacterData()
	local guid = NS:GetCurrentGUID()
	if not guid or not AltTabDB or not AltTabDB.characters then return nil end
	return AltTabDB.characters[guid]
end

function NS:DeleteCharacter(guid)
	if not guid or guid == NS:GetCurrentGUID() then return false end
	if AltTabDB and AltTabDB.characters then
		AltTabDB.characters[guid] = nil
		NS:Fire("DATA_UPDATED")
		return true
	end
	return false
end

StaticPopupDialogs["ALTTAB_CONFIRM_DELETE_CHAR"] = {
	text = "Remove %s from AltTab's saved character data?",
	button1 = DELETE or "Delete",
	button2 = CANCEL or "Cancel",
	OnAccept = function(self, guid)
		local targetGUID = guid or self.data
		if targetGUID and NS:DeleteCharacter(targetGUID) then
			NS:Print("Removed character from saved data.")
		end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

function NS:PromptDeleteCharacter(char)
	if not char or not char.guid then return end
	if char.guid == NS:GetCurrentGUID() then
		NS:Print("You cannot remove the character you are currently logged into.")
		return
	end
	local colored = NS:ColorizeClass(char.name or "this character", char.classFile)
	StaticPopup_Show("ALTTAB_CONFIRM_DELETE_CHAR", colored, nil, char.guid)
end

function NS:HandleItemClick(link, itemID)
	local resolved = link or (itemID and select(2, C_Item.GetItemInfo(itemID)))
	if not resolved then return false end
	if IsModifiedClick("CHATLINK") then
		if ChatEdit_InsertLink and ChatEdit_InsertLink(resolved) then
			return true
		end
		local chat = ChatEdit_GetLastActiveWindow and ChatEdit_GetLastActiveWindow()
		if chat and chat:IsShown() then
			chat:Insert(resolved)
			return true
		end
	end
	if IsModifiedClick("DRESSUP") and DressUpItemLink then
		DressUpItemLink(resolved)
		return true
	end
	if HandleModifiedItemClick and IsModifiedClick() then
		return HandleModifiedItemClick(resolved)
	end
	return false
end

function NS:GetLegacyRestedModifiers(char)
	local rateMult = 1.0
	local capMult = 1.5
	local nodes = char and char.legacyTalents and char.legacyTalents.nodes
	if not nodes then return rateMult, capMult end

	for _, node in ipairs(nodes) do
		local rank = node.rank or 0
		if rank > 0 then
			local text = ((node.name or "") .. " " .. (node.desc or "")):lower()
			if text:find("rested") or text:find("rest xp") or text:find("rest experience") then
				local pct = tonumber(text:match("(%d+)%%"))
				if pct and pct > 0 then
					if text:find("maximum") or text:find("max ") or text:find("cap") or text:find("limit") then
						capMult = capMult + (pct / 100)
					else
						rateMult = rateMult + (pct / 100)
					end
				end
			end
		end
	end

	return rateMult, capMult
end

function NS:GetCharacterRestedInfo(char)
	local maxLevel = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 60
	if not char or (char.level or 1) >= maxLevel then
		return 0, 0, 0, 0, 0, true, 0
	end

	local xpMax = math.max(1, char.xpMax or 1)
	local savedRest = char.restXP or 0
	local rateMult, capMult = NS:GetLegacyRestedModifiers(char)

	-- If Legacy Talents gave this character more rested XP than the computed cap, honor the observed cap
	if savedRest > (xpMax * capMult) then
		capMult = savedRest / xpMax
	end

	local maxRestXP = math.floor(xpMax * capMult)
	local offlineEarned = 0
	local isCurrent = (char.guid == NS:GetCurrentGUID())

	if not isCurrent and char.lastSeen and char.lastSeen > 0 then
		local elapsed = math.max(0, time() - char.lastSeen)
		-- Base WoW rate: 5% of a level (1 bubble = xpMax / 20) per 8 hours (28800s) when resting; 1/4 rate when not resting
		local oneBubble = xpMax / 20
		local bubbles = (elapsed / 28800) * rateMult
		offlineEarned = bubbles * oneBubble
		if not char.isResting then
			offlineEarned = offlineEarned / 4
		end
		if (savedRest + offlineEarned) > maxRestXP then
			offlineEarned = math.max(0, maxRestXP - savedRest)
		end
	end

	local totalRest = math.min(maxRestXP, savedRest + offlineEarned)
	local pctOfLevel = math.floor((totalRest / xpMax) * 100 + 0.5)
	local isFullyRested = (totalRest >= maxRestXP)
	local timeUntilFull = 0
	if not isFullyRested then
		local remainingXP = maxRestXP - totalRest
		local xpPerSec = ((xpMax / 20) / 28800) * rateMult
		if not char.isResting then xpPerSec = xpPerSec / 4 end
		if xpPerSec > 0 then
			timeUntilFull = math.floor(remainingXP / xpPerSec)
		end
	end

	return pctOfLevel, totalRest, maxRestXP, savedRest, math.floor(offlineEarned), isFullyRested, timeUntilFull
end

function NS:CollectAlerts()
	local alerts = {}
	local now = time()
	local maxLevel = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 60
	local chars = NS:GetSortedCharacters("name", true)

	for _, char in ipairs(chars) do
		-- 1. Mail expiring within 7 days
		if char.mails then
			for _, m in ipairs(char.mails) do
				local rem = (m.expiresAt or 0) - now
				if rem > 0 and rem <= (7 * 86400) then
					local isUrgent = rem <= (3 * 86400)
					table.insert(alerts, {
						severity = isUrgent and 1 or 2,
						tag = "MAIL",
						char = char,
						message = string.format("Mail \"%s\" expires in %s", m.subject or "(No Subject)", NS:FormatDuration(rem)),
						targetSubTab = "mails",
					})
				end
			end
		end

		-- 2. Unspent Class Talent points
		local unspentClass = char.talents and char.talents.unspent or 0
		if unspentClass > 0 then
			table.insert(alerts, {
				severity = 2,
				tag = "TALENTS",
				char = char,
				message = string.format("%d unspent class talent %s", unspentClass, unspentClass == 1 and "point" or "points"),
				targetSubTab = "talents",
			})
		end

		-- 3. Unspent Legacy Talent points
		local unspentLegacy = char.legacyTalents and char.legacyTalents.unspent or 0
		if unspentLegacy > 0 then
			table.insert(alerts, {
				severity = 2,
				tag = "LEGACY",
				char = char,
				message = string.format("%d unspent Legacy talent %s", unspentLegacy, unspentLegacy == 1 and "point" or "points"),
				targetSubTab = "legacy",
			})
		end

		-- 4. Profession Cooldowns Ready
		if char.cooldowns then
			for _, cd in pairs(char.cooldowns) do
				if cd.expiresAt and now >= cd.expiresAt then
					local profTag = (cd.profession and cd.profession ~= "") and (" (" .. cd.profession .. ")") or ""
					table.insert(alerts, {
						severity = 3,
						tag = "CRAFT",
						char = char,
						message = string.format("%s%s cooldown is ready!", cd.name or "Profession", profTag),
						targetSubTab = "containers",
					})
				end
			end
		end

		-- 5. Nearly full bags (<= 4 free slots)
		if (char.bagSlots or 0) > 0 and (char.bagFree or 0) <= 4 then
			local free = char.bagFree or 0
			table.insert(alerts, {
				severity = (free == 0) and 1 or 2,
				tag = "BAGS",
				char = char,
				message = (free == 0) and "Bags are completely full!" or string.format("Only %d free bag %s left", free, free == 1 and "slot" or "slots"),
				targetSubTab = "containers",
			})
		end

		-- 6. Broken or low equipment durability
		local broken = char.brokenCount or 0
		if broken > 0 then
			table.insert(alerts, {
				severity = 1,
				tag = "REPAIR",
				char = char,
				message = string.format("%d equipped %s broken (0%%) — %d%% overall durability", broken, broken == 1 and "item is" or "items are", char.durability or 0),
				targetPage = "equipment",
			})
		elseif char.durability ~= nil and char.durability <= 30 then
			table.insert(alerts, {
				severity = 2,
				tag = "REPAIR",
				char = char,
				message = string.format("Equipped gear durability is low (%d%%) — repair soon", char.durability),
				targetPage = "equipment",
			})
		end

		-- 7. Rested XP alerts (below max level)
		if (char.level or 1) < maxLevel then
			local pct, _, maxRest, _, _, isFull = NS:GetCharacterRestedInfo(char)
			if maxRest > 0 and isFull then
				table.insert(alerts, {
					severity = 3,
					tag = "RESTED",
					char = char,
					message = string.format("Fully rested (%d%%) — ready to level!", pct),
					targetSubTab = "containers",
				})
			elseif not char.isResting and char.guid ~= NS:GetCurrentGUID() then
				table.insert(alerts, {
					severity = 3,
					tag = "RESTING",
					char = char,
					message = "Logged out outside a rested area (earning 1/4 rested XP)",
					targetSubTab = "containers",
				})
			end
		end
	end

	table.sort(alerts, function(a, b)
		if a.severity ~= b.severity then return a.severity < b.severity end
		if a.tag ~= b.tag then return a.tag < b.tag end
		return (a.char.name or "") < (b.char.name or "")
	end)

	return alerts
end

function NS:Print(msg)
	local hex = (NS.Theme and NS.Theme.ACCENT_HEX) or "ffd100"
	DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff%sAltTab|r: %s", hex, tostring(msg)))
end

-- Initialize SavedVariables
NS:RegisterEvent("ADDON_LOADED", function(_, loadedName)
	if loadedName ~= addonName then return end
	AltTabDB = AltTabDB or {}
	AltTabDB.characters = AltTabDB.characters or {}
	AltTabDB.settings = AltTabDB.settings or {}
	if AltTabDB.settings.minimapAngle == nil then AltTabDB.settings.minimapAngle = 215 end
	if AltTabDB.settings.showMinimap == nil then AltTabDB.settings.showMinimap = true end
	if AltTabDB.settings.showMinimapBadge == nil then AltTabDB.settings.showMinimapBadge = true end
	if AltTabDB.settings.showTooltips == nil then AltTabDB.settings.showTooltips = true end
	if AltTabDB.settings.showSkillUpTooltips == nil then AltTabDB.settings.showSkillUpTooltips = true end
	if AltTabDB.settings.showMailPicker == nil then AltTabDB.settings.showMailPicker = true end
	if AltTabDB.settings.theme == nil then AltTabDB.settings.theme = "blizzard" end
	if AltTabDB.settings.windowWidth == nil then AltTabDB.settings.windowWidth = 1040 end
	if AltTabDB.settings.windowHeight == nil then AltTabDB.settings.windowHeight = 660 end
	if AltTabDB.settings.sortKey == nil then AltTabDB.settings.sortKey = "level" end
	if AltTabDB.settings.sortAsc == nil then AltTabDB.settings.sortAsc = false end
	if AltTabDB.settings.brokerTextMode == nil then AltTabDB.settings.brokerTextMode = "alerts_gold" end
	if NS.ApplyTheme then NS:ApplyTheme(AltTabDB.settings.theme) end
	NS:Fire("DB_READY")
end)

-- Slash commands
SLASH_ALTTAB1 = "/alttab"
SLASH_ALTTAB2 = "/at"
SlashCmdList["ALTTAB"] = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "scan" then
		NS:ScanAll()
		NS:Print("Character data refreshed.")
	elseif msg == "minimap" then
		AltTabDB.settings.showMinimap = not AltTabDB.settings.showMinimap
		if NS.UpdateMinimapVisibility then NS:UpdateMinimapVisibility() end
		NS:Print("Minimap icon " .. (AltTabDB.settings.showMinimap and "shown." or "hidden."))
	elseif msg:match("^search%s+") then
		local query = msg:gsub("^search%s+", "")
		NS:OpenToSearch(query)
	else
		NS:ToggleUI()
	end
end
