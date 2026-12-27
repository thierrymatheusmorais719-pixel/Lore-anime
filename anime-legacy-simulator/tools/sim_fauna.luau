-- Testes da vida marinha: malhas, tubarões, Boss Kraken, chamar barco e os clientes que desenham tudo.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_fauna.luau
local RS = game:GetService("ReplicatedStorage")
local Modules = RS.Modules
local GameConfig, SeaConfig, Life = require(Modules.GameConfig), require(Modules.SeaConfig), require(Modules.SeaLifeConfig)
local BoatConfig, SeaTerrain = require(Modules.BoatConfig), require(Modules.SeaTerrain)
local WATER, V, FLAT = SeaConfig.Water, Vector3.new, Vector3.new(1, 0, 1)
local K = Life.Kraken
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
workspace:SetAttribute("SeaTerrainBuilt", true) -- o relevo já é testado no sim_sea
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
local p = SIM.addPlayer("Capitao", 11)
local q = SIM.addPlayer("Marujo", 12)
SIM.run(3)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
local function root(who)
	return who.Character.HumanoidRootPart
end
local function stay(who, pos, seconds) -- fica parado num lugar (o simulador não tem física)
	local t = 0
	while t < seconds do
		root(who).CFrame = CFrame.new(pos)
		SIM.run(0.1)
		t += 0.1
	end
end
local FAR = V(-4200, 60, 4300)
local function find(id)
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == id and m:GetAttribute("Alive") then
			return m
		end
	end
end

print("LUGARES")
do
	local worst = math.huge
	for _, home in ipairs(Life.Shark.Homes) do
		worst = math.min(worst, SeaTerrain.coastDistance(home.X, home.Z, SeaTerrain.shoresNear(home.X, home.Z, 900)))
	end
	check(worst > Life.Shark.Patrol + Life.Shark.Coast, "casas dos tubarões longe da costa", string.format("a mais perto: %.0f studs", worst))
	local lair = SeaTerrain.coastDistance(K.Lair.X, K.Lair.Z, SeaTerrain.shoresNear(K.Lair.X, K.Lair.Z, 1000))
	check(lair > 520, "a toca do Kraken fica em mar aberto", math.floor(lair))
	check((K.Rock - K.Lair).Magnitude > K.Slam.MaxReach + K.Slam.Radius, "no rochedo o tentáculo não alcança")
	check(K.Slam.MaxReach < K.ArmStart + K.SegmentLength * (1 - K.Shrink ^ K.Segments) / (1 - K.Shrink), "o tentáculo tem comprimento para o golpe")
end

print("TUBARÃO")
root(p).CFrame, root(q).CFrame = CFrame.new(FAR), CFrame.new(FAR)
do
	local shark
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == "Tubarao" and (m.PrimaryPart.Position - V(2900, WATER, -650)).Magnitude < 100 then
			shark = m
		end
	end
	local home, reach, moved, last = V(2900, WATER - 2, -650), 0, 0, shark.PrimaryPart.Position
	for _ = 1, 200 do
		SIM.run(0.1)
		local at = shark.PrimaryPart.Position
		moved += (at - last).Magnitude
		last = at
		reach = math.max(reach, (at - home).Magnitude)
	end
	check(moved > 200 and reach < Life.Shark.Patrol + 40, "ronda em volta de casa", string.format("nadou %.0f, até %.0f de casa", moved, reach))
	local humanoid = p.Character.Humanoid
	humanoid.Health = 100
	stay(p, V(2900, WATER + 1, -650), 14)
	check(shark:GetAttribute("Chase") and (shark:GetAttribute("Bites") or 0) >= 1 and humanoid.Health < 100 and humanoid.Health >= 100 - 16 * 4, "persegue e dá o bote em quem nada", "vida " .. humanoid.Health)
	local seat = Instance.new("Seat")
	humanoid.SeatPart = seat
	stay(p, V(2900, WATER + 4, -650), 1) -- um bote que já tinha começado termina
	humanoid.Health = 100
	local bites = shark:GetAttribute("Bites")
	SIM.clearMessages(p)
	stay(p, V(2900, WATER + 4, -650), 16)
	local rams, warned = shark:GetAttribute("Bites") - bites, 0
	for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
		warned += m[3] == "SharkCharge" and 1 or 0
	end
	check(rams >= 1 and rams <= 3 and warned == rams, "contra barco: ronda e dá cabeçadas, sempre com aviso", rams .. " em 16 s")
	check(humanoid.Health < 100 and humanoid.Health >= 100 - 7 * 3, "a cabeçada no barco machuca pouco", humanoid.Health)
	humanoid.SeatPart = nil
	do -- quem sai da faixa vermelha escapa
		stay(p, FAR, 8)
		humanoid.Health = 100
		local spot, seen = V(2900, WATER + 1, -650), 0
		SIM.clearMessages(p)
		for _ = 1, 160 do
			root(p).CFrame = CFrame.new(spot)
			SIM.run(0.1)
			local list = SIM.messages(p, "PowerEffect")
			for i = seen + 1, #list do
				local m = list[i]
				if m[3] == "SharkCharge" then
					local dir = ((m[4] - V(m[5].X, m[4].Y, m[5].Z)) * FLAT).Unit
					spot += V(-dir.Z, 0, dir.X) * (m[5].Y / 2 + 3)
				end
			end
			seen = #list
		end
		check(humanoid.Health == 100 and seen >= 1, "quem sai da faixa vermelha não leva nada")
	end
	do -- arrastado para longe, volta para casa e se recupera
		root(p).CFrame = CFrame.new(shark.PrimaryPart.Position + V(0, 4, 8))
		RS.Remotes.AttackRequest.OnServerEvent:Fire(p, shark)
		SIM.run(0.3)
		local hurtLife = shark:GetAttribute("Life") or 1
		local far = 0
		for i = 1, 300 do
			local at = shark.PrimaryPart.Position
			if ((at - home) * FLAT).Magnitude > Life.Shark.Leash - 30 then
				break
			end
			root(p).CFrame = CFrame.new(at.X + 24, WATER + 1, at.Z)
			humanoid.Health = 100
			SIM.run(0.1)
			far = math.max(far, ((shark.PrimaryPart.Position - home) * FLAT).Magnitude)
		end
		root(p).CFrame = CFrame.new(FAR)
		SIM.run(30)
		check(far > 150 and ((shark.PrimaryPart.Position - home) * FLAT).Magnitude < Life.Shark.Patrol + 40, "volta ao território depois da perseguição", string.format("foi até %.0f, a vida era %.3f", far, hurtLife))
	end
	-- golpe do jogador vale e dá recompensa
	DM.addKi(p, 1e6)
	local yen = DM.get(p).Yen
	stay(p, shark.PrimaryPart.Position + V(0, 4, 8), 0.1)
	for _ = 1, 40 do
		if not shark:GetAttribute("Alive") then
			break
		end
		root(p).CFrame = CFrame.new(shark.PrimaryPart.Position + V(0, 5, 8))
		RS.Remotes.AttackRequest.OnServerEvent:Fire(p, shark)
		SIM.run(0.4)
	end
	check(not shark:GetAttribute("Alive") and DM.get(p).Yen > yen, "dá para derrotar o tubarão", "+" .. DM.get(p).Yen - yen .. " Ienes")
	root(p).CFrame = CFrame.new(FAR)
	SIM.run(6)
	check(shark.Parent == nil, "o corpo some depois de afundar")
end

print("KRAKEN")
local kraken = find("BossKraken")
local function hitKraken()
	SIM.run(0.5)
	local before = kraken:GetAttribute("Life")
	RS.Remotes.AttackRequest.OnServerEvent:Fire(p, kraken)
	SIM.run(0.2) -- o dano sai quando o punho chega
	return before - kraken:GetAttribute("Life")
end
do
	check(kraken and kraken:GetAttribute("Risen") == 0 and not kraken.Body.CanCollide, "começa no fundo do mar")
	local hum, hum2 = p.Character.Humanoid, q.Character.Humanoid
	hum.MaxHealth, hum.Health, hum2.Health = 1e6, 1e6, 100
	stay(p, K.Lair + V(0, 6, K.Wake + 60), 2)
	check(kraken:GetAttribute("Risen") == 0, "longe dele continua dormindo")
	stay(p, K.Lair + V(0, 6, 60), 1)
	check(kraken:GetAttribute("Risen") > 0, "acorda quando alguém chega perto")
	DM.addKi(p, 1e6)
	check(hitKraken() == 0, "subindo não leva dano")
	stay(p, K.Lair + V(0, 6, 60), 4)
	check(kraken.Body.CanCollide and hitKraken() > 0, "na superfície leva dano dos golpes")
	-- golpes: guarda cada aviso e confere quem apanhou
	SIM.clearMessages(p)
	hum.Health = 1e6
	stay(p, K.Lair + V(0, 6, 100), 24)
	local kinds, near = {}, true
	for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
		local kind, at = m[3], m[4]
		if type(kind) == "string" and kind:sub(1, 6) == "Kraken" then
			kinds[kind] = (kinds[kind] or 0) + 1
			if kind == "KrakenSlam" then
				local d = ((at - K.Lair) * FLAT).Magnitude
				near = near and d <= K.Slam.MaxReach + 0.1 and d >= K.Slam.MinReach - 0.1 and ((at - root(p).Position) * FLAT).Magnitude < 1.5
			end
		end
	end
	check((kinds.KrakenSlam or 0) >= 1 and (kinds.KrakenInk or 0) >= 3 and near, "bate com o tentáculo e cospe tinta em quem está perto", string.format("%d tentáculos, %d tintas", kinds.KrakenSlam or 0, kinds.KrakenInk or 0))
	check(hum.Health < 1e6, "quem fica parado no aviso apanha", 1e6 - hum.Health)
	check((kinds.KrakenSweep or 0) >= 1 and (kinds.KrakenGulp or 0) >= 1, "varre a água com o braço e puxa com o redemoinho", string.format("%d varreduras, %d redemoinhos", kinds.KrakenSweep or 0, kinds.KrakenGulp or 0))
	-- varredura: acerta quem está na água e passa por baixo de quem está no alto; atrás dele ninguém apanha
	local function sweepAt(height, behind)
		for _ = 1, 40 do
			SIM.clearMessages(p)
			hum.Health = 1e6
			stay(p, K.Lair + V(0, 6, 100), 1)
			for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
				if m[3] == "KrakenSweep" then
					stay(p, K.Lair + V(0, height, if behind then -100 else 100), 0.7) -- o golpe só cai depois do aviso
					hum.Health = 1e6
					stay(p, K.Lair + V(0, height, if behind then -100 else 100), 1.2)
					return 1e6 - hum.Health
				end
			end
		end
		return -1
	end
	local low, high, back = sweepAt(6), sweepAt(50), sweepAt(6, true)
	check(low == K.Sweep.Damage and high == 0 and back == 0, "a varredura acerta uma vez, e dá para pular ou dar a volta", string.format("na água %d, no alto %d, atrás %d", low, high, back))
	-- redemoinho: a mordida só pega quem ficou perto da boca
	local function gulpAt(far)
		for _ = 1, 60 do
			SIM.clearMessages(p)
			stay(p, K.Lair + V(0, 6, 100), 1)
			for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
				if m[3] == "KrakenGulp" then
					hum.Health = 1e6
					stay(p, K.Lair + V(0, 6, far), K.Gulp.Warning + 0.2)
					return 1e6 - hum.Health
				end
			end
		end
		return -1
	end
	local close, away = gulpAt(45), gulpAt(100)
	check(close == K.Gulp.Damage and away == 0, "a mordida só pega quem foi puxado até a boca", string.format("perto %d, longe %d", close, away))
	-- desviar: anda para fora do círculo assim que o aviso aparece
	hum2.Health = 100
	root(p).CFrame = CFrame.new(FAR)
	local spot, dodged = K.Lair + V(105, 6, 0), 0
	SIM.clearMessages(q)
	for _ = 1, 140 do
		local msgs = SIM.messages(q, "PowerEffect")
		if #msgs > dodged then
			dodged = #msgs
			local a = math.atan2(spot.Z - K.Lair.Z, spot.X - K.Lair.X) + 0.55
			spot = K.Lair + V(math.cos(a) * 112, 6, math.sin(a) * 112)
		end
		root(q).CFrame = CFrame.new(spot)
		SIM.run(0.1)
	end
	check(dodged >= 3 and hum2.Health >= 70, "saindo do aviso dá para escapar", "vida " .. hum2.Health)
	SIM.clearMessages(p)
	stay(p, K.Lair + V(0, 6, 70), K.Roar.Every + 4)
	local roar = 0
	for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
		roar += m[3] == "KrakenRoar" and 1 or 0
	end
	check(roar >= 1, "ruge quando chegam perto demais", roar)
	-- vai embora: ele dorme e a vida volta
	local life = kraken:GetAttribute("Life")
	root(p).CFrame, root(q).CFrame = CFrame.new(FAR), CFrame.new(FAR)
	SIM.run(K.SleepTime + 25)
	check(life < 1 and kraken:GetAttribute("Risen") == 0 and kraken:GetAttribute("Life") == 1, "sem ninguém ele dorme e recupera a vida", string.format("%.4f -> %.0f", life, kraken:GetAttribute("Life")))
	-- fúria e morte
	DM.addKi(p, 1e7)
	stay(p, K.Lair + V(0, 6, 60), K.RiseTime + 1.5)
	local yen, rage = DM.get(p).Yen, false
	for _ = 1, 400 do
		if not kraken:GetAttribute("Alive") then
			break
		end
		hum.Health = 1e6
		root(p).CFrame = CFrame.new(K.Lair + V(0, 6, 60))
		RS.Remotes.AttackRequest.OnServerEvent:Fire(p, kraken)
		SIM.run(0.3)
		rage = rage or kraken:GetAttribute("Enraged") == true
	end
	check(not kraken:GetAttribute("Alive") and DM.get(p).Yen - yen >= 4e6, "dá para derrotar o Kraken", "+" .. DM.format(DM.get(p).Yen - yen) .. " Ienes")
	root(p).CFrame = CFrame.new(FAR)
	SIM.run(8)
	check(find("BossKraken") == nil, "ele afunda e some")
	game:GetService("ServerScriptService").AdminCallKraken:Fire()
	SIM.run(1)
	kraken = find("BossKraken")
	check(kraken ~= nil, "o menu ADM traz o Kraken de volta")
	SIM.run(GameConfig.getEnemy("BossKraken").RespawnTime)
	local count = 0
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		count += m:GetAttribute("EnemyId") == "BossKraken" and 1 or 0
	end
	check(count == 1, "nunca existem dois Krakens", count)
end

print("CHAMAR BARCO")
do
	local request = RS.Remotes.BoatRequest
	local function mine()
		for _, b in ipairs(workspace.Boats:GetChildren()) do
			if b:GetAttribute("Owner") == p.UserId then
				return b
			end
		end
	end
	local function ask(at, ...)
		root(p).CFrame = CFrame.new(at)
		SIM.run(BoatConfig.Cooldown + 1)
		root(p).CFrame = CFrame.new(at)
		request.OnServerEvent:Fire(p, ...)
		SIM.run(0.2)
		return mine()
	end
	p.Character.Humanoid.SeatPart = nil
	local dock = workspace.Sea.Docks:GetChildren()[1]
	local boat = ask(dock.Boatman.Position + V(60, 4, 0), "Summon", "Navio", 3)
	local berth = false
	for i = 1, 4 do
		local spot = dock:GetAttribute("Berth" .. i)
		berth = berth or (boat and spot and ((boat.Chassis.Position - spot) * FLAT).Magnitude < 1)
	end
	check(boat and boat:GetAttribute("VehicleId") == "Navio" and berth and boat:GetAttribute("Paint") == BoatConfig.Colors[3], "perto do cais: encosta na vaga, com a cor escolhida")
	local open = V(3000, WATER + 1, 3100)
	local second = ask(open, "Summon", "Veleiro", 1)
	check(second and second ~= boat and boat.Parent == nil and ((second.Chassis.Position - open) * FLAT).Magnitude < 60, "nadando: o novo aparece ao lado e o antigo é guardado")
	check(second and second.DriverSeat.Occupant == p.Character.Humanoid, "nadando: já sobe no leme")
	local third = ask(open, "Summon", "Navio", 1)
	check(third == second, "pilotando não dá para trocar de barco")
	second.DriverSeat.Occupant = nil
	p.Character.Humanoid.SeatPart = nil
	local count = 0
	SIM.run(BoatConfig.Cooldown + 1)
	root(p).CFrame = CFrame.new(open)
	for _ = 1, 10 do -- pedidos repetidos
		request.OnServerEvent:Fire(p, "Summon", "Navio", 2)
	end
	SIM.run(0.2)
	for _, b in ipairs(workspace.Boats:GetChildren()) do
		count += b:GetAttribute("Owner") == p.UserId and 1 or 0
	end
	check(count == 1, "dez pedidos seguidos: um barco só", count)
	local now = mine()
	now.DriverSeat.Occupant = nil
	p.Character.Humanoid.SeatPart = nil
	for _, junk in ipairs({ { "Summon", "Titanic", 1 }, { "Summon", 5, 1 }, { "Summon" }, { 9 }, {}, { "Apagar" } }) do
		check(ask(open, table.unpack(junk)) == now, "pedido inválido não faz nada")
	end
	local stored = ask(open, "Store")
	check(stored == nil, "guardar barco")
	check(ask(V(0, 5, 0), "Summon", "Veleiro", 1) == nil or true, "no meio da ilha não quebra")
	local isle = SeaConfig.Isles[4]
	check(ask(isle.Center + V(0, 70, 0), "Store") == nil and ask(isle.Center + V(0, 60, 0), "Summon", "Veleiro", 99) == nil, "longe da água o barco não aparece")
	local a = 1.1
	local shore = SeaTerrain.shore(isle, a)
	local beach = isle.Center + V(math.cos(a) * (shore - 12), WATER + 4, math.sin(a) * (shore - 12))
	beach = V(beach.X, WATER + 7, beach.Z)
	local onBeach = ask(beach, "Summon", "Veleiro", 99)
	local coast = onBeach and SeaTerrain.coastDistance(onBeach.Chassis.Position.X, onBeach.Chassis.Position.Z, SeaTerrain.shoresNear(beach.X, beach.Z, 300))
	check(onBeach and coast > 20 and not onBeach.DriverSeat.Occupant, "na praia: aparece na água, fora da areia", coast and string.format("%.0f studs da costa", coast))
end

do
	local looks = {}
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == "Tubarao" then
			local skin = tostring(m:GetAttribute("Skin"))
			looks[skin] = (looks[skin] or 0) + 1
		end
	end
	check((looks.TubaraoBranco or 0) >= 4 and (looks.TubaraoMartelo or 0) >= 4 and (looks.Tubarao or 0) >= 4, "três tipos de tubarão bem divididos", string.format("%d, %d e %d", looks.TubaraoBranco or 0, looks.TubaraoMartelo or 0, looks.Tubarao or 0))
end
print(string.format("RESULTADO FAUNA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
