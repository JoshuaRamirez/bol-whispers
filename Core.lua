-- Core.lua: every whisper, in and out, character and Battle.net, kept in one conversation per person.
--
-- WHY (the guild lead, 2026-11-27): "i want something slim that replaces wim, based on what i have for guild
-- whispers what about a generic one? what if i expand that and rename it to support any whispers with options to
-- see just the guild whispers". BoL Whispers is GuildWhispers grown to every whisper, with views over them
-- (Views.lua) and the Guild view first. GuildWhispers' origin, 2026-11-25: "something similar to wim, but just
-- focused on the basics and without their look."
--
-- WHAT IS KEPT. Every whisper the game lets an addon read, with three exceptions, each counted or kept elsewhere:
--   * words the game hides from addons (issecretvalue, Forever/Guides/AddonDevelopment.md §1w): their sender is
--     hidden too, so they are counted, never kept;
--   * his recruiting pitch alone (an outgoing whisper matching a recruiting template, to someone not in the
--     guild): kept in a bounded pitch list (three days), not as a conversation, and moved into the conversation
--     the moment the person writes back. GuildKeeper's ledger already records the contact; ~10,000 pitches a week
--     as conversations would be the noise GuildWhispers was made to get away from;
--   * nothing else.
--
-- STORAGE. One string per line ("time<TAB>i|o<TAB>words"), as GuildWhispers and ChatRecorder: a saved variables
-- file is one Lua chunk, and one string costs one constant where a table of fields costs three. Bounded: LINES_MAX
-- lines a conversation; CONVS_MAX conversations in all, guild ones included (those holding only his welcome go
-- first, then the quietest that are not the guild's, then the quietest); PITCH_MAX pitches; and lines older than the
-- "Keep whispers for" days go at login (guild conversations with news are kept by count only while "Always keep
-- guild whispers" is on). Worst case ~160,000 constants (1,500 x 100 lines and a few fields), well under the 262,143
-- a chunk may hold.
local _, NS = ...

local BW = {}
NS.BW = BW
_G.BoLWhispers = BW

BW.SCHEMA = 1
BW.LINES_MAX = 100
BW.CONVS_MAX = 1500
BW.UNREAD_DAYS = 7 -- how long an unread conversation is kept before an answered one when the list is full
BW.PITCH_MAX = 6000 -- ~1,400 pitches a day (AddonDevelopment.md §1z): three days' worth
BW.PENDING_MAX = 200
BW.PITCH_DAYS = 3
BW.TEXT_MAX = 255
-- What a kept line may hold: the chat box limits what is SEEN to 255 bytes, and an item link's hidden part comes on
-- top (Blizzard's ChatFrameEditBox: bytes 1280, visibleBytes 255).
BW.STORE_MAX = 1280
BW.DAY = 86400
BW.DAYS_CHOICES = { 7, 14, 30, 90, 365, 0 }

--- The version the .toc says; "dev" in a working copy (the packager fills @project-version@ from the tag).
function BW.ReadVersion()
	local addons = _G.C_AddOns
	local get = (type(addons) == "table" and addons.GetAddOnMetadata) or _G.GetAddOnMetadata
	local v = type(get) == "function" and get("GuildKeeper_Whispers", "Version") or nil
	if type(v) ~= "string" or v == "" or v:find("@", 1, true) then return "dev" end
	return v
end

local function isSecret(v)
	local probe = _G.issecretvalue
	return probe ~= nil and probe(v) and true or false
end
BW.IsSecret = isSecret

--- What the game handed over, or nil when it is a value the game hides from addons (a secret boolean, number or
--- string, in instances and combat on 12.0): a secret may not be tested (`if`, `and`, `or`, `not`), compared,
--- used as a table key or joined without a "secret value" error, so it is dropped before any of that.
local function clear(v)
	if isSecret(v) then return nil end
	return v
end
BW.Clear = clear

--- Whether a value the game handed over is plainly `true` (a secret one is not known to be).
local function isTrue(v)
	return not isSecret(v) and v == true
end

-- ---------------------------------------------------------------------------
-- Names
-- ---------------------------------------------------------------------------

local function short(full)
	return (full:gsub("%-.*$", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- A roster read asks for the key and the display name of every member, and the same names come back at every update.
-- The answers are kept by full name (the text the game gave, suffix and all), up to NAMES_MAX names; past that the
-- memory is emptied and fills again. A name the game hides is never looked up here: a secret string may not be a key.
local NAMES_MAX = 4096
local nameKey, nameShown, nameCount = {}, {}, 0

local function rememberName(full)
	if nameCount >= NAMES_MAX then nameKey, nameShown, nameCount = {}, {}, 0 end
	local s = short(full)
	nameKey[full] = s ~= "" and s:lower() or false
	nameShown[full] = s ~= "" and s or "?"
	nameCount = nameCount + 1
end

--- How many names the memory holds (a test reads it to see that it stays bounded).
function BW.NameCacheSize() return nameCount end

--- The key for a character: the name without any "-Suffix", spaces squashed, lower case. Forever has no realms
--- (§1g) and its names are "First" or "First Last" (§1f). GuildWhispers' key exactly, so its conversations keep
--- theirs when they are imported.
function BW.Key(full)
	if type(full) ~= "string" or isSecret(full) then return nil end
	local k = nameKey[full]
	if k == nil then
		rememberName(full)
		k = nameKey[full]
	end
	return k or nil
end

--- The name as it reads: without the suffix.
function BW.Display(full)
	if type(full) ~= "string" or isSecret(full) then return "?" end
	local d = nameShown[full]
	if d == nil then
		rememberName(full)
		d = nameShown[full]
	end
	return d
end

--- The key for a Battle.net friend: the BattleTag, the one name that lasts across sessions (the real name the
--- game shows is a protected |K string that means nothing once saved). Never collides with a character's key:
--- no character name holds a colon.
function BW.BnKey(tag)
	if type(tag) ~= "string" or isSecret(tag) or tag == "" then return nil end
	return "bn:" .. tag:lower()
end

--- A BattleTag's name part, "Ann" for "Ann#1234".
function BW.TagName(tag)
	if type(tag) ~= "string" or isSecret(tag) then return "?" end
	local name = tag:match("^([^#]+)")
	return name or tag
end

-- ---------------------------------------------------------------------------
-- The database
-- ---------------------------------------------------------------------------

--- The fields the list can be sorted and filtered by (GuildWhispers 1.1.0's). The guild lead, 2026-11-26: "i want
--- to be able to sort them by last whisper them/me, first whisper, join time, and name, and i want a filter bar".
BW.FIELDS = { "latest", "them", "me", "first", "joined", "name" }
BW.FIELD = {}
for _, f in ipairs(BW.FIELDS) do BW.FIELD[f] = true end
function BW.DefaultDesc(field) return field ~= "name" end

--- The settings, each with its default. Neutral for anyone; the Guild view first, as his GuildWhispers was.
BW.DEFAULTS = {
	view = "guild",
	sound = false, -- the game plays its own tell sound; the minimap icon's glow and count are the alert
	flash = true, -- the game's icon flashes in the taskbar when the game is in the background
	alertLeads = false, -- recruiting replies come by the thousand a week: no alert for them unless asked
	hideInCombat = true,
	keepDays = 30, -- 0 keeps every line
	keepGuild = true, -- guild conversations are kept by count only, as GuildWhispers kept them
	unreadFirst = true, -- pin unread conversations above read rows regardless of sort field
	-- Off: picking a conversation shows it, as it always has. His condition, 2026-11-30: "default is to have selects
	-- in the list produce the chat as normal today." On, it also puts the cursor in the reply box (never in combat).
	focusReply = false,
	presence = "all", -- the All | Online | Offline filter
	minimapAngle = 226, -- where the minimap icon sits, in degrees: one icon's width from GuildKeeper's 200
	shown = false,
}

BW.PRESENCE_FILTERS = { "all", "online", "offline" }
BW.PRESENCE_FILTER = {}
for _, v in ipairs(BW.PRESENCE_FILTERS) do BW.PRESENCE_FILTER[v] = true end

BW.VIEWS = { "all", "guild", "leads", "friends", "others", "bn" }
BW.VIEW = {}
for _, v in ipairs(BW.VIEWS) do BW.VIEW[v] = true end

--- Completes the settings; anything unreadable becomes its default.
function BW.LoadSettings(s)
	for k, v in pairs(BW.DEFAULTS) do
		if type(s[k]) ~= type(v) then s[k] = v end
	end
	if not BW.VIEW[s.view] then s.view = BW.DEFAULTS.view end
	if not BW.PRESENCE_FILTER[s.presence] then s.presence = BW.DEFAULTS.presence end
	-- Only his own tick on the settings page turns it on: the build of 2026-11-30 15:50 had it on by default and may
	-- have saved that.
	if s.focusReplyChosen ~= true then s.focusReply = false end
	local days = false
	for _, d in ipairs(BW.DAYS_CHOICES) do if s.keepDays == d then days = true end end
	if not days then s.keepDays = BW.DEFAULTS.keepDays end
	s.sort = type(s.sort) == "table" and s.sort or {}
	if not BW.FIELD[s.sort.field] then s.sort.field = "latest" end
	if type(s.sort.desc) ~= "boolean" then s.sort.desc = BW.DefaultDesc(s.sort.field) end
	s.filter = type(s.filter) == "table" and s.filter or {}
	if not BW.FIELD[s.filter.field] then s.filter.field = "name" end
	s.filter.text = type(s.filter.text) == "string" and s.filter.text or ""
	return s
end

--- Completes one saved conversation; false for one that cannot be read (it is dropped).
function BW.LoadConv(key, c)
	if type(c) ~= "table" or type(c.lines) ~= "table" then return false end
	c.kind = c.kind == "bn" and "bn" or "char"
	c.unread = tonumber(c.unread) or 0
	c.last = tonumber(c.last) or 0
	c.name = type(c.name) == "string" and c.name or key
	local firstLine = BW.Decode(c.lines[1])
	c.first = tonumber(c.first) or (firstLine and firstLine.t) or c.last
	c.guild = c.guild == true or nil
	c.lead = c.lead == true or nil
	return true
end

--- Reads the database, creating or completing it. Data from a newer schema is left untouched.
function BW.LoadDB(saved)
	local db = type(saved) == "table" and saved or {}
	if (tonumber(db.schema) or BW.SCHEMA) > BW.SCHEMA then
		db.newer = true
		return db
	end
	db.newer = nil -- saved by an older version that met this data: with the right version back, it is read again
	db.schema = BW.SCHEMA
	db.convs = type(db.convs) == "table" and db.convs or {}
	db.pitches = type(db.pitches) == "table" and db.pitches or {}
	db.settings = type(db.settings) == "table" and db.settings or {}
	db.imported = type(db.imported) == "table" and db.imported or {}
	db.hidden = tonumber(db.hidden) or 0
	for key, c in pairs(db.convs) do
		if type(key) ~= "string" or not BW.LoadConv(key, c) then db.convs[key] = nil end
	end
	for key, p in pairs(db.pitches) do
		if type(key) ~= "string" or type(p) ~= "table" then db.pitches[key] = nil end
	end
	BW.LoadSettings(db.settings)
	return db
end

-- ---------------------------------------------------------------------------
-- One line
-- ---------------------------------------------------------------------------

function BW.Encode(t, out, text)
	return ("%d\t%s\t%s"):format(t, out and "o" or "i", text)
end

-- ---------------------------------------------------------------------------
-- Diagnostics: what the window's drawing costs, always counted (a few additions per redraw), shown by /bolw diag.
-- Times come from the client's debugprofilestop (milliseconds); without it only the counts are kept.
-- Added for the guild lead's 2026-11-28 "bol whispers is experience performance issues when scrolling the names
-- list on the left": a wheel tick was rebuilding the whole list twice and the thread once.
-- ---------------------------------------------------------------------------

local Diag = {}
BW.Diag = Diag
Diag.OPS = { "scroll", "listRebuild", "threadRedraw", "alertTotal" }
Diag.WORK = { "convsScanned", "linesDecoded", "rowsPainted" }

function Diag.Reset()
	Diag.ops, Diag.work, Diag.slowest = {}, {}, nil
	for _, op in ipairs(Diag.OPS) do Diag.ops[op] = { n = 0, ms = 0, max = 0 } end
	for _, w in ipairs(Diag.WORK) do Diag.work[w] = 0 end
end
Diag.Reset()

--- The client's clock in milliseconds, or nil outside the game.
function Diag.Clock()
	local f = _G.debugprofilestop
	if type(f) == "function" then return f() end
	return nil
end

--- One operation done; `t0` from Diag.Clock() when it started.
function Diag.Done(op, t0)
	local o = Diag.ops[op]
	o.n = o.n + 1
	local t1 = t0 and Diag.Clock()
	if not t1 then return end
	local ms = t1 - t0
	o.ms = o.ms + ms
	if ms > o.max then o.max = ms end
	if not Diag.slowest or ms > Diag.slowest.ms then Diag.slowest = { op = op, ms = ms } end
end

--- The diagnostics as lines of text.
function Diag.Report()
	local out = {}
	for _, op in ipairs(Diag.OPS) do
		local o = Diag.ops[op]
		out[#out + 1] = ("%s: %d, %.3f ms each, %.3f ms at most"):format(op, o.n, o.n > 0 and o.ms / o.n or 0, o.max)
	end
	local w = Diag.work
	out[#out + 1] = ("conversations scanned %d, lines decoded %d, rows painted %d")
		:format(w.convsScanned, w.linesDecoded, w.rowsPainted)
	if Diag.slowest then out[#out + 1] = ("slowest: %s, %.3f ms"):format(Diag.slowest.op, Diag.slowest.ms) end
	return out
end

--- The inverse of Encode; nil for a line not in the format (skipped, never fatal).
function BW.Decode(line)
	if type(line) ~= "string" then return nil end
	local work = Diag.work
	work.linesDecoded = work.linesDecoded + 1
	local t, dir, text = line:match("^(%d+)\t([io])\t(.*)$")
	if not t then return nil end
	return { t = tonumber(t), out = dir == "o", text = text }
end

--- Clips to the whisper limit (or `max`) at a UTF-8 boundary, so a line is never a broken character.
function BW.Clip(text, max)
	max = max or BW.TEXT_MAX
	if #text <= max then return text end
	local cut = max
	while cut > 0 do
		local b = text:byte(cut + 1)
		if not b or b < 0x80 or b >= 0xC0 then break end
		cut = cut - 1
	end
	return text:sub(1, cut)
end

-- ---------------------------------------------------------------------------
-- Presence: who is online now
-- ---------------------------------------------------------------------------
-- The guild lead, 2026-11-30: "i also want a new feature for filtering by who is online or not and an indicator
-- like a dot in the name list and something else in the chat area." Read only from what the client already tells
-- every addon; nothing is asked of the server for it, and no /who is ever sent (the server throttles it, and its
-- answers would land in his chat). Two kinds of signal:
--   live sources, each read whole on its own event: the guild roster, the friends list, the group, Battle.net
--   friends (Events.lua);
--   hints, one person at a time: a whisper from them, or one to them the server delivered (online); the server's
--   "No player named '...' is currently playing." after a whisper to them (offline); and the "has come online" and
--   "has gone offline" notices the game prints for friends and guild members.
-- A hint outranks the live sources only while it is fresh and newer than their last change for that person (a
-- roster can lag a whisper by a few seconds). With no live source a hint holds for its time and then the person is
-- "unknown": never shown as offline without a reason. Nothing here is saved: presence is about now, and the lines
-- it adds to a thread ("came online", "went offline") last this session only.

local P = {}
BW.Presence = P
P.ONLINE_HINT = 600 -- a whisper says "online" for ten minutes about someone in no list
P.OFFLINE_HINT = 1800 -- "No player named..." says "offline" for half an hour
P.MARKS_MAX = 10 -- "came online" and "went offline" lines kept per conversation, this session only
P.SOURCES = { "guild", "friend", "group", "bn" } -- the order a live source's details are preferred in

function P.Reset()
	P.src = { guild = {}, friend = {}, group = {}, bn = {} } -- source -> key -> record
	P.live = {} -- key -> "online" | "offline" | nil, what the live sources say together
	P.sig = {} -- key -> what was last drawn from them (state, away, zone), to tell a change worth a redraw
	P.changedAt = {} -- key -> when the live sources last changed their answer
	P.hints = {} -- key -> { online, source, t }
	P.lastOnline = {} -- key -> the last time anything said they were online
	P.last = {} -- key -> the state last resolved, for the transition lines
	P.marks = {} -- key -> { { t, online }, ... }
	P.quietUntil = 0 -- no transition lines before this: the lists settle in the first minute after login
end
P.SETTLE = 60
P.Reset()

local function plain(v)
	if type(v) ~= "string" or isSecret(v) or v == "" then return nil end
	return v
end

--- One person as a live source sees them; nil when the game hides whether they are online (a secret answer is no
--- answer, and this source then says nothing about them). A hidden detail is left out.
--- `reuse` is the record this person had from the same source at the last read: when nothing but the time last seen
--- differs it is given back (with that time brought up to date) rather than a new table, so a roster that has not
--- changed makes no tables. Nothing else holds a record: the presence sources are its only owner.
function P.Record(source, online, afk, dnd, zone, level, seen, reuse)
	if isSecret(online) then return nil end
	afk, dnd, level, seen = clear(afk), clear(dnd), clear(level), clear(seen)
	-- Truthy, not "== true": older clients answer 1 or nil.
	online = online and true or false
	afk = (online and afk) and true or nil
	dnd = (online and dnd) and true or nil
	zone = plain(zone)
	level = (type(level) == "number" and level > 0) and level or nil
	seen = tonumber(seen)
	if reuse and reuse.source == source and reuse.online == online and reuse.afk == afk and reuse.dnd == dnd
		and reuse.zone == zone and reuse.level == level then
		reuse.seen = seen
		return reuse
	end
	return { source = source, online = online, afk = afk, dnd = dnd, zone = zone, level = level, seen = seen }
end

--- The live sources' answer for a person: "online", "offline" or nil, and the record the details come from.
local function liveOf(key)
	local state, best
	for _, name in ipairs(P.SOURCES) do
		local rec = P.src[name][key]
		if rec then
			if rec.online then
				if state ~= "online" then state, best = "online", rec end
			elseif not state then
				state, best = "offline", rec
			end
		end
	end
	return state, best
end

local function sigOf(state, rec)
	if not state then return "" end
	return state .. (rec.afk and "/afk" or "") .. (rec.dnd and "/dnd" or "") .. "/" .. (rec.zone or "")
end

--- Settles one person's state and signature from the sources as they stand now; true when what is drawn for them
--- (state, away, zone) changed.
local function look(k, now)
	local state, rec = liveOf(k)
	if state ~= P.live[k] then
		P.live[k] = state
		P.changedAt[k] = now
	end
	if state == "online" then P.lastOnline[k] = now end
	local sig = sigOf(state, rec)
	if sig ~= (P.sig[k] or "") then
		P.sig[k] = sig
		return true
	end
	return false
end

--- One person's record from a live source put in by itself (a conversation begun after the last read), as a read
--- would have put it there. Returns whether what is drawn for them changed.
function P.SetRecord(name, key, rec, now)
	P.src[name][key] = rec
	return look(key, now)
end

--- A live source read whole. Returns the keys whose answer or details changed (key -> true).
function P.SetSource(name, recs, now)
	local old = P.src[name] or {}
	P.src[name] = recs
	local moved = {}
	local function look1(k)
		if look(k, now) then moved[k] = true end
	end
	for k, rec in pairs(old) do
		if recs[k] ~= rec then
			look1(k)
		elseif P.live[k] == "online" then
			-- the same record as at the last read: what the sources say of this person has not changed, so the state
			-- and the signature stand, and only the time they were last known online moves on
			P.lastOnline[k] = now
		end
	end
	for k in pairs(recs) do if not old[k] then look1(k) end end
	return moved
end

--- One person seen online or offline by a whisper or a notice.
function P.Hint(key, online, source, now)
	if not key then return end
	P.hints[key] = { online = online == true, source = source, t = now }
	if online then P.lastOnline[key] = now end
end

local function newest(a, b)
	if a and b then return math.max(a, b) end
	return a or b
end

--- What is known about a person now: { state = "online" | "offline" | "unknown", source, afk, dnd, zone, level,
--- seen (the last time they were known online, or nil) }.
function P.Resolve(key, now)
	local state, rec = liveOf(key)
	local seen = P.lastOnline[key]
	local h = P.hints[key]
	if h then
		local ttl = h.online and P.ONLINE_HINT or P.OFFLINE_HINT
		local fresh = now - h.t <= ttl
		local hinted = h.online and "online" or "offline"
		if fresh and hinted ~= state and (not state or h.t >= (P.changedAt[key] or 0)) then
			if rec then seen = newest(seen, rec.seen) end
			return { state = hinted, source = h.source, seen = seen }
		end
	end
	if state then
		if state == "offline" then
			for _, name in ipairs(P.SOURCES) do
				local r = P.src[name][key]
				if r then seen = newest(seen, r.seen) end
			end
		end
		return { state = state, source = rec.source, afk = rec.afk, dnd = rec.dnd, zone = rec.zone,
			level = rec.level, seen = seen }
	end
	return { state = "unknown", seen = seen }
end

--- Just the state, "online" | "offline" | "unknown", building nothing (Track asks it of many people).
function P.StateOf(key, now)
	local state = liveOf(key)
	local h = P.hints[key]
	if h and now - h.t <= (h.online and P.ONLINE_HINT or P.OFFLINE_HINT) then
		local hinted = h.online and "online" or "offline"
		if hinted ~= state and (not state or h.t >= (P.changedAt[key] or 0)) then return hinted end
	end
	return state or "unknown"
end

--- When the next whisper or notice ages out (the first second Resolve no longer believes it); nil with none held.
--- No game event says so, and the icon's number has to follow it.
function P.NextExpiry(now)
	local at
	for _, h in pairs(P.hints) do
		local ends = h.t + (h.online and P.ONLINE_HINT or P.OFFLINE_HINT) + 1
		if ends > now and (not at or ends < at) then at = ends end
	end
	return at
end

--- Notes who went from online to offline or back since the last look, as lines for their thread (this session
--- only, never saved). Only a move between two known states counts: someone first read at login, or whose whisper
--- has aged into "unknown", did not come or go; and none in the first minute after login, while the lists settle.
--- `keys` (key -> true) limits the look to the people an event touched; nil looks at every conversation. Returns
--- the keys that moved.
function P.Track(db, now, keys)
	local moved = {}
	if not (db and db.convs) then return moved end
	-- A whisper or notice that has aged out is not an event, so it is settled here, on any look: the person's state
	-- becomes what the lists (or nothing) say, with no line: a hint running out is not someone coming or going.
	for key, h in pairs(P.hints) do
		if now - h.t > (h.online and P.ONLINE_HINT or P.OFFLINE_HINT) then
			P.hints[key] = nil
			if db.convs[key] then P.last[key] = P.StateOf(key, now) end
		end
	end
	for key in pairs(keys or db.convs) do
		if db.convs[key] then P.TrackOne(key, now, moved) end
	end
	return moved
end

--- One person's look for Track.
function P.TrackOne(key, now, moved)
	local st = P.StateOf(key, now)
	local was = P.last[key]
	if was == st then return end
	local flipped = (was == "online" and st == "offline") or (was == "offline" and st == "online")
	if flipped and now >= P.quietUntil then
		local m = P.marks[key] or {}
		m[#m + 1] = { t = now, online = st == "online" }
		while #m > P.MARKS_MAX do table.remove(m, 1) end
		P.marks[key] = m
		moved[#moved + 1] = key
	end
	P.last[key] = st
end

--- A client format string ("No player named '%s' is currently playing.") as an anchored pattern capturing its
--- names. Positional forms ("%1$s") read as "%s".
function P.PatternOf(fmt)
	if type(fmt) ~= "string" or fmt == "" then return nil end
	local p = fmt:gsub("%%%d%$s", "%%s"):gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
	p = p:gsub("%%%%s", "(.-)"):gsub("%%%%d", "%%d+")
	return "^" .. p .. "$"
end

--- The three notices read, from the client's own strings in its language (English when one is missing).
P.NOTICES = {
	{ global = "ERR_CHAT_PLAYER_NOT_FOUND_S", english = "No player named '%s' is currently playing.",
		online = false, source = "notfound" },
	{ global = "ERR_FRIEND_ONLINE_SS", english = "|Hplayer:%s|h[%s]|h has come online.", online = true, source = "notice" },
	{ global = "ERR_FRIEND_OFFLINE_S", english = "%s has gone offline.", online = false, source = "notice" },
}

--- A system message: the key it is about, whether it says online, and its source; nil for any other message.
function P.FromSystem(msg)
	if type(msg) ~= "string" or isSecret(msg) then return nil end
	for _, n in ipairs(P.NOTICES) do
		local fmt = _G[n.global]
		if type(fmt) ~= "string" or isSecret(fmt) then fmt = n.english end
		local pattern = P.PatternOf(fmt)
		local name = pattern and msg:match(pattern)
		local key = name and BW.Key(name)
		if key then return key, n.online, n.source end
	end
	return nil
end

local AFK_FLAGS = { [1] = "afk", [2] = "dnd" }

--- A guild roster or group member's away flag: the number the client gives, or its "<AFK>" / "<DND>" text.
local function awayOf(status)
	status = clear(status)
	local flag = status ~= nil and AFK_FLAGS[status] or nil
	if not flag and type(status) == "string" then
		if status == _G.CHAT_FLAG_AFK or status:find("AFK", 1, true) then flag = "afk"
		elseif status == _G.CHAT_FLAG_DND or status:find("DND", 1, true) then flag = "dnd" end
	end
	return flag == "afk", flag == "dnd"
end

--- When an offline guild member was last on, from the roster's "years, months, days, hours ago"; nil inside the
--- hour (the roster cannot say when within it).
local function rosterSeen(i, now)
	if type(_G.GetGuildRosterLastOnline) ~= "function" then return nil end
	local y, mo, d, h = _G.GetGuildRosterLastOnline(i)
	y, mo, d, h = clear(y), clear(mo), clear(d), clear(h)
	if type(y) ~= "number" then return nil end
	local hours = (((y * 12) + (mo or 0)) * 30 + (d or 0)) * 24 + (h or 0)
	if hours <= 0 then return nil end
	return now - hours * 3600
end

-- ---------------------------------------------------------------------------
-- The guild roster and the friends list
-- ---------------------------------------------------------------------------

BW.members = nil -- nil until a real roster has been read; then key -> { name, rank }
BW.friends = {} -- character friends: key -> true

--- BW.Key and BW.Display read off the name memory in one look (a hidden name has neither).
local function keyAndShown(name)
	if type(name) ~= "string" or isSecret(name) then return nil end
	local key = nameKey[name]
	if key == nil then
		rememberName(name)
		key = nameKey[name]
	end
	return key or nil, nameShown[name]
end

BW.rowOf = {} -- key -> the row it had at the last read (a row that has gone is checked before it is used)

--- One roster row's presence record, as the roster read builds it (`reuse` is the record the person had before).
local function rowRecord(i, online, status, zone, level, now, reuse)
	if isSecret(online) then return nil end
	local afk, dnd = awayOf(status)
	return P.Record("guild", online, afk, dnd, zone, level, not online and rosterSeen(i, now) or nil, reuse)
end

--- Reads the roster through the client. nil when it is not a usable baseline: in a guild but no members listed
--- yet (the first roster at login can be empty). Second, who on it is online (Presence records by key). `convs`
--- (key -> conversation), when given, limits the presence records to the people the addon has a conversation with:
--- nothing it shows or tracks is about anyone else, and a conversation begun later is given its record at once
--- (`BW.WantPresence`). The members are always the whole roster.
function BW.ReadRoster(now, convs)
	now = now or time()
	local inGuild = type(_G.IsInGuild) == "function" and clear(_G.IsInGuild())
	if not inGuild then return {}, {} end
	local count = type(_G.GetNumGuildMembers) == "function" and clear(_G.GetNumGuildMembers()) or 0
	if type(count) ~= "number" or count == 0 then return nil end
	local presence = {}
	-- The read before last's table is emptied and filled again (the entries go, the room stays), so a read that
	-- changed nothing makes no table of 900 entries; the read just past is `before`, kept whole for the comparison.
	local members = BW.spareMembers
	BW.spareMembers = nil
	if members then
		for k in pairs(members) do members[k] = nil end
	else
		members = {}
	end
	-- last read's members and records, handed back for a row that has not changed (no table is made for it)
	local before, beforeRecs = BW.members, P.src.guild
	local rowOf = BW.rowOf
	for i = 1, count do
		local name, rank, _, level, _, zone, _, _, online, status = _G.GetGuildRosterInfo(i)
		local key, shown = keyAndShown(name)
		if key then
			rank = clear(rank)
			rank = type(rank) == "string" and rank or ""
			local had = before and before[key]
			if had and had.name == shown and had.rank == rank then
				members[key] = had
			else
				members[key] = { name = shown, rank = rank }
			end
			rowOf[key] = i
			-- Whether they are online, hidden, leaves the roster silent about them rather than calling them offline.
			if not convs or convs[key] then
				presence[key] = rowRecord(i, online, status, zone, level, now, beforeRecs[key])
			end
		end
	end
	return members, presence
end

--- A conversation begun after the last roster read with a guild member: gives them the presence record a read
--- would have, from the row they had at that read. Returns whether what is drawn for them changed.
function BW.WantPresence(key, now)
	if not BW.members or not BW.members[key] or P.src.guild[key] then return false end
	local i = BW.rowOf[key]
	if type(i) ~= "number" then return false end
	local name, _, _, level, _, zone, _, _, online, status = _G.GetGuildRosterInfo(i)
	if BW.Key(name) ~= key then return false end -- the roster has been reordered since; the next read gives it
	local rec = rowRecord(i, online, status, zone, level, now or time(), nil)
	if not rec then return false end
	return P.SetRecord("guild", key, rec, now or time())
end

function BW.IsMember(key)
	return BW.members ~= nil and key ~= nil and BW.members[key] ~= nil
end

function BW.RequestRoster()
	local info = _G.C_GuildInfo
	if type(info) == "table" and type(info.GuildRoster) == "function" then
		info.GuildRoster()
	elseif type(_G.GuildRoster) == "function" then
		_G.GuildRoster()
	end
end

--- A real roster arrived: remembers it, and marks every conversation with a member as the guild's, so it stays
--- in the Guild view after the person leaves (marked "not in the guild now"), as GuildWhispers kept them.
function BW.OnRoster(db, now)
	now = now or time()
	local members, presence = BW.ReadRoster(now, db.convs)
	if not members then return false end
	local before = BW.members
	BW.members = members
	BW.spareMembers = before
	BW.rosterMoved = P.SetSource("guild", presence or {}, now)
	-- Whether anything the window draws moved: the first roster, a conversation's person who joined, left, was
	-- renamed or changed rank (a changed row is a new table, an unchanged one the old table), a conversation newly
	-- marked as the guild's, or a conversation's person whose presence moved. Nothing else on a roster update shows.
	local drawn = before == nil
	for key, c in pairs(db.convs or {}) do
		if before ~= nil and before[key] ~= members[key] then drawn = true end
		if c.kind == "char" and members[key] then
			if c.guild ~= true or c.lead ~= nil then drawn = true end
			c.guild = true
			c.lead = nil
		end
	end
	if not drawn then
		for key in pairs(BW.rosterMoved) do
			if db.convs and db.convs[key] then drawn = true break end
		end
	end
	BW.rosterDrawn = drawn
	return true
end

--- Reads the character friends list (C_FriendList): key -> true, and second who on it is online.
function BW.ReadFriends()
	local fl = _G.C_FriendList
	local out, presence = {}, {}
	if type(fl) ~= "table" or type(fl.GetNumFriends) ~= "function" then return out, presence end
	local n = clear(fl.GetNumFriends())
	for i = 1, type(n) == "number" and n or 0 do
		local info = fl.GetFriendInfoByIndex(i)
		local key = type(info) == "table" and BW.Key(info.name) or nil
		if key and type(info) == "table" then
			out[key] = true
			presence[key] = P.Record("friend", info.connected, info.afk, info.dnd, info.area, info.level)
		end
	end
	return out, presence
end

--- A unit's flag, read truthily (older clients answer 1 or nil); `unknown` when the client has no such function or
--- hides the answer. 12.0 hides UnitIsAFK / UnitIsDND (and may hide UnitIsConnected) for party members in
--- instances and combat as secret booleans, which may not even be tested: testing one raised "attempt to perform
--- boolean test on a secret boolean value" here (his report, 2026-11-30 20:32, Core.lua:587).
local function unitFlag(fn, unit, unknown)
	if type(fn) ~= "function" then return unknown end
	local v = fn(unit)
	if isSecret(v) then return unknown end
	return v and true or false
end
BW.UnitFlag = unitFlag

--- One group member as a Presence record. Hidden flags: someone in the group whose connection is hidden counts as
--- connected (they are in the group, and the game says nothing to the contrary); hidden away / busy as neither.
local function groupRecord(unit)
	local online = unitFlag(_G.UnitIsConnected, unit, true)
	local level = type(_G.UnitLevel) == "function" and clear(_G.UnitLevel(unit)) or nil
	return P.Record("group", online, unitFlag(_G.UnitIsAFK, unit, false), unitFlag(_G.UnitIsDND, unit, false), nil,
		level)
end

--- A unit's full name. On Forever UnitName returns the first name and the surname apart, and the first name alone is
--- someone else's; nil when the game hides either.
local function unitName(unit)
	local first, surname = _G.UnitName(unit)
	if isSecret(first) or isSecret(surname) or type(first) ~= "string" then return nil end
	if type(surname) == "string" and surname ~= "" and not surname:find("-", 1, true) then
		return first .. " " .. surname
	end
	return first
end

--- Who in the group or raid is connected: key -> Presence record (never the player).
function BW.ReadGroup()
	local out = {}
	local n = type(_G.GetNumGroupMembers) == "function" and clear(_G.GetNumGroupMembers()) or 0
	if type(n) ~= "number" or n == 0 or type(_G.UnitName) ~= "function" then return out end
	local raid = type(_G.IsInRaid) == "function" and clear(_G.IsInRaid())
	local prefix, count = raid and "raid" or "party", raid and n or n - 1
	local me = BW.Key(unitName("player"))
	for i = 1, count do
		local unit = prefix .. i
		local key = BW.Key(unitName(unit)) -- nil for a hidden name
		if key and key ~= me then out[key] = groupRecord(unit) end
	end
	return out
end

--- How many Battle.net friends the client lists; 0 when it hides the count.
local function bnCount()
	local n = clear(_G.BNGetNumFriends())
	return type(n) == "number" and n or 0
end

--- Who on the Battle.net friends list is online: "bn:<battletag>" -> Presence record.
function BW.ReadBnPresence()
	local out = {}
	local bn = _G.C_BattleNet
	if type(bn) ~= "table" or type(bn.GetFriendAccountInfo) ~= "function" or type(_G.BNGetNumFriends) ~= "function" then
		return out
	end
	for i = 1, bnCount() do
		local info = bn.GetFriendAccountInfo(i)
		local tag = type(info) == "table" and plain(info.battleTag) or nil
		if tag and type(info) == "table" then
			local game = clear(info.gameAccountInfo)
			game = type(game) == "table" and game or {}
			local online = isTrue(game.isOnline) or isTrue(info.isOnline)
			-- Hidden and not otherwise known online: Battle.net says nothing about them, rather than "offline".
			if online or not (isSecret(game.isOnline) or isSecret(info.isOnline)) then
				out[BW.BnKey(tag)] = P.Record("bn", online, isTrue(info.isAFK) or isTrue(game.isGameAFK),
					isTrue(info.isDND) or isTrue(game.isGameBusy), game.areaName, nil, info.lastOnlineTime)
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------------------
-- Battle.net friends
-- ---------------------------------------------------------------------------

--- The friend behind a Battle.net account id, from the friends list: { id, tag, name }, or nil. `name` is the
--- game's own (a protected string it draws but an addon cannot read); only the BattleTag is ever saved.
--- Returns "secret" when the game hides the friend's BattleTag from addons.
function BW.BnFriend(id)
	local bn = _G.C_BattleNet
	if type(bn) ~= "table" or type(bn.GetFriendAccountInfo) ~= "function" or type(_G.BNGetNumFriends) ~= "function" then
		return nil
	end
	for i = 1, bnCount() do
		local info = bn.GetFriendAccountInfo(i)
		if type(info) == "table" and id ~= nil and clear(info.bnetAccountID) == id then
			if isSecret(info.battleTag) then return "secret" end
			if type(info.battleTag) == "string" and info.battleTag ~= "" then
				return { id = id, tag = info.battleTag, name = info.accountName }
			end
		end
	end
	return nil
end

--- The friend with a BattleTag now: { id, tag, name }, or nil (not a friend any more, or offline lists).
function BW.BnByTag(tag)
	local bn = _G.C_BattleNet
	if type(tag) ~= "string" or type(bn) ~= "table" or type(bn.GetFriendAccountInfo) ~= "function"
		or type(_G.BNGetNumFriends) ~= "function" then
		return nil
	end
	local want = tag:lower()
	for i = 1, bnCount() do
		local info = bn.GetFriendAccountInfo(i)
		if type(info) == "table" and type(info.battleTag) == "string" and not isSecret(info.battleTag)
			and info.battleTag:lower() == want then
			return { id = clear(info.bnetAccountID), tag = info.battleTag, name = info.accountName }
		end
	end
	return nil
end

-- ---------------------------------------------------------------------------
-- Filing
-- ---------------------------------------------------------------------------

--- Keeps CONVS_MAX conversations. What goes first: one holding only his welcome or pitch (no news), then the
--- quietest that is not the guild's, one unread for less than UNREAD_DAYS excepted, then the quietest. Unread used to
--- protect for good: a recruiter's unanswered replies filled the list, and every conversation he had answered went
--- within days (22 Dec 2026). Every conversation counts, the guild's too. `keep` (a key) stays whatever it is: a new
--- person's whisper used to be dropped as it arrived when all kept were the guild's.
function BW.TrimConvs(db, keep)
	local n = 0
	for _ in pairs(db.convs) do n = n + 1 end
	if n <= BW.CONVS_MAX then return end
	local now = time()
	local fresh = now - BW.UNREAD_DAYS * BW.DAY
	local views = NS.Views
	local function Rank(key, c)
		if key == keep then return 3 end
		if views and not views.HasNews(c, now) then return 0 end
		return (BW.IsGuild(key, c) or ((c.unread or 0) > 0 and c.last >= fresh)) and 2 or 1
	end
	--- Whether conversation a goes before b.
	local function Before(rankA, lastA, keyA, rankB, lastB, keyB)
		if rankA ~= rankB then return rankA < rankB end
		if lastA ~= lastB then return lastA < lastB end
		return keyA > keyB
	end
	-- One too many, as after every whisper from somebody new to a full list: one pass and no table (a sort of all
	-- 1,500 left 252 KB of garbage a whisper).
	if n == BW.CONVS_MAX + 1 then
		local key, rank, last
		for k, c in pairs(db.convs) do
			local r = Rank(k, c)
			if key == nil or Before(r, c.last, k, rank, last, key) then key, rank, last = k, r, c.last end
		end
		db.convs[key] = nil
		return
	end
	local list = {}
	for key, c in pairs(db.convs) do list[#list + 1] = { key = key, last = c.last, rank = Rank(key, c) } end
	table.sort(list, function(a, b) return Before(a.rank, a.last, a.key, b.rank, b.last, b.key) end)
	for i = 1, n - BW.CONVS_MAX do db.convs[list[i].key] = nil end
end
local trimConvs = BW.TrimConvs

local function keepNewest(lines)
	if #lines <= BW.LINES_MAX then return lines end
	local kept = {}
	for i = #lines - BW.LINES_MAX + 1, #lines do kept[#kept + 1] = lines[i] end
	return kept
end

--- Files one line. `who` = { kind, name, addr, tag }. `out` is his own words going out; `auto` an addon's, sent for
--- him (GuildPolls' thank-you): that answers nothing.
function BW.File(db, key, who, text, out, now, auto)
	local c = db.convs[key]
	if not c then
		c = { kind = who.kind or "char", name = who.name or key, lines = {}, unread = 0, last = 0, first = now }
		db.convs[key] = c
		BW.WantPresence(key, now)
	end
	if type(who.name) == "string" and who.name ~= "" then c.name = who.name end
	if type(who.addr) == "string" and who.addr ~= "" then c.addr = who.addr end
	if type(who.tag) == "string" and who.tag ~= "" then c.tag = who.tag end
	local lines = c.lines
	local before = lines[#lines] and BW.Decode(lines[#lines])
	-- still waiting for his answer, though the last line is one of his own
	c.waiting = (out and auto and (c.waiting or (before ~= nil and not before.out))) and true or nil
	lines[#lines + 1] = BW.Encode(now, out, BW.Clip(text, BW.STORE_MAX))
	c.lines = keepNewest(lines)
	if now > c.last then c.last = now end
	if out then
		if not auto then c.unread = 0 end -- answering is reading
	else
		-- Counted even when this conversation is on screen: the redraw that follows (UI.Refresh) marks it read.
		c.unread = c.unread + 1
	end
	trimConvs(db, key)
	return c
end

--- Keeps a pitch apart: newest PITCH_MAX people, PITCH_DAYS days, the newest three lines each.
function BW.KeepPitch(db, key, who, text, now)
	local p = db.pitches[key]
	if not p then
		p = { name = who.name, addr = who.addr, lines = {} }
		db.pitches[key] = p
	end
	p.lines[#p.lines + 1] = BW.Encode(now, true, BW.Clip(text, BW.STORE_MAX))
	while #p.lines > 3 do table.remove(p.lines, 1) end
	p.last = now
	BW.TrimPitches(db, now)
end

--- Runs after every pitch, so it makes no table while nothing or one is over (a list of the 1,800 he had on
--- 23 Dec 2026, made and thrown away at each whisper, was a quarter of a megabyte).
function BW.TrimPitches(db, now)
	local cutoff, n = now - BW.PITCH_DAYS * BW.DAY, 0
	local oldest, oldestLast
	for key, p in pairs(db.pitches) do
		local last = tonumber(p.last) or 0
		if last < cutoff or type(p.lines) ~= "table" then
			db.pitches[key] = nil
		else
			n = n + 1
			if not oldest or last < oldestLast or (last == oldestLast and key > oldest) then
				oldest, oldestLast = key, last
			end
		end
	end
	if n <= BW.PITCH_MAX then return end
	if n == BW.PITCH_MAX + 1 then
		db.pitches[oldest] = nil
		return
	end
	local list = {}
	for key, p in pairs(db.pitches) do list[#list + 1] = { key = key, last = tonumber(p.last) or 0 } end
	table.sort(list, function(a, b) if a.last ~= b.last then return a.last > b.last end return a.key < b.key end)
	for i = BW.PITCH_MAX + 1, #list do db.pitches[list[i].key] = nil end
end

BW.SAME_SECONDS = 2 -- WIM and this addon time one whisper apart by up to this

--- Whether conversation `c` holds a line said at `t`, heard by the other addon too while both ran.
function BW.Holds(c, t, out, text)
	for i = #c.lines, 1, -1 do
		local r = BW.Decode(c.lines[i])
		if r and r.t < t - BW.SAME_SECONDS then return false end -- lines are in time order
		if r and r.out == out and r.text == text and math.abs(r.t - t) <= BW.SAME_SECONDS then return true end
	end
	return false
end

--- The person wrote back: their pitch lines go into the conversation, in time order, before their words; one that WIM
--- brought into it already is not added again.
function BW.AdoptPitch(db, key, c)
	local p = db.pitches[key]
	if not p then return end
	db.pitches[key] = nil
	local merged = {}
	for _, line in ipairs(p.lines or {}) do
		local r = BW.Decode(line)
		if not (r and BW.Holds(c, r.t, r.out, r.text)) then merged[#merged + 1] = line end
	end
	for _, line in ipairs(c.lines) do merged[#merged + 1] = line end
	-- lines of the same second keep their order
	local order = {}
	for i, line in ipairs(merged) do
		local r = BW.Decode(line)
		order[i] = { line = line, t = r and r.t or 0, i = i }
	end
	table.sort(order, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.i < b.i end)
	for i, o in ipairs(order) do merged[i] = o.line end
	c.lines = keepNewest(merged)
	local firstLine = BW.Decode(c.lines[1])
	if firstLine and firstLine.t < c.first then c.first = firstLine.t end
end

-- Whether a whisper going out is GuildPolls' automatic thank-you.
local function isThanks(text)
	local polls = rawget(_G, "GuildPolls")
	return type(polls) == "table" and type(polls.WasThanks) == "function" and polls.WasThanks(text) == true
end

--- One character whisper, in or out. Returns "filed", "pitch", "hidden" or "ignored", and the conversation.
function BW.Hear(db, text, who, out, now, guid)
	if not db or db.newer then return "ignored" end
	now = now or time()
	if isSecret(text) or isSecret(who) then
		db.hidden = db.hidden + 1
		return "hidden"
	end
	if type(text) ~= "string" or type(who) ~= "string" then return "ignored" end
	guid = clear(guid) -- a hidden GUID is passed on to no one
	local key = BW.Key(who)
	if not key then return "ignored" end
	local member = BW.IsMember(key)
	local person = { kind = "char", name = BW.Display(who), addr = who }
	if out and not member and not db.convs[key] and NS.Host and NS.Host.IsPitch(text, now) then
		BW.KeepPitch(db, key, person, text, now)
		return "pitch"
	end
	local c = BW.File(db, key, person, text, out, now, out and isThanks(text))
	if member then
		c.guild = true
		c.lead = nil
	elseif not c.guild and NS.Host and NS.Host.IsLead(who, guid) then
		c.lead = true
	end
	if not out then BW.AdoptPitch(db, key, c) end
	return "filed", c
end

BW.bnPending = {}

--- One Battle.net whisper, in or out. `id` is the account id the event gives (its 13th argument), which names the
--- friend for this session only; the BattleTag is read from the friends list by it. Right after login that list
--- can still be empty: the whisper waits in memory (PENDING_MAX) and is filed when the list comes (FlushBn).
--- Returns "filed", "pending", "hidden" or "ignored", and the conversation.
function BW.HearBn(db, text, id, out, now)
	if not db or db.newer then return "ignored" end
	now = now or time()
	if isSecret(text) or isSecret(id) then
		db.hidden = db.hidden + 1
		return "hidden"
	end
	if type(text) ~= "string" or type(id) ~= "number" then return "ignored" end
	local friend = BW.BnFriend(id)
	if friend == "secret" then
		db.hidden = db.hidden + 1
		return "hidden"
	end
	if not friend then
		if #BW.bnPending < BW.PENDING_MAX then
			BW.bnPending[#BW.bnPending + 1] = { text = text, id = id, out = out, t = now }
		end
		return "pending"
	end
	local key = BW.BnKey(friend.tag)
	local c = BW.File(db, key, { kind = "bn", name = BW.TagName(friend.tag), tag = friend.tag }, text, out, now)
	return "filed", c
end

--- Files the Battle.net whispers that waited for the friends list; those still unknown wait on. Returns how many
--- were filed. `onFiled(c, out)`, when given, runs for each one filed: what a whisper heard at once gets (the alert,
--- the online mark) is owed to one filed late too (2026-12-05).
function BW.FlushBn(db, onFiled)
	local waiting = BW.bnPending
	BW.bnPending = {}
	local filed = 0
	for _, p in ipairs(waiting) do
		local result, c = BW.HearBn(db, p.text, p.id, p.out, p.t)
		if result == "filed" then
			filed = filed + 1
			if onFiled then onFiled(c, p.out) end
		end
	end
	return filed
end

-- ---------------------------------------------------------------------------
-- Days
-- ---------------------------------------------------------------------------

--- Whether a conversation is his guild's (kept by count only while "Always keep guild whispers" is on).
function BW.IsGuild(key, c)
	return c.kind == "char" and (c.guild == true or BW.IsMember(key))
end

--- After lines went: no more unread than lines from them that are left. One marked unread by hand stays at one.
local function capUnread(c)
	if (c.unread or 0) == 0 then return end
	local inbound = 0
	for _, line in ipairs(c.lines) do
		local r = BW.Decode(line)
		if r and not r.out then inbound = inbound + 1 end
	end
	c.unread = math.min(c.unread, math.max(1, inbound))
end

--- Drops lines older than "Keep whispers for"; a conversation with no line left goes. A guild conversation with news
--- is kept by count only while "Always keep guild whispers" is on; one holding only his welcome ages like any other.
--- Returns lines dropped.
function BW.Expire(db, now)
	local s = db.settings
	local days = tonumber(s.keepDays) or 0
	local dropped = 0
	if days > 0 then
		local cutoff = now - days * BW.DAY
		for key, c in pairs(db.convs) do
			if not (s.keepGuild and BW.IsGuild(key, c) and NS.Views.HasNews(c, now)) then
				local kept = {}
				for _, line in ipairs(c.lines) do
					local r = BW.Decode(line)
					if r and r.t >= cutoff then kept[#kept + 1] = line else dropped = dropped + 1 end
				end
				if #kept == 0 then
					db.convs[key] = nil
				elseif #kept < #c.lines then
					c.lines = kept
					capUnread(c)
				end
			end
		end
	end
	BW.TrimPitches(db, now)
	return dropped
end

-- ---------------------------------------------------------------------------
-- Reading and answering
-- ---------------------------------------------------------------------------

function BW.MarkRead(db, key)
	local c = db.convs[key]
	if c then c.unread = 0 end
end

--- Marks a read conversation unread (unread = 1). Leaves already-unread conversations untouched; returns true on change.
function BW.MarkUnread(db, key)
	local c = db.convs[key]
	if not c or (c.unread or 0) > 0 then return false end
	c.unread = 1
	return true
end

--- Marks every conversation in `keys` read at once. Returns what it changed (key -> the unread it had), for Undo,
--- and how many conversations that was.
function BW.MarkAllRead(db, keys)
	local before, n = {}, 0
	for _, key in ipairs(keys or {}) do
		local c = db.convs[key]
		if c and (c.unread or 0) > 0 then
			before[key] = c.unread
			c.unread = 0
			n = n + 1
		end
	end
	return before, n
end

--- Undoes MarkAllRead: each conversation gets its unread back, unless a new whisper has made it unread again since
--- (it is left as it is). Returns how many were put back.
function BW.UndoMarkAll(db, before)
	local n = 0
	for key, unread in pairs(before or {}) do
		local c = db.convs[key]
		if c and (c.unread or 0) == 0 then
			c.unread = unread
			n = n + 1
		end
	end
	return n
end

--- What may go out: 255 bytes of words, as the chat box allows; an item link's hidden part comes on top.
local function toSend(text)
	return BW.Clip(text, text:find("|H", 1, true) and BW.STORE_MAX or BW.TEXT_MAX)
end

--- Hands one whisper to the client. False when the client refused it: a refused call raises no error, it fires
--- ADDON_ACTION_BLOCKED or ADDON_ACTION_FORBIDDEN while it runs (Events.lua notes that in BW.sendRefused).
local function handOver(send, ...)
	BW.sending, BW.sendRefused = true, false
	local ok = pcall(send, ...)
	BW.sending = false
	return ok and not BW.sendRefused
end

--- Sends a whisper to a conversation's person. Must run from a press or Enter (a hardware event). The line is
--- filed when the server echoes it (CHAT_MSG_WHISPER_INFORM, CHAT_MSG_BN_WHISPER_INFORM), never here, so a
--- whisper the server refused is never shown as said. Returns true when handed to the client, else false and
--- why ("empty", "gone", "offline", "refused").
function BW.Send(db, key, text)
	if type(text) ~= "string" then return false, "empty" end
	text = text:gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then return false, "empty" end
	local c = db.convs[key]
	if not c then return false, "gone" end
	if c.kind == "bn" then
		local friend = BW.BnByTag(c.tag)
		if not friend or type(_G.BNSendWhisper) ~= "function" then return false, "offline" end
		if not handOver(_G.BNSendWhisper, friend.id, toSend(text)) then return false, "refused" end
		return true
	end
	local target = c.addr or c.name
	local info = _G.C_ChatInfo
	local send = (type(info) == "table" and info.SendChatMessage) or _G.SendChatMessage
	if type(send) ~= "function" then return false, "offline" end
	if not handOver(send, toSend(text), "WHISPER", nil, target) then return false, "refused" end
	return true
end
