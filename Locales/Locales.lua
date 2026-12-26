-- Locales.lua: the text table. A key with no translation reads as its English text, so a
-- missing line shows English rather than a key name or nothing.
local _, NS = ...

local L = setmetatable({}, { __index = function(_, key) return key end })
NS.L = L
NS.locale = (type(GetLocale) == "function" and GetLocale()) or "enUS"

--- Fills the table for one language when it is the client's language.
--- enUS always fills, so English is the base every other language overrides.
--- A Latin American Spanish client (esMX) also takes esES; esMX.lua, loaded after it, holds only the words that differ.
function NS.AddLocale(code, strings)
	if code ~= "enUS" and code ~= NS.locale and not (code == "esES" and NS.locale == "esMX") then return end
	for key, text in pairs(strings) do L[key] = text end
end
