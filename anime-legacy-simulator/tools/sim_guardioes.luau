-- Testes de Kakashi, Shisui e Ituchi (Trovoada, Miragem, Corvos): o guardião do Despertar, com o servidor REAL e o cliente REAL no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig, PowerConfig = require(RS.Modules.GameConfig), require(RS.Modules.PowerConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM, Guarda = require(SSS.Core.DataManager), require(SSS.Combat.Guarda)
local p = SIM.addPlayer("Dono", 973)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
SIM.frames(120)
local BOSS
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local EAST = V(1, 0, 0)
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function stand(d)
	SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * d)
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position, BOSS.HumanoidRootPart.Position)
	SIM.frames(2)
end
local function hits() return #SIM.messages(p, "DamageIndicator") end
local function left() return (p:GetAttribute("GuardiaoUntil") or 0) - workspace:GetServerTimeNow() end
local function heal() local h = BOSS.Humanoid h.Health = h.MaxHealth end
local function wake() -- enche a energia batendo no chefe, como o jogador faz
	local n = 0
	while (p:GetAttribute("Energy") or 0) < GameConfig.Awakening.MaxEnergy and n < 400 do
		stand(6) heal()
		p.Character.Humanoid.Health = p.Character.Humanoid.MaxHealth
		fire("AttackRequest", BOSS)
		SIM.run(0.5)
		n += 1
	end
	stand(26)
	fire("AwakenRequest")
	SIM.frames(12)
	return p:GetAttribute("Awakened") == true
end
local function hurt()
	local hum = p.Character.Humanoid
	hum.Health = hum.MaxHealth
	Guarda.hurt(p.Character.HumanoidRootPart, 10)
	return hum.MaxHealth - hum.Health
end

do -- o corpo do Kakashi: 45 metros, e cada junta com o seu movimento
	print("CORPO DO KAKASHI")
	local rule = GameConfig.Guardioes.Trovoada
	check(math.abs(rule.Height * 0.28 - 45) < 0.1, "45 metros de altura", rule.Height * 0.28)
	local Body = require(game:GetService("ReplicatedStorage").Modules.GuardiaoCorpo)
	local at = CFrame.new(0, 0, 0)
	local b = Body.new(at, rule.Scale, rule.Charge)
	local names = { "Tronco", "Cabeca", "BracoD", "AntebracoD", "CoxaD", "PernaD", "PeD", "CoxaE", "PernaE", "AsaD", "AsaPontaE" }
	local clock = 0
	local function watch(seconds, speed) -- quanto cada osso gira em relação ao corpo, em graus
		local first, most, steps = {}, {}, 0
		for _ = 1, seconds * 60 do
			at += at.LookVector * speed / 60
			clock += 1 / 60
			b.step(at, 1 / 60, clock)
			steps += #b.landed
			for _, name in ipairs(names) do
				local r = at.Rotation:Inverse() * b.bones[name].Rotation
				first[name] = first[name] or r
				local dot = math.clamp((r.LookVector:Dot(first[name].LookVector) + r.UpVector:Dot(first[name].UpVector)) / 2, -1, 1)
				most[name] = math.max(most[name] or 0, math.deg(math.acos(dot)))
			end
		end
		return most, steps
	end
	watch(6, 0)
	local still = watch(4, 0)
	check(still.Tronco > 0.4 and still.AsaPontaE > 1, "parado ele respira e as asas mexem", string.format("tronco %.1f, asa %.1f graus", still.Tronco, still.AsaPontaE))
	watch(2, 24)
	local walk, steps = watch(5, 24)
	check(steps >= 5 and walk.CoxaD > 12 and walk.PernaD > 12 and walk.CoxaE > 12, "andando ele dá passos e dobra o joelho", string.format("%d passos, coxa %.0f, perna %.0f graus", steps, walk.CoxaD, walk.PernaD))
	check(walk.BracoD > 5 and walk.Tronco > 2, "andando, braço e tronco acompanham", string.format("braço %.0f, tronco %.1f graus", walk.BracoD, walk.Tronco))
	watch(4, 0)
	clock = os.clock()
	b.gesture("D", 0.6)
	local blow = watch(1, 0)
	check(blow.BracoD > 50 and blow.AntebracoD > 30 and blow.Tronco > 12, "no soco o corpo inteiro gira", string.format("braço %.0f, antebraço %.0f, tronco %.0f graus", blow.BracoD, blow.AntebracoD, blow.Tronco))
end

local ORDER = { "Trovoada", "Miragem", "Corvos" }
for i, id in ipairs(ORDER) do
	local rule = GameConfig.Guardioes[id]
	print(string.upper(rule.Name))
	DM.givePower(p, id)
	DM.equipPower(p, id)
	SIM.frames(240)
	local function giant() return workspace:FindFirstChild(rule.Species, true) end
	check(giant() == nil and left() <= 0, "sem o Despertar ele não aparece")
	fire("AwakenRequest")
	SIM.frames(5)
	check(left() <= 0, "pedir o Despertar sem energia não chama ninguém")
	local before = hurt()
	check(wake() and math.abs(left() - GameConfig.awakenTime(id)) < 1, "Q: ele vem e fica o Despertar inteiro (100 s)", left())
	local n = hits()
	SIM.frames(math.ceil(rule.Charge * 60))
	check(hits() > n, "a chegada acerta quem está perto")
	local g = giant()
	check(g ~= nil and #g:GetChildren() > 10, "o modelo do arquivo está na tela", g and #g:GetChildren())
	SIM.frames(60)
	local low, high = 1e9, -1e9
	for _, part in ipairs(g and g:GetChildren() or {}) do
		if not ({ Faisca = 1, MaoD = 1 })[string.match(part.Name, "^%a+")] then low, high = math.min(low, part.Position.Y - part.Size.Y / 2), math.max(high, part.Position.Y + part.Size.Y / 2) end
	end
	local floor = p.Character.HumanoidRootPart.Position.Y - 3
	check(high - low > rule.Height * 0.8 and high - low < rule.Height * 1.3, "tem a altura combinada", high - low)
	do -- brilho baixo: tom por cima do Neon, luz fraca e chama pouco acesa
		local bright, lamp, hot = 0, 0, 0
		for _, d in ipairs(g:GetDescendants()) do
			if d:IsA("BasePart") and d.Material == Enum.Material.Neon then bright = math.max(bright, d.Color.R, d.Color.G, d.Color.B)
			elseif d:IsA("PointLight") then lamp = math.max(lamp, d.Brightness)
			elseif d:IsA("ParticleEmitter") then hot = math.max(hot, d.LightEmission) end
		end
		check(bright > 0.5 and bright < 0.85 and lamp <= 0.8 and hot <= 0.5, "o brilho dele é baixo", string.format("cor %.2f, luz %.1f, chama %.2f", bright, lamp, hot))
	end
	check(low < floor + rule.Hover + 3 and low > floor - 6, "a base fica no lugar certo do chão", low - floor)

	-- cliques
	stand(26) heal() SIM.frames(40)
	local m = #SIM.messages(p, "PowerEffect")
	n = hits()
	for _ = 1, 6 do fire("AttackRequest", BOSS) end -- autoclicker
	SIM.frames(math.ceil(rule.Hit * 60) + 6)
	local steps = {}
	local function read() table.clear(steps) for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > m and x[3] == "DonoSoco" then table.insert(steps, x[6]) end end return #steps end
	check(read() == 1 and hits() - n == 1, "seis cliques de uma vez viram um golpe só, e ele acerta a 26 studs", #steps .. " / " .. hits() - n)
	SIM.frames(math.ceil(rule.Every * 60))
	fire("AttackRequest", BOSS)
	SIM.frames(math.ceil(rule.Hit * 60) + 6)
	read()
	check(steps[2] ~= nil and steps[2] ~= steps[1], "o clique seguinte usa o outro braço", steps[2])
	SIM.frames(math.ceil(rule.Every * 60))
	stand(rule.Reach + 40)
	n = hits()
	fire("AttackRequest", BOSS)
	SIM.frames(math.ceil(rule.Hit * 60) + 20)
	check(hits() == n, "longe demais ele não acerta", hits() - n)

	-- defesa, andar e golpes
	SIM.run(2)
	local with = hurt()
	check(before > 0 and math.abs(with - before * rule.Guard) < 0.05, "com ele em campo entra só a parte combinada do dano", with .. " de " .. before)
	local root = p.Character.HumanoidRootPart
	local body
	for _, part in ipairs(g and g:GetChildren() or {}) do if string.match(part.Name, "^Corpo") then body = part break end end
	local was = body and body.Position
	root.CFrame += V(0, 0, 14)
	SIM.frames(12)
	check(body and ((body.Position - was) * V(1, 0, 1)).Magnitude > 10, "ele acompanha o dono")
	for _, a in ipairs(PowerConfig.kit(id).Awake) do
		stand(20) heal()
		p.Character.Humanoid.Health = p.Character.Humanoid.MaxHealth
		SIM.run(6) -- o Ki volta
		stand(20)
		m, n = #SIM.messages(p, "PowerEffect"), hits()
		fire("TechniqueRequest", a.Id, EAST)
		local ghost -- a cena do golpe final não pode entrar no corpo dele
		local spot = p.Character.HumanoidRootPart.CFrame -- a câmera do dono, onde o zoom do guardião a põe
		local behind = CFrame.lookAt(spot.Position + V(0, rule.Lift, 0) - EAST * rule.Zoom[2], spot.Position + V(0, rule.Height * 0.5, 0))
		workspace.CurrentCamera.CFrame = behind
		SIM.frames(20)
		if a.Slot == "C" then -- meio transparente, o Roblox mistura as camadas da armadura: ele tem de ser inteiro
			local thin = 0
			for _, part in ipairs(giant() and giant():GetChildren() or {}) do if part:IsA("BasePart") and part.Transparency > 0.001 and part.Transparency < 0.999 then thin += 1 end end
			check(thin == 0, "o corpo é sólido: nenhuma parte meio transparente", thin)
		end
		ghost = 0
		for _ = 1, math.ceil((a.CastTime + 1.6) * 60) do
			workspace.CurrentCamera.CFrame = behind
			SIM.frames(1)
			local whole = giant()
			for _, part in ipairs(whole and whole:GetChildren() or {}) do if string.match(part.Name, "^Corpo") then ghost = math.max(ghost, part.Transparency) end end
		end
		if a.Slot == "V" then check(ghost < 0.6, "na cena do V ele aparece inteiro", string.format("%.2f", ghost)) end
		local seen = false
		for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > m and x[3] == a.Id then seen = true end end
		check(seen and (a.Shape == "Counter" or a.Shape == "Shield" or hits() > n), a.Slot .. " " .. a.Name .. ": sai" .. (if a.Shape == "Counter" or a.Shape == "Shield" then "" else " e acerta"), hits() - n)
	end
	check(giant() ~= nil and left() > 0, "os golpes não tiram o guardião")

	-- saídas
	if i == 1 then
		SIM.run(math.max(0, left() + 0.5))
		SIM.frames(90)
		check(left() <= 0 and giant() == nil and p:GetAttribute("Awakened") ~= true, "acaba junto com o Despertar e o desenho some", left())
	elseif i == 2 then
		p.Character.Humanoid.Health = 0
		SIM.run(1)
		SIM.frames(120)
		check(left() <= 0 and giant() == nil, "se o dono cai, ele vai embora", left())
		SIM.run(8)
	else
		p:SetAttribute("Awakened", false)
		SIM.run(1)
		SIM.frames(90)
		check(left() <= 0 and giant() == nil, "se o Despertar é desligado, ele sai na hora")
	end
	SIM.run(2)
	check(math.abs(hurt() - before) < 0.05, "depois o dano volta ao normal")
	check(p.CameraMaxZoomDistance < rule.Zoom[3], "a câmera volta ao que era", p.CameraMaxZoomDistance)
end
print(string.format("RESULTADO GUARDIOES: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
