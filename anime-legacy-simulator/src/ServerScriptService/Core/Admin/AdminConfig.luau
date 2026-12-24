--!strict
-- AdminConfig (ModuleScript) — ServerScriptService > Core > Admin > AdminConfig
-- Quem pode abrir o menu ADM. O dono do jogo já é administrador automaticamente (se o jogo for de um grupo, também quem
-- tem cargo 254 ou 255 nele). Para dar o menu a um amigo, coloque o UserId dele em Admins: é o número do link do perfil,
-- roblox.com/users/NUMERO/profile. Só coloque quem você confia de verdade.

return {
	Admins = {
		-- 123456789, -- nome do amigo
	} :: { number },
	GroupRank = 254,
	EveryoneInStudio = true, -- no teste do Studio, todo mundo é administrador (não vale no jogo publicado)
}
