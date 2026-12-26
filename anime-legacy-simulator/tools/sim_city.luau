-- Testes da cidade e dos carros: organização, peças presas, ruas livres, viagem, física de direção, vagas e CityLod.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_city.luau
-- A física roda o VehiclePhysics real num corpo rígido simples (caixa com a massa do Chassis, 240 passos/s). NÃO é o motor do Roblox.
local RS = game:GetService("ReplicatedStorage")
local MapConfig = require(RS.Modules.MapConfig)
local VehicleConfig = require(RS.Modules.VehicleConfig)
local Physics = require(RS.Modules.VehiclePhysics)
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
for _, s in ipairs(GAME.server) do
	if s.Name ~= "CombatAndTrainServer" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local V = Vector3.new

--------------------------------------------------------------------------------
print("MAPA")
local map = MapConfig.Maps[1]
local city = workspace.Maps[map.Id]
local half = MapConfig.half(map)
for _, n in ipairs({ "Terrain", "Structures", "Props", "Spawns", "Vehicles" }) do
	check(city:FindFirstChild(n) ~= nil, "pasta " .. n)
end
local statics, loose, lights, solid = 0, 0, 0, {}
for _, n in ipairs({ "Terrain", "Structures", "Props", "Spawns" }) do
	local c = 0
	for _, d in ipairs(city[n]:GetDescendants()) do
		if d:IsA("BasePart") then
			c += 1
			loose += d.Anchored and 0 or 1
			if d.CanCollide ~= false then
				table.insert(solid, d)
			end
		elseif d.ClassName == "PointLight" then
			lights += 1
		end
	end
	statics += c
	print("  peças em " .. n .. ": " .. c)
end
check(loose == 0, "nenhuma peça solta (tudo Anchored)", loose)
check(statics < 9500, "limite de peças da cidade", statics)
check(half * 2 > 500, "tamanho do lado da cidade (studs)", half * 2)
print("  luzes: " .. lights .. ", peças com colisão: " .. #solid)

local function blockers(p, size) -- peças sólidas dentro de uma caixa alinhada
	local out = {}
	for _, d in ipairs(solid) do
		if d.Position.Y + d.Size.Y / 2 > 0.7 then
			local rel = p - d.Position
			local r, u, l, s = d.CFrame.RightVector, d.CFrame.UpVector, d.CFrame.LookVector, d.Size / 2
			local ex = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z
			local ey = math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z
			local ez = math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
			if math.abs(rel.X) < ex + size.X / 2 and math.abs(rel.Y) < ey + size.Y / 2 and math.abs(rel.Z) < ez + size.Z / 2 then
				out[d.Name] = true
			end
		end
	end
	local l = {}
	for n in pairs(out) do
		table.insert(l, n)
	end
	return table.concat(l, ",")
end
local n = #map.Layout
local found = ""
for i = 0, n do
	local x = (i - n / 2) * map.Pitch
	found ..= blockers(map.Center + V(x, 5.5, 0), V(map.Road - 1, 9, half * 2)) .. blockers(map.Center + V(0, 5.5, x), V(half * 2, 9, map.Road - 1))
end
check(found == "", "todas as ruas livres para os carros", found)
local pads = {}
for _, p in ipairs(city.Spawns:GetChildren()) do
	if p:GetAttribute("VehicleSlot") then
		table.insert(pads, p)
		local b = blockers(p.Position + V(0, 4, -20), V(8.4, 6, 58)) -- da vaga até a rua
		check(b == "", p.Name .. ": saída livre até a rua", b)
	end
end
check(blockers(city.Spawns.Spawn.Position + V(0, 4, 0), V(5, 6, 5)) == "", "chegada da cidade livre")

--------------------------------------------------------------------------------
print("VIAGEM")
local pl = SIM.addPlayer("Jogador", 1)
SIM.run(1)
local root = pl.Character.HumanoidRootPart
local toCity, toIsland
for _, d in ipairs(city.Spawns:GetDescendants()) do
	if d:GetAttribute("TravelTo") == map.Id then
		toCity = d
	elseif d:GetAttribute("TravelTo") then
		toIsland = d
	end
end
local function clear(door) -- lugar do portão da ilha sem enfeite sólido por cima
	local names = {}
	for _, d in ipairs(workspace.Islands[map.GateIsland]:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide ~= false then
			local rel = d.CFrame:Inverse() * (door.Position + V(0, -2, 0))
			if math.abs(rel.X) < d.Size.X / 2 + 4 and math.abs(rel.Y) < d.Size.Y / 2 + 2 and math.abs(rel.Z) < d.Size.Z / 2 + 4 then
				table.insert(names, d.Name)
			end
		end
	end
	return table.concat(names, ",")
end
check(clear(toCity) == "", "portão da ilha em lugar livre", clear(toCity))
toCity.Touched:Fire(root)
SIM.run(0.1)
check((root.Position - city.Spawns.Spawn.Position).Magnitude < 8, "portão leva para a cidade")
toIsland.Touched:Fire(root)
SIM.run(0.1)
check((root.Position - city.Spawns.Spawn.Position).Magnitude < 8, "portão tem espera no servidor")
SIM.run(3.2)
toIsland.Touched:Fire(root)
SIM.run(0.1)
check((root.Position - workspace.Islands[map.GateIsland].Spawn.Position).Magnitude < 8, "portão de volta leva para a ilha")

--------------------------------------------------------------------------------
print("CARROS")
local cars = city.Vehicles:GetChildren()
check(#cars == #pads and #cars > 0, "um carro por vaga", #cars)
local wrong = 0
for _, d in ipairs(workspace:GetDescendants()) do
	if d.ClassName == "VehicleSeat" and not d:IsDescendantOf(city.Vehicles) then
		wrong += 1
	end
end
check(wrong == 0, "nenhum carro fora dos mapas escolhidos")
for i = 1, 3 do
	local car = cars[i]
	local lost, heavy, parts = 0, 0, 0
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") then
			parts += 1
			if d ~= car.PrimaryPart then
				local w = d:FindFirstChild("Mount")
				local to = w and w.Part0
				while to and to ~= car.PrimaryPart do
					local up = to:FindFirstChild("Mount")
					to = up and up.Part0
				end
				lost += to and 0 or 1
				heavy += (d.Massless and not d.Anchored) and 0 or 1
			end
		end
	end
	check(lost == 0 and heavy == 0, car.Name .. ": tudo soldado no chassi e sem massa extra", parts .. " peças")
end

local G = workspace.Gravity or 196.2
-- corpo rígido: devolve um estado com step(input)
-- hold: quantos passos de física a mesma força vale (4 = jogo a 60 quadros, 8 = a 30)
local function body(cfg, height, hold)
	hold = hold or 4
	local held
	local count = 0
	local size = V(cfg.Width - 1.6, 1, cfg.Length - 1)
	local mass = size.X * size.Y * size.Z * 2
	local I = V(size.Y ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Y ^ 2) * (mass / 12)
	local b = { cf = CFrame.new(0, Physics.rideHeight(cfg) + 0.5, 0), v = Vector3.zero, w = Vector3.zero, steer = 0, tilt = 1, ground = height or function()
		return 0
	end }
	local function cast(o, d)
		local at = o + d * 0.5
		local g = b.ground(at)
		if d.Y >= 0 or o.Y < g then
			return nil, nil
		end
		local t = (g - o.Y) / d.Y
		if t > 1 then
			return nil, nil
		end
		return t * d.Magnitude, V(0, 1, 0)
	end
	function b.step(throttle, wheel, brake, seconds)
		local dt = 1 / 240
		for _ = 1, math.floor(seconds / dt + 0.5) do
			local speed = b.v:Dot(b.cf.LookVector)
			b.steer += (Physics.steerAngle(cfg, wheel, speed) - b.steer) * dt * 9
			if count % hold == 0 then
				held = Physics.forces(cfg, b.cf, b.cf.Position, b.v, b.w, mass, G, { throttle = throttle, steer = b.steer, handbrake = brake }, cast)
			end
			count += 1
			local forces = held
			local f, torque = V(0, -mass * G, 0), Vector3.zero
			for i, m in ipairs(Physics.mounts(cfg)) do
				f += forces[i]
				torque += b.cf:VectorToWorldSpace(m):Cross(forces[i])
			end
			b.v += f * (dt / mass)
			local lt = b.cf:VectorToObjectSpace(torque)
			b.w += b.cf:VectorToWorldSpace(V(lt.X / I.X, lt.Y / I.Y, lt.Z / I.Z)) * dt
			local x, y = b.cf.RightVector, b.cf.UpVector
			x = (x + b.w:Cross(x) * dt).Unit
			y = y + b.w:Cross(y) * dt
			y = (y - x * x:Dot(y)).Unit
			b.cf = CFrame.fromMatrix(b.cf.Position + b.v * dt, x, y, x:Cross(y))
			b.tilt = math.min(b.tilt, b.cf.UpVector.Y)
		end
		return b.v:Dot(b.cf.LookVector)
	end
	return b
end
for _, cfg in ipairs(VehicleConfig.Vehicles) do
	local b = body(cfg)
	b.step(0, 0, false, 3)
	local rest = b.cf.Position.Y
	check(math.abs(rest - Physics.rideHeight(cfg)) < 0.1 and b.v.Magnitude < 0.05, cfg.Name .. ": parado, a suspensão assenta sem tremer", string.format("altura %.2f, previsto %.2f", rest, Physics.rideHeight(cfg)))
	local v1 = b.step(1, 0, false, 1.5)
	local top = b.step(1, 0, false, 8)
	check(v1 > 15 and top > cfg.MaxSpeed * 0.9 and top < cfg.MaxSpeed * 1.02, cfg.Name .. ": acelera até a velocidade máxima", string.format("%.0f em 1,5 s; %.0f de %d", v1, top, cfg.MaxSpeed))
	local x = b.cf.Position.X
	check(math.abs(x) < 0.5, cfg.Name .. ": anda reto sem virar", string.format("desvio %.2f", x))
	local fast = b.step(1, 1, false, 2.5)
	check(b.tilt > 0.9 and fast > 20, cfg.Name .. ": curva fechada em alta velocidade sem capotar", string.format("inclinação máx. %.0f graus", math.deg(math.acos(math.min(1, b.tilt)))))
	b = body(cfg)
	b.step(0, 0, false, 1)
	b.step(1, 0, false, 9)
	local start = b.cf.Position
	local t = 0
	while b.v:Dot(b.cf.LookVector) > 1 and t < 10 do
		b.step(-1, 0, false, 0.05)
		t += 0.05
	end
	check(t < 4, cfg.Name .. ": freia", string.format("%.1f s, %.0f studs", t, (b.cf.Position - start).Magnitude))
	local back = b.step(-1, 0, false, 3)
	check(back < -cfg.ReverseSpeed * 0.8 and back > -cfg.ReverseSpeed * 1.05, cfg.Name .. ": dá ré", string.format("%.0f", back))
	b.step(0, 0, true, 3)
	check(b.v.Magnitude < 0.6, cfg.Name .. ": freio de mão para o carro", string.format("%.2f", b.v.Magnitude))
	b = body(cfg, nil, 8)
	b.step(0, 0, false, 3)
	local calm = b.v.Magnitude + b.w.Magnitude
	b.step(1, 0, false, 8)
	b.step(1, -1, false, 2.5)
	check(calm < 0.1 and b.tilt > 0.9, cfg.Name .. ": firme também num celular a 30 quadros", string.format("tremor %.3f, inclinação máx. %.0f graus", calm, math.deg(math.acos(math.min(1, b.tilt)))))
	-- raio da curva em velocidade de cidade
	b = body(cfg)
	b.step(0, 0, false, 1)
	b.step(1, 0, false, 0.8)
	local h0 = b.cf.LookVector
	local p0 = b.cf.Position
	b.step(0.35, 1, false, 1.2)
	check(b.cf.LookVector:Dot(h0) < 0.75 and (b.cf.Position - p0):Dot(V(1, 0, 0)) > 1, cfg.Name .. ": o volante para a direita vira para a direita", string.format("%.0f graus em 1,2 s", math.deg(math.acos(b.cf.LookVector:Dot(h0)))))
	-- subir na calçada
	b = body(cfg, function(p)
		return p.Z < -40 and 0.6 or 0
	end)
	b.step(0, 0, false, 1)
	b.step(1, 0, false, 4)
	check(b.cf.Position.Z < -60 and b.tilt > 0.93, cfg.Name .. ": sobe a calçada sem virar", string.format("inclinação máx. %.0f graus", math.deg(math.acos(math.min(1, b.tilt)))))
end

--------------------------------------------------------------------------------
print("QUEM DIRIGE")
game:GetService("UserInputService").IsKeyDown = function()
	return false
end
for _, c in ipairs(cars) do -- o simulador não calcula montagem de peças
	local ch = c.Chassis
	ch.AssemblyMass, ch.AssemblyCenterOfMass, ch.AssemblyAngularVelocity = 200, ch.Position, Vector3.zero
end
local car = cars[1]
local seat, chassis = car.DriverSeat, car.Chassis
local home = chassis.CFrame
local humanoid = pl.Character.Humanoid
seat.ProximityPrompt.Triggered:Fire(pl)
SIM.run(0.1)
check(seat.Occupant == nil and chassis.Anchored, "de longe não dá para entrar")
local owner
rawset(chassis, "SetNetworkOwner", function(_, who)
	owner = who
end)
pl.Character:PivotTo(CFrame.new(seat.Position + V(5, 1, 0)))
SIM.teleport(pl, seat.Position + V(5, 1, 0))
seat.ProximityPrompt.Triggered:Fire(pl)
SIM.run(0.1)
check(seat.Occupant == humanoid and chassis.Anchored == false, "perto: senta e o carro é solto")
check(car.Headlight.Beam.Enabled == true and seat.ProximityPrompt.Enabled == false, "faróis acendem e o aviso some")
local pl2 = SIM.addPlayer("Outro", 2)
SIM.run(0.5)
SIM.teleport(pl2, seat.Position + V(5, 1, 0))
seat.ProximityPrompt.Triggered:Fire(pl2)
SIM.run(0.1)
check(seat.Occupant == humanoid, "outro jogador não toma o volante")
car:PivotTo(home + V(0, 0, -60))
SIM.teleport(pl, seat.Position + V(0, 2, 0)) -- o simulador não leva o personagem junto com o carro
SIM.stand(humanoid)
SIM.run(0.2)
local side = chassis.CFrame:VectorToObjectSpace(root.Position - chassis.Position)
check(math.abs(side.X) > car.BodyCollider.Size.X / 2 + 1 and side.Magnitude < 10, "ao sair, aparece ao lado da porta", string.format("%.1f studs do centro", side.Magnitude))
SIM.run(9)
check(chassis.Anchored and not car.Headlight.Beam.Enabled, "sem motorista: para, trava e apaga")
check((chassis.Position - home.Position).Magnitude > 50, "fica onde foi deixado")
SIM.run(VehicleConfig.ReturnTime)
check((chassis.Position - home.Position).Magnitude < 0.1, "vazio por muito tempo: volta para a vaga")
local function enter()
	SIM.stand(humanoid)
	SIM.run(9)
	SIM.teleport(pl, seat.Position + V(5, 1, 0))
	seat.ProximityPrompt.Triggered:Fire(pl)
	SIM.run(0.1)
	return seat.Occupant == humanoid
end
check(enter(), "entra de novo")
car:PivotTo(home + V(0, -30, 0))
SIM.run(1)
check((chassis.Position - home.Position).Magnitude < 0.1, "caiu no mar: volta para a vaga")
check(enter(), "entra de novo")
chassis.AssemblyLinearVelocity = V(900, 0, 0)
SIM.run(0.6)
check(seat.Occupant and not chassis.Anchored, "um pico isolado de velocidade não pune")
SIM.run(1.5)
check(chassis.Anchored and (chassis.Position - home.Position).Magnitude < 0.1, "velocidade impossível: o servidor recolhe o carro")
check(enter(), "entra de novo")
car:PivotTo((home + V(0, 0, -60)) * CFrame.Angles(0, 0, math.pi))
SIM.run(3.2)
check(chassis.CFrame.UpVector.Y > 0.9, "carro virado é posto em pé")

check(seat.Occupant == humanoid, "continua dirigindo depois de desvirar")
local spot = chassis.Position
RS.Remotes.TeleportRequest.OnServerEvent:Fire(pl, "Vila")
SIM.run(0.2)
check(humanoid.Sit == false and (chassis.Position - spot).Magnitude < 1, "viajar pelo menu dirigindo: levanta primeiro e o carro fica")
SIM.stand(humanoid) -- no Roblox, Sit = false solta o assento
SIM.run(0.2)
check((root.Position - workspace.Islands.Vila.Spawn.Position).Magnitude < 8, "viajar pelo menu dirigindo: chega na ilha")

--------------------------------------------------------------------------------
print("CLIENTE")
SIM.stand(humanoid)
SIM.run(9)
SIM.setupClient(pl, 1600, 900)
workspace.CurrentCamera.CFrame = CFrame.new(map.Center + V(0, 20, 0))
for _, s in ipairs(GAME.client) do
	if s.Name == "CityLod" or s.Name == "VehicleClient" or s.Name == "VehicleSkin" then
		SIM.runScript(s)
	end
end
SIM.frames(60)
local gui = pl.PlayerGui.VehicleHUD
check(gui.Enabled == false, "velocímetro escondido a pé")
SIM.frames(400)
local dressed, basic = 0, 0
for _, c in ipairs(cars) do
	dressed += c:FindFirstChild("Skin") and #c.Skin:GetChildren() or 0
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BasePart") and not d:IsDescendantOf(c:FindFirstChild("Skin") or city) and d.Transparency < 1 then
			basic += 1
		end
	end
end
check(dressed >= #cars * 15 and basic == 0, "todos os carros recebem o modelo 3D e o de peças some", dressed .. " malhas")
for _ = 1, 400 do -- o servidor monta o resto da estante aos poucos: espera a malha que está pela metade
	if SIM.meshStats.frozen == SIM.meshStats.meshes then break end
	SIM.frames(1)
end
check(SIM.meshStats.badFaces == 0 and SIM.meshStats.frozen == SIM.meshStats.meshes, "malhas lidas sem triângulo estragado e congeladas", SIM.meshStats.tris .. " triângulos em " .. SIM.meshStats.meshes .. " malhas")
for _, cfg in ipairs(VehicleConfig.Vehicles) do
	for _, c in ipairs(cars) do
		if c.Name == cfg.Id then
			local ground = c.Chassis.Position.Y - Physics.rideHeight(cfg)
			local tire, paint = c.Skin.Tire, c.Skin.Paint
			check(math.abs(tire.Size.Y / 2 - cfg.WheelRadius) < 0.15 and paint.Position.Y - paint.Size.Y / 2 > ground + 0.3 and paint.Size.Z > cfg.Length * 0.9 and paint.Size.Z < cfg.Length * 1.1, cfg.Id .. ": modelo 3D do tamanho certo e acima do chão")
			break
		end
	end
end
car:PivotTo(home)
check(enter(), "entra de novo")
seat.ThrottleFloat, seat.SteerFloat = 1, 0
chassis.AssemblyCenterOfMass = chassis.Position
chassis.AssemblyLinearVelocity = chassis.CFrame.LookVector * 40
table.insert(SIM.groundPlanes, { y = 0.69, center = chassis.Position, radius = 60 })
local c0 = car.Wheel1.Mount.C0
SIM.frames(5)
check(gui.Enabled == true and gui.Frame.Speed.Text == "40 km/h", "velocímetro aparece dirigindo", gui.Frame.Speed.Text)
check(chassis.Suspension3.Force.Y > 0 and chassis.Suspension3.Force:Dot(chassis.CFrame.LookVector) > 0, "as forças chegam nas rodas", string.format("%.0f para cima, %.0f para a frente", chassis.Suspension3.Force.Y, chassis.Suspension3.Force:Dot(chassis.CFrame.LookVector)))
check((car.Wheel1.Mount.C0.UpVector - c0.UpVector).Magnitude > 0.05, "as rodas giram na tela")
local function shown()
	local c = 0
	for _, d in ipairs(city:GetDescendants()) do
		c += d:IsA("BasePart") and 1 or 0
	end
	return c
end
local inCity = shown()
workspace.CurrentCamera.CFrame = CFrame.new(0, 20, 0)
SIM.frames(120)
local far = shown()
check(#city.Props:GetChildren() == 0, "longe: enfeites de todas as quadras somem", far .. " peças; no centro da cidade " .. inCity)
workspace.CurrentCamera.CFrame = CFrame.new(map.Center + V(0, 20, 0))
SIM.frames(260)
check(shown() == inCity, "ao voltar, tudo reaparece")
check(math.abs(game:GetService("Lighting").ClockTime - 17.9) < 0.05, "clima da cidade", game:GetService("Lighting").ClockTime)
check(#SIM.errors == 0, "sem erros de script", SIM.errors[1])
print(string.format("RESULTADO CIDADE: %d OK, %d FALHAS", ok, bad))
