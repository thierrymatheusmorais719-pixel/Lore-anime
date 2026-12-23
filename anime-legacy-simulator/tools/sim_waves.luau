-- Testes das ondas: tamanho, malha do mar (OceanClient REAL), barco andando e parado sobre as ondas, nado e plano B.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_waves.luau
-- Os motores do Roblox são trocados por uma conta simples (velocidade e giro ideais).
local RS = game:GetService("ReplicatedStorage")
local SeaConfig = require(RS.Modules.SeaConfig)
local BoatConfig = require(RS.Modules.BoatConfig)
local Waves = require(RS.Modules.SeaWaves)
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

print("CONTA")
do
	local top, bottom, steep, now = 0, math.huge, 0, 1.7e9
	for i = 0, 4000 do
		local x, z = 1500 + (i % 61) * 9, -900 + (i // 61) * 9
		local h = Waves.height(x, z, now + i * 0.05)
		top, bottom = math.max(top, h), math.min(bottom, h)
		steep = math.max(steep, math.abs(Waves.height(x + 1, z, now + i * 0.05) - h))
	end
	check(bottom >= 0 and top > 5 and top <= Waves.Max + 0.4, "mar aberto: ondas de até", string.format("%.1f studs", top))
	check(steep < 0.5, "a onda não tem degrau", string.format("inclinação máxima %.2f", steep))
end

print("MAR 3D")
workspace:SetAttribute("OceanReady", true)
local folder = Instance.new("Folder")
folder.Name = "Boats"
folder.Parent = workspace
local p = SIM.addPlayer("Jogador", 1)
SIM.localPlayer = p
p.Character = SIM.makeCharacter(p)
SIM.setupClient(p, 1600, 900)
local boat = require(game:GetService("ServerScriptService").Boats.BoatFactory).build(CFrame.new(1700, SeaConfig.Water, -1300) * CFrame.Angles(0, math.rad(60), 0), BoatConfig.Colors[1])
boat.Parent = folder
workspace.CurrentCamera.CFrame = CFrame.new(boat.Chassis.Position)
for _, s in ipairs(GAME.client) do
	if s.Name == "VehicleSkin" or s.Name == "OceanClient" or s.Name == "BoatClient" then
		SIM.runScript(s)
	end
end
SIM.frames(160)
local chassis = boat.Chassis
boat.DriverSeat.Occupant = p.Character.Humanoid
p.Character.Humanoid.SeatPart = boat.DriverSeat
chassis.Anchored = false

local function sail(frames)
	for _ = 1, frames do
		SIM.frames(1)
		local v = chassis.Push.VectorVelocity
		chassis.AssemblyLinearVelocity = v
		boat:PivotTo(CFrame.new(chassis.Position + v / 60) * chassis.Steer.CFrame.Rotation)
	end
end
-- mar 3D: a malha acompanha a câmera e o convés fica seco, mesmo correndo
do
	check(Waves.On and SIM.lastMesh ~= nil and SIM.meshStats.badFaces == 0, "malha do mar montada", SIM.lastMesh.verts .. " pontos, " .. SIM.lastMesh.tris .. " triângulos")
	local side = math.sqrt(SIM.lastMesh.verts)
	local function surfaceAt(x, z) -- altura da malha desenhada (entre os 4 pontos do quadrado)
		local pts, o = SIM.lastMesh.batch.points, workspace.OceanSurface.Position
		local i, k = 1, 1
		while pts[i + 1].X + o.X < x do
			i += 1
		end
		while pts[k * side + 1].Z + o.Z < z do
			k += 1
		end
		local a = pts[(k - 1) * side + i]
		local b, c, d = pts[(k - 1) * side + i + 1], pts[k * side + i], pts[k * side + i + 1]
		local u, v = (x - o.X - a.X) / (b.X - a.X), (z - o.Z - a.Z) / (c.Z - a.Z)
		return o.Y + (a.Y * (1 - u) + b.Y * u) * (1 - v) + (c.Y * (1 - u) + d.Y * u) * v
	end
	for _, speed in ipairs({ 0, 1 }) do
		boat.DriverSeat.ThrottleFloat = speed
		local wet, samples, low, high, worst = 0, 0, math.huge, -math.huge, -math.huge
		for frame = 1, 170 do
			workspace.CurrentCamera.CFrame = CFrame.new(chassis.Position + V(0, 14, 30))
			sail(1)
			if frame > 60 and frame % 3 == 0 then
				for _, at in ipairs({ V(0, 1.1, 0), V(0, 1.1, 7), V(0, 1.1, -7), V(2.6, 1.1, 3), V(-2.6, 1.1, 3) }) do
					local spot = chassis.CFrame * at -- pouco acima do convés, por dentro das bordas
					local over = surfaceAt(spot.X, spot.Z) - spot.Y
					samples += 1
					wet += if over > 0 then 1 else 0
					worst = math.max(worst, over)
				end
				low, high = math.min(low, chassis.Position.Y), math.max(high, chassis.Position.Y)
			end
		end
		check(wet / samples < 0.03 and high - low > 2, (if speed == 0 then "parado" else "andando") .. " no mar aberto: sobe e desce com a onda e o convés fica seco",
			string.format("%.0f studs/s, balanço %.1f studs, água no convés em %.1f%% das medidas (folga mínima %.2f)", (chassis.AssemblyLinearVelocity * FLAT).Magnitude, high - low, wet / samples * 100, -worst))
	end
end
chassis.Anchored = true
do
	local at, look = chassis.Position, chassis.CFrame.LookVector * FLAT
	local low, high = math.huge, -math.huge
	workspace.CurrentCamera.CFrame = CFrame.new(at + V(0, 14, 30))
	for _ = 1, 150 do
		SIM.frames(1)
		low, high = math.min(low, chassis.Position.Y), math.max(high, chassis.Position.Y)
	end
	local turned = (chassis.CFrame.LookVector * FLAT).Unit:Dot(look.Unit)
	check(high - low > 1.5 and ((chassis.Position - at) * FLAT).Magnitude < 0.01 and turned > 0.9999, "barco parado balança na onda sem sair do lugar", string.format("%.1f studs", high - low))
end
-- nadando em mar aberto a água acalma em volta do jogador
do
	p.Character.Humanoid.SeatPart = nil
	boat.DriverSeat.Occupant = nil
	local root = p.Character.HumanoidRootPart
	local top = -math.huge
	for frame = 1, 130 do
		root.CFrame = CFrame.new(1700, WATER, -1300)
		workspace.CurrentCamera.CFrame = CFrame.new(1700, WATER + 12, -1290)
		SIM.frames(1)
		if frame > 80 then
			local o = workspace.OceanSurface.Position
			for _, q in ipairs(SIM.lastMesh.batch.points) do
				if math.abs(q.X + o.X - 1700) < 24 and math.abs(q.Z + o.Z + 1300) < 24 then
					top = math.max(top, q.Y)
				end
			end
		end
	end
	check(top < 1.6, "nadando: a onda não cobre a tela", string.format("água até %.1f studs em volta do jogador", top))
	-- dentro de uma ilha a malha é guardada
	workspace.CurrentCamera.CFrame = CFrame.new(-3300, 10, 700)
	SIM.frames(6)
	local far = true
	for _, q in ipairs(SIM.lastMesh.batch.points) do
		far = far and (math.abs(q.X) > 300 or math.abs(q.Z) > 300 or q.Y < 0)
	end
	check(far, "no meio da ilha não aparece mar por cima do chão")
end
check(#SIM.errors == 0, "nenhum erro nos scripts", #SIM.errors)
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
print(string.format("RESULTADO ONDAS: %d OK, %d FALHAS", ok, bad))
