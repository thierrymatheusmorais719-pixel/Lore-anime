-- Testes do gramado: a ilha inteira é plantada de uma vez, nada nasce nem some andando, e volta ao trocar de ilha.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_grama.luau
local RS = game:GetService("ReplicatedStorage")
local V = Vector3.new
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then ok += 1 else bad += 1 end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
local SeaConfig, T, Grama = require(RS.Modules.SeaConfig), require(RS.Modules.SeaTerrain), require(RS.Modules.Grama)
Grama.load = function() return true end -- as malhas do simulador são de reserva
local ground = Instance.new("Part")
local isle = SeaConfig.get("Bosque")
local arrived = true
workspace.Raycast = function(_, from) -- mesma conta do relevo do jogo
	local x, z = from.X - isle.Center.X, from.Z - isle.Center.Z
	if not arrived and x > 0 or math.abs(x) > 900 or math.abs(z) > 900 then return nil end
	local h = T.ground(isle, x, z)
	local dx, dz = T.ground(isle, x + 2, z) - T.ground(isle, x - 2, z), T.ground(isle, x, z + 2) - T.ground(isle, x, z - 2)
	local mat = T.material(isle, x, z, h, math.max(math.abs(dx), math.abs(dz)) / 4)
	return { Position = V(from.X, h, from.Z), Normal = V(-dx / 4, 1, -dz / 4).Unit, Material = mat, Instance = { IsA = function(_, c) return c == "Terrain" end } }
end
local p = SIM.addPlayer("Jogador", 1)
SIM.run(1)
SIM.setupClient(p, 1600, 900)
local camera = workspace.CurrentCamera
local reach = 0
for _, f in ipairs(Grama.Fields) do if f.id == "Bosque" then reach = f.radius end end
local function at(x, z) camera.CFrame = CFrame.new(isle.Center.X + x, 40, isle.Center.Z + z) end
at(0, 100)
arrived = false
for _, s in ipairs(GAME.client) do if s.Name == "GrassClient" then SIM.runScript(s) end end
local function count()
	local n, far = 0, 0
	local lawn = workspace:FindFirstChild("Gramado")
	for _, d in ipairs(lawn and lawn:GetDescendants() or {}) do
		if d:IsA("BasePart") then
			n += 1
			far = math.max(far, ((d.Position - isle.Center) * V(1, 0, 1)).Magnitude)
		end
	end
	return n, far
end
SIM.frames(400, 1 / 60)
local half = count()
arrived = true
SIM.frames(500, 1 / 30)
local total, far = count()
check(half > 200 and total > half * 1.4, "o chão que chega atrasado também é plantado", half .. " -> " .. total)
check(total > 1500 and total < 9000 and far > isle.Radius * 0.6, "a ilha inteira tem grama de uma vez", string.format("%d moitas, até %.0f studs do centro (ilha %d, campo %.0f)", total, far, isle.Radius, reach))
local function spread()
	local seen, n = {}, 0
	for _, p in ipairs(workspace.Gramado.Relva:GetChildren()) do seen[p] = true n += 1 end
	return seen, n
end
local before = spread()
for i = 1, 40 do
	at(-160 + i * 8, 100)
	SIM.frames(4, 1 / 60)
end
local after, kept = spread()
local eye, born, gone = camera.CFrame.Position, 0, 0
for p in pairs(after) do -- moita nova só pode ser lâmina fina, dentro do alcance de perto
	if not before[p] and ((p.Position - eye) * V(1, 0, 1)).Magnitude > 75 then born += 1 end
end
for p in pairs(before) do if not after[p] then gone += 1 end end
check(born == 0 and gone < 260, "andando nada nasce ao longe e a relva não some", born .. " nascidas ao longe, " .. gone .. " lâminas finas guardadas")
check(math.abs(kept - total) < 260, "o resto do gramado continua no lugar", total .. " -> " .. kept)
at(3000, 3000)
SIM.frames(60, 1 / 30)
check(count() == 0, "longe da ilha o gramado sai da memória")
at(0, 100)
SIM.frames(500, 1 / 30)
check(count() > 1500, "e volta inteiro na volta", count())
print(string.format("RESULTADO GRAMA: %d OK, %d FALHAS", ok, bad))
