-- Testes do mapa: peças obrigatórias, nada sólido no caminho dos jogadores/inimigos, limite de peças e o SceneryLod.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_map.luau
local RS = game:GetService("ReplicatedStorage")
local GameConfig = require(RS.Modules.GameConfig)
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. ((not cond and info) and (" -> " .. tostring(info)) or ""))
end
for _, s in ipairs(GAME.server) do
	SIM.runScript(s)
end
SIM.run(2)
local islands = workspace.Islands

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
		for _, pt in ipairs(points) do
			for _, d in ipairs(solid) do
				if inside(d, pt, 0.8) then
					names[d.Name] = true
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
	local r = island.Ground.Size.Y / 2
	local path = {}
	for x = -r * 0.8, (index == 4 and r * 0.45 or r * 0.74), 3 do
		for _, z in ipairs({ -4, 0, 4 }) do
			for _, y in ipairs({ 3, 5.5 }) do
				table.insert(path, Vector3.new(c.X + x, y, z))
			end
		end
	end
	local b = blockers(path)
	check(#b == 0, cfg.Id .. ": caminho livre da chegada até o portal", table.concat(b, ","))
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
check(total < 16500, "limite de peças do mapa", total)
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
	return #islands[id].Decoration:GetDescendants()
end
local vila, palacio = count("Vila"), count("Palacio")
workspace.CurrentCamera.CFrame = CFrame.new(0, 20, 0)
for _, s in ipairs(GAME.client) do
	if s.Name == "SceneryLod" then
		SIM.runScript(s)
	end
end
SIM.frames(120)
print("  peças na tela de quem está na Vila: " .. shown())
check(count("Vila") == vila, "LOD: a ilha onde o jogador está fica inteira", count("Vila") .. "/" .. vila)
check(count("Palacio") < palacio * 0.6 and islands.Palacio.Decoration:FindFirstChild("Castle") ~= nil, "LOD: longe só fica o que é grande", count("Palacio") .. "/" .. palacio)
workspace.CurrentCamera.CFrame = CFrame.new(2100, 20, 0)
SIM.frames(180)
check(count("Palacio") == palacio and count("Vila") < vila, "LOD: ao chegar perto tudo volta", count("Palacio") .. "/" .. palacio)
check(#SIM.errors == 0, "sem erros de script", SIM.errors[1])
print(string.format("RESULTADO MAPA: %d OK, %d FALHAS", ok, bad))
