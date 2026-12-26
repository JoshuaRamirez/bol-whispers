-- Import.lua: what is brought over into this addon's database, losslessly: WIM's history, and what the folder this
-- addon had until 0.4.0 (BoL_Whispers) saved.
--
-- The guild lead, 2026-11-27 16:52: "something slim that replaces wim". The game loads an addon's saved file only
-- when that addon itself loads, so WIM's history exists only while WIM is enabled, and the old folder's only while
-- its stub is. Both are listed in this .toc's ## OptionalDeps, so they load first and their data is there when
-- BoL Whispers loads.
--
-- WIM. WIM's archive (WIM3_HistoryArchive, one serialized string per conversation) is read once per archive update,
-- and after the first time only the lines it gained since: see takeWim.
-- A conversation where someone wrote is brought over; one holding only his own lines (his recruiting pitches, 5,683
-- of 7,175 on 2026-11-27) is not. They are filed by the same rules as a new whisper: Guild for a member, Recruiting
-- replies for a contact, Others otherwise, all read (WIM showed them). Each string is run with an empty environment,
-- so it can build a table and reach nothing else.
--
-- Nothing is ever written to WIM's tables: taking BoL Whispers out leaves them as they were.
--
-- (Until 2026-12-25 the conversations of GuildWhispers, an addon that was never published, were merged in here too.
-- What it saved is in this database: the lines, and `imported.GuildWhispers`, which still gives its owner /gw.)
local _, NS = ...
local BW = NS.BW

local Import = {}
NS.Import = Import
BW.Import = Import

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

--- How many of `lines` are from them.
local function fromThem(lines)
	local n = 0
	for _, line in ipairs(lines) do if not BW.Decode(line).out then n = n + 1 end end
	return n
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
--- (the source's own count; nil for a source that showed them all, as WIM did). Returns how many lines were new.
function Import.MergeInto(c, from, srcUnread)
	local fresh = #c.lines == 0
	local merged, added = union(c.lines, from)
	if #added == 0 then return 0 end
	c.lines = newest(stableByTime(merged))
	srcUnread = tonumber(srcUnread) or 0
	if fresh then
		-- A conversation new here is as unread as it was there, of the lines that came over.
		c.unread = math.min(srcUnread, fromThem(c.lines))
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

--- A long line brought over before 22 Dec 2026 was cut at 255 bytes: made whole, not added beside it.
local function mendCut(c, list)
	for _, m in ipairs(list) do
		if #m.text > BW.TEXT_MAX then
			local cut = BW.Encode(m.t, m.out, BW.Clip(m.text))
			for i, had in ipairs(c.lines) do
				if had == cut then c.lines[i] = BW.Encode(m.t, m.out, BW.Clip(m.text, BW.STORE_MAX)) end
			end
		end
	end
end

--- One WIM conversation into this database: one already here, or one where someone wrote. `since` = WIM's own mark
--- at the last read (nil the first time): every line older than it was offered then. Taking those again brought back,
--- at each login with WIM on, the conversations removed here since, and as many others, unread ones too, went to make
--- room (23 Dec 2026: 130 of the guild lead's 1,500 a login). Returns lines new, or nil when nothing was taken.
local function takeWim(db, who, s, since)
	local key = BW.Key(who)
	local list = key and Import.ReadWimConvo(s)
	if not list then return nil end
	local c = db.convs[key]
	if c then mendCut(c, list) end
	local lines, wrote = {}, c ~= nil
	for _, m in ipairs(list) do
		local text = BW.Clip(m.text, BW.STORE_MAX)
		if not (since and m.t < since) and not (c and BW.Holds(c, m.t, m.out, text)) then
			lines[#lines + 1] = BW.Encode(m.t, m.out, text)
			wrote = wrote or not m.out
		end
	end
	if #lines == 0 or not wrote then return nil end
	c = c or conv(db, key)
	c.kind = "char"
	if type(c.name) ~= "string" then c.name = BW.Display(who) end
	if type(c.addr) ~= "string" then c.addr = who end
	local added = Import.MergeInto(c, lines, nil)
	-- WIM heard them answer a pitch that is still kept apart here
	if fromThem(c.lines) > 0 then BW.AdoptPitch(db, key, c) end
	if BW.IsMember(key) then
		c.guild, c.lead = true, nil
	elseif not c.guild and NS.Host.IsLead(who) then
		c.lead = true
	end
	return added
end

--- Brings WIM's conversations where someone wrote, each character's archive once per WIM update. Returns "merged",
--- conversations that gained a line, lines new; or "none". The list is held to its size at login (Events.lua), once
--- the guild's roster can say who is a member.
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
				local since = tonumber(done[mark])
				for who, s in pairs(rec.convos) do
					local n = takeWim(db, who, s, since)
					if n and n > 0 then convs, added = convs + 1, added + n end
				end
				done[mark] = rec.updated or now
			end
		end
	end
	return "merged", convs, added
end

-- ---------------------------------------------------------------------------
-- The folder this addon had before: BoL_Whispers
-- ---------------------------------------------------------------------------
-- Until 0.4.0 (2026-12-19; the guild lead: "regarding BoL whispers, it should be part of the guildkeeper family of
-- addons") this addon's folder was BoL_Whispers and its saved table BoLWhispersDB. The game keeps saved data in a
-- file named after the folder (SavedVariables/BoL_Whispers.lua) and loads it only for an addon of that name that
-- declares it, so a renamed folder starts with nothing unless the old one is still there to load its file. The
-- BoL_Whispers folder is now a stub that only declares BoLWhispersDB (its Moved.lua), listed in this .toc's
-- ## OptionalDeps so it loads first; what it loaded is carried here ONCE, as a copy. The old table is never
-- written: switching the stub off, or taking it out, after the carry loses nothing, and the old file stays as it was.

Import.OLD_FOLDER = "BoL_Whispers"
Import.OLD_SAVED = "BoLWhispersDB"

local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end

--- Whether saved data is from a newer version of this addon than this one reads.
local function newer(saved)
	return (tonumber(saved.schema) or BW.SCHEMA) > BW.SCHEMA
end

--- The old folder's database `from` merged into this folder's own `db`: a conversation only the old one had comes
--- over whole; one both have is merged line by line, the same line once; pitches and import marks this one lacks
--- come over. The SETTINGS are the old folder's: it is the one the player lived in, and a table of this folder's that
--- exists before the carry is days old at most (a character on which the old folder was switched off logged in
--- first). Of the two keeping rules the one that keeps MORE stands, so the login's expiry that follows cannot remove
--- a line because of the merge. The hidden-whisper count is the larger of the two: both may hold the same
--- imported count, and a sum would count it twice.
local function keepsMore(a, b)
	if a == 0 or b == 0 then return 0 end -- 0 keeps every line
	return math.max(a, b)
end

local function mergeOld(db, from)
	local mine = db.settings
	db.settings = from.settings
	db.settings.keepDays = keepsMore(mine.keepDays, from.settings.keepDays)
	db.settings.keepGuild = mine.keepGuild or from.settings.keepGuild
	for key, oc in pairs(from.convs) do
		local c = db.convs[key]
		if not c then
			db.convs[key] = oc
		else
			Import.MergeInto(c, oc.lines, oc.unread)
			if tonumber(oc.first) then c.first = math.min(c.first or oc.first, oc.first) end
			c.guild = c.guild or oc.guild
			if type(c.addr) ~= "string" and type(oc.addr) == "string" then c.addr = oc.addr end
		end
	end
	for key, p in pairs(from.pitches) do
		if db.pitches[key] == nil then db.pitches[key] = p end
	end
	for name, mark in pairs(from.imported) do
		if db.imported[name] == nil then db.imported[name] = mark end
	end
	db.hidden = math.max(db.hidden, from.hidden)
end

--- This addon's database, with what the BoL_Whispers folder saved carried in the first time both are here.
--- `saved` is this folder's own saved table (nil on its first load), `old` the BoL_Whispers folder's (nil when
--- that folder is not loaded). With no table of its own, the copy of the old one IS the database: every
--- conversation, pitch, setting and import mark as it was. With one of its own already (the new folder ran a while
--- without the old one), the old data is merged in and the old settings taken (mergeOld). Done once (`db.carried`); nothing is carried into, or
--- out of, a newer version's data.
--- Returns the database and, on the load that carried, { from, at, convs, lines }.
function Import.FromOldFolder(saved, old, now)
	local mine = type(saved) == "table"
	if type(old) ~= "table" or (mine and saved.carried ~= nil) then return BW.LoadDB(saved), nil end
	if newer(old) then return BW.LoadDB(saved), nil end
	if mine and newer(saved) then return BW.LoadDB(saved), nil end
	local from = BW.LoadDB(copy(old))
	local convs, lines = 0, 0
	for _, c in pairs(from.convs) do
		convs = convs + 1
		lines = lines + #c.lines
	end
	local db = from
	if mine then
		db = BW.LoadDB(saved)
		mergeOld(db, from)
	end
	db.carried = { from = Import.OLD_FOLDER, at = now, convs = convs, lines = lines }
	return db, db.carried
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

--- Runs whatever can run now. Returns a report: { wim = result, wimConvs, wimAdded }.
function Import.Run(db, now)
	local report = {}
	if Import.Folder("WIM") then
		report.wim, report.wimConvs, report.wimAdded = Import.FromWIM(db, rawget(_G, "WIM3_HistoryArchive"), now)
	end
	return report
end
