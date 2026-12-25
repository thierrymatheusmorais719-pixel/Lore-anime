-- Testes de nível, XP, atributos, gráficos e números de dano reaproveitados: servidor REAL e cliente REAL no simulador.
SIM.tough = false
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then
		ok += 1
		print("  OK    " .. name)
	else
		bad += 1
		print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or ""))
	end
end
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig, LevelConfig = require(RS.Modules.GameConfig), require(RS.Modules.LevelConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local Remotes = RS.Remotes
local function assign(who, ...)
	Remotes.AssignStat.OnServerEvent:Fire(who, ...)
end
local p = SIM.addPlayer("Aprendiz", 801)
SIM.run(2)
SIM.teleport(p, Vector3.new(0, 500, 9000))
local hum = p.Character:FindFirstChildOfClass("Humanoid")
check(p:GetAttribute("Level") == 1 and p:GetAttribute("StatPoints") == 0, "começa no nível 1, sem pontos")
assign(p, "Forca", 1)
check(p:GetAttribute("StatForca") == 0, "sem pontos não dá para pôr")
local rising = true
for l = 1, 499 do
	rising = rising and LevelConfig.need(l + 1) > LevelConfig.need(l)
end
check(rising, "cada nível pede mais XP que o anterior", LevelConfig.need(1) .. " -> " .. LevelConfig.need(499))
DM.addKill(p, "Bandido")
SIM.run(0.1)
check(p:GetAttribute("XP") == LevelConfig.reward(GameConfig.getEnemy("Bandido")), "derrotar um inimigo dá XP", p:GetAttribute("XP"))
SIM.clearMessages(p)
DM.addXp(p, LevelConfig.need(1) + LevelConfig.need(2) + LevelConfig.need(3))
SIM.run(0.1)
check(p:GetAttribute("Level") == 4 and p:GetAttribute("StatPoints") == 9, "sobe vários níveis de uma vez e ganha 3 pontos por nível", p:GetAttribute("Level") .. "/" .. p:GetAttribute("StatPoints"))
local up = 0
for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
	up += if m[3] == "LevelUp" then 1 else 0
end
check(up == 1, "o brilho de subir de nível aparece uma vez")
for _, junk in ipairs({ { "Forca", -5 }, { "Forca", 0.5 }, { "Forca", 0 / 0 }, { "Forca", 99 }, { "Ki", 1 }, { 5, 1 }, { "Forca", "3" } }) do
	assign(p, junk[1], junk[2])
end
check(p:GetAttribute("StatPoints") == 9, "pedidos inválidos são recusados", p:GetAttribute("StatPoints"))
SIM.run(3)
local soco, poder = DM.statDamage(p, true), DM.statDamage(p, false)
assign(p, "Forca", 4)
check(math.abs(DM.statDamage(p, true) / soco - 1.06) < 1e-6 and DM.statDamage(p, false) == poder, "Força aumenta só o soco")
hum.Health = hum.MaxHealth
assign(p, "Vitalidade", 3)
check(hum.MaxHealth == 115 and hum.Health == 115, "Vitalidade aumenta a vida máxima", hum.Health .. "/" .. hum.MaxHealth)
assign(p, "Folego", 2)
SIM.run(1)
check(p:GetAttribute("StaminaMax") == 306 and p:GetAttribute("Stamina") == 306, "Fôlego aumenta a barra verde", p:GetAttribute("Stamina"))
check(p:GetAttribute("StatPoints") == 0, "os pontos acabaram")
Remotes.SetOption.OnServerEvent:Fire(p, "Graphics", "Baixo")
Remotes.SetOption.OnServerEvent:Fire(p, "Graphics", "Absurdo")
Remotes.SetOption.OnServerEvent:Fire(p, "Yen", "Alto")
Remotes.SetOption.OnServerEvent:Fire(p, "Music", "Muda")
check(p:GetAttribute("Graphics") == "Baixo", "a qualidade escolhida fica guardada")
DM.applyRebirth(p)
check(p:GetAttribute("Level") == 4, "o Rebirth não zera o nível")
SIM.removePlayer(p)
SIM.run(3)
local q = SIM.addPlayer("Aprendiz", 801)
SIM.run(2)
check(q:GetAttribute("Level") == 4 and q:GetAttribute("StatForca") == 4 and q:GetAttribute("Graphics") == "Baixo", "saiu e voltou: nível, atributos e gráficos salvos", q:GetAttribute("Level"))
check(q.Character:FindFirstChildOfClass("Humanoid").MaxHealth == 115, "e nasce com a vida certa", q.Character:FindFirstChildOfClass("Humanoid").MaxHealth)

local pg = SIM.setupClient(q)
game:GetService("UserInputService").KeyboardEnabled = true
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "LevelClient" then
		SIM.runScript(s)
	end
end
SIM.frames(60)
local hud = pg.MainHUD
local chip = hud:FindFirstChild("LevelButton", true)
check(chip.Text == "Nível 4", "a tela mostra o nível", chip.Text)
hud:FindFirstChild("StatsButton", true).Activated:Fire()
check(hud.StatsWindow.Visible, "Menu > Atributos abre a janela")
DM.addXp(q, LevelConfig.need(4))
SIM.frames(10)
hud.StatsWindow.Espirito.Plus10.Activated:Fire()
SIM.frames(5)
check(q:GetAttribute("StatEspirito") == 3 and hud.StatsWindow.Espirito.Value.Text == "3", "+10 usa os pontos que houver", q:GetAttribute("StatEspirito"))
local Graphics = require(RS.Modules.Graphics)
-- cada ajuste muda alguma coisa de verdade
do
	local Ajustes, Audio, Fov, Cine = require(RS.Modules.Ajustes), require(RS.Modules.Audio), require(RS.Modules.CameraFov), require(RS.Modules.CameraCine)
	local win = hud.GraphicsWindow
	local function pick(key, id)
		win[key][id].Activated:Fire()
		SIM.run(0.4)
	end
	local full = Graphics.Current.Effects
	pick("Particles", "Poucas")
	check(Graphics.Current.Effects < full * 0.5, "Partículas: Poucas diminui a quantidade", Graphics.Current.Effects)
	pick("Particles", "Total")
	pick("Effects", "Mudo")
	check(Audio.Buses.Efeitos.Volume == 0 and Audio.Buses.Graves.Volume == 0, "Efeitos sonoros: Mudo cala os golpes")
	pick("Effects", "Alto")
	check(Audio.Buses.Efeitos.Volume == 1, "e Alto volta")
	pick("Flash", "Zero")
	check(Ajustes.flash() == 0 and not require(RS.Modules.ImpactFrames).allowed(), "Clarões: Zero tira os quadros de impacto")
	pick("Flash", "Total")
	pick("Scenes", "Simples")
	Cine.play({ { At = 0, Eye = Vector3.new(0, 9, 9), Look = Vector3.zero, Cut = true } }, 1)
	check(Ajustes.calm() and not Cine.Active, "Câmera dos golpes: Simples não toma a câmera")
	pick("Scenes", "Completa")
	pick("HudSize", "Grande")
	check(Ajustes.hud() > 1, "Tamanho da interface: Grande aumenta")
	pick("HudSize", "Normal")
	pick("Mouse", "Alta")
	check(game:GetService("UserInputService").MouseDeltaSensitivity > 1, "Sensibilidade do mouse: Alta")
	pick("Mouse", "Normal")
	local names = 0
	for _, row in ipairs(Ajustes.Rows) do names += if win:FindFirstChild(row.Key) then 1 else 0 end
	check(names == 9, "a janela tem as nove linhas", names)
	local before = q:GetAttribute("Flash")
	RS.Remotes.SetOption.OnServerEvent:Fire(q, "Flash", "Invento")
	check(q:GetAttribute("Flash") == before, "o servidor recusa opção que não existe")
end
check(Graphics.Current.Lights == false and game:GetService("Lighting").GlobalShadows == false, "gráficos Baixo desligam as sombras")
hud.GraphicsWindow.Graphics.Alto.Activated:Fire()
SIM.frames(5)
check(Graphics.Current.Range == 1 and game:GetService("Lighting").GlobalShadows == true, "gráficos Alto ligam tudo")
hud.GraphicsWindow.Graphics.Auto.Activated:Fire()
SIM.frames(400, 1 / 20)
check(Graphics.Current.Range < 1, "no Automático, jogo lento desce a qualidade", Graphics.Current.Range)
-- números reaproveitados
local folder = workspace.LocalFx
SIM.frames(120)
local seen, total = {}, 0
for _ = 1, 6 do
	for _ = 1, 40 do
		Remotes.DamageIndicator:FireClient(q, Vector3.new(0, 5, 0), 123, "hit", false)
	end
	SIM.frames(2)
	for _, x in ipairs(folder:GetChildren()) do
		if x.Name == "DamageNumber" and not seen[x] then
			seen[x] = true
			total += 1
		end
	end
	SIM.frames(90)
end
check(total == 40, "240 números de dano usam só 40 placas", total)
local left = 0
for _, x in ipairs(folder:GetChildren()) do
	left += if x.Name == "DamageNumber" then 1 else 0
end
check(left == 0, "e nenhuma fica esquecida na tela", left)
print(string.format("RESULTADO NIVEIS: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO " .. tostring(e))
end
