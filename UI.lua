-- UI.lua: the button with the count, and the window: the views across the top, the two-row sort and filter bar,
-- the conversations on the left with a visible scrollbar and position readout, the thread and an answer box on
-- the right. Blizzard's own frame templates and font objects only (zero pixel sizes so 100%-150% Text Size scales
-- cleanly across all five languages), nothing of WIM's look.
--
-- His rule: a mode he must turn on gets a visible control, never only a slash command. The button is always on
-- the minimap (drag it around the edge; a right-click opens the settings); /bolw does the same as clicking it; the views are tabs; the settings have a button.
--
-- The guild lead, 2026-11-30: "in whispers i need a ux upgrade too many clicks of the same type. i also want a new
-- feature for filtering by who is online or not and an indicator like a dot in the name list and something else in
-- the chat area." So: picking a conversation puts the cursor in the reply box and sending keeps it there; Up and
-- Down in the box move between conversations and Tab jumps to the next unread; a row's read/unread is one click on
-- the button that shows when the pointer is over it; Mark all read (with Undo) does a whole list at once; All |
-- Online | Offline are one click each; each row has a presence dot, and the thread a presence badge, a notice over
-- the reply box when they are offline, and a line when they come or go. Forever/Docs/bol-whispers/
-- 02-click-audit-and-presence.md counts the clicks before and after.
local _, NS = ...
local BW, L = NS.BW, NS.L
local Views = NS.Views

-- ---------------------------------------------------------------------------
-- Standalone Style mirror: exact 8 Blizzard font-object roles + semantic tints
-- (mirrors GuildKeeper's UI/Style.lua with zero ## Dependencies).
-- ---------------------------------------------------------------------------

local Style = {}
NS.Style = Style
BW.Style = Style

Style.ROLES = {
	PAGE_TITLE     = { font = "GameFontHighlightHuge" },
	SECTION_HEADER = { font = "GameFontHighlightLarge" },
	LABEL          = { font = "GameFontNormal" },
	BODY           = { font = "GameFontHighlight" },
	INPUT          = { font = "ChatFontNormal" },
	HINT           = { font = "GameFontHighlightSmall", color = { 0.6, 0.85, 1.0 } },
	MUTED          = { font = "GameFontDisable" },
	WARN           = { font = "GameFontNormal", color = { 1.0, 0.45, 0.45 } },
}

Style.TINTS = {
	tip     = { 0.7, 0.7, 0.7 },
	preview = { 0.6, 0.85, 1.0 },
	warn    = { 1.0, 0.45, 0.45 },
	promote = { 0.35, 0.90, 0.45 },
	demote  = { 1.0, 0.72, 0.25 },
	remove  = { 1.0, 0.45, 0.45 },
	-- His words, 2026-12-02: "the blue and yellow is confusing", then "actually swap the colors". Sky blue is
	-- unread (the row's bar, its name and count, the tabs' counts, the button's glow); gold is read but not yet
	-- answered (the bar only, the name stays white); read and answered has no bar. Gold stays the game's own for
	-- titles and lit toggles; the selected row is a neutral band, so it never reads as either.
	unread  = { 0.45, 0.78, 1.0 },
	waiting = { 1.0, 0.82, 0.0 },
	gold    = { 1.0, 0.82, 0.0 },
	muted   = { 0.55, 0.55, 0.55 },
}

Style.DISABLED = { 0.5, 0.5, 0.5 }
Style.TITLE_X = 7
Style.TITLE_Y = 22
Style.RULE_Y = 50
Style.CONTENT_GAP = 12
Style.DIVIDER_ATLAS = "Options_HorizontalDivider"

--- Returns a WoW colour escape sequence for a semantic tint name, or "" if unknown.
function Style.Hex(tintName)
	local c = tintName and Style.TINTS[tintName]
	if not c then return "" end
	local r = math.floor(c[1] * 255 + 0.5)
	local g = math.floor(c[2] * 255 + 0.5)
	local b = math.floor(c[3] * 255 + 0.5)
	return ("|cff%02x%02x%02x"):format(r, g, b)
end

--- Active font height of `roleName`, falling back when outside the game.
function Style.FontSize(roleName, fallback)
	local role = Style.ROLES[roleName] or Style.ROLES.BODY
	local object = rawget(_G, role.font)
	if object and object.GetFont then
		local _, s = object:GetFont()
		local n = tonumber(s)
		if n and n > 0 then return n end
	end
	return fallback or 12
end

local function styleColour(role, tint)
	local t = tint and Style.TINTS[tint]
	if t then return t end
	if role.color then return role.color end
	local object = rawget(_G, role.font)
	if object and object.GetTextColor then
		local r, g, b = object:GetTextColor()
		if r then return { r, g, b } end
	end
	return nil
end

function Style.Apply(fs, roleName, tint)
	local role = Style.ROLES[roleName]
	if not (fs and role) then return fs end
	if fs.SetFontObject then
		local object = rawget(_G, role.font)
		fs:SetFontObject(object or role.font)
	end
	local c = styleColour(role, tint)
	if c and fs.SetTextColor then fs:SetTextColor(c[1], c[2], c[3]) end
	fs.styleRole, fs.styleTint = roleName, tint
	return fs
end

function Style.Text(parent, roleName, text, tint, layer)
	local valid = Style.ROLES[roleName] and roleName or "BODY"
	local role = Style.ROLES[valid]
	local fs = parent:CreateFontString(nil, layer or "OVERLAY", role.font)
	Style.Apply(fs, valid, tint)
	if fs.SetJustifyH then fs:SetJustifyH("LEFT") end
	if text then fs:SetText(text) end
	return fs
end

function Style.LinesHeight(lines, roleName, least)
	local size = Style.FontSize(roleName, 0)
	return math.max(least or 0, math.ceil(lines * size * 1.15 + 6))
end

function Style.Rule(parent)
	local rule = parent:CreateTexture(nil, "ARTWORK")
	local textures = rawget(_G, "C_Texture")
	local info = textures and textures.GetAtlasInfo and textures.GetAtlasInfo(Style.DIVIDER_ATLAS)
	if info and rule.SetAtlas then
		rule:SetAtlas(Style.DIVIDER_ATLAS)
		rule:SetHeight(math.max(1, info.height or 2))
	else
		if rule.SetColorTexture then rule:SetColorTexture(1.0, 0.82, 0.0, 0.3) end
		rule:SetHeight(1)
	end
	return rule
end

function Style.PageHeader(frame, title)
	local fs = Style.Text(frame, "PAGE_TITLE", title or "", nil, "ARTWORK")
	if fs.SetWordWrap then fs:SetWordWrap(false) end
	fs:SetPoint("TOPLEFT", frame, "TOPLEFT", Style.TITLE_X, -Style.TITLE_Y)
	fs:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Style.TITLE_X, -Style.TITLE_Y)
	local h = fs.GetStringHeight and fs:GetStringHeight() or 0
	local ruleY = math.max(Style.RULE_Y, math.ceil(Style.TITLE_Y + (tonumber(h) or 0) + 6))
	local rule = Style.Rule(frame)
	rule:SetPoint("TOPLEFT", frame, "TOPLEFT", Style.TITLE_X, -ruleY)
	rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Style.TITLE_X, -ruleY)
	frame.pageTitle, frame.pageRule = fs, rule
	frame.contentTop = -(ruleY + Style.CONTENT_GAP)
	return frame.contentTop
end

-- ---------------------------------------------------------------------------
-- Window layout constants and state
-- ---------------------------------------------------------------------------

local UI = {}
NS.UI = UI
BW.UI = UI

local W = 780
local TABS_Y, BAR1_Y, BAR2_Y = -30, -58, -84
local TOP = 112 -- the list and the thread start this far below the top
local LIST_W = 236
local ROWS = 10
local DOT = 12 -- the presence dot beside a name

UI.offset = 0
UI.selected = nil
UI.stickyKey = nil
UI.unreadOnly = false -- the Unread filter, this session only, as Unanswered is
UI.unreadCount = 0
UI.unansweredOnly = false
UI.unansweredCount = 0
UI.syncingSlider = false
UI.combatHidden = false
UI.undo = nil -- what Mark all read changed (key -> unread), until Undo or the list changes
UI.drafts = {} -- key -> what he had typed to them and not sent, this session: a switch never carries it to another
UI.sent = {} -- key -> { { text, t }, ... }: the words handed to the game for them, oldest first, until it answers
UI.navOrder = nil -- the list's order when Up / Down began, so Down then Up comes back though the list re-sorts
UI.presenceCounts = nil

--- When a line was said, short: the time today, else month-day and time.
function UI.When(t, now)
	now = now or time()
	if date("%Y-%m-%d", t) == date("%Y-%m-%d", now) then return date("%H:%M", t) end
	return date("%m-%d %H:%M", t)
end

--- The minimap icon's two tooltip lines: unread from people online (the number on the icon), and unread from
--- everyone; each in sky blue when it is not zero.
function UI.ButtonText(online, total)
	local function line(key, n)
		local text = L[key]:format(n or 0)
		if n and n > 0 then return Style.Hex("unread") .. text .. "|r" end
		return text
	end
	return line("BUTTON_ONLINE", online), line("BUTTON_TOTAL", total)
end

--- One line of the thread. With `linked`, their name is a link a shift-click puts in chat.
function UI.ThreadLine(name, r, now, linked)
	local grey, gold = Style.Hex("muted"), Style.Hex("gold")
	local who = r.out and (grey .. L["ME"] .. "|r") or (gold .. name .. "|r")
	if linked and not r.out then who = "|H" .. UI.NAME_LINK .. "|h" .. who .. "|h" end
	return ("%s[%s]|r %s: %s"):format(grey, UI.When(r.t, now), who, r.text)
end

--- What a row says under the name: who they are to him, then the last words.
function UI.Who(item)
	if item.kind == "bn" then return L["KIND_BN"] end
	if item.guild then
		if item.member then return item.rank or "" end
		if BW.members ~= nil then return L["LEFT_GUILD"] end
		return ""
	end
	if item.views.leads then return L["KIND_LEAD"] end
	if item.views.friends then return L["KIND_FRIEND"] end
	return ""
end

function UI.RowDetail(item)
	local who = UI.Who(item)
	local last = item.lastLine and ((item.lastLine.out and (L["ME"] .. ": ") or "") .. item.lastLine.text) or ""
	if who ~= "" and last ~= "" then return who .. " - " .. last end
	return who ~= "" and who or last
end

-- ---------------------------------------------------------------------------
-- Presence, as the list and the thread show it
-- ---------------------------------------------------------------------------

UI.SOURCE_TEXT = { guild = "SRC_GUILD", friend = "SRC_FRIEND", group = "SRC_GROUP", bn = "SRC_BN",
	whisper = "SRC_WHISPER", notice = "SRC_NOTICE", notfound = "SRC_NOTFOUND" }

--- The game's own friends-list status icons (its globals when it has them).
UI.DOTS = {
	online = { "FRIENDS_TEXTURE_ONLINE", "Interface\\FriendsFrame\\StatusIcon-Online" },
	afk = { "FRIENDS_TEXTURE_AFK", "Interface\\FriendsFrame\\StatusIcon-Away" },
	dnd = { "FRIENDS_TEXTURE_DND", "Interface\\FriendsFrame\\StatusIcon-DnD" },
	offline = { "FRIENDS_TEXTURE_OFFLINE", "Interface\\FriendsFrame\\StatusIcon-Offline" },
}

--- How long ago, short: "just now", "18 min ago", "3 h ago", "2 d ago".
function UI.Ago(t, now)
	local s = math.max(0, now - t)
	if s < 60 then return L["AGO_NOW"] end
	if s < 3600 then return L["AGO_MIN"]:format(math.floor(s / 60)) end
	if s < 86400 then return L["AGO_HOUR"]:format(math.floor(s / 3600)) end
	return L["AGO_DAY"]:format(math.floor(s / 86400))
end

--- A presence in one line: "Online - Guild - Elwynn Forest - Level 60", "AFK - Friends", "Offline - Guild - Last
--- seen 18 min ago", "Status unknown".
function UI.PresenceText(p, now)
	local parts = {}
	if p.state == "online" then
		parts[1] = (p.afk and L["PRESENCE_AFK"]) or (p.dnd and L["PRESENCE_DND"]) or L["PRESENCE_ONLINE"]
	elseif p.state == "offline" then
		parts[1] = L["PRESENCE_OFFLINE"]
	else
		parts[1] = L["PRESENCE_UNKNOWN"]
	end
	if p.state ~= "unknown" and UI.SOURCE_TEXT[p.source] then parts[#parts + 1] = L[UI.SOURCE_TEXT[p.source]] end
	if p.state == "online" then
		if p.zone then parts[#parts + 1] = p.zone end
		if p.level then parts[#parts + 1] = L["LEVEL"]:format(p.level) end
	elseif p.seen then
		parts[#parts + 1] = L["LAST_SEEN"]:format(UI.Ago(p.seen, now))
	end
	return table.concat(parts, " - ")
end

--- The tint a presence reads in: green online, amber away or busy, light grey offline, dim unknown.
function UI.PresenceTint(p)
	if p.state == "online" then return (p.afk or p.dnd) and "demote" or "promote" end
	if p.state == "offline" then return "tip" end
	return "muted"
end

--- The dot for a presence: its texture, its alpha, and which it is (online, afk, dnd, offline, unknown). Unknown is
--- the offline dot, faint and grey, so it never reads as a confirmed offline.
function UI.Dot(p)
	local kind = "offline"
	if p.state == "online" then kind = (p.afk and "afk") or (p.dnd and "dnd") or "online" end
	local d = UI.DOTS[kind]
	local path = _G[d[1]]
	if type(path) ~= "string" then path = d[2] end
	if p.state == "unknown" then return path, 0.3, "unknown" end
	return path, 1, kind
end

--- A label that widens its button to hold it (>= 16px horizontal padding for 125% Text Size).
local function fitText(button, text, min)
	button:SetText(text)
	local fs = button:GetFontString()
	local w = fs and fs:GetStringWidth() or 0
	button:SetWidth(math.max(min, math.ceil(w + 20)))
end
UI.FitText = fitText

--- The number on the minimap icon: nothing at none, and no wider than three digits and a plus.
function UI.CountText(unread)
	if not unread or unread <= 0 then return "" end
	return unread > 999 and "999+" or tostring(unread)
end

function UI.SetCount(unread, total)
	UI.button.unread, UI.button.unreadTotal = unread, total
	UI.button.count:SetText(UI.CountText(unread))
	UI.button.plate:SetShown(unread > 0)
end

local function savePoint(f, slot)
	local point, _, relPoint, x, y = f:GetPoint(1)
	if point then BW.db.settings[slot] = { point, relPoint, x, y } end
end

local function restorePoint(f, slot, default)
	local p = BW.db.settings[slot]
	f:ClearAllPoints()
	if type(p) == "table" and type(p[1]) == "string" then
		f:SetPoint(p[1], _G.UIParent, p[2], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
	else
		f:SetPoint(default[1], _G.UIParent, default[2], default[3], default[4])
	end
end

local function hideTip() if _G.GameTooltip then _G.GameTooltip:Hide() end end

local function tooltip(widget, text, title)
	widget:SetScript("OnEnter", function(self)
		local tip = _G.GameTooltip
		if not tip then return end
		tip:SetOwner(self, "ANCHOR_TOP")
		if title then tip:AddLine(title, 1, 0.82, 0) end
		tip:AddLine(type(text) == "function" and text() or text, 1, 1, 1, true)
		tip:Show()
	end)
	widget:SetScript("OnLeave", hideTip)
end

-- ---------------------------------------------------------------------------
-- Shift-click on a name
-- ---------------------------------------------------------------------------
-- The guild lead, 2026-12-02: "i want to be able to shift click on their names". A name in the list, over the
-- thread and at the start of their lines: shift-click puts it in the chat he is typing, as GuildKeeper's whisper
-- window and other addons do. Where it goes: this window's own reply box when the keys are in it, else the game's
-- open chat box (through the game's own call, reached as _G.X), else a line says to open one. A plain click is
-- untouched. Never a /who: only the name is written.

--- The name shift-click writes: a character's, without the suffix. Nil for a Battle.net friend (the name the game
--- shows is a protected string an addon may not read, and a BattleTag is no name chat can use) and for anything
--- the game hid.
function UI.ChatName(key)
	local c = key and BW.db.convs[key]
	if not c or c.kind == "bn" then return nil end
	local shown = BW.Display((Views.Name(key, c))) -- "?" for a name the game hid, or none
	if shown == "?" then return nil end
	return shown
end

--- Whether the Shift key is down (false where the game does not say).
function UI.ShiftDown()
	local down = _G.IsShiftKeyDown
	return type(down) == "function" and BW.Clear(down()) == true
end

--- The game's chat call `name` (ChatFrameUtil's on newer clients, the ChatEdit_ global on older), or nil.
local function chatCall(newer, older)
	local util = _G.ChatFrameUtil
	local fn = type(util) == "table" and util[newer] or nil
	if type(fn) ~= "function" then fn = _G[older] end
	return type(fn) == "function" and fn or nil
end

--- Puts the name of `key`'s conversation in the chat he is typing. True when it went in.
function UI.InsertName(key)
	local name = UI.ChatName(key)
	if not name then return false end
	local f = UI.frame
	local box = f and f.box
	if box and box:IsShown() and box:HasFocus() then
		box:Insert(name)
		return true
	end
	local active, insert = chatCall("GetActiveWindow", "ChatEdit_GetActiveWindow"),
		chatCall("InsertLink", "ChatEdit_InsertLink")
	if not (active and insert) then return false end -- a client without the calls: nothing to say
	if active() then return insert(name) ~= false end
	NS.Print(L["NAME_OPEN_CHAT"])
	return false
end

--- An item, spell or quest shift-clicked anywhere in the game goes into the reply box while it has the keys, as it does
--- into the game's own chat box. Runs after the game's own call: when that put the link in a chat box, that box has
--- taken the keys and nothing more is done.
function UI.TakeLink(link)
	local box = UI.frame and UI.frame.box
	if type(link) ~= "string" or BW.IsSecret(link) or not (box and box:IsShown() and box:HasFocus()) then return false end
	box:Insert(link)
	return true
end

--- Listens for those links (once).
local function hearLinks()
	local hook, util = _G.hooksecurefunc, _G.ChatFrameUtil
	if type(hook) ~= "function" then return end
	if type(util) == "table" and type(util.InsertLink) == "function" then
		hook(util, "InsertLink", UI.TakeLink)
	elseif type(_G.ChatEdit_InsertLink) == "function" then
		hook("ChatEdit_InsertLink", UI.TakeLink)
	end
end

--- A shift-click on a character's name: true when it was one (the name went in, a line said how, or the client has
--- no chat call to put it in), so the caller does nothing else; false for any other click, which then does what it
--- always did.
function UI.NameClick(key, button)
	if button ~= nil and button ~= "LeftButton" then return false end
	if not UI.ShiftDown() or not UI.ChatName(key) then return false end
	UI.InsertName(key)
	return true
end

--- The link a thread line's name is wrapped in, so a shift-click on it can be heard.
UI.NAME_LINK = "addon:BoLWhispers:name"

-- The links in someone's words that have a tip of their own.
UI.TIP_LINKS = { item = true, spell = true, quest = true, enchant = true, achievement = true, currency = true }

--- Whether `link` ("item:1234:0") is one the game's own tip can show.
function UI.IsTipLink(link)
	return type(link) == "string" and UI.TIP_LINKS[link:match("^(%a+):") or ""] == true
end

--- The tip of an item, spell or quest linked in the thread, at the cursor.
function UI.LinkTip(owner, link)
	local tip = _G.GameTooltip
	if not (tip and type(tip.SetHyperlink) == "function") then return end
	tip:SetOwner(owner, "ANCHOR_CURSOR")
	if pcall(tip.SetHyperlink, tip, link) then tip:Show() else tip:Hide() end
end

--- A click on such a link does what it does in the chat window: opens it, or with Shift puts it in the chat.
function UI.LinkClick(link, text, button)
	if type(_G.SetItemRef) == "function" then pcall(_G.SetItemRef, link, text, button) end
end

--- The tip over a name: the name, and what shift-click does with it.
function UI.NameTip(owner, key, anchor)
	local name = UI.ChatName(key)
	local tip = _G.GameTooltip
	if not (name and tip) then return end
	tip:SetOwner(owner, anchor or "ANCHOR_TOP")
	tip:AddLine(name, 1, 0.82, 0)
	tip:AddLine(L["NAME_SHIFT_TIP"], 1, 1, 1, true)
	tip:Show()
end

--- Fits the button over the thread's heading to the name alone (not the rank after it); none for a Battle.net
--- friend, whose name shift-click does not write.
function UI.SizeHeadName(f, name, bn)
	local b = f.headName
	if bn or type(name) ~= "string" or BW.IsSecret(name) then
		b:Hide()
		return
	end
	local measure = f.headMeasure
	measure:SetText(name)
	local w = measure.GetStringWidth and measure:GetStringWidth() or 0
	b:SetWidth(math.max(DOT, math.min(f.head:GetWidth(), math.ceil(tonumber(w) or 0) + 4)))
	b:Show()
end

-- ---------------------------------------------------------------------------
-- The view in use
-- ---------------------------------------------------------------------------

--- The view the list shows. The Guild view, the default, shows All for someone in no guild, so a stranger's
--- first look is never an empty window (the setting itself is not changed).
function UI.View()
	local v = BW.db.settings.view
	local inGuild = type(_G.IsInGuild) == "function" and BW.Clear(_G.IsInGuild())
	if v == "guild" and not inGuild then return "all" end
	if not Views.IsOffered(BW.db, v) then return "all" end -- its tab is not there to leave it by
	return v
end

function UI.Options()
	local s = BW.db.settings
	return {
		presence = s.presence,
		view = UI.View(),
		sort = s.sort.field,
		desc = s.sort.desc,
		field = s.filter.field,
		text = s.filter.text,
		unreadFirst = s.unreadFirst,
		stickyKey = UI.stickyKey,
		unreadOnly = UI.unreadOnly,
		unansweredOnly = UI.unansweredOnly,
	}
end

local function changedView()
	UI.stickyKey = nil
	UI.offset = 0
	UI.undo = nil -- Undo belongs to the list it acted on
	UI.navOrder = nil
	UI.Refresh()
end

function UI.PickView(view)
	if not BW.VIEW[view] then return end
	BW.db.settings.view = view
	changedView()
end

function UI.FieldName(field) return L["FIELD_" .. field:upper()] end

--- The direction toggler's tip: what descending or ascending means for the field in use (2026-12-01, his words:
--- "a generic sort direction toggler").
function UI.DirTip(field, desc)
	if field == "name" then return desc and L["DIR_DESC_NAME"] or L["DIR_ASC_NAME"] end
	return desc and L["DIR_DESC_TIME"] or L["DIR_ASC_TIME"]
end

UI.DIR_DOWN = "Interface\\Buttons\\Arrow-Down-Up"
UI.DIR_UP = "Interface\\Buttons\\Arrow-Up-Up"
UI.TO_END = "Interface\\ChatFrame\\UI-ChatIcon-ScrollEnd-Up"
UI.DROP_ARROW = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up"

--- Picks the sort field. The direction is generic: it is kept, never reset to the field's own default.
function UI.PickSort(field)
	if not BW.FIELD[field] then return end
	BW.db.settings.sort.field = field
	changedView()
end

--- Sets the direction: true descending (newest / Z to A), false ascending (oldest / A to Z), for any field.
function UI.PickDir(desc)
	if type(desc) ~= "boolean" then return end
	BW.db.settings.sort.desc = desc
	changedView()
end

function UI.ToggleDir()
	UI.PickDir(not BW.db.settings.sort.desc)
end

--- The Unread button: a filter, only conversations with something unread (2026-12-19, his words: "these are
--- supposed to be filters, not sorters"). The order setting it used to switch is on the settings page.
function UI.ToggleUnread()
	UI.unreadOnly = not UI.unreadOnly
	changedView()
end

--- The settings page changed how the list is ordered: nothing stays pinned from the order it had.
function UI.OrderChanged()
	changedView()
end

function UI.ToggleUnanswered()
	UI.unansweredOnly = not UI.unansweredOnly
	changedView()
end

--- All | Online | Offline: one click each.
function UI.PickPresence(want)
	if not BW.PRESENCE_FILTER[want] then return end
	BW.db.settings.presence = want
	changedView()
end

function UI.PickFilter(field)
	if not BW.FIELD[field] then return end
	BW.db.settings.filter.field = field
	changedView()
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

-- THE MINIMAP ICON (0.7.0; until then a wide "Whispers (119)" button floating over the world). The guild lead,
-- 2026-12-23: "this should be a minimap icon". Drawn on the same measures as GuildKeeper's own (its UI/Minimap.lua):
-- on Classic and Forever the hole of the 53x53 tracking ring is centred at (16, -15) from the button's top left.
-- Its place is an angle around the minimap, not a point on the screen: the minimap moves and changes size.
UI.ICON = "Interface\\Icons\\INV_Letter_15"

-- LibDBIcon-1.0's minimapShapes: which quarters of each map shape are round (1 bottom right, 2 bottom left,
-- 3 top right, 4 top left).
local ROUND_QUADRANTS = {
	["ROUND"] = { true, true, true, true }, ["SQUARE"] = { false, false, false, false },
	["CORNER-TOPLEFT"] = { false, false, false, true }, ["CORNER-TOPRIGHT"] = { false, false, true, false },
	["CORNER-BOTTOMLEFT"] = { false, true, false, false }, ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
	["SIDE-LEFT"] = { false, true, false, true }, ["SIDE-RIGHT"] = { true, false, true, false },
	["SIDE-TOP"] = { false, false, true, true }, ["SIDE-BOTTOM"] = { true, true, false, false },
	["TRICORNER-TOPLEFT"] = { false, true, true, true }, ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
	["TRICORNER-BOTTOMLEFT"] = { true, true, false, true }, ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

--- Puts the icon at its angle on the minimap's edge, by the map's size and shape (LibDBIcon-1.0's rule).
function UI.PlaceButton(angle)
	local b, map = UI.button, _G.Minimap
	if not (b and map) then return end
	local w, h = map:GetWidth(), map:GetHeight()
	local rx = (type(w) == "number" and w > 0) and w / 2 + 5 or 80
	local ry = (type(h) == "number" and h > 0) and h / 2 + 5 or 80
	local a = math.rad(angle)
	local x, y, q = math.cos(a), math.sin(a), 1
	if x < 0 then q = q + 1 end
	if y > 0 then q = q + 2 end
	local shapeOf = rawget(_G, "GetMinimapShape")
	local shape = shapeOf and shapeOf() or "ROUND"
	if (ROUND_QUADRANTS[shape] or ROUND_QUADRANTS["ROUND"])[q] then
		x, y = x * rx, y * ry
	else
		local dx, dy = math.sqrt(2 * rx ^ 2) - 10, math.sqrt(2 * ry ^ 2) - 10
		x, y = math.max(-rx, math.min(x * dx, rx)), math.max(-ry, math.min(y * dy, ry))
	end
	b:ClearAllPoints()
	b:SetPoint("CENTER", map, "CENTER", x, y)
end

--- The map was resized: place the icon again, on the next frame, when whoever resized it has also set its shape.
--- An icon that another addon has moved into its own frame is left there.
local function mapResized()
	local function place()
		local parent = UI.button:GetParent()
		if parent and parent ~= _G.Minimap then return end
		UI.PlaceButton(BW.db.settings.minimapAngle)
	end
	local timer = _G.C_Timer
	if timer and timer.After then timer.After(0, place) else place() end
end

--- While dragged: the icon follows the pointer around the edge. A minimap with no place on the screen (a loading
--- screen) or a zero scale changes nothing, so no unusable angle is ever saved.
local function dragStep()
	local map = _G.Minimap
	local mx, my = map:GetCenter()
	local cx, cy = _G.GetCursorPosition()
	local scale = map:GetEffectiveScale()
	if not (mx and my and cx and cy and scale) or scale == 0 then return end
	local angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
	if angle ~= angle then return end
	BW.db.settings.minimapAngle = angle
	UI.PlaceButton(angle)
end

local function buildButton()
	local b = CreateFrame("Button", "BoLWhispersButton", _G.Minimap or _G.UIParent)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	-- The OnUpdate is there only during a drag: the game calls one for every frame it draws.
	b:SetScript("OnDragStart", function(self)
		hideTip()
		self:SetScript("OnUpdate", dragStep)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnClick", function(_, which)
		if which == "RightButton" then
			if NS.Settings then NS.Settings.Open() end
		else
			UI.Toggle()
		end
	end)
	b:SetScript("OnEnter", function(self)
		local tip = _G.GameTooltip
		if not tip then return end
		tip:SetOwner(self, "ANCHOR_LEFT")
		tip:AddLine(L["TITLE"], 1, 0.82, 0)
		local online, total = UI.ButtonText(self.unread, self.unreadTotal)
		tip:AddLine(online, 1, 1, 1)
		tip:AddLine(total, 1, 1, 1)
		tip:AddLine(L["BUTTON_TIP"], 1, 1, 1, true)
		tip:Show()
	end)
	b:SetScript("OnLeave", hideTip)

	local back = b:CreateTexture(nil, "BACKGROUND")
	back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	back:SetSize(25, 25)
	back:SetPoint("CENTER", b, "TOPLEFT", 16, -15)
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(UI.ICON)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- without the square border the game's icons have
	icon:SetSize(21, 21)
	icon:SetPoint("CENTER", b, "TOPLEFT", 16, -15)
	local mask = type(b.CreateMaskTexture) == "function" and b:CreateMaskTexture()
	if mask then
		mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(icon)
		icon:AddMaskTexture(mask)
	end
	local ring = b:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(53, 53)
	ring:SetPoint("TOPLEFT")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

	-- The alert: a soft pulse in unread's sky blue around the icon while the number is above zero (never Blizzard's
	-- action button glow, which would carry this addon's taint into the action bars).
	local glow = b:CreateTexture(nil, "OVERLAY", nil, 1)
	glow:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	glow:SetVertexColor(Style.TINTS.unread[1], Style.TINTS.unread[2], Style.TINTS.unread[3], 1)
	glow:SetBlendMode("ADD")
	glow:SetSize(37, 37)
	glow:SetPoint("CENTER", b, "TOPLEFT", 16, -15)
	glow:Hide()
	local pulse = glow:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(0.15)
	fade:SetToAlpha(0.9)
	fade:SetDuration(0.8)
	b.glow, b.pulse = glow, pulse

	-- The count over the ring's lower edge, on a dark plate so it reads over any map.
	local count = Style.Text(b, "HINT", "", "unread", "OVERLAY")
	count:SetDrawLayer("OVERLAY", 7)
	count:SetJustifyH("CENTER")
	count:SetPoint("CENTER", b, "TOPLEFT", 16, -27)
	local plate = b:CreateTexture(nil, "OVERLAY", nil, 6)
	plate:SetColorTexture(0, 0, 0, 0.75)
	plate:SetPoint("TOPLEFT", count, "TOPLEFT", -2, 1)
	plate:SetPoint("BOTTOMRIGHT", count, "BOTTOMRIGHT", 2, -1)
	plate:Hide()
	b.plate = plate
	b.icon, b.count = icon, count
	return b
end

function UI.SetGlow(on)
	local b = UI.button
	if on then
		if not b.glow:IsShown() then
			b.glow:Show()
			b.pulse:Play()
		end
	elseif b.glow:IsShown() then
		b.pulse:Stop()
		b.glow:Hide()
	end
end

local function rowClick(r, button)
	if not r.key then return end
	if UI.NameClick(r.key, button) then return end -- shift-click: the name into chat, the selection kept
	if button == "RightButton" then
		UI.RowMenu(r, r.key)
	else
		UI.Select(r.key, true)
	end
end

--- The quick button's icon and tip follow the row's conversation: a tick to mark it read, a letter to mark it unread.
UI.QUICK_READ = "Interface\\RAIDFRAME\\ReadyCheck-Ready"
UI.QUICK_UNREAD = "Interface\\Icons\\INV_Letter_15"

function UI.QuickIcon(r)
	local c = r.key and BW.db.convs[r.key]
	if not c then return end
	r.quick.markRead = (c.unread or 0) > 0
	r.quick.icon:SetTexture(r.quick.markRead and UI.QUICK_READ or UI.QUICK_UNREAD)
end

function UI.QuickShow(r)
	-- Held only for the conversation it was clicked on: once the row shows another (a scroll), it may show again.
	if (r.quickHeld == r.key and r.key ~= nil) or not (r.key and BW.db.convs[r.key]) then return end
	UI.QuickIcon(r)
	r.quick:Show()
end

function UI.QuickHide(r)
	if r.IsMouseOver and r:IsMouseOver() then return end
	r.quick:Hide()
	r.quickHeld = nil -- the pointer has left the row: the next visit shows the button again
end

--- One click on a row's quick button: read if it was unread, else unread.
function UI.QuickAction(key)
	local c = key and BW.db.convs[key]
	if not c then return false end
	if (c.unread or 0) > 0 then return UI.MarkRead(key) end
	return UI.MarkUnread(key)
end

--- The dot's tip: the name, the presence in a line, and for "unknown" why.
function UI.DotTip(owner, key)
	local c = key and BW.db.convs[key]
	local tip = _G.GameTooltip
	if not (c and tip) then return end
	local now = time()
	local p = Views.Presence(key, c, now)
	local name, drawn = Views.Name(key, c)
	tip:SetOwner(owner, "ANCHOR_RIGHT")
	tip:AddLine(drawn and name or BW.Display(name), 1, 0.82, 0)
	local col = Style.TINTS[UI.PresenceTint(p)]
	tip:AddLine(UI.PresenceText(p, now), col[1], col[2], col[3], true)
	if p.state == "unknown" then tip:AddLine(L["UNKNOWN_TIP"], 1, 1, 1, true) end
	if UI.ChatName(key) then tip:AddLine(L["NAME_SHIFT_TIP"], 0.7, 0.7, 0.7, true) end
	tip:Show()
end

local function buildRow(parent, i, rowH)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(LIST_W - 26, rowH)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -4 - (i - 1) * rowH)
	r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	r.sel = r:CreateTexture(nil, "BACKGROUND")
	r.sel:SetAllPoints()
	r.sel:SetColorTexture(1, 1, 1, 0.12) -- neutral: over a blue or a gold bar it reads as neither
	r.sel:Hide()
	r.accent = r:CreateTexture(nil, "ARTWORK")
	r.accent:SetPoint("TOPLEFT", r, "TOPLEFT", 1, -2)
	r.accent:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 1, 2)
	r.accent:SetWidth(2)
	r.accent:Hide()
	r.when = Style.Text(r, "HINT", nil, "tip", "ARTWORK")
	r.when:SetPoint("TOPRIGHT", r, "TOPRIGHT", -4, -3)
	r.when:SetJustifyH("RIGHT")
	r.when:SetWordWrap(false)
	r.badge = Style.Text(r, "BODY", "", "unread", "ARTWORK")
	r.badge:SetPoint("TOPRIGHT", r.when, "TOPLEFT", -3, 0)
	r.badge:SetJustifyH("RIGHT")
	r.badge:SetWordWrap(false)
	r.badge:SetWidth(0)
	-- The presence dot: a button of its own for its tip, passing clicks on to the row.
	local dot = CreateFrame("Button", nil, r)
	dot:SetSize(DOT, DOT)
	dot:SetPoint("TOPLEFT", r, "TOPLEFT", 5, -3)
	dot.icon = dot:CreateTexture(nil, "ARTWORK")
	dot.icon:SetAllPoints()
	dot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	dot:SetScript("OnClick", function(_, button) rowClick(r, button) end)
	dot:SetScript("OnEnter", function(self) UI.DotTip(self, r.key) end)
	dot:SetScript("OnLeave", function() hideTip() UI.QuickHide(r) end)
	r.dot = dot
	r.name = Style.Text(r, "BODY", nil, nil, "ARTWORK")
	r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 6 + DOT + 3, -3)
	r.name:SetPoint("TOPRIGHT", r.badge, "TOPLEFT", -3, 0)
	r.name:SetWordWrap(false)
	r.detail = Style.Text(r, "HINT", nil, "tip", "ARTWORK")
	r.detail:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", -(DOT + 3), -2)
	r.detail:SetWidth(LIST_W - 36)
	r.detail:SetWordWrap(false)
	-- The quick button, shown while the pointer is over the row: read or unread in one click (it was a right-click
	-- and a menu pick).
	local q = CreateFrame("Button", nil, r)
	q:SetSize(18, 18)
	q:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -3, 2)
	q.bg = q:CreateTexture(nil, "BACKGROUND")
	q.bg:SetAllPoints()
	q.bg:SetColorTexture(0, 0, 0, 0.75)
	q.icon = q:CreateTexture(nil, "ARTWORK")
	q.icon:SetPoint("TOPLEFT", q, "TOPLEFT", 1, -1)
	q.icon:SetPoint("BOTTOMRIGHT", q, "BOTTOMRIGHT", -1, 1)
	-- After a click the button goes until the pointer leaves the row: with Unread first on, the row under the
	-- pointer may now be another conversation, and a second click must not act on it.
	q:SetScript("OnClick", function()
		local clicked = r.key
		UI.QuickAction(clicked)
		q:Hide()
		r.quickHeld = r.key -- the conversation now under the pointer: no second click on it by accident
	end)
	q:SetScript("OnEnter", function(self)
		local tip = _G.GameTooltip
		if not tip then return end
		tip:SetOwner(self, "ANCHOR_RIGHT")
		tip:AddLine(self.markRead and L["MARK_READ"] or L["MARK_UNREAD"], 1, 1, 1)
		tip:Show()
	end)
	q:SetScript("OnLeave", function() hideTip() UI.QuickHide(r) end)
	q:Hide()
	r.quick = q
	r:SetScript("OnEnter", function(self) UI.QuickShow(self) end)
	r:SetScript("OnLeave", function(self) UI.QuickHide(self) end)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r:SetScript("OnClick", function(self, button) rowClick(self, button) end)
	return r
end

local function buildTabs(f)
	f.tabs = {}
	for _, view in ipairs(BW.VIEWS) do
		local t = CreateFrame("Button", nil, f, "UIMenuButtonStretchTemplate")
		t:SetSize(70, 22)
		t.view = view
		t:SetScript("OnClick", function(self) UI.PickView(self.view) end)
		tooltip(t, L["VIEW_TIP_" .. view:upper()])
		f.tabs[view] = t
	end
end

--- The tab labels with their unread counts, laid out left to right; the chosen one is lit.
function UI.DrawTabs(f, unread)
	local offered = Views.Offered(BW.db)
	local shown = {}
	for _, v in ipairs(offered) do shown[v] = true end
	local prev
	local current = UI.View()
	local blue = Style.Hex("unread")
	for _, view in ipairs(BW.VIEWS) do
		local t = f.tabs[view]
		if shown[view] then
			local n = unread[view] or 0
			local label = L["VIEW_" .. view:upper()]
			if n > 0 then label = blue .. label .. " (" .. n .. ")|r" end
			fitText(t, label, 56)
			t:ClearAllPoints()
			if prev then
				t:SetPoint("LEFT", prev, "RIGHT", 2, 0)
			else
				t:SetPoint("TOPLEFT", f, "TOPLEFT", 12, TABS_Y)
			end
			if view == current then t:LockHighlight() else t:UnlockHighlight() end
			t:Show()
			prev = t
		else
			t:Hide()
		end
	end
end

--- One choice in a dropdown's list: a radio item marked when current, or (a client without radio items) a button.
local function choice(root, text, isCurrent, pick)
	if type(root.CreateRadio) == "function" then
		root:CreateRadio(text, function() return isCurrent() end, function() pick() end)
	else
		root:CreateButton(text, function() pick() end)
	end
end

--- A dropdown: a grey menu button showing its current choice, with the opening arrow on its right, that opens a
--- titled list with the current choice marked (MenuUtil, the client's menu system, guarded). `current` reads the
--- current field; `extra(root)` adds items after the fields. 2026-12-01: "in whispers i had dropdowns ... i'm
--- missing them": a picker that looked like the toggles beside it was not seen as one.
local function picker(parent, title, current, onPick, extra)
	local b = CreateFrame("Button", nil, parent, "UIMenuButtonStretchTemplate")
	b:SetSize(120, 22)
	local arrow = b:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture(UI.DROP_ARROW)
	arrow:SetSize(16, 16)
	arrow:SetPoint("RIGHT", b, "RIGHT", -3, 0)
	b.arrow = arrow
	b:SetScript("OnClick", function(self)
		local menu = _G.MenuUtil
		if type(menu) ~= "table" or type(menu.CreateContextMenu) ~= "function" then return end
		pcall(menu.CreateContextMenu, self, function(_, root)
			if type(root.CreateTitle) == "function" then root:CreateTitle(title) end
			for _, field in ipairs(BW.FIELDS) do
				choice(root, UI.FieldName(field), function() return current() == field end, function() onPick(field) end)
			end
			if extra then extra(root) end
		end)
	end)
	return b
end

--- A dropdown's label and width: the text left, room for the arrow on the right.
local function fitPicker(b, text, min)
	fitText(b, text, min)
	b:SetWidth(b:GetWidth() + 14)
	local fs = b:GetFontString()
	if fs then
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", b, "LEFT", 8, 0)
	end
end

local function buildBar(f)
	-- Row 1: Sort controls, then the two filters, Unread (N) and Unanswered (N)
	local sortLabel = Style.Text(f, "LABEL", L["SORT_BY"], nil, "ARTWORK")
	sortLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 14, BAR1_Y - 4)
	local sort = BW.db.settings.sort
	local sortPick = picker(f, L["SORT_BY"], function() return BW.db.settings.sort.field end, UI.PickSort,
		function(root)
			if type(root.CreateDivider) == "function" then root:CreateDivider() end
			choice(root, L["DESC_LONG"], function() return BW.db.settings.sort.desc == true end,
				function() UI.PickDir(true) end)
			choice(root, L["ASC_LONG"], function() return BW.db.settings.sort.desc == false end,
				function() UI.PickDir(false) end)
		end)
	sortPick:SetPoint("LEFT", sortLabel, "RIGHT", 6, 0)
	tooltip(sortPick, L["SORT_TIP"])
	-- The generic direction toggler: a square with an arrow, down for descending, up for ascending, for any field.
	local dir = CreateFrame("Button", nil, f, "UIMenuButtonStretchTemplate")
	dir:SetSize(24, 22)
	dir:SetPoint("LEFT", sortPick, "RIGHT", 4, 0)
	local icon = dir:CreateTexture(nil, "OVERLAY")
	icon:SetSize(14, 14)
	icon:SetPoint("CENTER", dir, "CENTER", 0, 0)
	icon:SetTexture(sort.desc and UI.DIR_DOWN or UI.DIR_UP)
	dir.icon = icon
	tooltip(dir, function()
		local s = BW.db.settings.sort
		return UI.DirTip(s.field, s.desc) .. "\n" .. L["DIR_TIP"]
	end)
	-- The tip is redrawn after a click, so it never shows the direction it had before.
	dir:SetScript("OnClick", function(self)
		UI.ToggleDir()
		local tip = _G.GameTooltip
		if tip and type(tip.IsOwned) == "function" and tip:IsOwned(self) then
			local enter = self:GetScript("OnEnter")
			if enter then enter(self) end
		end
	end)

	local unreadBtn = CreateFrame("Button", nil, f, "UIMenuButtonStretchTemplate")
	unreadBtn:SetSize(96, 22)
	unreadBtn:SetPoint("LEFT", dir, "RIGHT", 8, 0)
	unreadBtn:SetScript("OnClick", function() UI.ToggleUnread() end)
	tooltip(unreadBtn, L["UNREAD_ONLY_TIP"])

	local unansweredBtn = CreateFrame("Button", nil, f, "UIMenuButtonStretchTemplate")
	unansweredBtn:SetSize(96, 22)
	unansweredBtn:SetPoint("LEFT", unreadBtn, "RIGHT", 4, 0)
	unansweredBtn:SetScript("OnClick", function() UI.ToggleUnanswered() end)
	tooltip(unansweredBtn, L["UNANSWERED_TIP"])

	-- Row 2: All | Online | Offline, then the filter controls and the stretched input box
	f.pills = {}
	local prevPill
	for _, want in ipairs(BW.PRESENCE_FILTERS) do
		local b = CreateFrame("Button", nil, f, "UIMenuButtonStretchTemplate")
		b:SetSize(56, 22)
		b.presence = want
		if prevPill then
			b:SetPoint("LEFT", prevPill, "RIGHT", 2, 0)
		else
			b:SetPoint("TOPLEFT", f, "TOPLEFT", 12, BAR2_Y)
		end
		b:SetScript("OnClick", function(self) UI.PickPresence(self.presence) end)
		tooltip(b, L["PRESENCE_TIP_" .. want:upper()])
		f.pills[want] = b
		prevPill = b
	end
	local filterLabel = Style.Text(f, "LABEL", L["FILTER"], nil, "ARTWORK")
	filterLabel:SetPoint("LEFT", prevPill, "RIGHT", 12, 0)
	local filterPick = picker(f, L["FILTER_BY"], function() return BW.db.settings.filter.field end, UI.PickFilter)
	filterPick:SetPoint("LEFT", filterLabel, "RIGHT", 6, 0)
	tooltip(filterPick, L["FILTER_TIP"])

	local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	Style.Apply(box, "INPUT")
	box:SetAutoFocus(false)
	box:SetHeight(20)
	box:SetPoint("LEFT", filterPick, "RIGHT", 14, 0)
	box:SetPoint("RIGHT", f, "RIGHT", -14, 0)
	if box.SetMaxLetters then box:SetMaxLetters(40) end
	box:SetText(BW.db.settings.filter.text)
	-- Escape empties the filter in one key (a second gives the keys back); Enter opens the first match.
	box:SetScript("OnEscapePressed", function(self)
		if self:GetText() ~= "" then
			self:SetText("")
			BW.db.settings.filter.text = ""
			changedView()
		else
			self:ClearFocus()
		end
	end)
	box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		local first = UI.list and UI.list[1]
		if first and (self:GetText() or ""):find("%S") then UI.Select(first.key, true) end
	end)
	-- `userInput` is false when code set the text: only his typing changes the filter.
	box:SetScript("OnTextChanged", function(self, userInput)
		if not userInput then return end
		BW.db.settings.filter.text = self:GetText()
		changedView()
	end)
	tooltip(box, L["FILTER_TIP"])

	f.sortLabel, f.sortPick, f.dir = sortLabel, sortPick, dir
	f.unreadBtn, f.unansweredBtn = unreadBtn, unansweredBtn
	f.filterLabel, f.filterPick, f.filterBox = filterLabel, filterPick, box
end

local function drawToggle(btn, label, active, minW)
	if active then
		label = Style.Hex("gold") .. label .. "|r"
		btn:LockHighlight()
	else
		btn:UnlockHighlight()
	end
	fitText(btn, label, minW)
end

--- A pill's label: "All", or "Online (3)" with how many one click on it would show.
function UI.PillText(want, counts)
	local label = L["PRESENCE_" .. want:upper()]
	if want == "all" or not counts then return label end
	return label .. " (" .. (counts[want] or 0) .. ")"
end

function UI.DrawBar(f, unansweredCount, unreadCount)
	local s = BW.db.settings
	local n = unansweredCount ~= nil and unansweredCount or (UI.unansweredCount or 0)
	local r = unreadCount ~= nil and unreadCount or (UI.unreadCount or 0)
	fitPicker(f.sortPick, UI.FieldName(s.sort.field), 90)
	f.dir.icon:SetTexture(s.sort.desc and UI.DIR_DOWN or UI.DIR_UP)
	local rLabel = r > 0 and (L["UNREAD_ONLY"] .. " (" .. r .. ")") or L["UNREAD_ONLY"]
	drawToggle(f.unreadBtn, rLabel, UI.unreadOnly == true, 80)
	local uLabel = n > 0 and (L["UNANSWERED"] .. " (" .. n .. ")") or L["UNANSWERED"]
	drawToggle(f.unansweredBtn, uLabel, UI.unansweredOnly == true, 80)
	for _, want in ipairs(BW.PRESENCE_FILTERS) do
		drawToggle(f.pills[want], UI.PillText(want, UI.presenceCounts), s.presence == want, 40)
	end
	fitPicker(f.filterPick, UI.FieldName(s.filter.field), 90)
end

local function setButtonEnabled(btn, on)
	if type(btn) == "table" and type(btn.SetEnabled) == "function" then btn:SetEnabled(on) end
end

local function buildList(f, rowH, listH)
	local list = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
	list:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -TOP)
	list:SetSize(LIST_W, listH)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta) UI.Scroll(delta) end)
	f.list = list

	local slider = CreateFrame("Slider", nil, list, "UIPanelScrollBarTemplate")
	slider:SetPoint("TOPRIGHT", list, "TOPRIGHT", -3, -18)
	slider:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -3, 18)
	-- Clear UIPanelScrollBarTemplate's default OnValueChanged immediately before SetMinMaxValues/SetValue
	-- so it never calls SetVerticalScroll on our non-ScrollFrame InsetFrameTemplate parent.
	slider:SetScript("OnValueChanged", nil)
	slider.scrollStep = 1
	slider:SetValueStep(1)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
	slider:SetMinMaxValues(0, 0)
	slider:SetValue(0)
	slider._maxOffset = 0
	setButtonEnabled(slider.ScrollUpButton, false)
	setButtonEnabled(slider.ScrollDownButton, false)
	slider:Hide()
	slider:SetScript("OnValueChanged", function(_, value)
		if UI.syncingSlider then return end
		UI.ScrollTo(value)
	end)
	f.slider = slider

	f.rows = {}
	for i = 1, ROWS do f.rows[i] = buildRow(list, i, rowH) end
	f.empty = Style.Text(list, "MUTED", "", nil, "ARTWORK")
	f.empty:SetPoint("TOPLEFT", list, "TOPLEFT", 10, -12)
	f.empty:SetWidth(LIST_W - 28)
end

local function buildThread(f, right, listH)
	f.head = Style.Text(f, "LABEL", "", nil, "ARTWORK")
	f.head:SetPoint("TOPLEFT", f, "TOPLEFT", right, -TOP - 4)
	f.head:SetWidth(W - right - 12)
	f.head:SetWordWrap(true)
	-- Over the name: shift-click puts it in chat. Sized to the name each time the thread is drawn.
	local headName = CreateFrame("Button", nil, f)
	headName:SetPoint("TOPLEFT", f.head, "TOPLEFT", 0, 0)
	headName:SetHeight(Style.LinesHeight(1, "LABEL", 14))
	headName:RegisterForClicks("LeftButtonUp")
	-- A drag on the name still moves the window, as it did before the name was a button.
	headName:RegisterForDrag("LeftButton")
	headName:SetScript("OnDragStart", function() f:StartMoving() end)
	headName:SetScript("OnDragStop", function() f:StopMovingOrSizing() savePoint(f, "window") end)
	headName:SetScript("OnClick", function(_, button) UI.NameClick(UI.selected, button) end)
	headName:SetScript("OnEnter", function(self) UI.NameTip(self, UI.selected) end)
	headName:SetScript("OnLeave", hideTip)
	headName:Hide()
	f.headName = headName
	-- Measures the name alone, unseen, in the heading's font.
	local measure = Style.Text(f, "LABEL", nil, nil, "BACKGROUND")
	measure:SetWordWrap(false)
	measure:Hide()
	f.headMeasure = measure

	-- The presence badge under the name: a tinted pill, "Online - Guild - Elwynn Forest".
	local badge = Style.Text(f, "HINT", "", nil, "ARTWORK")
	badge:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 6, -6)
	badge:SetWordWrap(false)
	-- A height of its own, so the thread below does not jump when nothing is open and the badge is empty.
	badge:SetHeight(math.ceil(Style.FontSize("HINT", 10) * 1.2))
	badge.bg = f:CreateTexture(nil, "BORDER")
	badge.bg:SetPoint("TOPLEFT", badge, "TOPLEFT", -5, 3)
	badge.bg:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", 5, -3)
	badge.bg:Hide()
	badge.maxW = W - right - 30
	f.badge = badge

	local well = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
	well:SetPoint("TOPLEFT", badge, "BOTTOMLEFT", -6, -6)
	well:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -8, -TOP - listH + 28)
	f.well = well

	-- The notice over the reply box while they are confirmed offline: seen before typing, never in the way of it.
	local notice = CreateFrame("Frame", nil, well)
	notice:SetPoint("BOTTOMLEFT", well, "BOTTOMLEFT", 6, 6)
	notice:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", -6, 6)
	notice.bg = notice:CreateTexture(nil, "BACKGROUND")
	notice.bg:SetAllPoints()
	notice.bg:SetColorTexture(1, 0.45, 0.45, 0.14)
	notice.text = Style.Text(notice, "HINT", L["OFFLINE_NOTICE"], "warn", "ARTWORK")
	notice.text:SetPoint("LEFT", notice, "LEFT", 6, 0)
	notice.text:SetPoint("RIGHT", notice, "RIGHT", -6, 0)
	notice.text:SetWordWrap(true)
	notice:SetHeight(Style.LinesHeight(1, "HINT", 18))
	notice:Hide()
	f.notice = notice

	local thread = CreateFrame("ScrollingMessageFrame", nil, well)
	thread:SetPoint("TOPLEFT", 8, -6)
	thread:SetPoint("BOTTOMRIGHT", -8, 6)
	Style.Apply(thread, "INPUT")
	thread:SetJustifyH("LEFT")
	thread:SetFading(false)
	thread:SetMaxLines(BW.LINES_MAX + 10)
	thread:SetHyperlinksEnabled(true)
	thread:SetScript("OnHyperlinkClick", function(_, link, text, button)
		if link == UI.NAME_LINK then
			UI.NameClick(UI.selected, button)
		elseif UI.IsTipLink(link) then
			UI.LinkClick(link, text, button)
		end
	end)
	thread:SetScript("OnHyperlinkEnter", function(self, link)
		if link == UI.NAME_LINK then
			UI.NameTip(self, UI.selected, "ANCHOR_CURSOR") -- at the name, not the thread
		elseif UI.IsTipLink(link) then
			UI.LinkTip(self, link)
		end
	end)
	thread:SetScript("OnHyperlinkLeave", hideTip)
	thread:EnableMouseWheel(true)
	-- A line a notch; with Shift a page.
	thread:SetScript("OnMouseWheel", function(self, delta)
		if UI.ShiftDown() then
			if delta > 0 then self:PageUp() else self:PageDown() end
		elseif delta > 0 then
			self:ScrollUp()
		else
			self:ScrollDown()
		end
		UI.DrawToEnd(f)
	end)
	f.thread = thread

	-- Back to the newest line, shown while he reads further up; blue when a line has come in below since.
	local toEnd = CreateFrame("Button", nil, well)
	toEnd:SetSize(24, 24)
	toEnd:SetPoint("BOTTOMRIGHT", thread, "BOTTOMRIGHT", 2, -2)
	toEnd:SetFrameLevel((thread:GetFrameLevel() or 1) + 5)
	toEnd.glow = toEnd:CreateTexture(nil, "BACKGROUND")
	toEnd.glow:SetAllPoints()
	toEnd.glow:SetColorTexture(Style.TINTS.unread[1], Style.TINTS.unread[2], Style.TINTS.unread[3], 0.9)
	toEnd.glow:Hide()
	toEnd.icon = toEnd:CreateTexture(nil, "ARTWORK")
	toEnd.icon:SetPoint("TOPLEFT", 3, -3)
	toEnd.icon:SetPoint("BOTTOMRIGHT", -3, 3)
	toEnd.icon:SetTexture(UI.TO_END)
	toEnd:SetScript("OnClick", function()
		thread:ScrollToBottom()
		hideTip()
		UI.DrawToEnd(f)
	end)
	tooltip(toEnd, function() return toEnd.news and L["END_NEW_TIP"] or L["END_TIP"] end)
	toEnd:Hide()
	f.toEnd = toEnd

	f.pick = Style.Text(well, "MUTED", "", nil, "ARTWORK")
	f.pick:SetPoint("CENTER")
	f.pick:SetJustifyH("CENTER")
	f.pick:SetWidth(W - right - 40)

	local send = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	send:SetSize(90, 22)
	fitText(send, L["SEND"], 80)
	send:SetPoint("TOPRIGHT", well, "BOTTOMRIGHT", -2, -6)
	f.send = send

	local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	Style.Apply(box, "INPUT")
	box:SetAutoFocus(false)
	box:SetHeight(22)
	box:SetPoint("TOPLEFT", well, "BOTTOMLEFT", 8, -6)
	box:SetPoint("RIGHT", send, "LEFT", -8, 0)
	-- The game's own chat box: 255 bytes that are seen, and an item link's hidden part on top.
	if box.SetMaxBytes and box.SetVisibleTextByteLimit then
		box:SetMaxBytes(BW.STORE_MAX)
		box:SetVisibleTextByteLimit(BW.TEXT_MAX)
	elseif box.SetMaxBytes then
		box:SetMaxBytes(BW.TEXT_MAX + 1)
	end
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) UI.SendTyped(self) end)
	-- Keys while typing: Up and Down move between conversations, Tab jumps to the next unread. Only while this box
	-- has the keys, which it never takes in combat.
	box:SetScript("OnArrowPressed", function(_, key)
		if key == "UP" then UI.Move(-1) elseif key == "DOWN" then UI.Move(1) end
	end)
	box:SetScript("OnTabPressed", function() UI.NextUnread() end)
	f.box = box
	send:SetScript("OnClick", function() UI.SendTyped(box) end)
end

local function buildFooter(f, listH, posH)
	local pos = Style.Text(f, "HINT", "", "preview", "ARTWORK")
	pos:SetJustifyH("RIGHT")
	pos:SetWordWrap(false)
	pos:SetHeight(posH)
	pos:SetPoint("TOPLEFT", f.list, "BOTTOMLEFT", 4, -4)
	pos:SetPoint("TOPRIGHT", f.list, "BOTTOMRIGHT", -4, -4)
	f.pos = pos

	local settings = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	settings:SetSize(100, 22)
	fitText(settings, L["SETTINGS"], 90)
	settings:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -TOP - listH - 6)
	settings:SetScript("OnClick", function() if NS.Settings then NS.Settings.Open() end end)
	f.settings = settings

	-- Mark all read: every conversation the list shows, in one click; then Undo until the list changes.
	local markAll = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	markAll:SetSize(100, 22)
	markAll:SetPoint("TOPRIGHT", settings, "BOTTOMRIGHT", 0, -4)
	markAll:SetScript("OnClick", function() if UI.undo then UI.Undo() else UI.MarkAll() end end)
	tooltip(markAll, function() return UI.undo and L["UNDO_TIP"] or L["MARK_ALL_READ_TIP"] end)
	f.markAll = markAll

	local status = Style.Text(f, "HINT", "", "tip", "ARTWORK")
	status:SetWordWrap(true)
	status:SetPoint("TOPLEFT", pos, "BOTTOMLEFT", 0, -4)
	f.status = status
	UI.FitFooter(f)
end

--- The status line keeps clear of the footer's buttons, however wide their labels are.
function UI.FitFooter(f)
	local sw, mw = f.settings:GetWidth(), f.markAll:GetWidth()
	local widest = math.max(sw > 0 and sw or 100, mw > 0 and mw or 100)
	f.status:SetWidth(math.max(200, W - 12 - widest - 20))
end

local function buildWindow()
	local bodySize = Style.FontSize("BODY", 12)
	local hintSize = Style.FontSize("HINT", 10)
	local rowH = math.max(32, math.ceil((bodySize + hintSize) * 1.15 + 10))
	local listH = ROWS * rowH + 8
	local posH = math.ceil(hintSize * 1.2 + 4)
	local statusH = Style.LinesHeight(3, "HINT", 36)
	local footerH = 4 + posH + 4 + statusH + 6
	local h = TOP + listH + footerH

	local f = CreateFrame("Frame", "BoLWhispersFrame", _G.UIParent, "BasicFrameTemplateWithInset")
	f:SetSize(W, h)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePoint(self, "window") end)
	f:Hide()
	restorePoint(f, "window", { "CENTER", "CENTER", 0, 60 })

	local title = f.TitleText
	if type(title) ~= "table" and type(f.TitleContainer) == "table" then title = f.TitleContainer.TitleText end
	if type(title) ~= "table" then
		title = Style.Text(f, "LABEL", L["TITLE"], nil, "OVERLAY")
		title:SetPoint("TOP", f, "TOP", 0, -5)
	end
	title:SetText(L["TITLE"])
	f.title = title

	buildTabs(f)
	buildBar(f)
	buildList(f, rowH, listH)
	buildThread(f, LIST_W + 16, listH)
	buildFooter(f, listH, posH)

	f:SetScript("OnShow", function()
		BW.db.settings.shown = true
		if BW.AskLists then BW.AskLists() end
		UI.Refresh()
	end)
	f:SetScript("OnHide", function()
		-- Hidden by combat, it is still open as far as he is concerned: it comes back when combat ends.
		if not UI.combatHidden then BW.db.settings.shown = false end
		if not UI.combatHidden then UI.stickyKey = nil end
		UI.undo = nil
		f.box:ClearFocus()
		f.filterBox:ClearFocus()
		UI.Refresh()
	end)

	-- Escape closes it, as it closes the game's own windows: a name added into the game's list.
	local special = rawget(_G, "UISpecialFrames")
	if type(special) == "table" then special[#special + 1] = "BoLWhispersFrame" end
	return f
end

function UI.Build()
	if UI.button or not BW.db or BW.db.newer then return end
	hearLinks()
	UI.button = buildButton()
	UI.PlaceButton(BW.db.settings.minimapAngle)
	local map = _G.Minimap
	if map and map.HookScript then map:HookScript("OnSizeChanged", mapResized) end
	UI.frame = buildWindow()
	local inCombat = type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown()
	if BW.db.settings.shown then
		if inCombat and BW.db.settings.hideInCombat then UI.combatHidden = true else UI.frame:Show() end
	end
	UI.Refresh()
end

-- ---------------------------------------------------------------------------
-- Acting
-- ---------------------------------------------------------------------------

--- Opens `key` in the reply box's eyes: what was typed to the one open before is kept for them, and what was typed
--- to `key` comes back, so switching conversations (a click, Up, Down, Tab) never sends words to the wrong person.
local function switchTo(key)
	local box = UI.frame and UI.frame.box
	if box and UI.selected ~= key then
		local text = box:GetText() or ""
		if UI.selected then UI.drafts[UI.selected] = text ~= "" and text or nil end
		box:SetText(key and UI.drafts[key] or "")
		if key then UI.drafts[key] = nil end
	end
	UI.selected = key
end

--- He read, changed or answered this one himself: Undo leaves it alone.
function UI.ForgetUndo(key)
	if UI.undo and key then UI.undo[key] = nil end
end

local function setStickyFor(key)
	local c = key and BW.db and BW.db.convs[key]
	if c and (c.unread or 0) > 0 then
		UI.stickyKey = key
	elseif key ~= UI.stickyKey then
		UI.stickyKey = nil
	end
end

function UI.Toggle()
	if not UI.frame then return end
	UI.combatHidden = false
	if UI.frame:IsShown() then UI.frame:Hide() else UI.Open() end
end

--- Opens the window on `key`, else the newest conversation with something unread that alerts, else the one already
--- open if it is still listed, else the top of the list. The thread shows the conversation chosen even when the
--- view or filter does not list it.
function UI.Open(key)
	if not UI.frame then return end
	UI.combatHidden = false
	local pick = key
	if not pick then
		local unreadT = -1
		local list = Views.List(BW.db)
		for _, item in ipairs(list) do
			local ut = Views.UnreadTime(item)
			if item.unread > 0 and Views.Alerts(BW.db, item.views)
				and (ut > unreadT or (ut == unreadT and (pick == nil or item.key < pick))) then
				pick, unreadT = item.key, ut
			end
		end
	end
	if not pick then
		local list = Views.List(BW.db, UI.Options())
		for _, item in ipairs(list) do
			if item.key == UI.selected then pick = UI.selected break end
		end
		pick = pick or (list[1] and list[1].key)
	end
	setStickyFor(pick)
	switchTo(pick)
	UI.ForgetUndo(pick)
	if pick then BW.MarkRead(BW.db, pick) end
	UI.offset = 0
	UI.threadDrawn = nil -- opening shows the thread's newest lines, as it always has
	UI.frame:Show()
	UI.Refresh()
end

--- The reply hotkey and /bolw reply: the newest conversation with an unread that alerts, else the newest incoming
--- line, open with the answer box in focus.
function UI.Reply()
	if not UI.frame then return end
	local inCombat = type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown()
	-- In combat with "Hide the window in combat" on, the window stays hidden: it is not the moment to answer.
	if inCombat and BW.db.settings.hideInCombat and not UI.frame:IsShown() then return end
	UI.Open(Views.ReplyTarget(BW.db))
	if UI.selected and BW.db.convs[UI.selected] and not inCombat then UI.frame.box:SetFocus() end
end

--- Whether the reply box may take the keys now: "Type straight into the reply box" is on, and never in combat
--- (keys typed into a box are keys not moving him).
function UI.CanFocusReply()
	local inCombat = type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown()
	return BW.db.settings.focusReply == true and not inCombat
end

--- Whether the reply box keeps the cursor after a send: always, outside combat (he was typing; the setting is about
--- picking a conversation, not about this).
function UI.CanKeepFocus()
	return not (type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown())
end

--- Puts the cursor in the reply box when it may take the keys. Returns whether it did.
function UI.FocusReply()
	local f = UI.frame
	if not (f and f:IsShown() and UI.selected and BW.db.convs[UI.selected] and UI.CanFocusReply()) then return false end
	f.box:SetFocus()
	return true
end

--- Picks a conversation. `byHand`: he picked it (a click, Enter in the filter, a key), so the reply box takes the
--- cursor: picking and answering are one click, not two.
function UI.Select(key, byHand)
	if byHand then UI.navOrder = nil end
	setStickyFor(key)
	switchTo(key)
	UI.ForgetUndo(key)
	BW.MarkRead(BW.db, key)
	UI.Refresh()
	if byHand then UI.FocusReply() end
end

--- Scrolls the list so `key`'s row is on screen.
function UI.ShowKey(key)
	for i, item in ipairs(UI.list or {}) do
		if item.key == key then
			if i <= UI.offset then
				UI.ScrollTo(i - 1)
			elseif i > UI.offset + ROWS then
				UI.ScrollTo(i - ROWS)
			end
			return true
		end
	end
	return false
end

--- Up (-1) or Down (+1) the list from the open conversation; the first (or last) when none is open. Steps through
--- the order the list had when the moving began: with "Keep unread conversations at the top" on, a conversation
--- read on the way drops down the list, and Down then Up must still come back to it. Under the Unread filter a
--- conversation read on the way leaves the list, and the step passes over it.
function UI.Move(step)
	local list = UI.list
	if not (list and #list > 0) then return false end
	local shown = {}
	for _, item in ipairs(list) do shown[item.key] = true end
	local order = UI.navOrder
	-- A conversation the order has not seen (a new whisper) starts it again from the list as it is now.
	if order then for k in pairs(shown) do if not order.at[k] then order = nil break end end end
	local at = order and order.at[UI.selected]
	if not at then
		order = { keys = {}, at = {} }
		for i, item in ipairs(list) do order.keys[i], order.at[item.key] = item.key, i end
		at = order.at[UI.selected]
	end
	local to = at and (at + step) or (step > 0 and 1 or #order.keys)
	-- Past any the list no longer shows (a filter took them out since).
	while order.keys[to] and not shown[order.keys[to]] do to = to + step end
	local key = order.keys[to]
	if not (key and BW.db.convs[key]) then return false end
	UI.Select(key)
	UI.navOrder = order
	UI.ShowKey(key)
	return true
end

--- The next conversation down the list with something unread (Tab in the reply box, /bolw next, its key). With
--- the window closed it opens on the newest unread, as the button does.
function UI.NextUnread()
	if not UI.frame then return false end
	if not UI.frame:IsShown() then
		local inCombat = type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown()
		if inCombat and BW.db.settings.hideInCombat then return false end
		UI.Open()
		UI.FocusReply()
		return true
	end
	local key = Views.NextUnread(UI.list or {}, UI.selected)
	if not key then return false end
	UI.Select(key)
	UI.ShowKey(key)
	UI.FocusReply()
	return true
end

--- Marks every conversation the list shows read. Returns how many.
function UI.MarkAll()
	if not BW.db then return 0 end
	local keys = {}
	for _, item in ipairs(UI.list or {}) do keys[#keys + 1] = item.key end
	local before, n = BW.MarkAllRead(BW.db, keys)
	if n == 0 then return 0 end
	UI.undo = before
	UI.stickyKey = nil
	UI.Refresh()
	return n
end

--- Puts back what Mark all read changed. Returns how many.
function UI.Undo()
	if not (BW.db and UI.undo) then return 0 end
	local n = BW.UndoMarkAll(BW.db, UI.undo)
	UI.undo = nil
	UI.Refresh()
	return n
end

function UI.MarkUnread(key)
	if not (BW.db and key) then return false end
	if not BW.MarkUnread(BW.db, key) then return false end
	UI.ForgetUndo(key)
	if UI.selected == key then switchTo(nil) end
	if UI.stickyKey == key then UI.stickyKey = nil end
	UI.Refresh()
	return true
end

function UI.MarkRead(key)
	if not (BW.db and key) then return false end
	local c = BW.db.convs[key]
	if not c or (c.unread or 0) == 0 then return false end
	UI.ForgetUndo(key)
	BW.MarkRead(BW.db, key)
	if UI.stickyKey == key then UI.stickyKey = nil end
	UI.Refresh()
	return true
end

function UI.RowMenu(owner, key)
	local c = BW.db and BW.db.convs[key]
	local menu = _G.MenuUtil
	if not c or type(menu) ~= "table" or type(menu.CreateContextMenu) ~= "function" then return end
	pcall(menu.CreateContextMenu, owner, function(_, root)
		if (c.unread or 0) > 0 then
			root:CreateButton(L["MARK_READ"], function() UI.MarkRead(key) end)
		else
			root:CreateButton(L["MARK_UNREAD"], function() UI.MarkUnread(key) end)
		end
	end)
end

--- Moves the ten rows to `target` over the cached list (UI.list) and repaints them, nothing else.
--- Shared by both mouse-wheel ticks (UI.Scroll) and scrollbar slider drags (OnValueChanged).
function UI.ScrollTo(target)
	local t0 = BW.Diag.Clock()
	if not UI.list then UI.Refresh() end
	local n = UI.list and #UI.list or 0
	local rounded = math.floor((tonumber(target) or 0) + 0.5)
	local offset = math.max(0, math.min(rounded, math.max(0, n - ROWS)))
	if offset ~= UI.offset then
		UI.offset = offset
		if UI.list then UI.DrawRows() end
	end
	BW.Diag.Done("scroll", t0)
end

function UI.Scroll(delta)
	UI.ScrollTo(UI.offset - (delta or 0))
end

UI.GIVE_BACK = 10 -- seconds within which "No player named" is about the words just sent

--- The words sent to `key`'s person that the game may still answer for, oldest first.
local function waiting(key, now)
	local list = UI.sent[key] or {}
	while list[1] and now - list[1].t > UI.GIVE_BACK do table.remove(list, 1) end
	UI.sent[key] = list[1] and list or nil
	return list
end

--- The first of them, or the one with these words, is answered.
local function answered(key, now, text)
	local list, at = waiting(key, now), 1
	for i = #list, 1, -1 do if list[i].text == text then at = i end end
	local sent = table.remove(list, at)
	if not list[1] then UI.sent[key] = nil end
	return sent
end

--- The game says the whisper `text` reached `key`'s person: there is nothing of it to give back.
function UI.Delivered(key, text) answered(key, time(), text) end

--- The game says nobody of that name is playing: the words just sent to them come back, into the reply box when they
--- are the one open and it is empty, else as what is typed to them. Never over anything typed since. Of several sent
--- at once each is answered for; the next goes behind the ones just given back, as far as one whisper holds them.
function UI.GiveBack(key, now)
	local sent = answered(key, now)
	if not (sent and UI.frame) then return false end
	local open = UI.selected == key
	local typed = (open and UI.frame.box:GetText() or UI.drafts[key]) or ""
	local text = sent.text
	if typed ~= "" then
		if typed ~= UI.givenBack then return false end
		text = typed .. " " .. text
		if #text > BW.TEXT_MAX then return false end
	end
	UI.givenBack = text
	if open then UI.frame.box:SetText(text) else UI.drafts[key] = text end
	return true
end

function UI.SendTyped(box)
	if not UI.selected then return end
	local text = box:GetText()
	local ok, why = BW.Send(BW.db, UI.selected, text)
	if ok then
		local list = waiting(UI.selected, time())
		list[#list + 1] = { text = text:gsub("^%s+", ""):gsub("%s+$", ""), t = time() }
		UI.sent[UI.selected] = list
		box:SetText("")
		-- The cursor stays for the next line; Enter on an empty box or Escape gives the keys back.
		if UI.CanKeepFocus() then return end
	elseif why == "offline" then
		local c = BW.db.convs[UI.selected]
		NS.Print(L["OFFLINE"]:format(c and (c.tag or c.name) or "?"))
	elseif why == "refused" then
		NS.Print(L["REFUSED"]) -- the words stay in the box
	end
	box:ClearFocus()
end

--- Combat starts or ends.
function UI.OnCombat(starting)
	if not UI.frame then return end
	if starting then
		-- Combat: the keys go back to the game, whatever is open.
		UI.frame.box:ClearFocus()
		UI.frame.filterBox:ClearFocus()
		if BW.db.settings.hideInCombat and UI.frame:IsShown() then
			UI.combatHidden = true
			UI.frame:Hide()
		end
	elseif UI.combatHidden then
		UI.combatHidden = false
		UI.frame:Show()
	end
end

-- ---------------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------------

function UI.StatusText(db, quiet)
	local text = ""
	if BW.members == nil then text = L["ROSTER_WAIT"] end
	local function add(s) text = text == "" and s or (text .. " " .. s) end
	if (quiet or 0) > 0 then add(L["QUIET"]:format(quiet)) end
	if (db.hidden or 0) > 0 then add(L["HIDDEN"]:format(db.hidden)) end
	return text
end

function UI.RowTime(item, sort, unreadFirst, stickyKey)
	if unreadFirst and ((item.unread or 0) > 0 or (stickyKey ~= nil and item.key == stickyKey)) then
		return item.lastIn or item.last
	end
	if sort ~= "name" then
		local t = Views.Value(item, sort)
		if t then return t end
		-- A row with no time for the sort shows that (Never for Last I sent / Last they sent, a dash for a join
		-- time not known): it is why the row is at the bottom, and another time would read as this one.
		return nil
	end
	return item.last
end

--- The row's time as it reads: a short time, or Never when the sort's time does not exist.
function UI.RowTimeText(item, sort, unreadFirst, stickyKey, now)
	local t = UI.RowTime(item, sort, unreadFirst, stickyKey)
	if t == nil then return (sort == "me" or sort == "them") and L["NEVER"] or "-" end
	return UI.When(t, now)
end

--- The bar down a row's left edge: sky blue unread, gold read but not answered, none read and answered.
function UI.AccentTint(item)
	if (item.unread or 0) > 0 then return "unread" end
	if item.unanswered then return "waiting" end
	return nil
end

local function drawAccent(accent, item)
	local tint = UI.AccentTint(item)
	local c = tint and Style.TINTS[tint]
	if c then
		accent:SetColorTexture(c[1], c[2], c[3], 0.85)
		accent:Show()
	else
		accent:Hide()
	end
end

local function drawRow(row, item, now, sort, unreadFirst, stickyKey)
	if not item then
		row.key = nil
		row:Hide()
		return
	end
	row.key = item.key
	row.when:SetText(UI.RowTimeText(item, sort, unreadFirst, stickyKey, now))
	-- A Battle.net friend's name is the game's own string (drawn, never read); a character's reads without a suffix.
	local display = item.drawn and item.name or BW.Display(item.name)
	if item.unread > 0 then
		row.name:SetText(Style.Hex("unread") .. display .. "|r")
		row.badge:SetText("(" .. item.unread .. ")")
		row.badge:SetWidth(0)
		local bw = row.badge.GetStringWidth and row.badge:GetStringWidth() or 0
		if bw > 0 then row.badge:SetWidth(math.ceil(bw) + 1) end
	else
		row.name:SetText(display)
		row.badge:SetText("")
		row.badge:SetWidth(0)
	end
	drawAccent(row.accent, item)
	local path, alpha, kind = UI.Dot(item.presence or { state = "unknown" })
	if row.dot.kind ~= kind then
		row.dot.kind = kind
		row.dot.icon:SetTexture(path)
		row.dot.icon:SetAlpha(alpha)
		row.dot.icon:SetDesaturated(kind == "unknown")
	end
	if row.quick:IsShown() then UI.QuickIcon(row) end
	row.detail:SetText(UI.RowDetail(item))
	if item.key == UI.selected then row.sel:Show() else row.sel:Hide() end
	row:Show()
end

local function syncSlider(f, n)
	local slider = f and f.slider
	if not slider then return end
	local maxOffset = math.max(0, n - ROWS)
	UI.syncingSlider = true
	if slider._maxOffset ~= maxOffset then
		slider:SetMinMaxValues(0, maxOffset)
		slider._maxOffset = maxOffset
	end
	slider:SetValue(UI.offset)
	UI.syncingSlider = false
	setButtonEnabled(slider.ScrollUpButton, UI.offset > 0)
	setButtonEnabled(slider.ScrollDownButton, UI.offset < maxOffset)
	if maxOffset > 0 then slider:Show() else slider:Hide() end
end

--- After the rows were redrawn: an open tip of a row's dot or quick button says what the row shows now, or goes (the
--- pointer has not moved, so the game says nothing and the tip named the person who was there before).
local function renewTip(rows)
	local tip = _G.GameTooltip
	if not (tip and type(tip.IsOwned) == "function" and tip:IsShown()) then return end
	for _, r in ipairs(rows) do
		local owner = (tip:IsOwned(r.dot) and r.dot) or (tip:IsOwned(r.quick) and r.quick) or nil
		if owner then
			tip:Hide()
			local enter = r:IsShown() and owner:IsShown() and owner:GetScript("OnEnter")
			if enter then enter(owner) end
			return
		end
	end
end

--- The ten rows, over the list the last redraw built, from UI.offset.
function UI.DrawRows()
	local f, list = UI.frame, UI.list or {}
	local now, painted = time(), 0
	for i = 1, ROWS do
		local item = list[i + UI.offset]
		drawRow(f.rows[i], item, now, UI.listSort, UI.listUnreadFirst, UI.listStickyKey)
		if item then painted = painted + 1 end
	end
	renewTip(f.rows)
	local n = #list
	if f.pos then
		f.pos:SetText(n > 0 and L["POS"]:format(UI.offset + 1, math.min(UI.offset + ROWS, n), n) or "")
	end
	syncSlider(f, n)
	local work = BW.Diag.work
	work.rowsPainted = work.rowsPainted + painted
end

--- What the thread shows was drawn from: the conversation, its lines, the names over it, the day (a line's time
--- reads short today). The same again draws nothing, so a redraw keeps where he scrolled the thread to.
UI.threadDrawn = nil

local function drawnAlready(drawn, want)
	if type(drawn) ~= "table" then return false end
	for k, v in pairs(want) do if drawn[k] ~= v then return false end end
	return true
end

--- One "came online" / "went offline" line in a thread (this session's, never saved).
function UI.MarkLine(name, m, now)
	local text = (m.online and L["CAME_ONLINE"] or L["WENT_OFFLINE"]):format(name)
	return ("%s[%s] %s|r"):format(Style.Hex(m.online and "promote" or "muted"), UI.When(m.t, now), text)
end

--- The thread's presence: the badge under the name, and the notice over the reply box while they are offline.
local function drawPresence(f, key, c, now)
	local badge, notice = f.badge, f.notice
	local p = c and Views.Presence(key, c, now)
	if not p then
		badge:SetText("")
		badge.bg:Hide()
		badge.state = nil
	else
		local path, alpha = UI.Dot(p)
		local icon = alpha >= 1 and ("|T" .. path .. ":0|t ") or ""
		badge:SetText(icon .. UI.PresenceText(p, now))
		local col = Style.TINTS[UI.PresenceTint(p)]
		badge:SetTextColor(col[1], col[2], col[3])
		badge:SetWidth(0)
		local w = badge.GetStringWidth and badge:GetStringWidth() or 0
		if w > badge.maxW then badge:SetWidth(badge.maxW) end
		badge.bg:SetColorTexture(col[1], col[2], col[3], p.state == "unknown" and 0.08 or 0.16)
		badge.bg:Show()
		badge.state = p.state
	end
	local offline = p ~= nil and p.state == "offline"
	if offline ~= notice:IsShown() then
		if offline then
			local h = notice.text.GetStringHeight and notice.text:GetStringHeight() or 0
			notice:SetHeight(math.max(Style.LinesHeight(1, "HINT", 18), math.ceil((tonumber(h) or 0) + 8)))
			notice:Show()
		else
			notice:Hide()
		end
		f.thread:ClearAllPoints()
		f.thread:SetPoint("TOPLEFT", f.well, "TOPLEFT", 8, -6)
		f.thread:SetPoint("BOTTOMRIGHT", f.well, "BOTTOMRIGHT", -8, offline and (notice:GetHeight() + 10) or 6)
	end
end

--- The saved lines, with this session's "came online" / "went offline" lines among them by time (never saved).
local function writeThread(thread, lines, marks, plain, now, linked)
	local nm = marks and #marks or 0
	local mi = 1
	for _, line in ipairs(lines) do
		local r = BW.Decode(line)
		if r then
			while mi <= nm and marks[mi].t <= r.t do
				thread:AddMessage(UI.MarkLine(plain, marks[mi], now))
				mi = mi + 1
			end
			thread:AddMessage(UI.ThreadLine(plain, r, now, linked))
		end
	end
	for i = mi, nm do thread:AddMessage(UI.MarkLine(plain, marks[i], now)) end
end

--- How far up the thread is to stand after a redraw, in lines, and whether a line came in below: where he was
--- reading, with what has come in since below it. At the newest line for another conversation, when he was there
--- already, and after a line of his own.
function UI.KeepPlace(thread, was, lines, marks)
	local offset = thread:GetScrollOffset() or 0
	if offset == 0 or type(was) ~= "table" then return 0, false end
	local added, last = 0, BW.Decode(lines[#lines])
	for i = #lines, 1, -1 do
		if lines[i] == was.tail then break end
		added = added + 1
	end
	if added > 0 and last and last.out then return 0, false end
	local new = added
	for _, m in ipairs(marks or {}) do if m.t > was.markT then added = added + 1 end end
	return offset + added, new > 0
end

--- The button back to the newest line: there only while the thread stands further up.
function UI.DrawToEnd(f, news)
	local up = (f.thread:GetScrollOffset() or 0) > 0
	local b = f.toEnd
	b.news = up and (news or b.news) or false
	if b.news then b.glow:Show() else b.glow:Hide() end
	if up then b:Show() else b:Hide() end
end

local function drawThread(f, db, listed, now)
	local key = UI.selected
	local c = key and db.convs[key]
	drawPresence(f, key, c, now)
	if not c then
		local pick = listed == 0 and "" or L["PICK"]
		if UI.threadDrawn == pick then return end
		local t0 = BW.Diag.Clock()
		UI.threadDrawn = pick
		f.thread:Clear()
		UI.DrawToEnd(f)
		f.head:SetText("")
		f.headName:Hide()
		f.pick:SetText(pick)
		f.box:ClearFocus() -- a hidden box must not keep the keys
		f.box:Hide()
		f.send:Hide()
		BW.Diag.Done("threadRedraw", t0)
		return
	end
	local name = Views.Name(key, c)
	local item = Views.Item(key, c, nil, Views.Of(key, c))
	local who = UI.Who(item)
	if c.kind == "bn" and c.tag then who = c.tag end
	local head = who ~= "" and (name .. "  " .. Style.Hex("muted") .. who .. "|r") or name
	local plain = c.kind == "bn" and BW.TagName(c.tag) or name
	local lines = c.lines
	local marks = BW.Presence.marks[key]
	local nm = marks and #marks or 0
	local drawing = { key = key, lines = lines, n = #lines, head = head, tail = lines[#lines], first = lines[1],
		plain = plain, day = date("%Y-%m-%d", now), marks = nm, markT = nm > 0 and marks[nm].t or 0 }
	if drawnAlready(UI.threadDrawn, drawing) then return end
	local t0 = BW.Diag.Clock()
	local was = UI.threadDrawn
	if type(was) == "table" and was.key ~= key then was, f.toEnd.news = nil, false end
	local place, news = UI.KeepPlace(f.thread, was, lines, marks)
	UI.threadDrawn = drawing
	f.thread:Clear()
	f.head:SetText(head)
	UI.SizeHeadName(f, name, c.kind == "bn")
	writeThread(f.thread, lines, marks, plain, now, UI.ChatName(key) ~= nil)
	if place > 0 then f.thread:SetScrollOffset(place) else f.thread:ScrollToBottom() end
	UI.DrawToEnd(f, news)
	f.pick:SetText("")
	f.box:Show()
	f.send:Show()
	BW.Diag.Done("threadRedraw", t0)
end

local function emptyMessage(list, opts, counts)
	if #list > 0 then return "" end
	if (opts.text or ""):find("%S") ~= nil then return L["NO_MATCH"] end
	-- Only when the presence filter is what emptied it: an empty view still says it is empty.
	local before = counts and counts.all or 0
	if opts.presence == "online" and before > 0 then return L["NO_ONLINE"] end
	if opts.presence == "offline" and before > 0 then return L["NO_OFFLINE"] end
	if opts.unreadOnly then return L["NO_UNREAD"] end
	if opts.unansweredOnly then return L["NO_UNANSWERED"] end
	return L["EMPTY_" .. opts.view:upper()]
end

--- Mark all read, lit only while the list has something unread; Undo after it.
function UI.DrawMarkAll(f, list)
	if UI.undo then
		fitText(f.markAll, L["UNDO_MARK_ALL"], 90)
		f.markAll:SetEnabled(true)
	else
		fitText(f.markAll, L["MARK_ALL_READ"], 90)
		local any = false
		for _, item in ipairs(list) do if (item.unread or 0) > 0 then any = true break end end
		f.markAll:SetEnabled(any)
	end
	UI.FitFooter(f)
end

function UI.Refresh()
	local db = BW.db
	if not (db and UI.button) then return end
	local f = UI.frame
	-- Read only when it can be seen: with the interface hidden (Alt+Z, a cinematic) the window is still "shown". The
	-- window's OnShow redraws it when the interface is back.
	if UI.selected and f:IsVisible() then BW.MarkRead(db, UI.selected) end
	local t0 = BW.Diag.Clock()
	local alerting, unreadAll = Views.AlertTotal(db)
	BW.Diag.Done("alertTotal", t0)
	UI.SetCount(alerting, unreadAll)
	UI.SetGlow(alerting > 0)
	if not f:IsShown() then
		UI.list = nil
		return
	end

	local opts = UI.Options()
	t0 = BW.Diag.Clock()
	local list, quiet, unread, unanswered, counts, unreadConvs = Views.List(db, opts)
	BW.Diag.Done("listRebuild", t0)
	UI.list = list
	UI.presenceCounts = counts
	UI.listSort, UI.listUnreadFirst, UI.listStickyKey = opts.sort, opts.unreadFirst, opts.stickyKey
	UI.unansweredCount = unanswered or 0
	UI.unreadCount = unreadConvs or 0
	UI.offset = math.max(0, math.min(UI.offset, math.max(0, #list - ROWS)))
	local now = time()
	UI.DrawTabs(f, unread)
	UI.DrawBar(f, UI.unansweredCount, UI.unreadCount)
	UI.DrawRows()
	f.empty:SetText(emptyMessage(list, opts, counts))
	UI.DrawMarkAll(f, list)
	f.status:SetText(UI.StatusText(db, quiet))
	drawThread(f, db, #list, now)
end

-- ---------------------------------------------------------------------------
-- Slash commands and the key bindings
-- ---------------------------------------------------------------------------

--- /bolw [reply | next | settings | new | help | diag]. A key added into the game's list, never the list itself assigned
--- (AddonDevelopment.md §1y). /bw is BigWigs' and is left alone.
function UI.Slash(msg)
	local word = type(msg) == "string" and msg:lower():match("^%s*(%S*)") or ""
	if word == "reply" then
		UI.Reply()
	elseif word == "next" then
		UI.NextUnread()
	elseif word == "settings" or word == "options" or word == "config" then
		if NS.Settings then NS.Settings.Open() end
	elseif word == "new" then
		if not NS.Host.OpenWhatsNew() then NS.Print(L["WN_NO_CORE"]) end
	elseif word == "help" or word == "?" then
		NS.Print(L["HELP"])
	elseif word == "diag" then
		if msg:lower():find("^%s*diag%s+reset") then BW.Diag.Reset() end
		NS.Print(L["DIAG"])
		for _, line in ipairs(BW.Diag.Report()) do NS.Print(line) end
	else
		UI.Toggle()
	end
end

_G.SLASH_BOLWHISPERS1 = "/bolw"
_G.SLASH_BOLWHISPERS2 = "/bolwhispers"
_G.SLASH_BOLWHISPERS3 = "/gkw" -- the family's spelling (0.4.0); /bolw and /bolwhispers stay
local slash = rawget(_G, "SlashCmdList")
if type(slash) == "table" then slash.BOLWHISPERS = function(msg) UI.Slash(msg) end end

--- /gw, his GuildWhispers command, on a database that holds GuildWhispers' conversations (that addon is retired).
function NS.RegisterOldSlash()
	if UI.oldSlash then return end
	local list = rawget(_G, "SlashCmdList")
	if type(list) ~= "table" then return end
	_G.SLASH_BOLWHISPERSGW1 = "/gw"
	list.BOLWHISPERSGW = function(msg) UI.Slash(msg) end
	UI.oldSlash = true
end

-- Key Bindings > AddOns (Bindings.xml): the names the game shows.
_G.BINDING_HEADER_BOLWHISPERS = L["BINDING_HEADER"]
_G.BINDING_NAME_BOLWHISPERS_REPLY = L["BINDING_REPLY"]
_G.BINDING_NAME_BOLWHISPERS_TOGGLE = L["BINDING_TOGGLE"]
_G.BINDING_NAME_BOLWHISPERS_NEXT = L["BINDING_NEXT"]
