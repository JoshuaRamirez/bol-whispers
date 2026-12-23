-- Settings.lua: one page in the game's Settings (Options > AddOns > BoL Whispers), opened also by the window's
-- Settings button and /bolw settings. Every setting is a visible control (his rule).
local _, NS = ...
local BW, L = NS.BW, NS.L

local Settings = {}
NS.Settings = Settings
BW.Settings = Settings

--- The checkboxes, in the order they show: setting key, label key, tooltip key.
Settings.CHECKS = {
	{ "sound", "SET_SOUND", "SET_SOUND_TIP" },
	{ "flash", "SET_FLASH", "SET_FLASH_TIP" },
	{ "alertLeads", "SET_ALERT_LEADS", "SET_ALERT_LEADS_TIP" },
	{ "hideInCombat", "SET_HIDE_COMBAT", "SET_HIDE_COMBAT_TIP" },
	{ "keepGuild", "SET_KEEP_GUILD", "SET_KEEP_GUILD_TIP" },
	{ "focusReply", "SET_FOCUS_REPLY", "SET_FOCUS_REPLY_TIP" },
	-- The list's order, not a filter: it was the "Unread first" button over the list until 2026-12-19.
	{ "unreadFirst", "SET_UNREAD_FIRST", "SET_UNREAD_FIRST_TIP" },
}

--- How a days choice reads: "30 days", or "Always" for 0.
function Settings.DaysText(days)
	if days == 0 then return L["FOREVER"] end
	return L["DAYS"]:format(days)
end

--- Sets one setting and lets everything that reads it know.
function Settings.Set(key, value)
	local s = BW.db.settings
	if type(value) ~= type(BW.DEFAULTS[key]) then return false end
	s[key] = value
	if key == "focusReply" then s.focusReplyChosen = true end
	-- "Keep whispers for" and "Always keep guild whispers" remove nothing here: old lines go at the next login, as the
	-- tip says, so a wrong pick can be put right before anything is lost.
	if key == "unreadFirst" and NS.UI and NS.UI.OrderChanged then
		NS.UI.OrderChanged()
	elseif NS.UI and NS.UI.Refresh then
		NS.UI.Refresh()
	end
	Settings.Draw()
	return true
end

local function tooltip(widget, text)
	widget:SetScript("OnEnter", function(self)
		local tip = _G.GameTooltip
		if not tip then return end
		tip:SetOwner(self, "ANCHOR_RIGHT")
		tip:AddLine(text, 1, 1, 1, true)
		tip:Show()
	end)
	widget:SetScript("OnLeave", function() if _G.GameTooltip then _G.GameTooltip:Hide() end end)
end

function Settings.Build()
	if Settings.panel or not BW.db or BW.db.newer then return end
	local Style = NS.Style
	local p = CreateFrame("Frame", "BoLWhispersSettings", _G.UIParent)
	p:SetSize(620, 420)
	p:Hide()
	p.name = L["TITLE"]

	local contentTop = Style.PageHeader(p, L["SET_HEAD"] .. "  " .. Style.Hex("muted") .. BW.ReadVersion() .. "|r")
	p.head = p.pageTitle

	local intro = Style.Text(p, "BODY", L["SET_INTRO"], nil, "ARTWORK")
	intro:SetPoint("TOPLEFT", p, "TOPLEFT", 16, contentTop)
	intro:SetWidth(588)
	intro:SetWordWrap(true)
	p.intro = intro

	p.checks = {}
	local prev = intro
	local checkGap = math.max(6, Style.LinesHeight(1, "LABEL", 24) - 20)
	for i, def in ipairs(Settings.CHECKS) do
		local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
		cb:SetSize(24, 24)
		cb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", i == 1 and -2 or 0, i == 1 and -10 or -checkGap)
		cb.key = def[1]
		local label = Style.Text(p, "LABEL", L[def[2]], nil, "ARTWORK")
		label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
		label:SetWidth(562)
		label:SetWordWrap(true)
		cb.label = label
		cb:SetScript("OnClick", function(self) Settings.Set(self.key, self:GetChecked() and true or false) end)
		tooltip(cb, L[def[3]])
		p.checks[#p.checks + 1] = cb
		prev = cb
	end

	local daysLabel = Style.Text(p, "LABEL", L["SET_KEEP_DAYS"], nil, "ARTWORK")
	daysLabel:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 4, -12)
	local days = CreateFrame("Button", nil, p, "UIMenuButtonStretchTemplate")
	days:SetSize(110, 22)
	days:SetPoint("LEFT", daysLabel, "RIGHT", 10, 0)
	days:SetScript("OnClick", function(self)
		local menu = _G.MenuUtil
		if type(menu) ~= "table" or type(menu.CreateContextMenu) ~= "function" then return end
		pcall(menu.CreateContextMenu, self, function(_, root)
			for _, d in ipairs(BW.DAYS_CHOICES) do
				root:CreateButton(Settings.DaysText(d), function() Settings.Set("keepDays", d) end)
			end
		end)
	end)
	tooltip(days, L["SET_KEEP_DAYS_TIP"])
	p.daysLabel, p.days = daysLabel, days

	p:SetScript("OnShow", function() Settings.Draw() end)
	Settings.panel = p

	local S = _G.Settings
	if type(S) == "table" and type(S.RegisterCanvasLayoutCategory) == "function" then
		local ok, category = pcall(S.RegisterCanvasLayoutCategory, p, L["TITLE"])
		if ok and category then
			pcall(S.RegisterAddOnCategory, category)
			Settings.category = category
		end
	end
	Settings.Draw()
end

function Settings.Draw()
	local p = Settings.panel
	if not p then return end
	local s = BW.db.settings
	for _, cb in ipairs(p.checks) do cb:SetChecked(s[cb.key] == true) end
	if NS.UI and NS.UI.FitText then NS.UI.FitText(p.days, Settings.DaysText(s.keepDays), 110) end
end

--- Opens the page in the game's Settings.
function Settings.Open()
	-- Not in combat: the game does not open the options window in a fight (GuildPolls' CANT_OPEN_COMBAT). Nothing is
	-- called; he types it again after the fight.
	if type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown() then
		NS.Print(L["CANT_OPEN_COMBAT"])
		return false
	end
	local S = _G.Settings
	local c = Settings.category
	if not c or type(S) ~= "table" or type(S.OpenToCategory) ~= "function" then return false end
	local id = type(c.GetID) == "function" and c:GetID() or c.ID
	pcall(S.OpenToCategory, id)
	return true
end
