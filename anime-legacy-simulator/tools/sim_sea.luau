-- Testes do Mar 1: terreno, ilhas, cais, barcos, bônus/bloqueio de ilha e o menu ADM (permissões e valores).
-- Uso: python3 tools/run_sim.py <luau> tools/sim_sea.luau
-- O barco anda com o BoatClient REAL, mas os motores do Roblox são trocados por uma conta simples (velocidade e giro ideais).
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
local SeaConfig = require(RS.Modules.SeaConfig)
local T = require(RS.Modules.SeaTerrain)
local BoatConfig = require(RS.Modules.BoatConfig)
local WATER, V, FLAT = SeaConfig.Water, Vector3.new, Vector3.new(1, 0, 1)
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end

print("INÍCIO")
workspace:SetAttribute("SeaTerrainBuilt", nil)
for _, s in ipairs(GAME.server) do
	SIM.runScript(s)
end
for _ = 1, 60 do
	if workspace:FindFirstChild("Boats") and #workspace.Enemies:GetChildren() >= 184 then
		break
	end
	SIM.run(1)
end
local sea = workspace:FindFirstChild("Sea")
check(sea ~= nil and #SIM.errors == 0, "o mar sobe sem erros", SIM.errors[1])
check(#workspace.Enemies:GetChildren() == 184 + 8 + #require(game:GetService("ReplicatedStorage").Modules.SeaLifeConfig).Shark.Homes + 1, "inimigos das ilhas antigas e novas (8 bandidos na terra grande)", #workspace.Enemies:GetChildren())

--------------------------------------------------------------------------------
print("TERRENO")
local fills = {}
for i, f in ipairs(SIM.terrainFills) do
	if f.m == "Water" then
		table.insert(fills, f)
	end
end
local minX, maxX = math.huge, -math.huge
for _, f in ipairs(fills) do
	minX, maxX = math.min(minX, f.cf.Position.X - f.size.X / 2), math.max(maxX, f.cf.Position.X + f.size.X / 2)
end
check(minX <= -SeaConfig.Half and maxX >= SeaConfig.Half, "a água cobre o mar inteiro (studs de lado)", maxX - minX)
local solidCells, badCell = 0, nil
for _, c in ipairs(SIM.voxels) do
	for i, plane in ipairs(c.channels.SolidOccupancy) do
		for j, row in ipairs(plane) do
			for k, o in ipairs(row) do
				local m, w = c.channels.SolidMaterial[i][j][k], c.channels.LiquidOccupancy[i][j][k]
				if not (o >= 0 and o <= 1 and w >= 0 and w <= 1) or m == Enum.Material.Water or (o > 0) ~= (m ~= Enum.Material.Air) then
					badCell = tostring(o) .. "/" .. tostring(w) .. "/" .. m.Name
				end
				solidCells += if o > 0 then 1 else 0
			end
		end
	end
end
check(#SIM.voxels > 300 and badCell == nil, "blocos de terreno válidos (blocos / células sólidas)", badCell or (#SIM.voxels .. " / " .. solidCells))
for a, zone in ipairs(T.Zones) do
	local inside = math.abs(zone.Center.X) + zone.Radius < SeaConfig.Half and math.abs(zone.Center.Z) + zone.Radius < SeaConfig.Half
	local gap = math.huge
	for b, other in ipairs(T.Zones) do
		if a ~= b then
			gap = math.min(gap, ((zone.Center - other.Center) * FLAT).Magnitude - zone.Radius - other.Radius)
		end
	end
	check(inside and (gap > 150 or zone.Id == "Vila" or zone.Id == "PortoAurora"), zone.Name .. ": dentro do mar e longe das vizinhas", math.floor(gap))
end

--------------------------------------------------------------------------------
print("ILHAS")
local function inside(p, point, pad)
	if p.Shape == Enum.PartType.Ball then
		return (point - p.Position).Magnitude < p.Size.X / 2 + pad
	end
	local rel, s = p.CFrame:Inverse() * point, p.Size
	return math.abs(rel.X) < s.X / 2 + pad and math.abs(rel.Y) < s.Y / 2 + pad and math.abs(rel.Z) < s.Z / 2 + pad
end
local totalParts = 0
local function survey(root)
	local solid, loose, n = {}, 0, 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
			loose += d.Anchored and 0 or 1
			if d.CanCollide ~= false then
				table.insert(solid, d)
			end
			assert(d.Size.X == d.Size.X and d.Position.Y == d.Position.Y, "peça com NaN: " .. d.Name)
		end
	end
	totalParts += n
	return solid, loose, n
end
local function landNear(p) -- altura do chão mais alto naquele ponto
	local h = -1e3
	for _, isle in ipairs(SeaConfig.Isles) do
		local rel = p - isle.Center
		if (rel * FLAT).Magnitude < isle.Radius * 1.4 then
			h = math.max(h, T.height(isle, rel.X, rel.Z))
		end
	end
	return h
end
for _, isle in ipairs(SeaConfig.Isles) do
	local model, dock = sea[isle.Id], sea.Docks[isle.Id]
	local solid, loose, n = survey(model)
	local dockSolid = survey(dock)
	check(loose == 0 and n > 250 and n < (if isle.Id == "Folhas" then 7700 else 6200), isle.Name .. ": peças (todas presas)", n)
	local blocked = {}
	local function clear(p, list)
		for _, d in ipairs(list) do
			if inside(d, p, 0.8) then
				blocked[d.Name] = true
			end
		end
	end
	local high = 0
	for _, sp in ipairs(model.EnemySpawns:GetChildren()) do
		local rel = sp.Position - isle.Center
		high = math.max(high, math.abs(T.ground(isle, rel.X, rel.Z) + 0.5 - sp.Position.Y))
		check(GameConfig.getEnemy(sp:GetAttribute("EnemyId")).IslandId == isle.Id or sp.Name == "", sp.Name .. " é desta ilha")
		clear(sp.Position + V(0, 3, 0), solid)
	end
	check(high < 0.1 and next(blocked) == nil, isle.Name .. ": inimigos nascem no chão e sem nada em cima", next(blocked))
	clear(model.Spawn.Position + V(0, 4, 0), solid)
	-- caminho a pé do cais até a praça
	local out = dock:GetAttribute("Out")
	if not isle.Float then
		local a = math.atan2(out.Z, out.X)
		local shore = T.shore(isle, a)
		local last, step = nil, 0
		for d = shore - 34, shore - 122, -3 do
			local x, z = math.cos(a) * d, math.sin(a) * d
			local y = T.ground(isle, x, z)
			step = math.max(step, if last then math.abs(y - last) / 3 else 0)
			last = y
			clear(isle.Center + V(x, 0, z) + V(0, y + 3, 0), solid)
			clear(isle.Center + V(x, 0, z) + V(0, y + 3, 0), dockSolid)
		end
		check(step < 0.7 and next(blocked) == nil, isle.Name .. ": caminho livre do cais até a praça", next(blocked) or step)
	end
	-- barcos: vagas em água funda, separadas do cais e com saída livre
	local depth = -1e3
	for i = 1, 4 do
		local berth = dock:GetAttribute("Berth" .. i)
		for s = -1, 1 do
			for f = -12, 700, 12 do
				depth = math.max(depth, landNear(berth + out * f + V(-out.Z, 0, out.X) * s * 4.5))
			end
		end
		for _, d in ipairs(dockSolid) do
			if inside(d, berth, 0) then
				blocked.Vaga = true
			end
		end
	end
	if isle.Cliff then -- trilha até o mirante: nenhum trecho íngreme demais para subir andando
		local steep, last = 0, nil
		for _, q in ipairs({ { -44, -90 }, { -150, -84 }, { -285, -74 }, { -290, 60 }, { -272, 190 }, { -196, 300 }, { -96, 356 }, { -20, 300 }, { 0, isle.Cliff.Z + 44 } }) do
			local now = V(q[1], 0, q[2])
			if last then
				local k = math.floor((now - last).Magnitude / 4)
				for i = 1, k do
					local a, b = last:Lerp(now, (i - 1) / k), last:Lerp(now, i / k)
					steep = math.max(steep, math.abs(T.ground(isle, a.X, a.Z) - T.ground(isle, b.X, b.Z)) / 4)
				end
			end
			last = now
		end
		-- muralha: alta em volta da aldeia toda, aberta só no portão e nas duas passagens
		local W, high, open, inside = SeaConfig.Wall, 0, {}, false
		for a = 0, 359 do
			local dir, top = V(math.cos(math.rad(a)), 0, math.sin(math.rad(a))), 0
			for r = 120, 480, 2 do
				top = math.max(top, T.ground(isle, dir.X * r, W.Z + dir.Z * r) - WATER)
			end
			if top > 70 then
				high += 1
				inside = false
			elseif not inside then
				inside = true
				table.insert(open, a)
			end
		end
		check(#open == 3 and high > 325, isle.Name .. ": a muralha cerca a aldeia, com três passagens", string.format("%d de 360 graus fechados; aberta em %s", high, table.concat(open, ", ")))
		for _, way in ipairs({ { { 0, -610 }, { 0, -480 } }, { { 150, -76 }, { 264.5, 11 } }, { { -150, -84 }, { -285, -74 } } }) do
			local a, b, worst = V(way[1][1], 0, way[1][2]), V(way[2][1], 0, way[2][2]), 0
			for i = 0, 60 do
				local q = a:Lerp(b, i / 60)
				local p = a:Lerp(b, math.max(i - 1, 0) / 60)
				worst = math.max(worst, math.abs(T.ground(isle, q.X, q.Z) - T.ground(isle, p.X, p.Z)) / ((b - a).Magnitude / 60))
			end
			check(worst < 0.8, isle.Name .. ": passagem da muralha dá para andar", worst)
		end
		local buried = {} -- nada da aldeia pode ficar enterrado na pedra
		local skip = { Terrain = true, StoneFace = true, WallBanner = true, WallBannerRod = true, WallBannerCrest = true }
		for _, p in ipairs(workspace.Sea:FindFirstChild(isle.Id):GetDescendants()) do
			if p:IsA("BasePart") and p.CanCollide and not skip[p.Name] and p.Size.Y > 4 then
				local x, z = p.Position.X - isle.Center.X, p.Position.Z - isle.Center.Z
				if z < isle.Cliff.Z - 30 and T.ground(isle, x, z) - p.Position.Y > p.Size.Magnitude / 2 + 3 then
					buried[p.Parent.Name .. "/" .. p.Name] = (buried[p.Parent.Name .. "/" .. p.Name] or 0) + 1
				end
			end
		end
		local names = {}
		for name, n in pairs(buried) do
			table.insert(names, name .. "=" .. n)
		end
		check(#names == 0, isle.Name .. ": nada enterrado na muralha", table.concat(names, " "))
		check(steep < 1, isle.Name .. ": dá para subir a pé até o mirante", steep)
	end
	check(depth < WATER - 2.2 and not blocked.Vaga, isle.Name .. ": vagas e saída em água funda", depth - WATER)
end
for _, spot in ipairs(SeaConfig.CliffDocks) do
	local id = spot.Id
	local dock, all = sea.Docks[id], survey(workspace.Islands[id])
	local c, r = GameConfig.getIsland(id).Center, workspace.Islands[id].Ground.Size.Y / 2
	local out = dock:GetAttribute("Out")
	local side = V(-out.Z, 0, out.X)
	local points = {}
	for d = r - 11, r + 36, 3 do -- a pé: a ponte inteira (no gramado dá para contornar uma árvore)
		for s = -3, 3, 3 do
			table.insert(points, c + out * d + side * s + V(0, 3.4, 0))
		end
	end
	for t = 0, 1, 0.05 do -- a rampa
		table.insert(points, c + (out * (r + 36) + V(0, 3.4, 0)):Lerp(out * (r + 88) + V(0, WATER + 6.4, 0), t))
	end
	for i = 1, 4 do -- vagas e saída dos barcos
		for f = -12, 400, 8 do
			for s = -4.5, 4.5, 4.5 do
				table.insert(points, dock:GetAttribute("Berth" .. i) + out * f + side * s + V(0, 1, 0))
			end
		end
	end
	local hits = {}
	for _, d in ipairs(all) do
		if d.Name ~= "Ground" then
			for _, p in ipairs(points) do
				if (p - d.Position).Magnitude < d.Size.Magnitude / 2 + 1 and inside(d, p, 0.5) then
					hits[d.Name] = true
					break
				end
			end
		end
	end
	-- tem chão de madeira em cada passo, do gramado até a ponta do cais?
	local floors, holes, worst = {}, 0, 0
	for _, m in ipairs(sea.Docks:GetChildren()) do
		for _, d in ipairs(m:GetDescendants()) do
			if d.Name == "RampFloor" or d.Name == "PierBase" then
				table.insert(floors, d)
			end
		end
	end
	local before = 0
	for d = r - 7, r + 88 + 94, 1 do
		local best = nil
		for _, f in ipairs(floors) do
			local up = f.CFrame.UpVector
			local top = f.Position + up * f.Size.Y / 2
			local q = c + out * d
			local y = top.Y - ((q.X - top.X) * up.X + (q.Z - top.Z) * up.Z) / up.Y -- altura do piso ali
			local rel = f.CFrame:Inverse() * V(q.X, y, q.Z)
			if math.abs(rel.X) < f.Size.X / 2 and math.abs(rel.Z) < f.Size.Z / 2 + 0.3 then
				best = math.max(best or -1e3, y)
			end
		end
		holes += if best then 0 else 1
		worst = math.max(worst, math.abs((best or before) - before))
		before = best or before
	end
	check(holes == 0 and worst < 1.6, "cais em " .. id .. ": chão contínuo do gramado até a ponta", holes .. " buracos, maior degrau " .. string.format("%.2f", worst))
	check(next(hits) == nil and dock:FindFirstChild("Boatman") ~= nil, "cais em " .. id .. ": ponte, rampa e saída livres", next(hits))
end
survey(sea.Docks)
print("  peças no mar inteiro: " .. totalParts)
for _, e in ipairs(GameConfig.Enemies) do
	local skin = GameConfig.EnemySkins[e.Id]
	check((skin ~= nil or e.IslandId == "Mar" or e.Beast ~= nil or e.Id == "BossRaposa") and #e.Name > 0, e.Name .. " tem skin (bichos têm malha própria)")
end

--------------------------------------------------------------------------------
print("ILHA ATUAL")
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Jogador", 1)
local q = SIM.addPlayer("Visita", 2)
SIM.run(2)
local function root(who)
	return who.Character.HumanoidRootPart
end
local function go(who, pos)
	SIM.teleport(who, pos)
	SIM.run(1.3)
end
go(p, sea.Dunas.Spawn.Position + V(0, 4, 0))
check(p:GetAttribute("CurrentIsland") == "Dunas" and GameConfig.kiMultiplierAt("Dunas") == 1.25, "ilha nova: reconhece e dá o bônus de treino", p:GetAttribute("CurrentIsland"))
go(p, V(3100, WATER + 3, -3300))
check(p:GetAttribute("CurrentIsland") == "Mar" and GameConfig.kiMultiplierAt("Mar") == 1, "mar aberto: sem bônus")
local palace = GameConfig.getIsland("Palacio")
go(p, palace.Center + V(0, 4, 0))
check(p:GetAttribute("CurrentIsland") == "Mar", "ilha bloqueada não dá bônus para quem chega de barco", p:GetAttribute("CurrentIsland"))
local function enemyOf(id)
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == id and m:GetAttribute("Alive") then
			return m
		end
	end
	return nil
end
local function fight(model)
	SIM.teleport(p, model.HumanoidRootPart.Position + V(3, 0, 0))
	SIM.clearMessages(p)
	for _ = 1, 4 do
		RS.Remotes.AttackRequest.OnServerEvent:Fire(p, model)
		SIM.run(0.6)
	end
	return #SIM.messages(p, "DamageIndicator")
end
local locked
for _, e in ipairs(GameConfig.Enemies) do
	if e.IslandId == "Palacio" then
		locked = e.Id
	end
end
check(fight(enemyOf(locked)) == 0 and #SIM.messages(p, "Notify") > 0, "ilha bloqueada: não dá para bater nos inimigos e avisa")
check(fight(enemyOf("Pirata")) > 0, "ilha do mar: dá para lutar à vontade")

--------------------------------------------------------------------------------
do
	local wet, Waves = 0, require(RS.Modules.SeaWaves)
	for _, dock in ipairs(sea.Docks:GetChildren()) do
		for i = 1, 4 do
			local b = dock:GetAttribute("Berth" .. i)
			wet = math.max(wet, b and Waves.height(b.X, b.Z, 1.7e9) or 0)
		end
	end
	check(wet == 0, "cais e vagas ficam em água calma (as ondas têm teste próprio: sim_waves.luau)", wet)
end

-- inimigos dormem longe dos jogadores
do
	SIM.teleport(p, V(5000, 3, 5000))
	SIM.teleport(q, V(5000, 3, 5000))
	SIM.run(3)
	local function asleep()
		local n = 0
		for _, m in ipairs(workspace.Enemies:GetChildren()) do
			n += if m.HumanoidRootPart.Anchored then 1 else 0
		end
		return n
	end
	check(asleep() == #workspace.Enemies:GetChildren(), "sem ninguém por perto todos os inimigos dormem", asleep())
	SIM.teleport(p, V(0, 3, 0))
	SIM.run(2)
	local n, close = asleep(), 0
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		local d = (m.HumanoidRootPart.Position - root(p).Position).Magnitude
		if d < 225 then
			close += if m.HumanoidRootPart.Anchored then 100 else 1
		end
	end
	check(n < #workspace.Enemies:GetChildren() and close > 0 and close < 100, "jogador chegou: os de perto acordam", string.format("%d acordados de %d", #workspace.Enemies:GetChildren() - n, #workspace.Enemies:GetChildren()))
end

--------------------------------------------------------------------------------
print("BARCOS")
local dock = sea.Docks.Vila
local call = dock.Boatman:FindFirstChild("Veleiro")
local function boatOf(who)
	for _, b in ipairs(workspace.Boats:GetChildren()) do
		if b:GetAttribute("Owner") == who.UserId then
			return b
		end
	end
	return nil
end
SIM.teleport(p, dock.Boatman.Position + V(200, 0, 0))
call.Triggered:Fire(p)
check(boatOf(p) == nil, "longe do barqueiro não chama barco")
SIM.teleport(p, dock.Boatman.Position + V(2, 0, 0))
call.Triggered:Fire(p)
local boat = boatOf(p)
check(boat ~= nil and boat.Chassis.Anchored and math.abs(boat.Chassis.Position.Y - WATER - BoatConfig.get(boat).Float) < 0.01, "barco nasce na vaga, na linha d'água")
call.Triggered:Fire(p)
check(boatOf(p) == boat, "pedido repetido espera o tempo")
SIM.run(BoatConfig.Cooldown + 0.5)
call.Triggered:Fire(p)
check(#workspace.Boats:GetChildren() == 1 and boatOf(p) ~= boat, "novo pedido troca o barco (nunca dois)", #workspace.Boats:GetChildren())
boat = boatOf(p)
SIM.teleport(q, dock.Boatman.Position + V(-2, 0, 0))
call.Triggered:Fire(q)
check(boatOf(q) ~= nil and (boatOf(q).Chassis.Position - boat.Chassis.Position).Magnitude > BoatConfig.get(boat).Width * 2, "dois barcos usam vagas diferentes")
local function use(who, seat)
	SIM.teleport(who, seat.Position + V(0, 2, 0))
	seat.ProximityPrompt.Triggered:Fire(who)
end
use(q, boat.DriverSeat)
check(boat.DriverSeat.Occupant == nil, "ninguém pilota o barco dos outros")
use(q, boat.Seat2)
check(boat.Seat2.Occupant == q.Character.Humanoid, "amigo vai de carona")
-- cliente de quem pilota
SIM.localPlayer = p
local pg = SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "BoatClient" or s.Name == "SeaClient" then
		SIM.runScript(s)
	end
end
use(p, boat.DriverSeat)
SIM.frames(3)
local chassis = boat.Chassis
check(boat.DriverSeat.Occupant ~= nil and not chassis.Anchored and pg.BoatHUD.Enabled, "dono pilota: barco solto e painel aparece")
local function sail(frames, blocked)
	local low, high = math.huge, -math.huge
	for _ = 1, frames do
		SIM.frames(1)
		if not chassis.Anchored then
			local v = if blocked then V(0, chassis.Push.VectorVelocity.Y, 0) else chassis.Push.VectorVelocity
			chassis.AssemblyLinearVelocity = v
			boat:PivotTo(CFrame.new(chassis.Position + v / 60) * chassis.Steer.CFrame.Rotation)
		end
		low, high = math.min(low, chassis.Position.Y), math.max(high, chassis.Position.Y)
	end
	return low - WATER, high - WATER
end
local start = chassis.Position
boat.DriverSeat.ThrottleFloat = 1
local low, high = sail(300)
local speed = (chassis.AssemblyLinearVelocity * FLAT).Magnitude
check(math.abs(speed - BoatConfig.get(boat).MaxSpeed) < 3, "acelera até a velocidade máxima", speed)
check(low > 0.3 and high < 1.9, "flutua balançando na linha d'água", string.format("%.2f a %.2f", low, high))
check((chassis.Position - start):Dot(dock:GetAttribute("Out")) > 250, "sai do cais para o mar aberto")
local before = chassis.CFrame.LookVector
boat.DriverSeat.SteerFloat = 1
sail(60)
boat.DriverSeat.SteerFloat = 0
local after = chassis.CFrame.LookVector
check(before.X * after.Z - before.Z * after.X > 0.5, "D vira para a direita", math.deg(math.acos(math.clamp(before:Dot(after), -1, 1))))
sail(60, true)
boat.DriverSeat.ThrottleFloat = -1
sail(240)
check(chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector) < -20, "depois de encalhar, a ré solta o barco")
boat.DriverSeat.ThrottleFloat = 1
boat:PivotTo(CFrame.new(SeaConfig.Half - 200, WATER + 1, -500) * CFrame.Angles(0, -math.pi / 2, 0))
require(game:GetService("ReplicatedStorage").Modules.HudWindows).toggle("Mapa")
check(pg.SeaHUD.SeaMap.Visible and #pg.SeaHUD.SeaMap:GetChildren() > 30, "mapa abre com todas as ilhas")
SIM.stand(p.Character.Humanoid)
SIM.frames(2)
check(chassis.Anchored and not pg.BoatHUD.Enabled, "ao levantar, o barco para e fica preso")
use(p, boat.DriverSeat)
SIM.frames(3)
sail(400)
check(chassis.Position.X < SeaConfig.Half + 5, "não passa da borda do mar", chassis.Position.X)
SIM.stand(p.Character.Humanoid)
use(p, boat.DriverSeat)
chassis.AssemblyLinearVelocity = V(900, 0, 0)
for _ = 1, 100 do
	SIM.run(1 / 60, 1 / 60)
	if not chassis.Anchored then
		chassis.AssemblyLinearVelocity = V(900, 0, 0)
	end
end
check(chassis.Anchored, "velocidade impossível: o servidor segura o barco")
SIM.stand(p.Character.Humanoid)
SIM.stand(q.Character.Humanoid)
SIM.run(BoatConfig.EmptyTime + 2, 0.5)
check(boatOf(p) == nil, "barco abandonado some")
-- navio pirata: chamado no mesmo barqueiro
do
	local ship = dock.Boatman:FindFirstChild("Navio")
	SIM.teleport(p, dock.Boatman.Position + V(2, 0, 0))
	ship.Triggered:Fire(p)
	SIM.teleport(q, dock.Boatman.Position + V(-2, 0, 0))
	ship.Triggered:Fire(q)
	local a, b = boatOf(p), boatOf(q)
	check(a and b and a:GetAttribute("VehicleId") == "Navio" and (a.Chassis.Position - b.Chassis.Position).Magnitude > 30, "navio pirata: dois cabem no cais", a and b and (a.Chassis.Position - b.Chassis.Position).Magnitude)
	local hits = 0
	for _, part in ipairs(a:GetChildren()) do
		if part:IsA("BasePart") and part.CanCollide then
			for _, o in ipairs(dock:GetDescendants()) do
				if o:IsA("BasePart") and o.CanCollide then
					local d, s = part.Position - o.Position, (part.Size + o.Size) / 2
					local r = math.max(part.Size.X, part.Size.Z) / 2
					if (part.Position * FLAT - o.Position * FLAT).Magnitude < 3 and math.abs(d.Y) < s.Y and r > 0 then
						hits += 1
					end
				end
			end
		end
	end
	check(hits == 0, "navio na vaga não encosta no píer", hits)
	local nest = a.Seat8
	SIM.teleport(p, a.Chassis.Position + V(0, 6, 0))
	nest:FindFirstChildWhichIsA("ProximityPrompt", true).Triggered:Fire(p)
	check(nest.Occupant == p.Character.Humanoid and nest.Position.Y - WATER > 30, "dá para subir na gávea", nest.Position.Y - WATER)
	SIM.stand(p.Character.Humanoid)
	SIM.run(BoatConfig.EmptyTime + 2, 0.5)
end
-- baleia com sela
do
	local MountConfig, SeaWaves = require(RS.Modules.MountConfig), require(RS.Modules.SeaWaves)
	for _, m in ipairs(MountConfig.Mounts) do
		check(m.Kind ~= "Mar" or BoatConfig.find(m.Id) and BoatConfig.find(m.Id).Creature == m.Species, m.Name .. ": tem ficha de montaria")
	end
	for _, s in ipairs(GAME.client) do
		if s.Name == "MountClient" then
			SIM.runScript(s)
		end
	end
	local open = V(300, WATER + 1, 1000)
	SIM.run(BoatConfig.Cooldown + 1)
	SIM.teleport(p, open)
	RS.Remotes.BoatRequest.OnServerEvent:Fire(p, "Summon", "Inexistente")
	SIM.run(0.2)
	check(boatOf(p) == nil, "montaria inventada é ignorada")
	RS.Remotes.BoatRequest.OnServerEvent:Fire(p, "Summon", "MontariaBaleia")
	SIM.run(0.2)
	boat = boatOf(p)
	check(boat and boat:GetAttribute("Creature") == "Baleia" and boat.DriverSeat.Occupant == p.Character.Humanoid, "nadando: a baleia chega e o jogador já está na sela")
	chassis = boat.Chassis
	local loose = 0
	for _, d in ipairs(boat:GetDescendants()) do
		loose += if d:IsA("BasePart") and (d.Transparency or 0) < 1 then 1 else 0
	end
	check(loose == 0, "nenhuma peça do casco aparece", loose)
	workspace.CurrentCamera.CFrame = CFrame.new(chassis.Position + V(0, 30, 80))
	boat.DriverSeat.ThrottleFloat = 1
	sail(200)
	local body = workspace.Mounts:FindFirstChild("Baleia")
	check(body and body:FindFirstChild("Sela") and body:FindFirstChild("S13"), "a baleia inteira é desenhada, com a sela")
	local gap, wave = 0, 0
	local tail = {}
	local function seatGap() -- a sela tem de ficar sempre embaixo do banco
		local sela = body.Sela
		local at = chassis.CFrame:PointToObjectSpace(sela.Position)
		seatGap0 = seatGap0 or at
		gap = math.max(gap, (at - seatGap0).Magnitude)
		table.insert(tail, chassis.CFrame:PointToObjectSpace(body.S13.Position).Y)
	end
	for _ = 1, 120 do
		sail(1)
		seatGap()
	end
	table.sort(tail)
	check(gap < 0.6, "a sela não sai de baixo de quem monta", gap)
	check(tail[#tail] - tail[1] > 1.5, "a cauda bate para cima e para baixo", tail[#tail] - tail[1])
	check(math.abs((chassis.AssemblyLinearVelocity * FLAT).Magnitude - BoatConfig.get(boat).MaxSpeed) < 4, "nada na velocidade da ficha")
	local act = SIM.actions.MountLeap
	check(act and act[2] == BoatConfig.LeapKey, "montado: E (ou o botão do celular) salta")
	act[1]("MountLeap", Enum.UserInputState.Begin)
	local _, top = sail(140)
	check(top > 18 and top < 34, "salta para fora da água", top)
	act[1]("MountLeap", Enum.UserInputState.Begin)
	local _, again = sail(60)
	check(again < 6, "não salta de novo antes da recarga", again)
	check(not chassis.Anchored, "o servidor aceita o salto")
	SIM.stand(p.Character.Humanoid)
	SIM.frames(3)
	check(SIM.actions.MountLeap == nil and chassis.Anchored, "ao descer, o botão some e a baleia espera parada")
	RS.Remotes.BoatRequest.OnServerEvent:Fire(p, "Store")
	SIM.run(BoatConfig.Cooldown + 1)
	RS.Remotes.BoatRequest.OnServerEvent:Fire(p, "Store")
	SIM.frames(5)
	check(boatOf(p) == nil and workspace.Mounts:FindFirstChild("Baleia") == nil, "guardar some com o corpo também")
end
-- elevador de luz
local pads = {}
for _, d in ipairs(sea.Jardins:GetDescendants()) do
	if d:GetAttribute("LiftTo") then
		table.insert(pads, d)
	end
end
table.sort(pads, function(a, b)
	return a.Position.Y < b.Position.Y
end)
pads[1].Touched:Fire(root(p))
local jardins = SeaConfig.get("Jardins")
local rel = root(p).Position - jardins.Center
check(#pads == 2 and math.abs(root(p).Position.Y - T.ground(jardins, rel.X, rel.Z)) < 7, "elevador leva até a ilha do céu", root(p).Position.Y)
check((root(p).Position - pads[2].Position).Magnitude > 12, "chega fora do outro elevador (não volta sozinho)")
SIM.run(2.5)
pads[2].Touched:Fire(root(p))
check(root(p).Position.Y < WATER + 25, "e traz de volta", root(p).Position.Y)

--------------------------------------------------------------------------------
print("MENU ADM")
game.CreatorId = 77
local boss = SIM.addPlayer("Dono", 77)
SIM.run(2)
check(boss:GetAttribute("IsAdmin") == true and p:GetAttribute("IsAdmin") == nil, "só o dono do jogo vira administrador")
local remote = RS.Remotes.AdminRequest
local function ask(who, ...)
	SIM.run(0.2)
	return remote.OnServerInvoke(who, ...)
end
p:SetAttribute("IsAdmin", true) -- trapaceiro mexendo no próprio atributo
local ki = DM.get(p).Ki
check(not ask(p, "Ki", 1, 1000).ok and DM.get(p).Ki == ki, "jogador comum é recusado mesmo forçando o botão")
p:SetAttribute("IsAdmin", nil)
local refused = 0
local tricks = { { "Ki", 1, 0 / 0 }, { "Ki", 1, math.huge }, { "Ki", 1, -5 }, { "Ki", 1, "9" }, { "Ki", 999, 5 }, { "Ki", 0 / 0, 5 }, { "Ki" }, { "Nada", 1 }, { 5, 1 }, { "Rebirths", 1, 1e9 },
	{ "Power", 1, "Inexistente" }, { "Travel", 1, {} }, { "Speed", 1, 5000 }, { "Announce", 77, string.rep("a", 300) }, { "Kick", 77 } }
for _, t in ipairs(tricks) do
	refused += ask(boss, t[1], t[2], t[3]).ok and 0 or 1
end
check(refused == #tricks and #SIM.errors == 0, "pedidos inválidos são recusados sem erro", refused .. "/" .. #tricks)
SIM.run(0.2)
check(remote.OnServerInvoke(boss, "Heal", 77).ok and not remote.OnServerInvoke(boss, "Heal", 77).ok, "limite de pedidos seguidos")
ask(boss, "Ki", 1, 5000)
check(DM.get(p).Ki == ki + 5000, "dar Ki", DM.get(p).Ki)
local yen = DM.get(p).Yen
ask(boss, "Yen", 1, 700)
check(DM.get(p).Yen == yen + 700, "dar Ienes")
ask(boss, "Rebirths", 1, 7)
check(DM.get(p).Rebirths == 7 and p:GetAttribute("Rebirths") == 7, "definir Rebirths")
ask(boss, "Power", 1, "RelampagoRoxo")
check(DM.get(p).EquippedPower == "RelampagoRoxo", "dar e equipar poder")
check(ask(boss, "AllPowers", 1).ok, "dar todos os poderes")
ask(boss, "AllIslands", 1)
check(DM.hasIsland(p, "Palacio"), "liberar ilhas")
p.Character.Humanoid.Health = 10
ask(boss, "Heal", 1)
check(p.Character.Humanoid.Health == p.Character.Humanoid.MaxHealth, "curar")
ask(boss, "Speed", 1, 80)
ask(boss, "Jump", 1, 120)
check(p.Character.Humanoid.WalkSpeed == 80 and p.Character.Humanoid.JumpPower == 120, "velocidade e pulo")
local wrong
for _, zone in ipairs(T.Zones) do
	local res = ask(boss, "Travel", 1, zone.Id)
	local here = T.zoneAt(root(p).Position)
	wrong = if res.ok and here and here.Id == zone.Id then wrong else zone.Id .. ": " .. res.message
end
check(wrong == nil, "viajar para as " .. #T.Zones .. " ilhas e mapas", wrong)
ask(boss, "Bring", 1)
check((root(p).Position - root(boss).Position).Magnitude < 6, "trazer jogador")
ask(boss, "Travel", 1, "Forte")
ask(boss, "GoTo", 1)
check((root(p).Position - root(boss).Position).Magnitude < 6, "ir até jogador")
SIM.clearMessages(p)
ask(boss, "Announce", 77, "festa palavrao")
local said = SIM.messages(p, "Notify")[1]
check(said ~= nil and string.find(said[1], "festa ####", 1, true) ~= nil, "aviso passa pelo filtro de texto", said and said[1])
ask(boss, "ClearEnemies", 77)
SIM.run(0.2)
local alive = 0
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	alive += m:GetAttribute("Alive") and m:GetAttribute("Risen") ~= 0 and 1 or 0 -- Kraken dormindo no fundo não conta
end
check(alive == 0, "derrotar todos os inimigos", alive)
SIM.run(20)
check(enemyOf("Pirata") ~= nil, "e eles renascem")
p:SetAttribute("Awakened", false)
ask(boss, "FillEnergy", 1)
check(p:GetAttribute("Energy") == require(RS.Modules.GameConfig).Awakening.MaxEnergy, "encher o Despertar", p:GetAttribute("Energy"))
check(ask(boss, "Breath", 1).ok, "encher o fôlego")
check(ask(boss, "Freeze", 1, true).ok and root(p).Anchored and not ask(boss, "Freeze", 77, true).ok and not ask(boss, "Freeze", 1, "x").ok, "prender um jogador comum (nunca um administrador)")
check(ask(boss, "Freeze", 1, false).ok and not root(p).Anchored, "e soltar")
check(not ask(p, "Freeze", 77, true).ok and not ask(p, "FillEnergy", 1).ok, "jogador comum não prende nem enche nada")
ask(boss, "Kick", 2)
check(SIM.kicked[q] ~= nil and SIM.kicked[boss] == nil, "expulsar jogador comum")
-- o painel de verdade
local ui = SIM.setupClient(boss, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "AdminClient" then
		SIM.runScript(s)
	end
end
SIM.frames(5)
local panel = ui.AdminHUD.AdminPanel
require(game:GetService("ReplicatedStorage").Modules.HudWindows).toggle("ADM")
check(panel.Visible and panel.Jogador.Visible and not panel.Viajar.Visible, "painel abre na primeira aba")
local mine = DM.get(boss).Ki
panel.Jogador.Amount.Text = "2,5M"
SIM.run(0.2)
panel.Jogador.Ki.Activated:Fire()
check(DM.get(boss).Ki == mine + 2.5e6, "botão Dar Ki entende 2,5M", panel.Status.Text)
panel.TabViajar.Activated:Fire()
SIM.run(0.2)
panel.Viajar.Pico.Activated:Fire()
check(panel.Viajar.Visible and T.zoneAt(root(boss).Position).Id == "Pico", "botão de viagem", panel.Status.Text)
panel.Next.Activated:Fire()
check(panel.Target.Text ~= "Dono (você)", "escolher outro jogador", panel.Target.Text)
panel.Ajustes.Fly.Activated:Fire()
SIM.frames(3)
check(root(boss):FindFirstChildOfClass("LinearVelocity") ~= nil, "voo liga")
panel.Ajustes.Fly.Activated:Fire()
check(root(boss):FindFirstChildOfClass("LinearVelocity") == nil, "voo desliga e limpa")
-- o defeito do fundo preto: ordem de desenho, transparência, fechar de verdade e não duplicar
local Windows = require(RS.Modules.HudWindows)
check(ui.AdminHUD.ZIndexBehavior == Enum.ZIndexBehavior.Sibling, "os botões ficam na frente do fundo")
check(panel.BackgroundTransparency >= 0.2, "dá para ver o jogo através do painel", panel.BackgroundTransparency)
SIM.frames(40) -- as ondinhas dos cliques de antes já sumiram
local pieces = #ui.AdminHUD:GetDescendants()
local good = 0
for _ = 1, 12 do
	Windows.toggle("ADM") SIM.frames(20)
	local shut = not panel.Visible
	Windows.toggle("ADM") SIM.frames(20)
	good += if shut and panel.Visible then 1 else 0
end
check(good == 12 and #ui.AdminHUD:GetDescendants() == pieces, "abre e fecha 12 vezes sem duplicar nada", good .. " " .. pieces .. "/" .. #ui.AdminHUD:GetDescendants())
panel.Close.Activated:Fire() SIM.frames(20)
local left = 0
for _, x in ipairs(ui.AdminHUD:GetChildren()) do left += if x:IsA("GuiObject") and x.Visible then 1 else 0 end
check(left == 0, "fechado, não sobra nada na tela tapando os cliques", left)
local huge = nil
for _, x in ipairs(ui.AdminHUD:GetDescendants()) do
	if x:IsA("GuiObject") and x.Size and x.Parent == ui.AdminHUD and (x.Size.X.Scale >= 1 or x.Size.Y.Scale >= 1) then huge = x.Name end
end
check(huge == nil, "nenhuma peça do ADM ocupa a tela inteira", huge)
local Fui = require(RS.Modules.FantasyUi)
local camera, before = workspace.CurrentCamera, workspace.CurrentCamera.ViewportSize
local out = {}
for _, v in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 3440, 1440 }, { 1024, 768 }, { 844, 390 }, { 667, 375 } }) do
	camera.ViewportSize = Vector2.new(v[1], v[2])
	local k = Fui.fit(700, 440)
	if 700 * k > v[1] or (440 + 50) * k > v[2] then table.insert(out, v[1] .. "x" .. v[2]) end
end
camera.ViewportSize = before
check(#out == 0, "o painel cabe em computador, ultrawide, tablet e celular", table.concat(out, " "))
for name, list in pairs({ Poderes = require(RS.Modules.GameConfig).Powers, Viajar = T.Zones }) do
	local spots, clash = {}, nil
	for _, x in ipairs(panel[name]:GetChildren()) do
		if x:IsA("TextButton") then
			local key = x.Position.X.Offset .. ":" .. x.Position.Y.Offset
			clash = if spots[key] then x.Name else clash
			spots[key] = true
		end
	end
	check(clash == nil and #list > 0, "botões de " .. name .. " não ficam um em cima do outro", clash)
end
SIM.localPlayer = p
SIM.removePlayer(p)
SIM.run(1)
check(#SIM.errors == 0, "sem erros de script", SIM.errors[1])
print(string.format("RESULTADO MAR: %d OK, %d FALHAS", ok, bad))
