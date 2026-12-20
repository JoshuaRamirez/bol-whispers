-- Moved.lua -- BoL Whispers became GuildKeeper Whispers (folder GuildKeeper_Whispers) in 0.4.0, 2026-12-19; the guild
-- lead: "regarding BoL whispers, it should be part of the guildkeeper family of addons".
--
-- WHY A STUB AND NOT NOTHING. The game keeps saved data in a file named after the addon's folder
-- (WTF/.../SavedVariables/BoL_Whispers.lua), and loads it only for an addon of that name that declares it. This stub
-- declares BoLWhispersDB and does nothing else with it, so GuildKeeper_Whispers can copy every conversation and
-- setting into its own GuildKeeperWhispersDB, once (its Import.lua, Import.FromOldFolder). The table is never changed
-- here or there, so the old file stays as it was. It registers no commands, opens no window and records nothing.
--
-- It says one line at login only while there is something to do: the new folder is not running (so whispers are not
-- being kept), or it has not yet carried this folder's conversations. After the carry, and on an install that never had
-- any, it is silent.

local WORDS = {
	enUS = { "is now GuildKeeper Whispers. It needs GuildKeeper (Blades of Law Core): install and enable both, and your conversations are carried across. Nothing is lost meanwhile.",
		"is now GuildKeeper Whispers. Your conversations will be carried across at the next login or /reload." },
	deDE = { "heißt jetzt GuildKeeper Whispers. Es braucht GuildKeeper (Blades of Law Core): installiere und aktiviere beide, dann werden deine Gespräche übernommen. Bis dahin geht nichts verloren.",
		"heißt jetzt GuildKeeper Whispers. Deine Gespräche werden beim nächsten Einloggen oder /reload übernommen." },
	frFR = { "s'appelle désormais GuildKeeper Whispers. Il a besoin de GuildKeeper (Blades of Law Core) : installez et activez les deux, et vos conversations seront reprises. Rien n'est perdu entre-temps.",
		"s'appelle désormais GuildKeeper Whispers. Vos conversations seront reprises à la prochaine connexion ou au prochain /reload." },
	esES = { "ahora es GuildKeeper Whispers. Necesita GuildKeeper (Blades of Law Core): instala y activa ambos y tus conversaciones se traerán. Mientras tanto no se pierde nada.",
		"ahora es GuildKeeper Whispers. Tus conversaciones se traerán en el próximo inicio de sesión o /reload." },
	ruRU = { "теперь называется GuildKeeper Whispers. Ему нужен GuildKeeper (Blades of Law Core): установите и включите оба, и ваши разговоры будут перенесены. До тех пор ничего не теряется.",
		"теперь называется GuildKeeper Whispers. Ваши разговоры будут перенесены при следующем входе или /reload." },
}

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
	local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
	local words = WORDS[locale] or WORDS.enUS
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("GuildKeeper_Whispers")
	local new = rawget(_G, "GuildKeeperWhispersDB")
	-- something to carry: a new install gets this folder from the zip too, and has no old conversations
	local old = rawget(_G, "BoLWhispersDB")
	local waiting = type(old) == "table" and type(old.convs) == "table" and next(old.convs) ~= nil
	if not loaded then
		print("|cffffd200BoL Whispers:|r " .. words[1])
	elseif waiting and (type(new) ~= "table" or (new.carried == nil and not new.newer)) then
		print("|cffffd200BoL Whispers:|r " .. words[2])
	end
end)
