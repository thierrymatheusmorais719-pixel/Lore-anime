-- COM PODERES APOSENTADOS
-- Testes do ATAQUE CARREGADO (CargaConfig + Combat.Carga + CargaClient): servidor REAL e cliente REAL no simulador.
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
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig, PowerConfig, MoveConfig = require(RS.Modules.GameConfig), require(RS.Modules.PowerConfig), require(RS.Modules.MoveConfig)
check(#GameConfig.validate() == 0, "configuração válida (chances somam 100)", GameConfig.validate()[1])
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM, Guarda = require(SSS.Core.DataManager), require(SSS.Combat.Guarda)
local Remotes = RS.Remotes
local function fire(name, who, ...)
	Remotes[name].OnServerEvent:Fire(who, ...)
end
local p = SIM.addPlayer("Elemental", 701)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do
	DM.unlockIsland(p, island.Id)
end
local function count(name, kind)
	local n, last = 0, nil
	for _, m in ipairs(SIM.messages(p, name)) do
		if not kind or m[3] == kind then
			n += 1
			last = m
		end
	end
	return n, last
end
local boss
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then
		boss = m
	end
end
check(boss ~= nil, "alvo de teste encontrado")
local EAST = V(1, 0, 0)
local function near(d)
	SIM.teleport(p, boss.HumanoidRootPart.Position - EAST * d)
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position, p.Character.HumanoidRootPart.Position + EAST)
end
local CargaConfig = require(RS.Modules.CargaConfig)
local Carga = require(SSS.Combat.Carga)
local function ready() -- zera as recargas esperando
	SIM.run(62)
	p:SetAttribute("Stamina", 100)
end
local hum = p.Character:FindFirstChildOfClass("Humanoid")

print("== O que carrega")
local yes, no = 0, 0
for _, power in ipairs(PowerConfig.Powers) do
	for _, a in ipairs(power.Abilities) do
		local allowed = CargaConfig.allows(power.Id, a.Id, false)
		if allowed then yes += 1 else no += 1 end
		if (a.Shape == "Dash" or a.Shape == "Blink" or a.Shape == "Fly" or a.Shape == "Shield" or a.Shape == "Counter" or a.Shape == "Chain") and allowed and not (a :: any).Segura then
			check(false, a.Id .. " não devia carregar")
		end
	end
end
check(yes >= 12 and no >= 4, "ataques carregam; avanço, escudo e voo não", yes .. " / " .. no)
check(CargaConfig.allows("InfinitoCeleste", "Skill") and CargaConfig.allows("InfinitoCeleste", "Repulsao") and CargaConfig.allows("InfinitoCeleste", "Ultimate"), "Azul, Vermelho e Vazio Roxo carregam")
check(not CargaConfig.allows("InfinitoCeleste", "Dominio") and not CargaConfig.allows("CeifaLunar", "Colheita") and not CargaConfig.allows("GuerraIndigo", "Repulsao") and not CargaConfig.allows(5, {}), "domínios não carregam; pedido estranho é recusado")

print("== Tamanho e dano (servidor)")
DM.givePower(p, "InfinitoCeleste")
DM.equipPower(p, "InfinitoCeleste")
local power = GameConfig.getPower("InfinitoCeleste")
local function blue(d, held) -- Azul a `d` studs do alvo; devolve o dano de um golpe e a carga anunciada
	ready()
	near(d)
	SIM.clearMessages(p)
	if held then
		fire("ChargeRequest", p, "Skill")
		SIM.run(held)
	end
	fire("SkillRequest", p, EAST)
	SIM.run(3)
	local worst
	for _, m in ipairs(SIM.messages(p, "DamageIndicator")) do
		worst = math.max(worst or 0, type(m[2]) == "number" and m[2] or 0)
	end
	local _, last = count("PowerEffect", "Pull")
	return worst, last and last[8] or nil
end
local far = power.SkillRadius * 1.5 + (power.Pull and power.Pull.Distance or 14) -- o Azul nasce à frente do jogador
local tap, k0 = blue(far)
local big, k1 = blue(far, CargaConfig.Full + 0.3)
check(not tap and k0 == 0, "toque rápido: tamanho normal, não alcança longe", tap)
check(big and k1 == 1, "carga cheia: alcança o dobro do raio", tostring(big) .. " / " .. tostring(k1))
local _, half = blue(far, CargaConfig.Full * 0.5)
check(half and half > 0.4 and half < 0.62, "meia carga = meio caminho, pelo relógio do servidor", half)
local _, long = blue(far, CargaConfig.Limit - 1)
check(long == 1, "a carga nunca passa do máximo", long)
local _, old = blue(far, CargaConfig.Limit + 1)
check(old == 0, "carga velha demais é esquecida", old)

print("== Cancelamentos e trapaças")
ready()
fire("ChargeRequest", p, "Skill")
SIM.run(0.2)
check(p:GetAttribute("ChargeId") == "Skill" and Carga.active(p) and hum.WalkSpeed < 16 * 0.8, "carregando: anda mais devagar e todos sabem", hum.WalkSpeed)
SIM.clearMessages(p)
fire("AttackRequest", p, EAST)
SIM.run(0.3)
check(count("PowerEffect", "Hit") == 0, "carregando não soca")
Guarda.stun(p, 0.5)
SIM.run(0.4)
check(p:GetAttribute("ChargeId") == "" and not Carga.active(p), "atordoado perde a carga")
SIM.run(1)
check(hum.WalkSpeed >= 15.5, "a velocidade volta", hum.WalkSpeed)
fire("ChargeRequest", p, "Skill")
SIM.run(1)
fire("ChargeRequest", p, "")
SIM.run(0.2)
check(not Carga.active(p), "soltar sem atacar cancela")
fire("ChargeRequest", p, "Skill")
SIM.run(CargaConfig.Full + 0.2)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Repulsao", EAST)
SIM.run(1)
local _, red = count("PowerEffect", "Repulsao")
check(red and red[8] == 0 and not Carga.active(p), "carga de um golpe não serve para outro", red and red[8])
SIM.run(1)
fire("ChargeRequest", p, "Repulsao")
SIM.run(0.2)
check(not Carga.active(p), "golpe em recarga não começa a carregar")
for _, bad2 in ipairs({ "Dominio", "nada", 7, {} }) do
	fire("ChargeRequest", p, bad2)
end
SIM.run(0.2)
check(not Carga.active(p), "pedido inválido é ignorado")
fire("ChargeRequest", p, "Skill")
SIM.run(0.3)
DM.givePower(p, "ImperadorChamas")
DM.equipPower(p, "ImperadorChamas")
SIM.run(0.4)
check(not Carga.active(p), "trocar de poder perde a carga")

print("== Tela")
DM.equipPower(p, "InfinitoCeleste")
ready()
near(30)
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(120)
local UIS = game:GetService("UserInputService")
local gui = p.PlayerGui
local function key(name, down)
	(if down then UIS.InputBegan else UIS.InputEnded):Fire({ KeyCode = Enum.KeyCode[name], UserInputType = Enum.UserInputType.Keyboard }, false)
end
local bar = gui:FindFirstChild("BarraDeCarga", true)
check(bar ~= nil and not bar.Visible, "barra de carga existe e fica escondida")
SIM.clearMessages(p)
key("X", true)
SIM.frames(4)
key("X", false)
SIM.frames(20)
local _, quick = count("PowerEffect", "Repulsao")
check(quick and quick[8] == 0, "tecla: toque rápido solta o golpe normal", quick and quick[8])
SIM.frames(200)
SIM.clearMessages(p)
key("Z", true)
SIM.frames(70)
check(bar.Visible and p:GetAttribute("ChargeId") == "Skill" and count("PowerEffect", "Pull") == 0, "tecla: segurando, a energia cresce e nada sai ainda")
SIM.frames(60)
key("Z", false)
SIM.frames(20)
local _, held = count("PowerEffect", "Pull")
check(held and held[8] == 1 and not bar.Visible, "tecla: soltar dispara com a carga cheia", held and held[8])
SIM.frames(1500)
-- botão com o mouse ou o dedo
local function button(id)
	local list = {}
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("GuiButton") and d.Name == id then
			table.insert(list, d)
		end
	end
	return list[1]
end
local slot = nil
for _, d in ipairs(gui.MainHUD:FindFirstChild("BarraDePoder", true):GetDescendants()) do
	if d:IsA("GuiButton") and not slot then
		slot = d
	end
end
check(slot ~= nil, "botão da barra encontrado")
SIM.clearMessages(p)
local finger = { UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.Unknown, Position = V(0, 0, 0) }
slot.InputBegan:Fire(finger)
SIM.frames(60)
local charging = p:GetAttribute("ChargeId")
UIS.InputEnded:Fire(finger, true)
slot.Activated:Fire()
SIM.frames(20)
local n, touch = count("PowerEffect", "Pull")
check(charging == "Skill" and n == 1 and touch[8] > 0.3 and touch[8] < 0.8, "botão: segurar e soltar dispara uma vez só, carregado", tostring(charging) .. " / " .. n .. " / " .. tostring(touch and touch[8]))
SIM.frames(1500)
SIM.clearMessages(p)
key("Z", true)
SIM.frames(60)
UIS.WindowFocusReleased:Fire()
SIM.frames(10)
check(count("PowerEffect", "Pull") == 0 and not Carga.active(p) and not bar.Visible, "janela perdeu o foco: cancela sem atacar")
SIM.frames(20)
key("Z", false)
SIM.clearMessages(p)
key("Z", true)
SIM.frames(math.floor((CargaConfig.Tap + CargaConfig.Full + CargaConfig.Rest) * 60) + 30)
check(count("PowerEffect", "Pull") == 1, "cheia há muito tempo: sai sozinha")
key("Z", false)
SIM.frames(1100)
local left = 0
for _, x in ipairs(workspace.LocalFx:GetChildren()) do
	if string.find(x.Name, "Energia") or string.find(x.Name, "Nuvem") then
		left += 1
	end
end
check(left == 0, "nada sobra na tela", left)
print(string.format("RESULTADO CARGA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
