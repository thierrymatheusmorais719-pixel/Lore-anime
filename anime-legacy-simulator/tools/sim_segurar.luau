-- Testes do EFEITO DE SEGURAR de cada personagem (SegurarPoder) e do golpe que ARRASTA (Elementos.drag + Crateras.sweep): servidor REAL e cliente REAL no simulador.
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

print("== Azul do Gojo: segurar arrasta, dá para andar, quebra o cenário")
do
	DM.givePower(p, "Paralaxe")
	DM.equipPower(p, "Paralaxe")
	ready()
	SIM.run(2)
	SIM.boxAll = true -- a busca de peças do cenário do simulador
	local foe -- inimigo comum, fora da cidade dos chefes
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and not string.find(tostring(m:GetAttribute("EnemyId")), "Boss") then
			foe = m
			break
		end
	end
	local root = p.Character.HumanoidRootPart
	local fr = foe.HumanoidRootPart
	local ground = require(SSS.World.Crateras).groundAt(fr.Position)
	local rule = CargaConfig.Drag
	local me = V(fr.Position.X - rule.Ahead - 13, fr.Position.Y, fr.Position.Z)
	local sweepAt = me + V(rule.Ahead, 0, 0)
	local scenery = workspace:FindFirstChild("Islands") or workspace
	local function block(name, size, at)
		local b = Instance.new("Part")
		b.Name, b.Size, b.Anchored, b.CanCollide, b.CanQuery, b.CFrame = name, size, true, true, true, CFrame.new(at)
		b.Parent = Instance.new("Folder")
		b.Parent.Name = name
		b.Parent.Parent = scenery
		return b
	end
	local y = ground.Y
	local tree, house, slab, away = block("ArvoreTeste", V(3, 9, 3), V(sweepAt.X, y + 4.5, sweepAt.Z + 5)), block("CasaTeste", V(40, 12, 34), V(sweepAt.X, y + 6, sweepAt.Z - 30)), block("ChaoTeste", V(20, 1, 20), V(sweepAt.X, y - 0.4, sweepAt.Z)), block("LongeTeste", V(3, 9, 3), V(sweepAt.X - 70, y + 4.5, sweepAt.Z))
	local function face()
		SIM.teleport(p, me)
		root.CFrame = CFrame.lookAt(root.Position, root.Position + EAST)
	end
	face()
	local id = "ParalaxeBaseZ"
	local x0 = (fr.Position - sweepAt).Magnitude
	SIM.clearMessages(p)
	fire("ChargeRequest", p, id)
	SIM.run(0.2)
	check(Carga.active(p) and hum.WalkSpeed > 16 * 0.8, "segurando o azul quase não perde velocidade", hum.WalkSpeed)
	SIM.run(1.5)
	check((fr.Position - sweepAt).Magnitude < x0 - 3, "o inimigo é puxado para a esfera", string.format("%.1f -> %.1f", x0, (fr.Position - sweepAt).Magnitude))
	local hurtN, sum = 0, 0
	for _, m in ipairs(SIM.messages(p, "DamageIndicator")) do
		if m[5] == foe then
			hurtN += 1
			sum += m[2]
		end
	end
	check(hurtN >= 3 and sum / hurtN >= 1, "e leva dano aos poucos", hurtN .. " golpes, " .. sum)
	check(not tree.CanCollide, "a árvore perto é arrancada")
	check(house.CanCollide and slab.CanCollide and away.CanCollide, "casa, chão e o que está longe ficam de pé")
	local far2 = block("ArvoreAndando", V(3, 9, 3), V(sweepAt.X, y + 4.5, sweepAt.Z + 28))
	SIM.teleport(p, me + V(0, 0, 28)) -- andou para o lado com ele na mão
	root.CFrame = CFrame.lookAt(root.Position, root.Position + EAST)
	SIM.run(0.7)
	check(Carga.active(p) and not far2.CanCollide, "andando com a esfera, ela quebra o que está no caminho")
	fire("ChargeRequest", p, "")
	SIM.run(0.2)
	local left = (p:GetAttribute(id .. "ReadyAt") or 0) - workspace:GetServerTimeNow()
	check(not Carga.active(p) and left > 1, "desistir depois de arrastar gasta a recarga", left)
	fire("ChargeRequest", p, id)
	SIM.run(0.2)
	check(not Carga.active(p), "e não dá para arrastar de novo sem esperar")
	SIM.run(20)
	check(tree.CanCollide and far2.CanCollide, "o cenário volta")
	-- soltar com a carga cheia
	ready()
	face()
	SIM.clearMessages(p)
	fire("ChargeRequest", p, id)
	SIM.run(CargaConfig.Full + 0.2)
	fire("TechniqueRequest", p, id, EAST)
	SIM.run(1)
	local n, last = count("PowerEffect", id)
	check(n >= 1 and not Carga.active(p), "soltar dispara o golpe", n)
	ready()
	face()
	local St = require(SSS.Combat.Stamina)
	fire("ChargeRequest", p, id)
	for _, n in ipairs({ 50, 20, 10, 5, 2, 1 }) do
		while St.spend(p, n) do end
	end
	SIM.clearMessages(p)
	SIM.run(0.7)
	check(#SIM.messages(p, "DamageIndicator") == 0, "sem energia não arrasta")
	fire("ChargeRequest", p, "")
	SIM.run(20)
	SIM.boxAll = false
	for _, b in ipairs({ tree, house, slab, away, far2 }) do
		b.Parent:Destroy()
	end
	-- a mão de raios do Sasuke também pode ser segurada
	DM.givePower(p, "ArcoVoltaico")
	DM.equipPower(p, "ArcoVoltaico")
	ready()
	check(CargaConfig.allows("ArcoVoltaico", "ArcoVoltaicoBaseZ") and not CargaConfig.allows("RastroSolar", "RastroSolarBaseZ"), "a mão de raios carrega; os outros avanços não")
	fire("ChargeRequest", p, "ArcoVoltaicoBaseZ")
	SIM.run(1)
	check(Carga.active(p) and hum.WalkSpeed < 16 * 0.8, "com os raios na mão anda devagar", hum.WalkSpeed)
	fire("ChargeRequest", p, "")
	SIM.run(0.2)
	check(((p:GetAttribute("ArcoVoltaicoBaseZReadyAt") or 0) - workspace:GetServerTimeNow()) <= 0, "desistir de um golpe que não arrasta não gasta nada")
end

print("== Efeito de segurar de cada personagem (tela)")
do
	local Segurar = require(RS.Modules.SegurarPoder)
	local seen, n, all2 = {}, 0, true
	for id in pairs(PowerConfig.Expansao) do
		for _, list in ipairs({ PowerConfig.kit(id).Abilities, PowerConfig.kit(id).Awake }) do
			for _, a in ipairs(list) do
				local style, name = Segurar.of(a)
				if not style then
					all2 = false
				elseif not seen[name] then
					seen[name] = true
					n += 1
				end
			end
		end
	end
	check(all2 and n >= 19, "os 12 personagens têm efeito próprio", n)
end


print("== Segurando na tela: aparece, acompanha a mão e some")
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(120)
do
	local Client, HeroMoves = require(RS.Modules.CargaClient), require(RS.Modules.HeroMoves)
	local fx = workspace.LocalFx
	local peak, poor, stuck, walk = 0, nil, nil, true
	for _, id in ipairs({ "Vendaval", "ArcoVoltaico", "Umbral", "Moncao", "MolaRubra", "RastroSolar", "Fornalha", "Zenite", "Estuario", "Paralaxe", "Ruptura", "Penumbra" }) do
		DM.givePower(p, id)
		DM.equipPower(p, id)
		SIM.frames(20)
		for _, a in ipairs(PowerConfig.kit(id).Abilities) do
			if CargaConfig.allows(id, a.Id, false) then
				p:SetAttribute("Stamina", 100)
				p:SetAttribute(a.Id .. "ReadyAt", 0)
				local old = {}
				for _, x in ipairs(fx:GetChildren()) do old[x] = true end
				local function fresh() local n = 0 for _, x in ipairs(fx:GetChildren()) do if not old[x] then n += 1 end end return n end
				Client.press(a.Id)
				SIM.frames(14)
				local early = fresh()
				SIM.frames(24)
				local most = fresh()
				peak = math.max(peak, most)
				if math.max(early, most) < 3 then
					poor = a.Id
				end
				Client.cancel()
				SIM.frames(110)
				break -- um golpe por personagem basta aqui: os 19 desenhos são conferidos logo abaixo
			end
		end
	end
	check(poor == nil, "todo personagem mostra o seu efeito ao segurar", poor)
	check(peak < 260, "poucas peças ao mesmo tempo", peak)
	SIM.frames(260)
	local base = #fx:GetChildren()
	local Segurar = require(RS.Modules.SegurarPoder)
	local root = p.Character.HumanoidRootPart
	for name, style in pairs(Segurar.Styles) do
		local before = #fx:GetChildren()
		local tick, clean = Segurar.start(style, p.Character, root, 6, Color3.fromRGB(40, 120, 255), Color3.fromRGB(200, 230, 255), name == "Agua", true)
		for i = 0, 20 do
			style.pose(i / 12, i / 20)
			tick(i / 12, i / 20)
			SIM.frames(1)
		end
		clean()
		clean() -- chamar duas vezes não pode dar erro
	end
	SIM.frames(420)
	check(#fx:GetChildren() <= base, "depois de soltar não sobra nada", base .. " -> " .. #fx:GetChildren())
end
print(string.format("RESULTADO SEGURAR: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
