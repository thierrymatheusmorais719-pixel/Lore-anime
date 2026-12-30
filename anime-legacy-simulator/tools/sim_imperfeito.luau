-- Testes do Guardião Imperfeito (tecla G do ArcoVoltaico): servidor REAL e cliente REAL no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
local tech, arm = GameConfig.Imperfeito, GameConfig.ImperfeitoBraco
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM, Guarda = require(SSS.Core.DataManager), require(SSS.Combat.Guarda)
local p = SIM.addPlayer("Dono", 972)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
DM.givePower(p, "ArcoVoltaico")
DM.equipPower(p, "ArcoVoltaico")
SIM.frames(300)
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
local function left() return (p:GetAttribute("ImperfeitoUntil") or 0) - workspace:GetServerTimeNow() end
local function bones() return workspace:FindFirstChild("Imperfeito", true) end
local function eyes(on)
	if (p:GetAttribute("Olho") == true) ~= on then
		SIM.run(GameConfig.OlharTempestade.Cooldown)
		if on then for _ = 1, 3 do fire("TechniqueRequest", "OlharTempestade", EAST) SIM.frames(math.ceil(GameConfig.OlharFases.Every * 60) + 6) end end -- as três gotas
		fire("TechniqueRequest", "OlharTempestade", EAST)
		SIM.frames(math.ceil((GameConfig.OlharTempestade.Charge + 0.6) * 60))
	end
end

print("CHAMAR")
stand(20)
fire("TechniqueRequest", tech.Id, EAST)
SIM.frames(10)
check(left() <= 0 and (p:GetAttribute(tech.Id .. "ReadyAt") or 0) <= workspace:GetServerTimeNow(), "sem os olhos acesos ele não vem e a recarga não é gasta")
eyes(true)
check(p:GetAttribute("Olho") == true, "os olhos acendem (tecla Y)")
stand(20)
local n = hits()
fire("TechniqueRequest", tech.Id, EAST)
SIM.frames(20)
check(math.abs(left() + 20 / 60 - tech.Duration) < 0.3, "G: fica 25 segundos, sem precisar do Despertar", left())
check(bones() ~= nil, "os ossos aparecem em volta do dono")
SIM.frames(math.ceil((tech.Charge + 0.4) * 60) - 20)
check(hits() - n == 1, "quando os braços fecham, quem está perto leva o golpe", hits() - n)

print("CLIQUES")
SIM.frames(30)
stand(26)
local m = #SIM.messages(p, "PowerEffect")
n = hits()
fire("AttackRequest", BOSS)
fire("AttackRequest", BOSS) -- autoclicker
SIM.frames(30)
local punches = {}
for i, x in ipairs(SIM.messages(p, "PowerEffect")) do if i > m and x[3] == "ImperfeitoSoco" then table.insert(punches, x[6]) end end
check(#punches == 1 and hits() - n == 1, "o clique vira um soco dele, um de cada vez, e acerta a 26 studs", #punches .. " / " .. hits() - n)
SIM.frames(30)
fire("AttackRequest", BOSS)
SIM.frames(30)
for i, x in ipairs(SIM.messages(p, "PowerEffect")) do if i > m and x[3] == "ImperfeitoSoco" then punches[#punches + 1] = x[6] end end
check(punches[#punches] == 2, "o segundo clique usa o outro braço", punches[#punches])
stand(60)
n = hits()
SIM.frames(50)
fire("AttackRequest", BOSS)
SIM.frames(40)
check(hits() == n, "longe demais ele não acerta", hits() - n)

print("DEFESA")
stand(200)
SIM.run(1)
local hum = p.Character.Humanoid
local function hurt()
	hum.Health = hum.MaxHealth
	Guarda.hurt(p.Character.HumanoidRootPart, 10)
	return hum.MaxHealth - hum.Health
end
local with = hurt()
local root = p.Character.HumanoidRootPart
root.CFrame += V(0, 0, 12)
SIM.frames(10)
local b = bones()
check(b and ((b.Tronco.Position - root.Position) * V(1, 0, 1)).Magnitude < 12, "ele acompanha o dono")
SIM.run(left() + 0.5)
SIM.frames(60)
check(left() <= 0 and bones() == nil, "acaba no tempo e o desenho some")
local without = hurt()
check(math.abs(with - without * arm.Guard) < 0.01 and without > 0, "com ele em campo entra só metade do dano", with .. " / " .. without)

print("SAÍDAS")
SIM.run(tech.Cooldown)
fire("TechniqueRequest", tech.Id, EAST)
SIM.frames(90)
check(left() > 0, "volta depois da recarga")
eyes(false)
SIM.frames(20)
check(left() <= 0 and bones() == nil, "apagar os olhos desfaz o guardião")

print("ARMADURA")
local plate = GameConfig.ImperfeitoArmadura
local function armor() return workspace:FindFirstChild("Armadura", true) end
local function key() return (p:GetAttribute(tech.Id .. "ReadyAt") or 0) - workspace:GetServerTimeNow() end
eyes(true)
SIM.run(math.max(0, key()) + 0.2)
stand(24)
fire("TechniqueRequest", tech.Id, EAST)
SIM.frames(10)
fire("TechniqueRequest", tech.Id, EAST)
SIM.frames(20)
check(p:GetAttribute("ImperfeitoFase") == 1, "G duas vezes seguidas não pula os ossos", p:GetAttribute("ImperfeitoFase"))
SIM.run(plate.After)
check(key() <= 0, "com os ossos em campo a tecla volta logo", key())
local zoom = { p.CameraMinZoomDistance, p.CameraMaxZoomDistance }
do -- a forma do meio: o Desperto
	local awake = GameConfig.ImperfeitoDesperto
	n = hits()
	fire("TechniqueRequest", tech.Id, EAST)
	SIM.frames(6)
	check(p:GetAttribute("ImperfeitoFase") == 3 and math.abs(left() + 0.1 - awake.Duration) < 0.2, "G de novo traz o Desperto, com o tempo dele", left())
	SIM.frames(math.ceil((awake.Charge + 0.25) * 60))
	local d = workspace:FindFirstChild("Desperto", true)
	check(d ~= nil and d:FindFirstChild("Corpo") ~= nil and bones() == nil and armor() == nil, "o Desperto aparece no lugar dos ossos")
	check(hits() - n == 1, "a chegada dele atinge quem está perto", hits() - n)
	local feet = p.Character.HumanoidRootPart.Position.Y - 3
	local low = math.huge
	for _, x in ipairs(d and d:GetChildren() or {}) do if x.Name == "Corpo" then low = x.Position.Y - x.Size.Y / 2 end end
	check(math.abs(low - feet) < 1.5, "ele fica no chão", low - feet)
	stand(200)
	SIM.run(0.8)
	local soft = hurt()
	check(math.abs(soft - without * awake.Guard) < 0.01, "com o Desperto entra 42% do dano", soft .. " / " .. without)
	stand(34)
	SIM.run(0.5)
	n = hits()
	fire("AttackRequest", BOSS)
	SIM.frames(40)
	check(hits() - n == 1, "o clique dele acerta a 34 studs", hits() - n)
	stand(24)
	SIM.run(math.max(0, key()) + 0.2)
end
n = hits()
fire("TechniqueRequest", tech.Id, EAST)
SIM.frames(6)
check(p:GetAttribute("ImperfeitoFase") == 2 and math.abs(left() + 0.1 - plate.Duration) < 0.2, "G mais uma vez veste a armadura, com o tempo dela", left())
SIM.frames(60)
check(armor() ~= nil and armor():FindFirstChild("Escudo") ~= nil and workspace:FindFirstChild("Desperto", true) == nil, "a armadura aparece no lugar do Desperto")
check(p.CameraMaxZoomDistance >= 60, "a câmera do dono pode abrir", p.CameraMaxZoomDistance)
check(p.Character.Humanoid.CameraOffset.Y > 15, "a câmera sobe para olhar por cima dos ombros", p.Character.Humanoid.CameraOffset.Y)
SIM.frames(20)
check(hits() - n == 1, "a chegada dela atinge quem está perto", hits() - n)
local peito, dono = armor().Tronco, p.Character.HumanoidRootPart
local ahead = (dono.Position - peito.Position):Dot(dono.CFrame.LookVector) - peito.Size.Z / 2
check(ahead > -1 and ahead < 9, "o dono fica na frente do peito, fora do corpo", ahead)
stand(34)
SIM.frames(30)
m, n, punches = #SIM.messages(p, "PowerEffect"), hits(), {}
for _ = 1, 2 do
	stand(34) -- o golpe empurra o alvo
	fire("AttackRequest", BOSS)
	SIM.frames(62)
end
for i, x in ipairs(SIM.messages(p, "PowerEffect")) do if i > m and x[3] == "ImperfeitoSoco" then table.insert(punches, x[6]) end end
check(#punches == 2 and punches[1] == 1 and punches[2] == 2 and hits() - n == 2, "os cliques alternam a palma do fogo negro e o escudo, e acertam a 34 studs", #punches .. " / " .. hits() - n)
stand(200)
SIM.run(1)
local plated = hurt()
check(math.abs(plated - without * plate.Guard) < 0.01, "com a armadura entra 35% do dano", plated .. " / " .. without)
check(key() > 10, "vestir a armadura gasta a recarga inteira", key())
SIM.run(left() + 0.5)
SIM.frames(60)
check(left() <= 0 and armor() == nil and p:GetAttribute("ImperfeitoFase") == 0, "acaba no tempo e some")
check(p.Character.Humanoid.CameraOffset.Y < 1 and p.CameraMinZoomDistance == zoom[1] and p.CameraMaxZoomDistance == zoom[2], "a câmera volta ao que era")
SIM.run(math.max(0, key()) + 0.2)
fire("TechniqueRequest", tech.Id, EAST)
local called = os.clock()
SIM.run(6)
eyes(false)
SIM.frames(5)
check(math.abs(key() - (tech.Cooldown - (os.clock() - called))) < 0.5, "sair só com os ossos: falta o resto da recarga deles", key())
print("MOVIMENTO")
do
	local Anima = require(RS.Modules.GuardiaoAnima)
	for name, case in pairs({ Ossos = { Anima.Ossos, 0.3, 1.7, 0.3 }, Armadura = { Anima.Armadura, plate.Hit, 2.8, 9.9 } }) do
		local rig, hit, k, back = table.unpack(case)
		for _, fps in ipairs({ 60, 30 }) do
			local clock, at = 100, CFrame.new(0, 0, back)
			local s = Anima.new(rig, at, back)
			local function step() clock += 1 / fps Anima.step(s, 1 / fps, at, back, clock, 0, k) end
			for _ = 1, fps * 2 do step() end
			-- parado: tudo respira, nada pula
			local before, jump, moved = table.clone(s.x), 0, 0
			for _ = 1, fps * 4 do
				step()
				for i = 1, #s.x do jump = math.max(jump, math.abs(s.x[i] - before[i])) moved += math.abs(s.x[i] - before[i]) end
				before = table.clone(s.x)
			end
			check(jump < 300 / fps and moved > 20, name .. " " .. fps .. " fps: parado ele respira sem pular", string.format("%.2f / %.0f", jump, moved))
			-- o golpe chega na hora em que o servidor acerta, e volta sozinho
			for blow = 1, 4 do
				Anima.strike(s, (blow - 1) % 2 + 1, clock, hit)
				local peak, best, start, wild = 0, 0, clock, 0
				local goal, tool = nil, (s.clip :: any).tool
				for _, key in ipairs((s.clip :: any).keys) do if key.at > (if tool and tool.loose then 0.75 else 0.9) and key.at < 1 then goal = key.pose.Tronco end end -- a pose do tronco na batida: mede quando ele chega nela
				local o, size = s.slot.Tronco, math.sqrt(goal[1] ^ 2 + (goal[2] or 0) ^ 2)
				for _ = 1, math.floor(fps * 0.72) do
					step()
					local reach = (s.x[o + 1] * goal[1] + s.x[o + 2] * (goal[2] or 0)) / size
					if reach > size * 0.85 and peak == 0 and clock - start > hit * 0.5 then peak = clock - start end -- quando ele chega na pose
					best = math.max(best, reach)
					for _, v in ipairs(s.x) do wild = math.max(wild, math.abs(v)) end
				end
				local early, late = hit * 0.8, hit + 0.17
				if tool and tool.loose then early, late = hit * 0.3, hit * tool.loose + 0.03 end -- no arco, o corpo tem de estar armado antes de a flecha sair
				check(best > 10 and peak > early and peak < late and wild < 150, name .. " " .. fps .. " fps: golpe " .. blow .. " bate na hora", string.format("%.2f s, %.0f graus, maior %.0f", peak, best, wild))
			end
			for _ = 1, fps * 2 do step() end
			check(math.abs(s.x[s.slot.Tronco + 2] - (if rig == Anima.Armadura then -16 else 0)) < 9 and s.x[1] == s.x[1], name .. " " .. fps .. " fps: depois do golpe volta ao repouso", s.x[s.slot.Tronco + 2])
			-- andando e virando o corpo segue o dono sem largar; teleporte não arrasta
			local far, yaw, pos = 0, 0, Vector3.zero
			for i = 1, fps * 3 do
				yaw += 2 / fps
				local turn = CFrame.Angles(0, yaw, 0)
				pos += turn.LookVector * 30 / fps
				at = CFrame.new(pos) * turn * CFrame.new(0, 0, back)
				step()
				far = math.max(far, ((s.base * CFrame.new(0, 0, -back)).Position - pos).Magnitude)
			end
			check(far < 0.76 * k and s.x[s.slot.Tronco + 1] < -3, name .. " " .. fps .. " fps: correndo ele se inclina e acompanha", string.format("%.2f / %.1f", far, s.x[s.slot.Tronco + 1]))
			at += Vector3.new(500, 0, 0)
			step()
			check((s.base.Position - at.Position).Magnitude < 1, name .. " " .. fps .. " fps: teleporte não arrasta o corpo")
		end
	end
	-- a armadura: arco, giro com a espada, três flechas e o corte de cima; ela nunca sai do chão
	local at = CFrame.new(0, 0, 9.9)
	local s, clock = Anima.new(Anima.Armadura, at, 9.9), 50
	local high, behind, kinds, low, last, tools = 0, 1, "", 99, 0, ""
	for blow = 1, 4 do
		kinds ..= Anima.strike(s, (blow - 1) % 2 + 1, clock, plate.Hit)
		local seen
		for _ = 1, math.floor(plate.Every * 60) do
			clock += 1 / 60
			Anima.step(s, 1 / 60, at, 9.9, clock, 0, 2.8)
			local tool, u = Anima.tool(s, clock)
			seen = if tool and u >= tool.from then tool.name .. (tool.arrows or "") else seen
			local body = Anima.pose(s, "Corpo", 2.8)
			high, low = math.max(high, body.Position.Y), math.min(low, body.Position.Y)
			behind = math.min(behind, -body.LookVector.Z)
			last = -body.LookVector.Z
		end
		tools ..= seen .. " "
	end
	check(kinds == "1234" and tools == "Arco1 Espada Arco3 Espada ", "os quatro golpes saem em ordem, cada um com a sua arma", tools)
	check(high < 0.8 and low > -3, "a armadura nunca pula nem se enterra ao golpear", string.format("%.1f / %.1f", high, low))
	check(behind < -0.8 and last > 0.8, "a volta inteira passa pelas costas e termina de frente", string.format("%.2f / %.2f", behind, last))
	for _ = 1, 180 do
		clock += 1 / 60
		Anima.step(s, 1 / 60, at, 9.9, clock, 0, 2.8)
	end
	check(Anima.tool(s, clock) == nil and math.abs(s.x[s.slot.Tronco + 2] + 16) < 6, "no fim ele guarda a arma e volta para a guarda", s.x[s.slot.Tronco + 2])
	-- andando em linha reta: os braços ficam parados, no esqueleto e na armadura
	for name, rig in pairs({ Ossos = Anima.Ossos, Armadura = Anima.Armadura }) do
		local walker, pos, worst = Anima.new(rig, at, 9.9), 0, 0
		local low, high = {}, {}
		for i = 1, 300 do
			clock += 1 / 60
			pos -= 16 / 60
			Anima.step(walker, 1 / 60, CFrame.new(0, 0, 9.9 + pos), 9.9, clock, 0, 2.8)
			if i > 120 then
				for _, joint in ipairs({ "Tronco", "BracoD", "AnteD", "BracoE", if rig == Anima.Armadura then "Escudo" else "AnteE" }) do
					for c = 1, 3 do
						local k = walker.slot[joint] + c
						low[k], high[k] = math.min(low[k] or 999, walker.x[k]), math.max(high[k] or -999, walker.x[k])
						worst = math.max(worst, high[k] - low[k])
					end
				end
			end
		end
		check(worst < 8, name .. ": andando, os braços ficam parados", string.format("mexe %.1f graus", worst))
	end
end
print(string.format("RESULTADO IMPERFEITO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
