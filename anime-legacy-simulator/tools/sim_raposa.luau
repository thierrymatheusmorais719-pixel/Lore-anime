-- Testes da raposa Enko: todos os golpes, dano no servidor, fase 2, desistência, divisão do prêmio e o desenho no cliente.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_raposa.luau
SIM.tough = false
local RS = game:GetService("ReplicatedStorage")
local Modules = RS.Modules
local C, SeaConfig, GameConfig = require(Modules.FoxConfig), require(Modules.SeaConfig), require(Modules.GameConfig)
local V, FLAT = Vector3.new, Vector3.new(1, 0, 1)
local ok, bad = 0, 0
local ENKO
for _, e in pairs(GameConfig.Enemies) do
	if e.Id == C.Id then
		ENKO = e
	end
end
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
workspace:SetAttribute("SeaTerrainBuilt", true)
for _, s in ipairs(GAME.server) do
	SIM.runScript(s)
end
for _ = 1, 120 do
	if workspace:FindFirstChild("SeaSpawns") and workspace:FindFirstChild("Sea") then
		break
	end
	SIM.run(1)
end
SIM.run(2)
local p, q = SIM.addPlayer("Capitao", 11), SIM.addPlayer("Marujo", 12)
SIM.run(3)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
local function find()
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == C.Id then
			return m
		end
	end
	return nil
end
local fox = find()
local home = fox.PrimaryPart.Position - V(0, C.BodyHeight, 0)
local FAR = home + V(0, 6, -1500)
local function root(who)
	return who.Character.HumanoidRootPart
end
local function heal(who)
	local h = who.Character.Humanoid
	h.MaxHealth, h.Health = 1e6, 1e6
end
-- roda `seconds`; `where(who)` diz onde cada jogador fica; devolve os avisos e o dano levado
local function play(seconds, where, each)
	SIM.clearMessages(p)
	local hurt = { [p] = 0, [q] = 0 }
	for _ = 1, math.floor(seconds / 0.1) do
		for _, who in ipairs({ p, q }) do
			heal(who)
			root(who).CFrame = CFrame.new(where(who))
		end
		SIM.run(0.1)
		for _, who in ipairs({ p, q }) do
			hurt[who] += 1e6 - who.Character.Humanoid.Health
		end
		if each then
			each()
		end
	end
	local kinds, list = {}, {}
	for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
		if type(m[3]) == "string" and m[3]:sub(1, 3) == "Fox" then
			kinds[m[3]] = (kinds[m[3]] or 0) + 1
			table.insert(list, m)
		end
	end
	return kinds, hurt, list
end
local function hit(who)
	local before = fox:GetAttribute("Life")
	RS.Remotes.AttackRequest.OnServerEvent:Fire(who, fox)
	SIM.run(0.05)
	return before - fox:GetAttribute("Life")
end

print("ACORDAR")
play(2, function()
	return FAR
end)
check(fox:GetAttribute("Fox") == "Dorme", "dorme enquanto ninguém chega")
local k = play(3, function(who)
	return who == p and home + V(40, 4, 0) or FAR
end)
check(fox:GetAttribute("Fox") ~= "Dorme" and (k.FoxRoar or 0) >= 1, "acorda e ruge quando alguém entra na clareira")

print("FASE 1")
local h
k, h = play(24, function(who)
	return who == p and home + V(40, 4, 0) or FAR
end)
check((k.FoxClaw or 0) >= 1 and (k.FoxRoar or 0) >= 1, "de perto usa garra e rugido", string.format("garra %d, rugido %d", k.FoxClaw or 0, k.FoxRoar or 0))
check(h[p] > 0 and h[q] == 0, "só quem está na área leva dano", h[p])
local away = 0
k = play(24, function(who)
	away += 0.01
	local dir = CFrame.Angles(0, away, 0).LookVector
	return who == p and home + dir * 260 + V(0, 4, 0) or FAR
end)
check((k.FoxLeap or 0) >= 1, "de longe salta em cima", k.FoxLeap)
do
	k, h, list = play(60, function(who)
		away += 0.01
		return who == p and home + CFrame.Angles(0, away, 0).LookVector * 260 + V(0, 4, 0) or FAR
	end)
	local START = { FoxCharge = "esfera", FoxGather = "rajada", FoxSky = "chuva", FoxSweep = "raio", FoxClaw = "garra", FoxRoar = "rugido", FoxLeap = "salto" }
	local order, twice, blasts, others = {}, false, 0, 0
	for _, m in ipairs(list) do
		local name = START[m[3]]
		if name then
			twice = twice or order[#order] == name and name ~= "garra"
			table.insert(order, name)
			if ({ FoxCharge = 1, FoxGather = 1, FoxSky = 1 })[m[3]] then blasts += 1 else others += 1 end
		end
	end
	check((k.FoxCharge or 0) >= 1 and (k.FoxGather or 0) >= 1 and (k.FoxSky or 0) >= 1, "a Bijudama sai desde a fase 1, de três jeitos", table.concat(order, ", "))
	check(blasts >= others * 0.8, "Bijudama tanto quanto os golpes de corpo", blasts .. " de " .. #order .. " golpes em 60 s")
	check(not twice, "nunca repete o mesmo golpe em seguida")
	check((k.FoxPop or 0) >= C.Volley.Count + C.Rain.Count and k.FoxSpit == k.FoxGather * C.Volley.Count, "cada bolinha estoura", string.format("%d tiros da rajada, %d explosões pequenas", k.FoxSpit or 0, k.FoxPop or 0))
	check((k.FoxSweep or 0) == 0 and (k.FoxDash or 0) == 0, "raio e investida só na fase 2")
end
do -- sair do círculo antes do golpe evita o dano
	local safe, last, clock = home + V(0, 4, 0), 0, 0
	local rings = {}
	local function free(at)
		for _, one in ipairs(rings) do
			if one.till > clock and ((at - one.at) * FLAT).Magnitude < one.r + 6 then return false end
		end
		return true
	end
	local _, dodged, marks = play(40, function(who)
		if who ~= p then
			return FAR
		end
		clock += 0.1
		local list = SIM.messages(p, "PowerEffect")
		for i = last + 1, #list do
			local m = list[i]
			last = i
			if m[3] == "FoxLeap" or m[3] == "FoxClaw" or m[3] == "FoxRoar" or m[3] == "FoxMark" then
				table.insert(rings, { at = m[4], r = m[5].Y, till = clock + m[5].Z + 0.35 })
			end
		end
		for try = 0, 400 do -- o lugar livre mais perto
			if free(safe) then break end
			safe = home + CFrame.Angles(0, try * 2.4, 0).LookVector * math.sqrt(try / 400) * 400 + V(0, 4, 0)
		end
		return safe
	end)
	check((marks and #marks or 0) > 20, "a conta do desvio viu avisos de verdade", #marks)
	check(dodged[p] == 0, "quem sai do aviso vermelho não leva nada", dodged[p])
end

print("FASE 2")
DM.addKi(p, 1e7)
DM.addKi(q, 1e7)
local near = function()
	return fox.PrimaryPart.Position + V(8, -8, 8)
end
local dealt = { [p] = 0, [q] = 0 }
play(1, near)
for i = 1, 400 do
	if fox:GetAttribute("Enraged") or not fox:GetAttribute("Alive") then
		break
	end
	for _, who in ipairs({ p, q }) do
		heal(who)
		root(who).CFrame = CFrame.new(near())
	end
	dealt[p] += hit(p)
	if i % 3 == 0 then
		dealt[q] += hit(q)
	end
	SIM.run(0.4)
end
check(fox:GetAttribute("Enraged") == true and fox:GetAttribute("Alive"), "entra em fúria com metade da vida", string.format("%.0f%%", fox:GetAttribute("Life") * 100))
local rage, list = false, nil
k, h, list = play(38, function(who)
	return who == p and home + V(220, 4, 60) or FAR
end, function()
	rage = rage or fox:GetAttribute("Fox") == "Furia"
end)
check((k.FoxCharge or 0) >= 1 and k.FoxShot == k.FoxCharge and (k.FoxBurst or 0) >= 1, "carrega, atira e explode a esfera", string.format("%d cargas, %d tiros, %d explosões", k.FoxCharge or 0, k.FoxShot or 0, k.FoxBurst or 0))
check((k.FoxSweep or 0) >= 1, "na fúria entra o raio que varre o chão", k.FoxSweep)
check((k.FoxDash or 0) >= C.Dash.Count, "investidas em cadeia", k.FoxDash)
do
	local inside = true
	for _, m in ipairs(list) do
		if m[3] == "FoxDash" or m[3] == "FoxLeap" then
			inside = inside and ((m[4] - home) * FLAT).Magnitude <= C.Arena + 0.5
		end
	end
	check(inside, "nunca sai da clareira")
	check(h[p] > 0, "a fase 2 machuca", h[p])
end

print("DIVISÃO DO PRÊMIO")
do
	local FoxBoss = require(game:GetService("ServerScriptService").Combat.FoxBoss)
	local s = FoxBoss.shares({ [p] = 750, [q] = 250 })
	check(s[p] == 0.75 and s[q] == 0.25, "75% do dano = 75% do prêmio")
	s = FoxBoss.shares({ [p] = 9999, [q] = 1 })
	check(s[q] == nil, "menos de 1% do dano não ganha")
	local yen = { [p] = DM.get(p).Yen, [q] = DM.get(q).Yen }
	local notes = {}
	for i = 1, 600 do
		if not fox:GetAttribute("Alive") then
			break
		end
		for _, who in ipairs({ p, q }) do
			heal(who)
			root(who).CFrame = CFrame.new(near())
		end
		hit(p)
		if i % 3 == 0 then
			hit(q)
		end
		SIM.run(0.4)
	end
	SIM.run(0.5)
	local a, b = DM.get(p).Yen - yen[p], DM.get(q).Yen - yen[q]
	check(not fox:GetAttribute("Alive") and a > b and b > 0, "quem bateu mais ganhou mais", a .. " e " .. b)
	check(math.abs(a + b - ENKO.YenReward) < ENKO.YenReward * 0.02, "as duas partes somam um prêmio inteiro", a + b)
end

print("DESISTÊNCIA")
do
	local function away2()
		return FAR
	end
	for _ = 1, 60 do
		play(10, away2)
		fox = find()
		if fox and fox:GetAttribute("Alive") then
			break
		end
	end
	check(fox and fox:GetAttribute("Alive"), "renasce")
	play(2, near)
	hit(p)
	SIM.run(0.2) -- o dano sai no instante do contato
	local wounded = fox:GetAttribute("Life")
	play(C.Forget + 14, away2)
	check(fox:GetAttribute("Fox") == "Dorme" and fox:GetAttribute("Life") > wounded, "sem ninguém volta para casa, dorme e se cura")
end

print("DESENHO NO CLIENTE")
do
	SIM.setupClient(p, 1600, 900)
	for _, s in ipairs(GAME.client) do
		if s.Name == "FoxClient" or s.Name == "FoliageClient" then
			SIM.runScript(s)
		end
	end
	local camera = workspace.CurrentCamera
	camera.CFrame = CFrame.lookAt(home + V(330, 90, -200), home + V(0, 60, 0))
	SIM.frames(60, 0.05)
	local fx = workspace:FindFirstChild("FoxFx")
	local body = fx and fx:FindFirstChild("Enko")
	local n = body and #body:GetChildren() or 0
	check(n > 130, "corpo, pelos e nove caudas do arquivo do dono", n .. " peças")
	local lowest, finite = 1e9, true
	for _, d in ipairs(body and body:GetChildren() or {}) do
		lowest = math.min(lowest, d.Position.Y)
		finite = finite and d.Position.X == d.Position.X and (d.Position - home).Magnitude < 520
	end
	check(finite, "nenhuma peça foge do corpo")
	local effect, seen, most = RS.Remotes.PowerEffect, {}, 0
	do -- os movimentos, medidos nas peças desenhadas
		local function part(name) for _, d in ipairs(body:GetChildren()) do if d.Name == name then return d end end return nil end
		local function low() return math.min(part("MaoE").Position.Y, part("MaoD").Position.Y) end
		local function pitch() return part("Cabeca").CFrame.LookVector.Y end
		local rest, floor0 = pitch(), low()
		effect:FireAllClients(nil, "", "FoxCharge", home, V(0, 9, 2.4))
		local up, near, motes = -1, math.huge, 0
		for _ = 1, 160 do
			SIM.frames(1)
			up = math.max(up, pitch())
			local core = fx:FindFirstChild("SphereCore", true)
			local now = 0
			for _, d in ipairs(fx:GetChildren()) do if d.Name == "SphereMote" then now += 1 end end
			motes = math.max(motes, now)
			if core then
				near = math.min(near, (part("Dente-Mandibula").Position - core.Position).Magnitude)
			end
		end
		check(motes >= 8, "a energia preta e a branca sobem até a boca", motes .. " esferas")
		check(up > rest + 0.08, "carregando a esfera, ela ergue a cabeça", string.format("%.2f -> %.2f", rest, up))
		check(near < 70, "a esfera cresce na frente da boca", string.format("%.1f", near))
		SIM.frames(400)
		effect:FireAllClients(nil, "", "FoxClaw", home, V(0, 25, 1))
		local high, down = -1e9, 1e9
		for _ = 1, 110 do SIM.frames(1) high, down = math.max(high, part("MaoE").Position.Y, part("MaoD").Position.Y), math.min(down, low()) end
		check(high > floor0 + 15 and down > floor0 - 3, "as patas sobem alto e batem sem atravessar o chão", string.format("%.1f a %.1f (parada %.1f)", down, high, floor0))
		SIM.frames(300)
		local open0 = (part("Cabeca").CFrame:ToObjectSpace(part("Mandibula").CFrame)).LookVector.Y
		effect:FireAllClients(nil, "", "FoxRoar", home, V(0, 72, 1.3))
		local open = 0
		for _ = 1, 130 do SIM.frames(1) open = math.max(open, math.abs((part("Cabeca").CFrame:ToObjectSpace(part("Mandibula").CFrame)).LookVector.Y - open0)) end
		check(open > 0.1, "rugindo, a boca escancara", string.format("%.2f", open))
		SIM.frames(300)
	end
	do -- a andada: cada pata pisa e fica parada no chão enquanto o corpo passa por cima
		local Rigs = require(RS.Modules.FoxPose)
		local rig = Rigs.new(C.Size, workspace)
		local state = Rigs.blank()
		local from = CFrame.new(home)
		local steps, slide, lift, down = 0, 0, 0, 1e9
		local before = {}
		for i = 0, 420 do
			from += from.LookVector * C.Walk / 60
			Rigs.pose(rig, from, 10 + i / 60, state)
			steps += #rig.Landed
			local planted = 0
			for n, f in ipairs(rig.Walk.feet) do
				lift = math.max(lift, f.lift)
				if f.down then
					planted += 1
					if before[n] then slide = math.max(slide, ((f.at - before[n]) * V(1, 0, 1)).Magnitude) end
				end
				before[n] = if f.down then f.at else nil
			end
			if i > 60 then down = math.min(down, planted) end
		end
		check(steps >= 12, "andando, as quatro patas dão passos", steps .. " pisadas em 7 s")
		check(slide < 0.05, "pata no chão não escorrega", string.format("%.3f", slide))
		check(lift > 8 and down >= 2, "a pata sobe para dar o passo e nunca faltam apoios", string.format("sobe %.1f, no mínimo %d no chão", lift, down))
		Rigs.destroy(rig)
	end
	local bubble = false
	local foot = home
	local shots = { { "FoxClaw", foot, V(0, 25, 1) }, { "FoxRoar", foot, V(0, 72, 1.3) }, { "FoxLeap", foot + V(40, 0, 0), V(0.7, 32, 1.7) }, { "FoxCharge", foot, V(0, 9, 2.4) }, { "FoxMark", foot + V(90, 0, 0), V(0, 56, 1) }, { "FoxShot", foot + V(90, 4, 0), foot + V(20, 28, 0) }, { "FoxBurst", foot + V(90, 0, 0), V(0, 38, 14) }, { "FoxDash", foot + V(60, 0, 0), V(foot.X, 19, foot.Z) }, { "FoxGather", foot, V(1.3, 0.5, 5) }, { "FoxSpit", foot + V(90, 0, 0), foot + V(20, 28, 0) }, { "FoxPop", foot + V(90, 0, 0), V(14, 44, 5) }, { "FoxSky", foot, V(0, 24, 2.2) }, { "FoxDrop", foot + V(80, 0, 0), V(0, 16, 1.6) }, { "FoxSweep", foot, V(-0.8, 0.8, 260) } }
	for _, shot in ipairs(shots) do
		effect:FireAllClients(nil, "", shot[1], shot[2], shot[3])
		for _ = 1, 60 do
			SIM.frames(1, 0.05)
			for _, d in ipairs(fx:GetChildren()) do
				seen[d.Name] = true
				bubble = bubble or (d:IsA("BasePart") and d.Material == Enum.Material.ForceField)
			end
			most = math.max(most, #fx:GetDescendants())
		end
	end
	for _, name in ipairs({ "Warning", "ClawScar", "SphereCore", "SphereHeart", "SphereTrail", "SphereFire", "SmallSphere", "SweepBeam" }) do
		check(seen[name], "aparece: " .. name)
	end
	check(not bubble, "nenhuma bolha transparente nos golpes")
	SIM.frames(400, 0.05)
	local left = 0
	for _, d in ipairs(fx:GetChildren()) do
		left += d.Name ~= "Enko" and 1 or 0
	end
	check(left == 0, "os efeitos somem sozinhos", left .. " sobrando (pico " .. most .. ")")
	camera.CFrame = CFrame.new((SeaConfig.get("Folhas") :: any).Center + V(0, 90, -200)) -- a Aldeia continua inteira sem ela
	SIM.frames(120, 0.05)
	local dressed, faces = 0, workspace:FindFirstChild("StoneFaces")
	for _, d in ipairs(workspace.Sea:GetDescendants()) do
		dressed += (d.Name == "LeafMesh" or d.Name == "LongeMesh") and 1 or 0 -- de perto ou a versão leve
	end
	check(dressed > 100, "árvores ganharam folhas", dressed)
	check(faces and #faces:GetChildren() == 4, "quatro rostos no paredão")
	camera.CFrame = CFrame.new(FAR + V(0, 0, -3000))
	SIM.frames(60, 0.05)
	check(fx:FindFirstChild("Enko") == nil and workspace:FindFirstChild("StoneFaces") == nil, "longe, nada disso fica desenhado")
end
print(string.format("RESULTADO: %d OK, %d falhas", ok, bad))
