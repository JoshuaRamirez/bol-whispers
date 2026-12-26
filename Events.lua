-- Events.lua: what the game tells BoL Whispers, and what it does about it. Loaded last: every module is in place.
local _, NS = ...
local BW, L = NS.BW, NS.L
local Views = NS.Views
local Presence = BW.Presence

--- One line in the chat window, prefixed.
function NS.Print(msg)
	local frame = _G.DEFAULT_CHAT_FRAME
	if frame and frame.AddMessage then frame:AddMessage("|cffffd100" .. L["TITLE"] .. ":|r " .. msg) end
end

local frame = CreateFrame("Frame")
BW.frame = frame
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")

BW.EVENTS = { "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
	"GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED",
	"BN_FRIEND_LIST_SIZE_CHANGED", "BN_CONNECTED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	-- Presence (Core.lua): the group, the system notices, Battle.net friends coming and going. No /who, ever.
	"GROUP_ROSTER_UPDATE", "UNIT_CONNECTION", "CHAT_MSG_SYSTEM", "BN_FRIEND_ACCOUNT_ONLINE",
	"BN_FRIEND_ACCOUNT_OFFLINE",
	-- The client refusing a call of ours: a whisper it did not send.
	"ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }

local changed

--- One timer, for the next whisper or notice to age out: the icon and the window are then drawn again. A timer
--- already set for that time or sooner stands; a later one that a sooner time replaces does nothing when it fires.
local function awaitExpiry()
	local timer = _G.C_Timer
	if not (timer and timer.After) then return end
	local now = time()
	local at = Presence.NextExpiry(now)
	if not at or (BW.expiryAt and BW.expiryAt <= at) then return end
	BW.expiryAt = at
	timer.After(at - now, function()
		if BW.expiryAt ~= at then return end
		BW.expiryAt = nil
		Presence.Track(BW.db, time(), {})
		changed()
	end)
end

function changed()
	awaitExpiry()
	if NS.UI and NS.UI.Refresh then NS.UI.Refresh() end
end
BW.Changed = changed

--- A live presence source was read: notes who came and went, and says whether anyone it moved has a conversation
--- (only then is the window redrawn).
local function presenceMoved(moved)
	local db = BW.db
	if not db then return false end
	Presence.Track(db, time(), moved or {})
	for k in pairs(moved or {}) do if db.convs[k] then return true end end
	return false
end

--- Asks the server for the guild roster and the friends list again, at most once a minute (opening the window does
--- it). Both are lists the client keeps anyway; this never sends /who.
BW.ASK_EVERY = 60
function BW.AskLists(now)
	now = now or time()
	if BW.askedAt and now - BW.askedAt < BW.ASK_EVERY then return false end
	BW.askedAt = now
	BW.RequestRoster()
	local fl = _G.C_FriendList
	if type(fl) == "table" and type(fl.ShowFriends) == "function" then pcall(fl.ShowFriends) end
	return true
end

--- A new whisper from someone: the alert, when it is one that alerts. The count and the glow come with the redraw.
function BW.Alert(key, c)
	local db = BW.db
	if not (db and c) then return false end
	if not Views.HasNews(c, time()) or not Views.Alerts(db, Views.Of(key, c)) then return false end
	local s = db.settings
	local inCombat = type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown()
	if s.sound and not inCombat and type(_G.PlaySound) == "function" and type(_G.SOUNDKIT) == "table" then
		pcall(_G.PlaySound, _G.SOUNDKIT.TELL_MESSAGE)
	end
	if s.flash and type(_G.FlashClientIcon) == "function" then pcall(_G.FlashClientIcon) end
	return true
end

--- What the imports did, said once in chat, and what is still running beside BoL Whispers.
local function sayImports(report)
	if report.wim == "merged" and (report.wimConvs or 0) > 0 then NS.Print(L["WIM_IMPORTED"]:format(report.wimConvs)) end
	-- the load that carried the BoL_Whispers folder's saved data says so, and that the old entry can be switched off
	if BW.carried then NS.Print(L["CARRIED"]:format(BW.carried.convs, BW.carried.lines)) end
end

local function besideChecks()
	if NS.Import.Folder("WIM") then NS.Print(L["WIM_RUNNING"]) end
end

--- One handler an event; the frame's OnEvent only looks the event up.
local on = {}
BW.on = on

function on.ADDON_LOADED(name)
	if name ~= "GuildKeeper_Whispers" then return end
	-- The BoL_Whispers folder (this addon's name until 0.4.0, now a stub in ## OptionalDeps) has loaded first when it
	-- is installed, and its saved table is carried here once (Import.FromOldFolder).
	local old = rawget(_G, NS.Import.OLD_SAVED)
	local firstInstall = type(_G.GuildKeeperWhispersDB) ~= "table" and type(old) ~= "table"
	BW.db, BW.carried = NS.Import.FromOldFolder(_G.GuildKeeperWhispersDB, old, time())
	_G.GuildKeeperWhispersDB = BW.db
	if BW.db.newer then return end
	-- GuildKeeper's what's new window (Host.lua): a first install records this version without showing it.
	NS.Host.RegisterWhatsNew(firstInstall)
	for _, e in ipairs(BW.EVENTS) do pcall(frame.RegisterEvent, frame, e) end
	-- WIM is in ## OptionalDeps, so it has loaded and its saved data is here; it may reshape that data at login, so
	-- it is read now.
	BW.loadAt = time()
	BW.report = NS.Import.Run(BW.db, BW.loadAt)
	-- the mark an earlier version left when it brought GuildWhispers' conversations in: its owner keeps /gw
	if BW.db.imported.GuildWhispers then NS.RegisterOldSlash() end
end

function on.PLAYER_LOGIN()
	local db = BW.db
	if not db then return end
	if db.newer then
		NS.Print(L["DB_NEWER"])
		return
	end
	local now = time()
	BW.RequestRoster()
	-- With no roster read yet a guild member is not known for one, and their old whispers would be dropped: they wait
	-- for the first roster.
	local known = BW.OnRoster(db)
	BW.expireDue = not known and type(_G.IsInGuild) == "function" and BW.Clear(_G.IsInGuild()) and true or false
	if not BW.expireDue then
		BW.Expire(db, now)
		BW.TrimConvs(db)
	end
	local friendsOnline
	BW.friends, friendsOnline = BW.ReadFriends()
	Presence.SetSource("friend", friendsOnline, now)
	Presence.SetSource("group", BW.ReadGroup(), now)
	Presence.SetSource("bn", BW.ReadBnPresence(), now)
	Presence.Track(db, now)
	Presence.quietUntil = now + Presence.SETTLE
	local fl = _G.C_FriendList
	if type(fl) == "table" and type(fl.ShowFriends) == "function" then pcall(fl.ShowFriends) end
	NS.UI.Build()
	NS.Settings.Build()
	sayImports(BW.report or {})
	besideChecks()
	changed()
end

--- The first real roster also settles who among the rest recruiting contacted (the core's store has loaded by then).
local function sweepLeads(db)
	if BW.leadsSwept then return end
	BW.leadsSwept = true
	for key, c in pairs(db.convs) do
		if BW.IsMember(key) then
			c.lead = nil
		elseif c.kind == "char" and not c.guild and not c.lead and NS.Host.IsLead(c.addr or c.name) then
			c.lead = true
		end
	end
end

function on.GUILD_ROSTER_UPDATE()
	if BW.OnRoster(BW.db) then
		if BW.expireDue then
			BW.expireDue = false
			BW.Expire(BW.db, time())
			BW.TrimConvs(BW.db)
		end
		local swept = not BW.leadsSwept
		sweepLeads(BW.db)
		Presence.Track(BW.db, time(), BW.rosterMoved)
		-- A roster that moved nothing the window shows does not redraw it (a redraw rebuilds the whole list)
		if swept or BW.rosterDrawn then changed() end
	end
end
on.PLAYER_GUILD_UPDATE = on.GUILD_ROSTER_UPDATE

function on.FRIENDLIST_UPDATE()
	local friendsOnline
	BW.friends, friendsOnline = BW.ReadFriends()
	Presence.Track(BW.db, time(), Presence.SetSource("friend", friendsOnline, time()))
	changed()
end

--- A Battle.net whisper filed into conversation `c`, at once or after waiting for the friends list: they are online,
--- and one from them alerts.
local function bnFiled(c, out)
	local key = BW.BnKey(c.tag)
	Presence.Hint(key, true, "whisper", time())
	Presence.Track(BW.db, time(), { [key] = true })
	if out then NS.UI.ForgetUndo(key) else BW.Alert(key, c) end
end

function on.BN_FRIEND_INFO_CHANGED()
	local filed = #BW.bnPending > 0 and BW.FlushBn(BW.db, bnFiled) > 0
	local moved = presenceMoved(Presence.SetSource("bn", BW.ReadBnPresence(), time()))
	if filed or moved then changed() end
end
on.BN_FRIEND_LIST_SIZE_CHANGED = on.BN_FRIEND_INFO_CHANGED
on.BN_CONNECTED = on.BN_FRIEND_INFO_CHANGED
on.BN_FRIEND_ACCOUNT_ONLINE = on.BN_FRIEND_INFO_CHANGED
on.BN_FRIEND_ACCOUNT_OFFLINE = on.BN_FRIEND_INFO_CHANGED

function on.GROUP_ROSTER_UPDATE()
	if presenceMoved(Presence.SetSource("group", BW.ReadGroup(), time())) then changed() end
end
on.UNIT_CONNECTION = on.GROUP_ROSTER_UPDATE

--- "No player named '...' is currently playing." and the friends' and guild's "has come online" / "has gone
--- offline": one person's presence, at once.
function on.CHAT_MSG_SYSTEM(msg)
	local key, online, source = Presence.FromSystem(msg)
	-- Only for someone with a conversation: recruiting whispers find hundreds of people offline a day.
	if not (key and BW.db and BW.db.convs[key]) then return end
	local now = time()
	Presence.Hint(key, online, source, now)
	Presence.Track(BW.db, now, { [key] = true })
	if source == "notfound" then NS.UI.GiveBack(key, now) end
	-- A guild member came or went: the roster says so too, and is asked again (at most once a minute) so the dot does
	-- not fall back to a stale roster when this notice ages out.
	if source == "notice" and BW.IsMember(key) then BW.AskLists(now) end
	changed()
end

function on.ADDON_ACTION_BLOCKED(addon)
	if addon == "GuildKeeper_Whispers" and BW.sending then BW.sendRefused = true end
end
on.ADDON_ACTION_FORBIDDEN = on.ADDON_ACTION_BLOCKED

function on.PLAYER_REGEN_DISABLED() NS.UI.OnCombat(true) end
function on.PLAYER_REGEN_ENABLED() NS.UI.OnCombat(false) end

--- A character whisper: text and sender first, the sender's GUID twelfth.
local function heard(out, text, who, ...)
	local guid = select(10, ...)
	local result, c = BW.Hear(BW.db, text, who, out, nil, guid)
	if result == "filed" then
		-- A whisper from them, or one to them the server delivered: they are online now. Only remembered for someone
		-- with a conversation (a recruiting pitch alone is not one), so hints stay bounded by the conversations.
		local key = BW.Key(who)
		if out then
			NS.UI.Delivered(key, text)
			if not c.waiting then NS.UI.ForgetUndo(key) end -- answered, not an automatic thank-you
		end
		Presence.Hint(key, true, "whisper", time())
		Presence.Track(BW.db, time(), { [key] = true })
	end
	if result == "filed" and not out then BW.Alert(BW.Key(who), c) end
	if result ~= "ignored" then changed() end
end
function on.CHAT_MSG_WHISPER(...) heard(false, ...) end
function on.CHAT_MSG_WHISPER_INFORM(...) heard(true, ...) end

--- A Battle.net whisper: text first, the friend's account id thirteenth.
local function heardBn(out, text, ...)
	local id = select(12, ...)
	-- One that waited for the friends list goes in first: filed after this one, it would stand below it, and an older
	-- answer of his would mark this one read.
	if #BW.bnPending > 0 then BW.FlushBn(BW.db, bnFiled) end
	local result, c = BW.HearBn(BW.db, text, id, out)
	if result == "filed" then bnFiled(c, out) end
	if result ~= "ignored" then changed() end
end
function on.CHAT_MSG_BN_WHISPER(...) heardBn(false, ...) end
function on.CHAT_MSG_BN_WHISPER_INFORM(...) heardBn(true, ...) end

frame:SetScript("OnEvent", function(_, event, ...)
	local handler = on[event]
	if handler then handler(...) end
end)
