-- Testes do clima (WeatherService e WeatherClient REAIS) e das animações do bandido (BanditPose e BanditMoves).
-- Uso: python3 tools/run_sim.py <luau> tools/sim_weather.luau
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local Config = require(RS.Modules.WeatherConfig)
local Waves = require(RS.Modules.SeaWaves)
local Scenery = require(RS.Modules.Scenery)
local Pose = require(RS.Modules.BanditPose)
local V = Vector3.new
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end

print("SERVIDOR")
local p = SIM.addPlayer("Jogador", 1)
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.server) do
	if s.Name == "WeatherService" then
		SIM.runScript(s)
	end
end
SIM.run(1)
check(workspace:GetAttribute("Weather") == "Sol", "começa com sol")
local Control = require(SSS.World.Weather.WeatherControl)
local seen, repeated, last, jump, power = { Sol = true }, false, "Sol", 0, Waves.power(workspace:GetServerTimeNow())
for _ = 1, 8000 do
	SIM.run(0.5, 0.5)
	local now = workspace:GetAttribute("Weather")
	local k = Waves.power(workspace:GetServerTimeNow())
	jump, power = math.max(jump, math.abs(k - power)), k
	seen[now] = true
	last = now
end
local kinds = 0
for _ in pairs(seen) do
	kinds += 1
end
check(kinds == #Config.List, "em 66 minutos passam todos os tempos", kinds)
check(jump < 0.05, "o mar muda de força aos poucos, sem pulo", string.format("maior mudança em meio segundo: %.3f", jump))
check(Control.set("Granizo") == nil and Control.set(5 :: any) == nil, "tempo inventado é recusado")

check(Config.get("Chuva").Lightning > 0 and Config.get("Chuva").Lightning < Config.get("Tempestade").Lightning and Config.get("Sol").Lightning == 0, "raio na chuva e, mais ainda, na tempestade")

print("CLIENTE")
Control.set("Sol")
local roof = Instance.new("Part")
roof.Name = "Roof"
roof.Size = V(60, 1, 60)
roof.CFrame = CFrame.new(1000, 40, 0)
roof.Anchored, roof.CanCollide, roof.CanQuery = true, true, true
roof.Parent = workspace
local rays, realCast = 0, workspace.Raycast
workspace.Raycast = function(_, from, dir) -- chão em Y = 0 e o telhado de cima
	rays += 1
	local r = roof.Position
	local under = math.abs(from.X - r.X) < 30 and math.abs(from.Z - r.Z) < 30
	local to = from + dir
	for _, y in ipairs(if dir.Y < 0 then (if under then { r.Y, 0 } else { 0 }) else (if under then { r.Y } else {})) do
		if (from.Y - y) * (to.Y - y) < 0 then
			return { Position = V(from.X, y, from.Z), Instance = roof, Normal = Vector3.yAxis, Material = Enum.Material.Slate }
		end
	end
	return nil
end
local cam = workspace.CurrentCamera
cam.CFrame = CFrame.new(0, 10, 0)
for _, s in ipairs(GAME.client) do
	if s.Name == "WeatherClient" then
		SIM.runScript(s)
	end
end
local fx = workspace.WeatherFx
local function falling(name)
	local n = 0
	for _, c in ipairs(fx:GetChildren()) do
		local e = c:FindFirstChild(name)
		n += if e and e.Rate > 0 then 1 else 0
	end
	return n
end
SIM.frames(90)
check(falling("Rain") == 0 and falling("Snow") == 0, "sol: nada cai do céu")
Control.set("Chuva")
SIM.frames(600)
local open = falling("Rain")
check(open > 15, "chuva: cai em volta da câmera", open .. " nuvenzinhas")
local sound = game:GetService("SoundService").RainLoop
check(sound.Volume > 0.3, "som da chuva", sound.Volume)
local loud = sound.Volume
cam.CFrame = CFrame.new(1000, 10, 0)
SIM.frames(90)
check(falling("Rain") < open and falling("Rain") > 0, "debaixo do telhado não chove, lá fora sim", falling("Rain") .. " nuvenzinhas")
check(sound.Volume < loud * 0.75 and sound.EqualizerSoundEffect.HighGain < -15, "debaixo do telhado o som fica abafado")
cam.CFrame = CFrame.new(0, 10, 0)
Scenery.applyMood("Neve")
SIM.frames(60)
check(falling("Snow") > 0 and falling("Rain") == 0, "no pico gelado a chuva vira neve")
check(falling("Streak") >= 5 and falling("Veil") >= 5, "na neve o vento levanta neve do chão e passa um véu branco", falling("Streak") .. " / " .. falling("Veil"))
Scenery.applyMood("Dunas")
SIM.frames(60)
check(falling("Streak") == 0 and falling("Veil") == 0, "fora da neve as rajadas param")
check(falling("Sand") > 0 and falling("Rain") == 0, "nas dunas vira vento de areia")
Scenery.applyMood("Mar")
Control.set("Tempestade")
local bolts, most = 0, 0
local forked, halo = 0, 0
local had = false
for _ = 1, 60 * 45 do
	SIM.frames(1)
	local holder = fx:FindFirstChild("Lightning")
	if holder and not had then
		bolts += 1
	end
	had = holder ~= nil
	if holder then
		local a, b = 0, 0
		for _, d in ipairs(holder:GetChildren()) do
			a += if d.Name == "Bolt" then 1 else 0
			b += if d.Name == "Halo" then 1 else 0
		end
		forked, halo = math.max(forked, a), math.max(halo, b)
	end
	most = math.max(most, #fx:GetDescendants())
end
check(bolts >= 4, "tempestade: caem raios", bolts .. " em 45 s")
check(forked > 60 and halo > 15, "raio com canal quebrado, galhos e brilho em volta", forked .. " trechos")
check(most < 520, "poucos objetos ao mesmo tempo", most)
check(math.abs(Waves.power(workspace:GetServerTimeNow()) - Config.get("Tempestade").Waves) < 0.01, "tempestade: ondas maiores", Waves.power(workspace:GetServerTimeNow()))
check(workspace.GlobalWind.Magnitude > 30, "tempestade: vento forte")
rays = 0
SIM.frames(60)
check(rays < 420, "conferências de telhado e respingo por segundo", rays)
Control.set("Sol")
SIM.frames(60 * 16)
check(falling("Rain") == 0 and not fx:FindFirstChild("Lightning") and not sound.IsPlaying, "volta o sol: chuva, raios e som param")
workspace.Raycast = realCast

print("BANDIDO")
local folder = Instance.new("Folder")
folder.Name = "Enemies"
folder.Parent = workspace
local function enemy(id, at)
	local m = SIM.makeR15(1)
	m:SetAttribute("EnemyId", id)
	m:PivotTo(CFrame.new(at))
	m.Parent = folder
	return m
end
local bandit, far, ninja = enemy("Bandido", V(0, 3, 0)), enemy("Bandido", V(900, 3, 0)), enemy("NinjaRenegado", V(10, 3, 0))
cam.CFrame = CFrame.new(0, 8, 20)
for _, s in ipairs(GAME.client) do
	if s.Name == "BanditMoves" then
		SIM.runScript(s)
	end
end
SIM.frames(60)
check(bandit:FindFirstChild("HandBlade") ~= nil and not far:FindFirstChild("HandBlade") and not ninja:FindFirstChild("HandBlade"), "só bandido perto ganha faca e poses")
local function bend(m)
	return m.RightLowerLeg.RightKnee.Transform.LookVector.Y
end
check(math.abs(bend(bandit)) > 0.2, "parado: joelhos dobrados, ginga de malandro")
-- pés: nunca afundam nem flutuam demais em nenhuma pose
local worst, best = math.huge, -math.huge
local cases = { idle = {}, sneak = {}, guard = {} }
for i = 0, 40 do
	table.insert(cases.idle, Pose.idle(i * 0.31))
	table.insert(cases.sneak, Pose.sneak(i * 0.2, i / 40 * 6.283))
	table.insert(cases.guard, Pose.guard(i * 0.13))
end
for name, list in pairs(cases) do
	for _, pose in ipairs(list) do
		for joint, limb in pairs(Pose.Joints) do
			bandit[limb][joint].Transform = Pose.cframe(joint, pose, 1)
		end
		local _, cfs = __MOCK_SOLVE(bandit)
		local low = math.huge
		for _, foot in ipairs({ "LeftFoot", "RightFoot" }) do
			low = math.min(low, (cfs[bandit[foot]] * V(0, -0.15, 0)).Y)
		end
		worst, best = math.min(worst, low), math.max(best, low)
	end
end
check(worst > -0.3 and best < 0.4, "o pé de apoio fica no chão em todas as poses", string.format("de %.2f a %.2f studs", worst, best))
-- jogador perto: guarda e golpes
p.Character = SIM.makeCharacter(p)
p.Character.HumanoidRootPart.CFrame = CFrame.new(0, 3, 6)
local high, frames = 0, 0
for i = 1, 240 do
	if i % 100 == 20 then
		bandit:SetAttribute("Windup", i) -- o servidor avisa cada golpe
	end
	SIM.frames(1)
	local reach = bandit.RightUpperArm.RightShoulder.Transform.RightVector
	high = math.max(high, math.abs(reach.Z))
	frames += 1
end
check(high > 0.4, "perto do jogador: guarda e golpes com a faca", string.format("giro do ombro %.2f", high))
bandit:SetAttribute("Hits", 1)
SIM.frames(8)
check(bandit.UpperTorso.Waist.Transform.LookVector.Y > 0.1 and math.abs(bandit.LeftUpperArm.LeftShoulder.Transform.UpVector.X) > 0.3, "apanhou: leva o tranco")
check(#SIM.errors == 0, "nenhum erro nos scripts", SIM.errors[1])
print(string.format("RESULTADO CLIMA: %d OK, %d FALHAS", ok, bad))
