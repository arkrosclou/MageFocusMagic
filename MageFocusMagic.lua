--[[ MageFocusMagic - who trades Focus Magic with whom (WoW 3.3.5a)

	One button. Left click casts Focus Magic on the mage the plan gave you,
	right click announces the whole plan, hovering shows it. A yellow border
	means your Focus Magic is not on that mage.

	The plan is built from what every client sees the same way (names and raid
	groups), so all mages running the addon get the same one. ]]

local FOCUS_MAGIC = 54646
local FM_NAME = GetSpellInfo(FOCUS_MAGIC) or "Focus Magic"
local FM_ICON = select(3, GetSpellInfo(FOCUS_MAGIC))
	or "Interface\\Icons\\Spell_Arcane_StudentOfMagic"

local ANNOUNCE_COOLDOWN = 1
local CHAT_LIMIT = 255

local db, button, border
local mages, groups = {}, {}
local target          -- { name, unit } of the mage you cast on, or nil
local lastAnnounce = 0
local moving = false

local function print_(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff69ccf0MageFocusMagic|r: " .. tostring(msg))
end

-- ---------------------------------------------------------------------------
-- the plan
-- ---------------------------------------------------------------------------
local function byName(a, b) return a.name < b.name end
local function byGroup(a, b)
	if a.group ~= b.group then return a.group < b.group end
	return a.name < b.name
end

-- offline mages are left out: they cannot cast anything
local function addMage(unit, group)
	local _, class = UnitClass(unit)
	local name = UnitName(unit)
	if class == "MAGE" and name and UnitIsConnected(unit) then
		mages[#mages + 1] = { name = name, unit = unit, group = group }
	end
end

local function collectMages()
	wipe(mages)
	local raid = GetNumRaidMembers()
	if raid > 0 then
		for i = 1, raid do
			local _, _, subgroup = GetRaidRosterInfo(i)
			addMage("raid" .. i, subgroup or 1)
		end
	else
		addMage("player", 1)
		for i = 1, GetNumPartyMembers() do addMage("party" .. i, 1) end
	end
end

-- Even number of mages: pairs inside a raid group first, then whoever is left
-- over is paired in group order.
local function pairByRaidGroup()
	table.sort(mages, byGroup)
	local rest = {}
	local i = 1
	while i <= #mages do
		local a, b = mages[i], mages[i + 1]
		if b and a.group == b.group then
			groups[#groups + 1] = { a.name, b.name }
			i = i + 2
		else
			rest[#rest + 1] = a.name
			i = i + 1
		end
	end
	for j = 1, #rest, 2 do
		groups[#groups + 1] = { rest[j], rest[j + 1] }
	end
end

-- Odd number: alphabetical pairs, and the last three form a ring.
local function pairByName()
	table.sort(mages, byName)
	local n = #mages
	for i = 1, n - 3, 2 do
		groups[#groups + 1] = { mages[i].name, mages[i + 1].name }
	end
	groups[#groups + 1] = { mages[n - 2].name, mages[n - 1].name, mages[n].name }
end

local function rebuild()
	collectMages()
	wipe(groups)
	target = nil
	if #mages < 2 then return end
	if #mages % 2 == 0 then pairByRaidGroup() else pairByName() end

	local me, targetName = UnitName("player")
	for _, g in ipairs(groups) do
		for i, name in ipairs(g) do
			if name == me then targetName = g[i % #g + 1] end
		end
	end
	for _, m in ipairs(mages) do
		if m.name == targetName then target = m end
	end
end

local function groupText(g)
	if #g == 2 then
		return g[1] .. " <> " .. g[2]
	end
	return table.concat(g, " > ") .. " > " .. g[1]
end

-- ---------------------------------------------------------------------------
-- chat
-- ---------------------------------------------------------------------------
-- "[Focus Magic]: Aaa <> Bbb | Ccc > Ddd > Eee > Ccc", split between trades
-- if a big raid does not fit into one message
local function planLines()
	local prefix = (GetSpellLink(FOCUS_MAGIC) or FM_NAME) .. ": "
	local lines, line = {}, nil
	for _, g in ipairs(groups) do
		local text = groupText(g)
		-- "||" prints as one "|"
		if line and #line + #text + 4 <= CHAT_LIMIT then
			line = line .. " || " .. text
		else
			if line then lines[#lines + 1] = line end
			line = prefix .. text
		end
	end
	if line then lines[#lines + 1] = line end
	return lines
end

local function announce()
	if #groups == 0 then
		print_("no other mage in the group")
		return
	end
	local t = GetTime()
	if t - lastAnnounce < ANNOUNCE_COOLDOWN then return end
	lastAnnounce = t
	local channel = GetNumRaidMembers() > 0 and "RAID" or "PARTY"
	for _, line in ipairs(planLines()) do
		SendChatMessage(line, channel)
	end
end

-- ---------------------------------------------------------------------------
-- the button
-- ---------------------------------------------------------------------------
local function showTooltip()
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:SetText("MageFocusMagic")
	if #groups == 0 then
		GameTooltip:AddLine("No other mage in the group", 0.7, 0.7, 0.7)
	end
	local me = UnitName("player")
	for _, g in ipairs(groups) do
		local mine = g[1] == me or g[2] == me or g[3] == me
		GameTooltip:AddLine(groupText(g), 1, mine and 0.82 or 1, mine and 0 or 1)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Left click: cast. Right click: announce.", 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

local function update()
	local owed = false
	if target then
		local name, _, _, _, _, _, _, caster = UnitBuff(target.unit, FM_NAME)
		owed = not (name and caster == "player")
	end
	if owed then border:Show() else border:Hide() end

	-- the game lets the aim be rewritten only out of combat
	if not InCombatLockdown() then
		button:SetAttribute("macrotext1",
			target and ("/cast [target=" .. target.name .. "] " .. FM_NAME) or "")
	end
end

local function refresh()
	rebuild()
	update()
end

local function stopMoving()
	if not moving then return end
	moving = false
	button:StopMovingOrSizing()
	local point, _, relative, x, y = button:GetPoint()
	db.point = { point, relative, x, y }
end

local function createButton()
	button = CreateFrame("Button", "MageFocusMagicButton", UIParent, "SecureActionButtonTemplate")
	button:SetFrameStrata("LOW")
	button:SetClampedToScreen(true)
	button:SetMovable(true)
	button:SetWidth(db.buttonSize)
	button:SetHeight(db.buttonSize)
	local p = db.point
	button:SetPoint(p[1], UIParent, p[2], p[3], p[4])

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	icon:SetTexture(FM_ICON)

	border = CreateFrame("Frame", nil, button)
	border:SetPoint("TOPLEFT", -2, 2)
	border:SetPoint("BOTTOMRIGHT", 2, -2)
	border:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
	border:SetBackdropBorderColor(1, 0.85, 0.1, 1)
	border:Hide()

	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetAttribute("type1", "macro")
	button:SetScript("PostClick", function(_, mouse)
		if mouse == "RightButton" then announce() end
	end)

	button:RegisterForDrag("LeftButton")
	button:SetScript("OnDragStart", function()
		if db.locked or InCombatLockdown() then return end
		moving = true
		button:StartMoving()
	end)
	button:SetScript("OnDragStop", stopMoving)
	button:SetScript("OnEnter", showTooltip)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- ---------------------------------------------------------------------------
-- slash command
-- ---------------------------------------------------------------------------
SLASH_MAGEFOCUSMAGIC1 = "/mfm"
SlashCmdList["MAGEFOCUSMAGIC"] = function(msg)
	if not db then
		print_("this addon only does something on a mage")
		return
	end
	local cmd, arg = string.match(string.lower(strtrim(msg or "")), "^(%S*)%s*(.*)$")
	local size = tonumber(arg)
	if cmd == "lock" or cmd == "unlock" then
		db.locked = cmd == "lock"
		print_("button " .. cmd .. "ed")
	elseif InCombatLockdown() and (cmd == "reset" or cmd == "size") then
		print_("not in combat")
	elseif cmd == "reset" then
		db.point = { "CENTER", "CENTER", 0, 0 }
		button:ClearAllPoints()
		button:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	elseif cmd == "size" and size and size >= 16 and size <= 64 then
		db.buttonSize = size
		button:SetWidth(size)
		button:SetHeight(size)
	else
		print_("commands: lock | unlock | reset | size 16-64")
	end
end

-- ---------------------------------------------------------------------------
-- events
-- ---------------------------------------------------------------------------
local driver = CreateFrame("Frame")
local since, dirty = 0, true

driver:SetScript("OnUpdate", function(_, dt)
	if not db then return end
	since = since + dt
	if since < 0.5 then return end
	since = 0
	if dirty then
		dirty = false
		refresh()
	else
		update()
	end
end)

driver:RegisterEvent("ADDON_LOADED")
driver:SetScript("OnEvent", function(self, event, arg1)
	if event == "PLAYER_REGEN_DISABLED" then
		stopMoving() -- the last moment a secure button may still be touched
	elseif event ~= "ADDON_LOADED" then
		dirty = true
	elseif arg1 == "MageFocusMagic" then
		self:UnregisterEvent("ADDON_LOADED")
		local _, class = UnitClass("player")
		if class ~= "MAGE" then return end

		MageFocusMagicDB = MageFocusMagicDB or {}
		db = MageFocusMagicDB
		db.point = db.point or { "CENTER", "CENTER", 0, 0 }
		db.buttonSize = db.buttonSize or 32
		db.iconSize, db.anchor = nil, nil -- settings of 1.x
		createButton()

		self:RegisterEvent("RAID_ROSTER_UPDATE")
		self:RegisterEvent("PARTY_MEMBERS_CHANGED")
		self:RegisterEvent("PARTY_MEMBER_DISABLE")
		self:RegisterEvent("PARTY_MEMBER_ENABLE")
		self:RegisterEvent("PLAYER_ENTERING_WORLD")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
	end
end)
