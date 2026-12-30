-- Testes das ondas: tamanho, malha do mar (OceanClient REAL), barco andando e parado sobre as ondas, nado e plano B.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_waves.luau
-- Os motores do Roblox são trocados por uma conta simples (velocidade e giro ideais).
local RS = game:GetService("ReplicatedStorage")
local SeaConfig = require(RS.Modules.SeaConfig)
local BoatConfig = require(RS.Modules.BoatConfig)
local Waves = require(RS.Modules.SeaWaves)
local SeaTerrain = require(RS.Modules.SeaTerrain)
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

-- mar aberto de verdade, longe de qualquer ilha: procurado, para o teste não envelhecer quando uma ilha crescer
local SEA
for r = 0, 5000, 250 do
	for a = 0, 330, 30 do
		local x, z = math.cos(math.rad(a)) * r, math.sin(math.rad(a)) * r
		if not SEA and Waves.strength(x, z) == 1 and Waves.strength(x + 700, z) == 1 and Waves.strength(x - 700, z) == 1 and Waves.strength(x, z + 700) == 1 and Waves.strength(x, z - 700) == 1 then
			SEA = V(x, 0, z)
		end
	end
end
print("mar aberto em", SEA)
print("CONTA")
do
	local top, bottom, steep, now = 0, math.huge, 0, 1.7e9
	for i = 0, 4000 do
		local x, z = SEA.X + (i % 61) * 9, SEA.Z + (i // 61) * 9
		local h = Waves.height(x, z, now + i * 0.05)
		top, bottom = math.max(top, h), math.min(bottom, h)
		steep = math.max(steep, math.abs(Waves.height(x + 1, z, now + i * 0.05) - h))
	end
	check(bottom >= 0 and top > 5 and top <= Waves.Max + 0.4, "mar aberto: ondas de até", string.format("%.1f studs", top))
	check(steep < 0.7, "a onda não tem degrau", string.format("inclinação máxima %.2f", steep))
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
local Factory = require(game:GetService("ServerScriptService").World.Boats.BoatFactory)
local ship = Factory.build(BoatConfig.get("Navio"), CFrame.new(SEA.X - 300, SeaConfig.Water, SEA.Z - 200), BoatConfig.Colors[1])
ship.Parent = folder
local boat = Factory.build(BoatConfig.get("Veleiro"), CFrame.new(SEA.X, SeaConfig.Water, SEA.Z) * CFrame.Angles(0, math.rad(60), 0), BoatConfig.Colors[1])
boat.Parent = folder
workspace.CurrentCamera.CFrame = CFrame.new(boat.Chassis.Position)
for _, s in ipairs(GAME.client) do
	if s.Name == "VehicleSkin" or s.Name == "OceanClient" or s.Name == "WakeClient" or s.Name == "BoatClient" then
		SIM.runScript(s)
	end
end
SIM.frames(360) -- as imagens do mar são desenhadas aos poucos (uns 5 segundos)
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
local Visao = require(RS.Modules.Visao)
local function onTouch(at) -- o ponto está na tela, sem folga nenhuma?
	Visao.look(workspace.CurrentCamera, 0)
	return Visao.sees(at, 0)
end
-- mar 3D: a malha acompanha a câmera e o convés fica seco, mesmo correndo
do
	check(Waves.On and SIM.lastMesh ~= nil and SIM.meshStats.badFaces == 0, "malha do mar montada", SIM.lastMesh.verts .. " pontos, " .. SIM.lastMesh.tris .. " triângulos")
	local side = math.sqrt(SIM.lastMesh.verts)
	local function surfaceAt(x, z) -- altura da malha desenhada. Os pontos também andam para os lados: acha o quadrado que está em (x, z) agora
		local pts, o = SIM.lastMesh.batch.points, workspace.OceanSurface.Position
		local function place(list, first, step, at) -- posição na grade parada (a borda da malha não se mexe)
			local i = 1
			while i < side - 1 and list(first + i * step) < at do
				i += 1
			end
			local a, b = list(first + (i - 1) * step), list(first + i * step)
			return i, (at - a) / (b - a)
		end
		local px, pz, y = x - o.X, z - o.Z, 0
		for _ = 1, 6 do
			local i, u = place(function(n) return pts[n].X end, 1, 1, px)
			local k, v = place(function(n) return pts[n].Z end, 1, side, pz)
			local a, b, c, d = pts[(k - 1) * side + i], pts[(k - 1) * side + i + 1], pts[k * side + i], pts[k * side + i + 1]
			local q = (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
			y = q.Y
			px += x - o.X - q.X
			pz += z - o.Z - q.Z
		end
		return o.Y + y
	end
	local spots = { Veleiro = { V(0, 1.1, 0), V(0, 1.1, 7), V(0, 1.1, -7), V(2.6, 1.1, 3), V(-2.6, 1.1, 3) },
		Navio = { V(0, 2.4, 0), V(0, 2.4, 7), V(0, 3.9, -17), V(5, 2.4, 0), V(-5, 2.4, 0), V(5, 2.4, -8), V(-5, 2.4, 7) } }
	for _, case in ipairs({ { boat, 0, 1 }, { boat, 1, 1 }, { ship, 0, 1 }, { ship, 1, 1 }, { ship, 1, 1.5 }, { boat, 1, 1.5 } }) do
		local speed = case[2]
		if boat ~= case[1] then -- troca de barco
			chassis.Anchored = true
			p.Character.Humanoid.SeatPart = nil
			boat.DriverSeat.Occupant = nil
			SIM.frames(3)
			boat = case[1]
			chassis = boat.Chassis
			boat.DriverSeat.Occupant = p.Character.Humanoid
			p.Character.Humanoid.SeatPart = boat.DriverSeat
			chassis.Anchored = false
		end
		workspace:SetAttribute("WaveFrom", case[3])
		workspace:SetAttribute("WaveTo", case[3])
		workspace:SetAttribute("WaveAt", 0)
		boat.DriverSeat.ThrottleFloat = speed
		local wet, samples, low, high, worst = 0, 0, math.huge, -math.huge, -math.huge
		for frame = 1, if speed == 0 then 660 else 170 do -- parado: 10 s, para passar uma onda inteira
			workspace.CurrentCamera.CFrame = CFrame.new(chassis.Position + V(0, 14, 30))
			sail(1)
			if frame > 60 and frame % 3 == 0 then
				for _, at in ipairs(spots[boat:GetAttribute("VehicleId")]) do
					local spot = chassis.CFrame * at -- pouco acima do convés, por dentro das bordas
					local over = surfaceAt(spot.X, spot.Z) - spot.Y
					samples += 1
					wet += if over > 0 then 1 else 0
					worst = math.max(worst, over)
				end
				low, high = math.min(low, chassis.Position.Y), math.max(high, chassis.Position.Y)
			end
		end
		check(wet / samples < 0.03 and high - low > 2, boat:GetAttribute("VehicleId") .. (if speed == 0 then " parado" else " andando") .. (if case[3] > 1 then " na tempestade" else "") .. " no mar aberto: sobe e desce com a onda e o convés fica seco",
			string.format("%.0f studs/s, balanço %.1f studs, água no convés em %.1f%% das medidas (folga mínima %.2f)", (chassis.AssemblyLinearVelocity * FLAT).Magnitude, high - low, wet / samples * 100, -worst))
		if speed == 1 then
			local wake, part = nil, nil
			for _, w in ipairs(workspace:GetChildren()) do -- o rastro mais perto deste barco
				if w.Name == "BoatWake" and (not part or (w.Position - chassis.Position).Magnitude < (part.Position - chassis.Position).Magnitude) then
					wake, part = SIM.meshOf[w], w
				end
			end
			local wide, foam, low, high = 0, 0, math.huge, -math.huge
			local back = -chassis.CFrame.LookVector * FLAT
			local cfg = BoatConfig.get(boat)
			for i, q in ipairs(wake.batch.points) do
				if wake.batch.alphas[i] > 0.15 then
					foam += 1
					local at = q + part.Position
					local rel = (at - chassis.Position) * FLAT
					wide = math.max(wide, (rel - back * rel:Dot(back)).Magnitude)
					if onTouch(at) then -- atrás da câmera o mar não é contado
						local above = at.Y - surfaceAt(at.X, at.Z)
						low, high = math.min(low, above), math.max(high, above)
					end
				end
			end
			check(foam > 60 and wide > cfg.Width * 1.6 and low > -0.6, "rastro em V atrás do " .. cfg.Name, string.format("%d pontos com espuma, abre até %.0f studs de cada lado, de %.1f a %.1f acima da água", foam, wide, low, high))
		end
	end
end
workspace:SetAttribute("WaveFrom", 1)
workspace:SetAttribute("WaveTo", 1)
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
		root.CFrame = CFrame.new(SEA.X, WATER, SEA.Z)
		workspace.CurrentCamera.CFrame = CFrame.new(SEA.X, WATER + 12, SEA.Z + 10)
		SIM.frames(1)
		if frame > 80 then
			local o = workspace.OceanSurface.Position
			for _, q in ipairs(SIM.lastMesh.batch.points) do
				if math.abs(q.X + o.X - SEA.X) < 24 and math.abs(q.Z + o.Z - SEA.Z) < 24 then
					top = math.max(top, q.Y)
				end
			end
		end
	end
	-- a conta que os barcos e os bichos usam é a mesma altura da malha desenhada (com o mar calmo em volta de quem nada)
	local worst, floating = 0, 0
	for _ = 1, 40 do
		SIM.frames(1)
		local o = workspace.OceanSurface.Position
		local now = workspace:GetServerTimeNow()
		for i, q in ipairs(SIM.lastMesh.batch.points) do
			if i % 7 == 0 and math.abs(q.X) < 420 and math.abs(q.Z) < 420 and q.Y > -2.5 and onTouch(q + o) then
				worst = math.max(worst, math.abs(Waves.height(q.X + o.X, q.Z + o.Z, now) - q.Y))
			end
		end
	end
	for _, one in ipairs({ boat, ship }) do
		local c = one.Chassis.Position
		local cfg = BoatConfig.get(one)
		floating = math.max(floating, math.abs(c.Y - cfg.Float - WATER - Waves.height(c.X, c.Z, workspace:GetServerTimeNow())))
	end
	check(worst < 1.8, "barcos e bichos usam a água que aparece na tela", string.format("diferença máxima %.2f studs (na água afastada pelo casco)", worst))
	check(floating < 1.2, "quem pula na água não deixa o barco flutuando no ar", string.format("%.2f studs entre o casco e a água", floating))
	check(top < 1.6, "nadando: a onda não cobre a tela", string.format("água até %.1f studs em volta do jogador", top))
	-- giro rápido: a água que entra na tela já está certa quando a câmera termina de virar
	local late, hidden, seen = 0, 0, 0
	for turn = 0, 35 do
		workspace.CurrentCamera.CFrame = CFrame.new(SEA.X, WATER + 12, SEA.Z + 10) * CFrame.Angles(0, turn * math.rad(10), 0) -- 600 graus por segundo
		SIM.frames(1)
		if turn > 6 then
			local o, now = workspace.OceanSurface.Position, workspace:GetServerTimeNow()
			for i, q in ipairs(SIM.lastMesh.batch.points) do
				if i % 5 == 0 and math.abs(q.X) < 420 and math.abs(q.Z) < 420 and q.Y > -2.5 then
					local off = math.abs(Waves.height(q.X + o.X, q.Z + o.Z, now) - q.Y)
					if onTouch(q + o) then
						seen += 1
						late = math.max(late, off)
					elseif off > 2.5 then
						hidden += 1
					end
				end
			end
		end
	end
	check(late < 2.5 and seen > 500, "câmera girando depressa: o mar da tela está sempre em dia", string.format("diferença máxima %.2f studs em %d pontos; %d pontos fora da tela esperando", late, seen, hidden))
	-- dentro de uma ilha a malha é guardada
	workspace.CurrentCamera.CFrame = CFrame.new(-3300, 10, 700)
	SIM.frames(14) -- longe do mar aberto a conta se divide em seis quadros
	local far = true
	for _, q in ipairs(SIM.lastMesh.batch.points) do
		local at = q + workspace.OceanSurface.Position
		far = far and (SeaTerrain.coastDistance(at.X, at.Z, SeaTerrain.shoresNear(at.X, at.Z, 10)) > -72 or q.Y < 0) -- a malha desliza até 8 studs com o vento entre uma conta e outra
	end
	check(far, "no meio da ilha não aparece mar por cima do chão")
end
check(#SIM.errors == 0, "nenhum erro nos scripts", #SIM.errors)
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
print(string.format("RESULTADO ONDAS: %d OK, %d FALHAS", ok, bad))
