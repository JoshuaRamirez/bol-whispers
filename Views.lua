-- Views.lua: the six views over the conversations, and the list one of them shows, sorted and filtered.
--
-- The guild lead, 2026-11-27: "support any whispers with options to see just the guild whispers"; 16:58: "Guild
-- view default". A view is a filter over every conversation, not a bucket a conversation is moved into:
--   all      every listed conversation
--   guild    a character on the roster now, or one filed while on it (who has left keeps it, marked)
--   leads    recruiting replies: not the guild's, recruiting contacted them, and they wrote (only with
--            GuildKeeper; the tab is not shown without one)
--   friends  a character on the friends list now
--   others   a character in none of guild, leads, friends
--   bn       Battle.net friends
-- A conversation holding only his welcome, or only his pitch, is in no view (Host.lua) and counted under the list.
local _, NS = ...
local BW = NS.BW
local Host = NS.Host

local Views = {}
NS.Views = Views
BW.Views = Views

--- What the list needs from a conversation's lines: the time of its last line from them (lastIn) and from him
--- (lastOut), whether any is from them (inbound), and its last line decoded (lastLine, nil when not in the format).
--- Remembered per lines table while its count and its first and last lines are the same (a line is only ever added
--- at the end; a trim makes a new table), and read from the end, stopping once both times are found: the list is
--- built over every conversation, and this was decoding every line of every one each time.
Views.lineMemo = setmetatable({}, { __mode = "k" })

function Views.Summary(c)
	local lines = c.lines
	local n, head, tail = #lines, lines[1], lines[#lines]
	local m = Views.lineMemo[lines]
	if m and m.n == n and m.head == head and m.tail == tail then return m end
	local lastIn, lastOut
	for i = n, 1, -1 do
		local r = BW.Decode(lines[i])
		if r then
			if r.out then lastOut = lastOut or r.t else lastIn = lastIn or r.t end
			if lastIn and lastOut then break end
		end
	end
	local lastLine = BW.Decode(tail)
	m = { n = n, head = head, tail = tail, lastIn = lastIn, lastOut = lastOut, inbound = lastIn ~= nil,
		lastLine = lastLine, unanswered = lastLine ~= nil and not lastLine.out }
	Views.lineMemo[lines] = m
	return m
end

local function hasInbound(c) return Views.Summary(c).inbound end

--- Whether the conversation holds news: after his last welcome line, a line from them or one of his that is neither
--- a welcome nor a pitch.
--- Remembered per conversation while its lines and the templates are the same: the list is drawn after every
--- whisper, over up to CONVS_MAX conversations.
Views.memo = setmetatable({}, { __mode = "k" })

function Views.HasNews(c, now)
	-- Asked first, so the templates are read (and Host.gen moves) before the remembered answer is trusted.
	Host.IsWelcome("", now)
	Host.IsPitch("", now)
	local m = Views.memo[c]
	local n, tail = #c.lines, c.lines[#c.lines]
	if m and m.n == n and m.tail == tail and m.gen == Host.gen then return m.news end
	-- Only what came after his last welcome line counts (GuildWhispers 1.1.0's rule, "until after the whispers that
	-- occur after the invite welcome message"): a recruit's "sure" before they joined is not news in the Guild view
	-- once they are welcomed. Without a welcome line every line counts.
	local from = 1
	for i = n, 1, -1 do
		local r = BW.Decode(c.lines[i])
		if r and r.out and Host.IsWelcome(r.text, now) then from = i + 1 break end
	end
	local news = false
	for i = from, n do
		local r = BW.Decode(c.lines[i])
		if r and (not r.out or not (Host.IsWelcome(r.text, now) or Host.IsPitch(r.text, now))) then
			news = true
			break
		end
	end
	Views.memo[c] = { n = n, tail = tail, gen = Host.gen, news = news }
	return news
end

--- The views a conversation is in: a set of view -> true (all included).
function Views.Of(key, c)
	local in_ = { all = true }
	if c.kind == "bn" then
		in_.bn = true
		return in_
	end
	if BW.IsGuild(key, c) then in_.guild = true end
	if not in_.guild and c.lead and hasInbound(c) then in_.leads = true end
	if BW.friends[key] then in_.friends = true end
	if not (in_.guild or in_.leads or in_.friends) then in_.others = true end
	return in_
end

local function holdsLeads(db)
	for key, c in pairs(db and db.convs or {}) do
		if c.lead and Views.Of(key, c).leads then return true end
	end
	return false
end

--- Whether a view has a tab: Recruiting replies only when recruiting is installed or a kept conversation is in it.
function Views.IsOffered(db, view)
	return view ~= "leads" or Host.HasRecruiting() or holdsLeads(db)
end

--- The views the tab bar offers.
function Views.Offered(db)
	local out = {}
	for _, v in ipairs(BW.VIEWS) do
		if Views.IsOffered(db, v) then out[#out + 1] = v end
	end
	return out
end

--- Whether a conversation's unread counts on the button and alerts: everything but recruiting replies, unless
--- "Alert for recruiting replies" is on.
function Views.Alerts(db, views)
	if views.leads and not views.guild and not views.friends then return db.settings.alertLeads == true end
	return true
end

-- ---------------------------------------------------------------------------
-- One row
-- ---------------------------------------------------------------------------

--- Lower case for the letters the five languages use (as GuildPolls' GP.Lower): Lua's lower() changes only A-Z.
function Views.Lower(s)
	s = s:lower()
	s = s:gsub("\208([\144-\175])", function(c)
		local b = c:byte()
		if b < 160 then return "\208" .. string.char(b + 32) end
		return "\209" .. string.char(b - 32)
	end)
	s = s:gsub("\208\129", "\209\145")
	s = s:gsub("\195([\128-\158])", function(c)
		local b = c:byte()
		if b == 151 then return "\195" .. c end
		return "\195" .. string.char(b + 32)
	end)
	return s
end

--- One item's value for a field: a time, the name in lower case, or nil when it has none.
function Views.Value(item, field)
	if field == "name" then return Views.Lower(item.name or item.key) end
	if field == "them" then return item.lastIn end
	if field == "me" then return item.lastOut end
	if field == "first" then return item.first end
	if field == "joined" then return item.joined end
	return item.last
end

--- A time as the filter reads it: every way it might be typed, "2026-11-26 12:05 11/26/2026 26.11.2026".
function Views.TimeText(t)
	return date("%Y-%m-%d %H:%M", t) .. " " .. date("%m/%d/%Y", t) .. " " .. date("%d.%m.%Y", t)
end

--- Whether an item passes the filter. Names: contains, any case. Times: the typed text is found in TimeText. An
--- item with no value for the field passes no filter but the empty one.
function Views.Matches(item, field, text)
	text = type(text) == "string" and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
	text = Views.Lower(text)
	if text == "" then return true end
	local v = Views.Value(item, field)
	if v == nil then return false end
	if field == "name" then return v:find(text, 1, true) ~= nil end
	return Views.TimeText(v):lower():find(text, 1, true) ~= nil
end

--- The name a conversation shows: the roster's for a member, the friends list's for a Battle.net friend (the
--- game draws it), else the saved one.
function Views.Name(key, c)
	if c.kind == "bn" then
		local friend = BW.BnByTag(c.tag)
		if friend and friend.name ~= nil then return friend.name, true end
		return c.name, false
	end
	local m = BW.members and BW.members[key]
	return m and m.name or c.name, false
end

--- A person's presence as the list shows it: Presence.Resolve's, with "last seen" no earlier than their last
--- whisper to him.
function Views.Presence(key, c, now)
	local p = BW.Presence.Resolve(key, now or time())
	local lastIn = Views.Summary(c).lastIn
	if p.state ~= "online" and lastIn and (not p.seen or lastIn > p.seen) then p.seen = lastIn end
	return p
end

function Views.Item(key, c, joins, views, now)
	local m = BW.members and BW.members[key]
	local s = Views.Summary(c)
	local name, drawn = Views.Name(key, c)
	return {
		presence = Views.Presence(key, c, now),
		key = key, kind = c.kind, name = name, drawn = drawn, sortName = c.name, rank = m and m.rank or nil,
		member = m ~= nil, guild = views.guild == true, views = views, unread = c.unread, last = c.last,
		lastLine = s.lastLine, unanswered = s.unanswered or c.waiting == true, first = c.first, lastIn = s.lastIn, lastOut = s.lastOut,
		joined = joins and joins[key] or nil, tag = c.tag,
	}
end

-- ---------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------

--- The items of a view that pass the filter, unsorted; how many held only his welcome or pitch; every view's unread;
--- how many conversations in the active view are currently unanswered (last line from them); and how many of them
--- hold something unread.
function Views.Collect(db, view, field, text, joins)
	local now = time()
	local out, quiet, unread, unanswered, unreadConvs = {}, 0, {}, 0, 0
	for _, v in ipairs(BW.VIEWS) do unread[v] = 0 end
	local work = BW.Diag.work
	for key, c in pairs(db.convs or {}) do
		work.convsScanned = work.convsScanned + 1
		if Views.HasNews(c, now) then
			local views = Views.Of(key, c)
			for v in pairs(views) do unread[v] = unread[v] + (c.unread or 0) end
			if views[view] then
				local item = Views.Item(key, c, joins, views, now)
				item.alerts = Views.Alerts(db, views)
				if item.unanswered then unanswered = unanswered + 1 end
				if (item.unread or 0) > 0 then unreadConvs = unreadConvs + 1 end
				-- A Battle.net name the game draws cannot be read; the filter reads the saved name.
				local probe = item
				if item.drawn then probe = setmetatable({ name = item.sortName }, { __index = item }) end
				if Views.Matches(probe, field, text) then out[#out + 1] = item end
			end
		else
			quiet = quiet + 1
		end
	end
	return out, quiet, unread, unanswered, unreadConvs
end

local function filterUnanswered(items)
	local out = {}
	for _, item in ipairs(items) do
		if item.unanswered then out[#out + 1] = item end
	end
	return out
end

--- The items with something unread, and the open conversation (`stickyKey`): reading it does not take it out of
--- the list under his cursor; it leaves when he picks another or changes the list.
local function filterUnread(items, stickyKey)
	local out = {}
	for _, item in ipairs(items) do
		if (item.unread or 0) > 0 or (stickyKey ~= nil and item.key == stickyKey) then out[#out + 1] = item end
	end
	return out
end

--- How many of `items` are online, offline and unknown.
function Views.PresenceCounts(items)
	local n = { all = #items, online = 0, offline = 0, unknown = 0 }
	for _, item in ipairs(items) do
		local st = item.presence and item.presence.state or "unknown"
		n[st] = n[st] + 1
	end
	return n
end

--- The items whose person is in `want` ("online" or "offline"); all of them for "all". Unknown is under All only:
--- never counted as offline without a reason.
function Views.FilterPresence(items, want)
	if want ~= "online" and want ~= "offline" then return items end
	local out = {}
	for _, item in ipairs(items) do
		if item.presence and item.presence.state == want then out[#out + 1] = item end
	end
	return out
end

local function priorityTier(item, view, stickyKey)
	local pinned = (item.unread or 0) > 0 or (stickyKey ~= nil and item.key == stickyKey)
	if not pinned then return 0 end
	if view == "all" and not item.alerts then return 1 end
	return 2
end

local function unreadTime(item)
	return item.lastIn or item.last or 0
end
Views.UnreadTime = unreadTime

local function sortValue(item, sort)
	if sort == "name" then return Views.Lower(item.sortName or item.key) end
	return Views.Value(item, sort)
end

local function wantJoinTimes(sort, field, text)
	return sort == "joined" or (field == "joined" and (text or "") ~= "")
end

local function sortList(out, view, sort, sortDesc, unreadFirst, stickyKey)
	local unreadDesc = sort == "name" and true or sortDesc
	table.sort(out, function(a, b)
		if unreadFirst then
			local ta, tb = priorityTier(a, view, stickyKey), priorityTier(b, view, stickyKey)
			if ta ~= tb then return ta > tb end
			if ta > 0 then
				local ua, ub = unreadTime(a), unreadTime(b)
				if ua ~= ub then
					if unreadDesc then return ua > ub end
					return ua < ub
				end
				return a.key < b.key
			end
		end
		local desc = sortDesc
		local va, vb = sortValue(a, sort), sortValue(b, sort)
		if va ~= vb then
			-- Nothing to sort by goes last, whichever way the list runs.
			if va == nil then return false end
			if vb == nil then return true end
			if desc then return va > vb end
			return va < vb
		end
		return a.key < b.key
	end)
end

--- The conversations in a view, filtered and sorted. `opts` = { view, sort, desc, field, text, unreadFirst,
--- stickyKey, unreadOnly, unansweredOnly, presence }, all optional (all, newest line first, no filter). Unread and
--- Unanswered are filters (2026-12-19, his words: "these are supposed to be filters, not sorters"): each takes
--- conversations out, both together apply both conditions, and neither changes the order. `unreadFirst` is the
--- setting on the settings page, not a control of the list. Returns the list, how many held only his welcome or
--- pitch, the unread count of every view, the active view's unanswered count, how many of the list before the
--- presence filter are online, offline and unknown (the filter's counts: they follow the view, the text, Unread and
--- Unanswered, so each says what one click on it shows), and how many conversations in the active view are unread.
function Views.List(db, opts)
	opts = opts or {}
	local view = BW.VIEW[opts.view] and opts.view or "all"
	local sort = BW.FIELD[opts.sort] and opts.sort or "latest"
	local sortDesc = opts.desc
	if sortDesc == nil then sortDesc = BW.DefaultDesc(sort) end
	local field = BW.FIELD[opts.field] and opts.field or "name"
	local joins = wantJoinTimes(sort, field, opts.text) and Host.JoinTimes() or nil
	local unreadFirst = opts.unreadFirst
	if unreadFirst == nil then unreadFirst = db.settings and db.settings.unreadFirst == true end
	local out, quiet, unread, unanswered, unreadConvs = Views.Collect(db, view, field, opts.text, joins)
	if opts.unreadOnly then out = filterUnread(out, opts.stickyKey) end
	if opts.unansweredOnly then out = filterUnanswered(out) end
	local counts = Views.PresenceCounts(out)
	out = Views.FilterPresence(out, opts.presence)
	sortList(out, view, sort, sortDesc, unreadFirst, opts.stickyKey)
	return out, quiet, unread, unanswered, counts, unreadConvs
end

--- The next conversation in `list` after `key` with something unread, wrapping round; nil when none has.
function Views.NextUnread(list, key)
	local n = #list
	if n == 0 then return nil end
	local at = 0
	for i, item in ipairs(list) do if item.key == key then at = i break end end
	for step = 1, n do
		local item = list[(at + step - 1) % n + 1]
		if (item.unread or 0) > 0 and item.key ~= key then return item.key end
	end
	return nil
end

--- Unread messages that alert, counted two ways: from people online now (the icon's number and glow), and from
--- everyone (the icon's tooltip). Offline and unknown people are in the second only.
function Views.AlertTotal(db)
	local online, total = 0, 0
	local now = time()
	local work = BW.Diag.work
	for key, c in pairs(db.convs or {}) do
		work.convsScanned = work.convsScanned + 1
		if (c.unread or 0) > 0 and Views.HasNews(c, now) and Views.Alerts(db, Views.Of(key, c)) then
			total = total + c.unread
			if BW.Presence.StateOf(key, now) == "online" then online = online + c.unread end
		end
	end
	return online, total
end

local function isNewerTarget(t, key, bestT, bestKey)
	return t > bestT or (t == bestT and (bestKey == nil or key < bestKey))
end

--- The conversation to answer with the hotkey: the newest with something unread that alerts, else the newest
--- line from anyone.
function Views.ReplyTarget(db)
	local now = time()
	local best, bestT, unreadBest, unreadT = nil, -1, nil, -1
	for key, c in pairs(db.convs or {}) do
		local s = Views.Summary(c)
		if s.lastIn and isNewerTarget(s.lastIn, key, bestT, best) then
			best, bestT = key, s.lastIn
		end
		if (c.unread or 0) > 0 and Views.HasNews(c, now) and Views.Alerts(db, Views.Of(key, c)) then
			local ut = s.lastIn or ((c.last and c.last > 0) and c.last) or (s.lastLine and s.lastLine.t) or 0
			if isNewerTarget(ut, key, unreadT, unreadBest) then
				unreadBest, unreadT = key, ut
			end
		end
	end
	return unreadBest or best
end
