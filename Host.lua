-- Host.lua: what BoL Whispers reads from GuildKeeper or BoL Core when one is installed, and nothing when not.
--
-- BoL Whispers stands alone (no ## Dependencies): anyone can use it. When the guild lead's GuildKeeper or an
-- officer's BoL Core and BoL Recruiter are installed it reads four things from them, every call in pcall so a
-- change on their side can only show more, never break this:
--   * when each member joined (Census.Members, joinedAt): the "Join time" sort and filter;
--   * who recruiting has contacted (Ledger.ResolveKey, Ledger.Get): the Recruiting replies view;
--   * his welcome lines (Templates.Welcome, Retired, SEEDS, the follow-up, the schema's older wordings): a
--     conversation holding only his welcome is not listed (GuildWhispers 1.1.0's rule);
--   * his recruiting pitches (Templates.All): a pitch alone is kept apart, not listed (Core.lua).
-- The core is found by its one global: BoL (BoL Core, from GuildKeeper 3.0.0 on) else GuildKeeper (before it).
--
-- RECOGNISING A TEMPLATED LINE (GuildWhispers 1.1.0, AddonDevelopment.md §1z): by the template, never a copied
-- string. A {token} becomes any text, every space run optional, the rest is escaped and anchored, and a template
-- with fewer than MIN literal characters is refused so "{name}" alone can never match every line. Without a core
-- nothing is a welcome or a pitch, so its absence can only show more, never hide a real whisper.
local _, NS = ...
local BW = NS.BW

local Host = {}
NS.Host = Host
BW.Host = Host

Host.REBUILD = 10 -- seconds a set of patterns is trusted before the core is read again
Host.MIN = 12 -- literal characters a pattern needs
Host.gen = 0 -- bumped whenever a set of patterns changes, so answers built on the old set are not trusted

--- The core's table, or nil.
function Host.Core()
	local core = rawget(_G, "BoL")
	if type(core) == "table" then return core end
	core = rawget(_G, "GuildKeeper")
	if type(core) == "table" then return core end
	return nil
end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, value = pcall(fn, ...)
	if ok then return value end
	return nil
end
Host.Call = call

--- Whether recruiting is installed (the Recruiting replies view shows only then).
function Host.HasRecruiting()
	local core = Host.Core()
	return core ~= nil and type(core.Ledger) == "table" and type(core.Ledger.Get) == "function"
end

-- ---------------------------------------------------------------------------
-- Patterns
-- ---------------------------------------------------------------------------

--- The text a template can become, as an anchored pattern; nil for one too short to trust.
function Host.Pattern(text)
	if type(text) ~= "string" then return nil end
	local literal = text:gsub("{%w+}", ""):gsub("%s+", "")
	if #literal < Host.MIN then return nil end
	local p = text:gsub("^%s+", ""):gsub("%s+$", "")
	p = p:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	p = p:gsub("{%w+}", "\1"):gsub("%s+", "%%s*"):gsub("\1", ".-")
	return "^%s*" .. p .. "%s*$"
end

--- Every text the core whispers, or ever whispered, to welcome a new member.
function Host.WelcomeTexts()
	local texts = {}
	local core = Host.Core()
	if not core then return texts end
	local function add(t) if type(t) == "string" then texts[#texts + 1] = t end end
	-- Keys and values both: a pool is a list, a rewording table maps the old text to the new.
	local function addAll(list)
		if type(list) ~= "table" then return end
		for k, v in pairs(list) do add(k) add(v) end
	end
	local followups = {}
	local T = core.Templates
	if type(T) == "table" then
		addAll(call(T.Welcome, "WHISPER"))
		addAll(call(T.Retired, "WHISPER"))
		if type(T.SEEDS) == "table" then addAll(T.SEEDS.WHISPER) end
	end
	if type(core.Config) == "table" then
		followups[#followups + 1] = call(core.Config.Get, "pipeline.welcomeFollowup")
	end
	local schema = core.Schema
	if type(schema) == "table" then
		local defaults = type(schema.DEFAULTS) == "table" and schema.DEFAULTS.pipeline
		if type(defaults) == "table" then followups[#followups + 1] = defaults.welcomeFollowup end
		for name, t in pairs(schema) do
			if type(name) == "string" and type(t) == "table"
				and (name:find("^REWORDED_") or name:find("^OLD_TEXTS_")) then
				addAll(t.welcomeTemplates)
				followups[#followups + 1] = t.welcomeFollowup
			end
		end
	end
	for _, f in pairs(followups) do
		if type(f) == "string" and f ~= "" then
			add(f)
			addAll(call(core.SplitChat, f, core.CHAT_LIMIT))
		end
	end
	return texts
end

--- Adds every string key and value of a table to `texts`.
local function addPairs(texts, t)
	if type(t) ~= "table" then return end
	for k, v in pairs(t) do
		if type(k) == "string" then texts[#texts + 1] = k end
		if type(v) == "string" then texts[#texts + 1] = v end
	end
end

--- Older pitch wordings, from the migrations that replaced them (Schema.REWORDED_*.templates maps old to new), and
--- the shipped ones (Schema.DEFAULTS.templates): a pitch sent before a rewording is still a pitch.
local function oldPitches(texts, schema)
	if type(schema) ~= "table" then return end
	for name, t in pairs(schema) do
		if type(name) == "string" and type(t) == "table" and (name:find("^REWORDED_") or name:find("^OLD_TEXTS_")) then
			addPairs(texts, t.templates)
		end
	end
	local d = type(schema.DEFAULTS) == "table" and schema.DEFAULTS.templates
	if type(d) ~= "table" then return end
	for _, t in pairs(d) do
		if type(t) == "string" then
			texts[#texts + 1] = t
		elseif type(t) == "table" and type(t.text) == "string" then
			texts[#texts + 1] = t.text
		end
	end
end

--- Every recruiting template's text (enabled or not: a pitch sent yesterday from a template turned off today is
--- still a pitch), and every older wording the core's migrations name.
function Host.PitchTexts()
	local texts = {}
	local core = Host.Core()
	if not core then return texts end
	local T = core.Templates
	local all = type(T) == "table" and call(T.All) or nil
	if type(all) == "table" then
		for _, t in pairs(all) do
			if type(t) == "table" and type(t.text) == "string" then texts[#texts + 1] = t.text end
		end
	end
	oldPitches(texts, core.Schema)
	return texts
end

local function build(texts)
	local patterns, seen = {}, {}
	for _, text in ipairs(texts) do
		local p = Host.Pattern(text)
		if p and not seen[p] then
			seen[p] = true
			patterns[#patterns + 1] = p
		end
	end
	return patterns
end

Host.sets = {
	welcome = { read = Host.WelcomeTexts },
	pitch = { read = Host.PitchTexts },
}

--- Whether a text is one of a set's lines ("welcome" or "pitch"), patterns rebuilt every REBUILD seconds.
function Host.Is(set, text, now)
	if type(text) ~= "string" then return false end
	local s = Host.sets[set]
	now = now or time()
	if not s.patterns or now - s.built >= Host.REBUILD or now < s.built then
		local patterns = build(s.read())
		local sig = table.concat(patterns, "\0")
		-- Read again every REBUILD seconds, but answers are forgotten only when the templates really changed.
		if sig ~= s.sig then
			s.memo, s.sig = {}, sig
			Host.gen = Host.gen + 1
		end
		s.patterns, s.built = patterns, now
	end
	local hit = s.memo[text]
	if hit == nil then
		hit = false
		for _, p in ipairs(s.patterns) do
			if text:find(p) then hit = true break end
		end
		s.memo[text] = hit
	end
	return hit
end

function Host.IsWelcome(text, now) return Host.Is("welcome", text, now) end

--- A pitch is a recruiting template's line that is not also a welcome line.
function Host.IsPitch(text, now)
	return Host.Is("pitch", text, now) and not Host.Is("welcome", text, now)
end

--- Forgets the patterns, so the next question reads the core again (tests, and a core that loads late).
function Host.Reset()
	for _, s in pairs(Host.sets) do s.patterns, s.built, s.memo, s.sig = nil, nil, nil, nil end
	Host.joins = nil
	Host.gen = Host.gen + 1
end

-- ---------------------------------------------------------------------------
-- Recruiting and the census
-- ---------------------------------------------------------------------------

--- Whether recruiting has a ledger entry for this person in the current guild (they were contacted).
function Host.IsLead(name, guid)
	local core = Host.Core()
	local ledger = core and core.Ledger
	if type(ledger) ~= "table" then return false end
	local short = type(name) == "string" and name:gsub("%-.*$", "") or nil
	local key = call(ledger.ResolveKey, guid, short, nil)
	if not key then return false end
	return type(call(ledger.Get, key)) == "table"
end

--- When each member joined, from the census: short-name key -> time. Empty without a core.
--- Remembered for REBUILD seconds while the census hands back the same table: the Joined sort reads it on every
--- redraw, and the census holds well over a thousand records.
Host.joins = nil
function Host.JoinTimes(now)
	local out = {}
	local core = Host.Core()
	local census = core and core.Census
	if type(census) ~= "table" then return out end
	local members = call(census.Members)
	if type(members) ~= "table" then return out end
	now = now or time()
	local j = Host.joins
	if j and j.members == members and now >= j.at and now - j.at < Host.REBUILD then return j.out end
	Host.joins = { members = members, at = now, out = out }
	for name, rec in pairs(members) do
		if type(rec) == "table" and tonumber(rec.joinedAt) then
			local key = BW.Key(rec.fullName or rec.name or name)
			-- Someone who left and came back: the record of the stay that is current wins.
			if key and (out[key] == nil or not rec.left) then out[key] = tonumber(rec.joinedAt) end
		end
	end
	return out
end
