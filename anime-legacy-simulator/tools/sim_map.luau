-- Testes do mapa: peças obrigatórias, nada sólido no caminho dos jogadores/inimigos, limite de peças e o SceneryLod.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_map.luau
local RS = game:GetService("ReplicatedStorage")
local GameConfig = require(RS.Modules.GameConfig)
local ok, bad = 0, 0
local started = os.clock()
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. ((not cond and info) and (" -> " .. tostring(info)) or ""))
end
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then -- o mar tem os seus testes: sim_sea.luau e sim_waves.luau
		SIM.runScript(s)
	end
end
SIM.run(2)
local islands = workspace.Islands
print(string.format("  montagem do mapa: %.1f s", os.clock() - started))

-- o ponto está dentro da peça (com folga)? considera a rotação; esfera pela distância, cilindro como caixa
local function inside(p, point, pad)
	if p.Shape == Enum.PartType.Ball then
		return (point - p.Position).Magnitude < p.Size.X / 2 + pad
	end
	local rel = p.CFrame:Inverse() * point
	local s = p.Size
	return math.abs(rel.X) < s.X / 2 + pad and math.abs(rel.Y) < s.Y / 2 + pad and math.abs(rel.Z) < s.Z / 2 + pad
end
local total = 0
for index, cfg in ipairs(GameConfig.Islands) do
	local island = islands:FindFirstChild(cfg.Id)
	local solid = {}
	for _, d in ipairs(island:GetDescendants()) do
		if d:IsA("BasePart") then
			total += 1
			if d.CanCollide ~= false then
				table.insert(solid, d)
			end
		end
	end
	local function blockers(points)
		local names = {}
		local lo, hi = points[1], points[1]
		for _, pt in ipairs(points) do
			lo = Vector3.new(math.min(lo.X, pt.X), math.min(lo.Y, pt.Y), math.min(lo.Z, pt.Z))
			hi = Vector3.new(math.max(hi.X, pt.X), 0, math.max(hi.Z, pt.Z))
		end
		for _, d in ipairs(solid) do
			local c, reach = d.Position, d.Size.Magnitude / 2 + 1
			if c.X + reach > lo.X and c.X - reach < hi.X and c.Z + reach > lo.Z and c.Z - reach < hi.Z and c.Y + reach > lo.Y then
				for _, pt in ipairs(points) do
					if math.abs(pt.X - c.X) < reach and math.abs(pt.Z - c.Z) < reach and inside(d, pt, 0.8) then
						names[d.Name] = true
						break
					end
				end
			end
		end
		local l = {}
		for n in pairs(names) do
			table.insert(l, n)
		end
		return l
	end
	local c = island.Ground.Position
	local gate = island:FindFirstChild("Portal")
	local path = {}
	for x = island.Spawn.Position.X - c.X - 14, (if cfg.Id == "Vila" then 200 elseif gate then gate.Position.X - c.X - 9 else 68), 3 do
		-- na Vila o caminho dá a volta na fonte do centro da praça, dos dois lados
		for _, z in ipairs(if cfg.Id == "Vila" and math.abs(x) < 14 then { -13, -11, 11, 13 } else { -4, 0, 4 }) do
			for _, y in ipairs({ 3, 5.5 }) do
				table.insert(path, Vector3.new(c.X + x, y, z))
			end
		end
	end
	local b = blockers(path)
	check(#b == 0, cfg.Id .. ": caminho livre pela rua principal", table.concat(b, ","))
	local home = {}
	for _, sp in ipairs(island.EnemySpawns:GetChildren()) do
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			table.insert(home, sp.Position + Vector3.new(math.cos(a) * 5, 3, math.sin(a) * 5))
		end
	end
	b = blockers(home)
	check(#b == 0, cfg.Id .. ": inimigos nascem em lugar livre", table.concat(b, ","))
	check(island.Spawn.Transparency == 1 and island.Spawn.CanCollide ~= false, cfg.Id .. ": Spawn invisível e sólido")
	check((GameConfig.Islands[index + 1] == nil) == (island:FindFirstChild("Portal") == nil), cfg.Id .. ": Portal só quando há próxima ilha")
end
check(total < 42000, "limite de peças do mapa", total)
print("  peças do mapa: " .. total)
local function shown()
	local n = 0
	for _, d in ipairs(islands:GetDescendants()) do
		n += d:IsA("BasePart") and 1 or 0
	end
	return n
end

-- SceneryLod: enfeites pequenos somem nas ilhas longe e voltam ao chegar
local p = SIM.addPlayer("Jogador", 1)
SIM.run(1)
SIM.setupClient(p, 1600, 900)
local function count(id)
	local deco = islands[id]:FindFirstChild("Decoration")
	return if deco then #deco:GetDescendants() else 0
end
local vila, palacio = count("Vila"), count("Palacio")
workspace.CurrentCamera.CFrame = CFrame.new(0, 20, 0)
for _, s in ipairs(GAME.client) do
	if s.Name == "SceneryLod" or s.Name == "SceneryLife" then
		SIM.runScript(s)
	end
end
local far = islands.Palacio.Decoration
local wheel = islands.Vila.Decoration.WaterWheel.WheelPaddle
local dragonStart = far.SkyDragon.DragonHead.Position
SIM.frames(300)
check(far.SkyDragon.DragonHead.Position == dragonStart, "vida: ilha longe fica parada")
print("  peças na tela de quem está na Vila: " .. shown())
local deco = islands.Vila.Decoration
local function near(cx, cz, reach, name)
	local n = 0
	for _, d in ipairs(deco:GetChildren()) do
		if d.Name == name and d:IsA("BasePart") and (d.Position - Vector3.new(cx, d.Position.Y, cz)).Magnitude < reach then
			n += 1
		end
	end
	return n
end
check(near(0, 0, 150, "TallGrass") > 20 and near(0, 350, 55, "TallGrass") == 0, "LOD: capim só em volta da câmera", near(0, 0, 150, "TallGrass") .. " / " .. near(0, 350, 55, "TallGrass"))
check(count("Vila") < vila * 0.95 and deco:FindFirstChild("House") ~= nil, "LOD: na ilha grande, o que está longe fica simples", count("Vila") .. "/" .. vila)
check(shown() < 12000, "LOD: peças na tela de quem está na Vila", shown())
check(islands.Palacio:FindFirstChild("Decoration") == nil, "LOD: ilha do outro lado do mar sai inteira")
workspace.CurrentCamera.CFrame = CFrame.new(GameConfig.getIsland("Palacio").Center + Vector3.new(-1000, 60, 0))
SIM.frames(240)
check(count("Palacio") < palacio * 0.7 and islands.Palacio.Decoration:FindFirstChild("Castle") ~= nil, "LOD: longe só fica o que é grande", count("Palacio") .. "/" .. palacio)
workspace.CurrentCamera.CFrame = CFrame.new(GameConfig.getIsland("Palacio").Center + Vector3.new(0, 20, 0))
SIM.frames(180)
local back = count("Palacio")
workspace.CurrentCamera.CFrame = CFrame.new(GameConfig.getIsland("Palacio").Center + Vector3.new(200, 20, 0))
SIM.frames(120)
workspace.CurrentCamera.CFrame = CFrame.new(GameConfig.getIsland("Palacio").Center + Vector3.new(0, 20, 0))
SIM.frames(120)
check(back > palacio * 0.55 and math.abs(back - count("Palacio")) < back * 0.03 and islands.Vila:FindFirstChild("Decoration") == nil, "LOD: ao chegar perto os detalhes voltam, sem perder peças", back .. "/" .. count("Palacio") .. "/" .. palacio)
-- SceneryLife: cenário que se mexe e clima da ilha
local dragon = far.SkyDragon
local head = dragon.DragonHead
local before, neck = head.CFrame, (head.Position - dragon.DragonBody.Position).Magnitude
local still = wheel.Position
SIM.frames(12)
check((head.Position - before.Position).Magnitude < 8, "vida: o dragão anda sem pulos", (head.Position - before.Position).Magnitude)
SIM.frames(240)
check((head.Position - before.Position).Magnitude > 20, "vida: o dragão voa", (head.Position - before.Position).Magnitude)
check(math.abs((head.Position - dragon.DragonBody.Position).Magnitude - neck) < 2.5, "vida: o corpo do dragão continua inteiro")
check(wheel.Position == still or (wheel.Position - still).Magnitude < 0.01, "vida: longe da câmera nada se mexe")
check(math.abs(game:GetService("Lighting").ClockTime - 17.4) < 0.05, "clima: pôr do sol no Palácio", game:GetService("Lighting").ClockTime)
local low, nearest = math.huge, math.huge
local Scenery = require(RS.Modules.Scenery)
for i = 0, 400 do
	local p = Scenery.Paths.Dragon.Point(i / 400)
	low = math.min(low, p.Y)
	if p.Y < 62 then
		nearest = math.min(nearest, math.sqrt(p.X * p.X + p.Z * p.Z))
	end
end
check(low > 33 and nearest > 40, "vida: o dragão passa acima da arena e fora do castelo", low .. " / " .. nearest)
workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(0, 20, 0), still) -- fora da tela o cenário espera parado
SIM.frames(200)
check((wheel.Position - still).Magnitude > 1, "vida: a roda d'água gira")
check(math.abs(game:GetService("Lighting").ClockTime - 16.2) < 0.05, "clima: tarde dourada na Vila", game:GetService("Lighting").ClockTime)
check(#SIM.errors == 0, "sem erros de script", SIM.errors[1])
print(string.format("RESULTADO MAPA: %d OK, %d FALHAS", ok, bad))
