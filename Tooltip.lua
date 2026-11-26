local _, NS = ...

local function CountItemOnCharacter(char, targetID)
	local bags, bank, equipped, mail = 0, 0, 0, 0

	if char.bags then
		for _, bag in pairs(char.bags) do
			if bag.slots then
				for _, item in pairs(bag.slots) do
					if item.id == targetID then
						bags = bags + (item.count or 1)
					end
				end
			end
		end
	end

	if char.bank then
		for _, bag in pairs(char.bank) do
			if bag.slots then
				for _, item in pairs(bag.slots) do
					if item.id == targetID then
						bank = bank + (item.count or 1)
					end
				end
			end
		end
	end

	if char.equipment then
		for _, item in pairs(char.equipment) do
			if item.id == targetID then
				equipped = equipped + 1
			end
		end
	end

	if char.mails then
		for _, m in ipairs(char.mails) do
			if m.attachments then
				for _, att in ipairs(m.attachments) do
					if att.id == targetID then
						mail = mail + (att.count or 1)
					end
				end
			end
		end
	end

	return bags, bank, equipped, mail, (bags + bank + equipped + mail)
end

local function AddItemCountsToTooltip(tooltip, data)
	if not AltTabDB or not AltTabDB.settings or not AltTabDB.settings.showTooltips then return end
	if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
	if not data or not data.id then return end

	local targetID = data.id
	local chars = NS:GetSortedCharacters("name", true)
	local lines = {}
	local grandTotal = 0

	for _, char in ipairs(chars) do
		local bags, bank, equipped, mail, total = CountItemOnCharacter(char, targetID)
		if total > 0 then
			grandTotal = grandTotal + total
			local parts = {}
			if bags > 0 then table.insert(parts, "Bags: |cff00d99b" .. bags .. "|r") end
			if bank > 0 then table.insert(parts, "Bank: |cff00d99b" .. bank .. "|r") end
			if equipped > 0 then table.insert(parts, "Equipped: |cff00d99b" .. equipped .. "|r") end
			if mail > 0 then table.insert(parts, "Mail: |cff00d99b" .. mail .. "|r") end
			table.insert(lines, {
				left = NS:ColorizeClass(char.name, char.classFile),
				right = string.format("|cffffb347%d|r |cff99a5b8(%s)|r", total, table.concat(parts, ", ")),
			})
		end
	end

	if #lines == 0 then return end

	tooltip:AddLine(" ")
	for _, entry in ipairs(lines) do
		tooltip:AddDoubleLine(entry.left, entry.right)
	end
	if #lines > 1 then
		tooltip:AddDoubleLine("|cff00d99bTotal Owned|r", "|cffffffff" .. grandTotal .. "|r")
	end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, AddItemCountsToTooltip)
end
