--!strict
-- SocialConfig (ModuleScript) — ReplicatedStorage > Modules > SocialConfig
-- Números da Festa e do Clã. As telas leem daqui; quem confere tudo é o servidor (ServerScriptService > Social).

local SocialConfig = {}

SocialConfig.Party = {
	Max = 4,
	XpShare = 0.4, -- parte do XP de cada derrota que vai para cada companheiro por perto
	XpRange = 320, -- studs
	InviteTime = 30, -- segundos para responder
	InviteEvery = 8, -- segundos entre dois convites para a mesma pessoa
}
SocialConfig.Clan = {
	Cost = 5_000, -- Ienes para fundar
	Max = 20,
	NameMin = 3, NameMax = 16,
	TagMin = 2, TagMax = 4,
	KillPoints = 1, BossPoints = 25, -- pontos do clã por inimigo derrotado
	InviteTime = 45,
	InviteEvery = 10,
	SaveEvery = 60, -- segundos entre gravações dos pontos
	Store = "AnimeLegacyClans_v1",
}

-- nome sem espaços nas pontas nem espaços repetidos; nil se não servir
function SocialConfig.cleanName(raw: any): string?
	if type(raw) ~= "string" or #raw > 60 then
		return nil
	end
	local name = raw:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	local size = utf8.len(name)
	if not size or size < SocialConfig.Clan.NameMin or size > SocialConfig.Clan.NameMax or name:find("[%c<>\"\\/{}%[%]]") then
		return nil
	end
	return name
end
function SocialConfig.cleanTag(raw: any): string?
	if type(raw) ~= "string" then
		return nil
	end
	local tag = raw:upper()
	return if #tag >= SocialConfig.Clan.TagMin and #tag <= SocialConfig.Clan.TagMax and tag:match("^[A-Z0-9]+$") then tag else nil
end

return SocialConfig
