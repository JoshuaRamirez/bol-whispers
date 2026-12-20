-- Sync.lua: BoL Whispers' keeping rules through GuildKeeper's courier sync, when GuildKeeper is installed; nothing
-- when not (GuildKeeper's SyncCatalog.lua documents the fields).
--
-- One settings feature, "whispers.retention", that a higher rank pushes down: keepDays (one of BW.DAYS_CHOICES) and
-- keepGuild (true or false), each held to the same rules as Settings.Set and BW.LoadSettings, and refused otherwise.
--
-- Never synced: the conversations. They are his own private whispers, never a guildmate's to receive. The rest of
-- the settings (view, sort, filter, sound, flash, the window) are this computer's own.
local _, NS = ...
local BW = NS.BW

local Sync = {}
NS.Sync = Sync
BW.Sync = Sync

Sync.FEATURE = "whispers.retention"

--- Whether the settings can be read and written (loaded, and not a newer version's data).
function Sync.Ready()
	return BW.db ~= nil and not BW.db.newer and type(BW.db.settings) == "table"
end

function Sync.Collect()
	if not Sync.Ready() then return {} end
	local s = BW.db.settings
	return { keepDays = s.keepDays, keepGuild = s.keepGuild }
end

local function isDays(v)
	for _, d in ipairs(BW.DAYS_CHOICES) do if v == d then return true end end
	return false
end

--- One pushed setting. Returns false when it is refused.
function Sync.Apply(path, value)
	if not Sync.Ready() then return false end
	if path == "keepDays" then
		if not isDays(value) then return false end
	elseif path == "keepGuild" then
		if type(value) ~= "boolean" then return false end
	else
		return false
	end
	return NS.Settings.Set(path, value) == true
end

--- Registers with GuildKeeper's courier when it is there (found by its one global, as Host.lua finds it). Returns
--- true when registered.
function Sync.Register()
	local gk = rawget(_G, "GuildKeeper")
	local api = type(gk) == "table" and gk.Sync or nil
	if type(api) ~= "table" or type(api.RegisterSettings) ~= "function" then return false end
	local ok, done = pcall(api.RegisterSettings, { id = Sync.FEATURE, addon = "GuildKeeper Whispers",
		title = "GuildKeeper Whispers: how long whispers are kept", group = "whispers", collect = Sync.Collect,
		apply = Sync.Apply })
	Sync.registered = ok and done == true
	return Sync.registered
end

Sync.Register()
