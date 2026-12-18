-- Import.lua: his GuildWhispers conversations and his WIM history, brought over losslessly.
--
-- The guild lead, 2026-11-27 16:58: "BoL Whispers: replaces GuildWhispers (keeps my conversations, Guild view
-- default)"; 16:52: "something slim that replaces wim". The game loads an addon's saved file only when that addon
-- itself loads, so GuildWhispersDB exists only while the GuildWhispers folder is enabled, and WIM's history only
-- while WIM is. Both are listed in this .toc's ## OptionalDeps, so they load first and their data is there when
-- BoL Whispers loads.
--
-- GUILDWHISPERS. GuildWhispers 1.2.0 stays installed as the carrier of its own file: at login it sees BoL Whispers
-- loaded and steps aside (no button, window, whispers or /gw). Every load where GuildWhispers is loaded, its
-- conversations are merged in line by line (the same time, direction and words is the same line), so a day with
-- BoL Whispers switched off is not lost either. Each is marked the guild's (GuildWhispers kept guild members only).
-- The sort, filter and the two window places are taken once, the first time.
--
-- WIM. WIM's archive (WIM3_HistoryArchive, one serialized string per conversation) is read once per archive update.
-- A conversation where someone wrote is brought over; one holding only his own lines (his recruiting pitches, 5,683
-- of 7,175 on 2026-11-27) is not. They are filed by the same rules as a new whisper: Guild for a member, Recruiting
-- replies for a contact, Others otherwise, all read (WIM showed them). Each string is run with an empty environment,
-- so it can build a table and reach nothing else.
--
-- Nothing is ever written to GuildWhispersDB or WIM's tables: taking BoL Whispers out leaves both as they were.
local _, NS = ...
local BW = NS.BW

local Import = {}
NS.Import = Import
BW.Import = Import

Import.SOURCE_SCHEMA = 1 -- the GuildWhispers schema this reads

local function lineTime(line)
	local r = BW.Decode(line)
	return r and r.t or 0
end

--- Sorts lines by time, keeping the order they were in for lines of the same second (table.sort is not stable).
local function stableByTime(lines)
	local decorated = {}
	for i, line in ipairs(lines) do decorated[i] = { line = line, t = lineTime(line), i = i } end
	table.sort(decorated, function(a, b)
		if a.t ~= b.t then return a.t < b.t end
		return a.i < b.i
	end)
	for i, d in ipairs(decorated) do lines[i] = d.line end
	return lines
end

--- The union of two lists of lines: `have` first, then each line of `from` not in it. Returns it and the new lines.
local function union(have, from)
	local seen, merged, added = {}, {}, {}
	for _, line in ipairs(have) do
		if not seen[line] then seen[line] = true merged[#merged + 1] = line end
	end
	for _, line in ipairs(from) do
		if type(line) == "string" and BW.Decode(line) and not seen[line] then
			seen[line] = true
			merged[#merged + 1] = line
			added[#added + 1] = line
		end
	end
	return merged, added
end

local function newest(lines)
	if #lines <= BW.LINES_MAX then return lines end
	local kept = {}
	for i = #lines - BW.LINES_MAX + 1, #lines do kept[#kept + 1] = lines[i] end
	return kept
end

--- How many of `added` are from them after his last word in `lines`.
local function newFromThem(lines, added)
	local lastOut = 0
	for _, line in ipairs(lines) do
		local r = BW.Decode(line)
		if r.out and r.t > lastOut then lastOut = r.t end
	end
	local n = 0
	for _, line in ipairs(added) do
		local r = BW.Decode(line)
		if not r.out and r.t > lastOut then n = n + 1 end
	end
	return n
end

--- Merges `from` lines into conversation `c`: union in time order (lines of the same second keep their order), the
--- same line once, the newest LINES_MAX kept. `srcUnread` = how many lines from them the source held unread
--- (GuildWhispers' own count; nil for a source that showed them all, as WIM did). Returns how many lines were new.
function Import.MergeInto(c, from, srcUnread)
	local fresh = #c.lines == 0
	local merged, added = union(c.lines, from)
	if #added == 0 then return 0 end
	c.lines = newest(stableByTime(merged))
	srcUnread = tonumber(srcUnread) or 0
	if fresh then
		-- A conversation new here is exactly as unread as it was there.
		c.unread = srcUnread
	elseif srcUnread > 0 then
		-- Lines new here from them, after his last word, that the source had not read either.
		c.unread = (c.unread or 0) + math.min(newFromThem(c.lines, added), srcUnread)
	end
	local firstT, lastT = lineTime(c.lines[1]), lineTime(c.lines[#c.lines])
	c.first = c.first and math.min(c.first, firstT) or firstT
	c.last = math.max(c.last or 0, lastT)
	return #added
end

local function conv(db, key)
	local c = db.convs[key]
	if not c then
		c = { kind = "char", lines = {}, unread = 0, last = 0 }
		db.convs[key] = c
		if BW.WantPresence then BW.WantPresence(key) end
	end
	return c
end

-- ---------------------------------------------------------------------------
-- GuildWhispers
-- ---------------------------------------------------------------------------

--- His sort, filter and window places, the first time only (his later choices here stand).
local function takeSettings(db, src)
	local s, ss = db.settings, type(src.settings) == "table" and src.settings or {}
	if type(ss.sort) == "table" and BW.FIELD[ss.sort.field] and type(ss.sort.desc) == "boolean" then
		s.sort = { field = ss.sort.field, desc = ss.sort.desc }
	end
	if type(ss.filter) == "table" and BW.FIELD[ss.filter.field] and type(ss.filter.text) == "string" then
		s.filter = { field = ss.filter.field, text = ss.filter.text }
	end
	for _, slot in ipairs({ "button", "window" }) do
		local p = ss[slot]
		if s[slot] == nil and type(p) == "table" and type(p[1]) == "string" then
			s[slot] = { p[1], p[2], tonumber(p[3]) or 0, tonumber(p[4]) or 0 }
		end
	end
end

--- One GuildWhispers conversation into this database. Returns how many lines were new.
--- `since` = when this database last read GuildWhispers' file (nil the first time). That file is never written here,
--- so every older line in it was already offered at that read: taking them again would bring back the lines
--- retention removed since, and count them unread at every login (2026-12-05). Only lines it wrote since are new.
local function takeConv(db, key, sc, since)
	local c = conv(db, key)
	c.kind = "char"
	local from = sc.lines
	if since then
		from = {}
		for _, line in ipairs(sc.lines) do
			if lineTime(line) >= since then from[#from + 1] = line end
		end
	end
	local added = Import.MergeInto(c, from, sc.unread)
	if type(c.name) ~= "string" then c.name = type(sc.name) == "string" and sc.name or key end
	if type(c.addr) ~= "string" and type(sc.addr) == "string" then c.addr = sc.addr end
	-- GuildWhispers keeps when a conversation began apart from its lines (trimming them keeps it), and so does this.
	if tonumber(sc.first) then c.first = math.min(c.first or sc.first, tonumber(sc.first)) end
	if tonumber(sc.last) then c.last = math.max(c.last or 0, tonumber(sc.last)) end
	c.guild = true
	c.lead = nil
	return added
end

--- Merges one GuildWhispers database into this one. Returns "merged", conversations seen, lines new; or "none" (no
--- table), "newer" (a GuildWhispers schema this does not know), "blocked" (this database is from a newer BoL
--- Whispers).
function Import.FromGuildWhispers(db, src, now)
	if not db or db.newer then return "blocked" end
	if type(src) ~= "table" or type(src.convs) ~= "table" then return "none" end
	if (tonumber(src.schema) or 1) > Import.SOURCE_SCHEMA then return "newer" end
	local convs, added, lines = 0, 0, 0
	local since = db.imported.GuildWhispers and tonumber(db.imported.GuildWhispers.last)
	for key, sc in pairs(src.convs) do
		if type(key) == "string" and type(sc) == "table" and type(sc.lines) == "table" then
			added = added + takeConv(db, key, sc, since)
			convs = convs + 1
			lines = lines + #sc.lines
		end
	end
	if not db.imported.GuildWhispers then
		takeSettings(db, src)
		db.hidden = db.hidden + (tonumber(src.hidden) or 0)
		db.imported.GuildWhispers = { at = now, convs = convs, lines = lines, schema = tonumber(src.schema) or 1 }
	end
	db.imported.GuildWhispers.last = now
	return "merged", convs, added
end

-- ---------------------------------------------------------------------------
-- WIM
-- ---------------------------------------------------------------------------

--- One WIM conversation string as a list of { t, out, text }, or nil. Run with an empty environment.
function Import.ReadWimConvo(s)
	if type(s) ~= "string" then return nil end
	local load = rawget(_G, "loadstring")
	if type(load) ~= "function" then return nil end
	local fn = load(s)
	if type(fn) ~= "function" then return nil end
	setfenv(fn, {})
	local ok, list = pcall(fn)
	if not ok or type(list) ~= "table" then return nil end
	local out = {}
	for _, m in ipairs(list) do
		if type(m) == "table" and tonumber(m.time) and type(m.msg) == "string" then
			out[#out + 1] = { t = tonumber(m.time), out = not m.inbound, text = m.msg }
		end
	end
	return out
end

--- One WIM conversation into this database, when someone wrote in it. Returns lines new, or nil when not taken.
local function takeWim(db, who, s)
	local key = BW.Key(who)
	local list = key and Import.ReadWimConvo(s)
	if not list then return nil end
	local wrote = false
	for _, m in ipairs(list) do if not m.out then wrote = true break end end
	if not wrote then return nil end
	local lines = {}
	for _, m in ipairs(list) do lines[#lines + 1] = BW.Encode(m.t, m.out, BW.Clip(m.text)) end
	local c = conv(db, key)
	c.kind = "char"
	if type(c.name) ~= "string" then c.name = BW.Display(who) end
	if type(c.addr) ~= "string" then c.addr = who end
	local added = Import.MergeInto(c, lines, nil)
	if BW.IsMember(key) then
		c.guild, c.lead = true, nil
	elseif not c.guild and NS.Host.IsLead(who) then
		c.lead = true
	end
	return added
end

--- Brings WIM's conversations where someone wrote, each character's archive once per WIM update. Returns "merged",
--- conversations brought, lines new; or "none".
function Import.FromWIM(db, archive, now)
	if not db or db.newer then return "blocked" end
	if type(archive) ~= "table" then return "none" end
	db.imported.WIM = type(db.imported.WIM) == "table" and db.imported.WIM or {}
	local done = db.imported.WIM
	local convs, added = 0, 0
	for realm, chars in pairs(archive) do
		for char, rec in pairs(type(chars) == "table" and chars or {}) do
			local mark = tostring(realm) .. "/" .. tostring(char)
			if type(rec) == "table" and type(rec.convos) == "table" and done[mark] ~= rec.updated then
				for who, s in pairs(rec.convos) do
					local n = takeWim(db, who, s)
					if n then convs, added = convs + 1, added + n end
				end
				done[mark] = rec.updated or now
			end
		end
	end
	BW.TrimConvs(db)
	return "merged", convs, added
end

-- ---------------------------------------------------------------------------
-- The folders
-- ---------------------------------------------------------------------------

--- Whether a folder has loaded, and whether it is installed at all.
function Import.Folder(name)
	local addons = _G.C_AddOns
	if type(addons) ~= "table" then return false, false end
	local loaded = type(addons.IsAddOnLoaded) == "function" and addons.IsAddOnLoaded(name) and true or false
	local installed = loaded
	if not installed and type(addons.GetAddOnInfo) == "function" then
		local ok, title = pcall(addons.GetAddOnInfo, name)
		installed = ok and type(title) == "string" and title ~= ""
	end
	return loaded, installed
end

--- Runs whatever can run now. Returns a report: { gw = result, gwConvs, gwAdded, wim = result, wimConvs, wimAdded }.
function Import.Run(db, now)
	local report = {}
	if Import.Folder("GuildWhispers") then
		report.gw, report.gwConvs, report.gwAdded = Import.FromGuildWhispers(db, rawget(_G, "GuildWhispersDB"), now)
	end
	if Import.Folder("WIM") then
		report.wim, report.wimConvs, report.wimAdded = Import.FromWIM(db, rawget(_G, "WIM3_HistoryArchive"), now)
	end
	return report
end
