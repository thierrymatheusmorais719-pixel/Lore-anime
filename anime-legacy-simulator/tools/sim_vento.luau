-- Testes do vento e do céu: pano das velas, SailClient num navio de verdade, nuvens de cada tempo e o tombo da baleia.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_vento.luau
local RS = game:GetService("ReplicatedStorage")
local M = RS.Modules
local SailCloth, SeaSplash, Scenery, Weather = require(M.SailCloth), require(M.SeaSplash), require(M.Scenery), require(M.WeatherConfig)
local BoatConfig, SeaConfig = require(M.BoatConfig), require(M.SeaConfig)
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

print("PANO")
local function blow(id, wind)
	local c = SailCloth.new(id)
	for _ = 1, 240 do
		SailCloth.step(c, 1 / 60, wind, wind, Vector3.zero, V(0, -9, 0))
	end
	return c
end
local function belly(sail) -- quanto o meio do pano avança em relação à verga
	local s = sail.shape
	return s.At(0.5, 0).Z - sail.now[(s.Rows // 2) * s.Cols + s.Cols // 2 + 1].Z
end
for _, id in ipairs({ "Veleiro", "Navio" }) do
	local strong, against = blow(id, V(0, 0, -30)), blow(id, V(0, 0, 14))
	local a, b = belly(strong.sails[1]), belly(against.sails[1])
	check(a > b + 1, id .. ": o vento a favor enche a vela e o contrário a empurra no mastro", string.format("%.1f x %.1f studs", a, b))
	local stretch, broken = 0, false
	for _, s in ipairs(blow(id, V(20, 0, -34)).sails) do
		for q = 1, #s.lengths do
			local d = (s.now[s.links[q * 2]] - s.now[s.links[q * 2 - 1]]).Magnitude
			broken = broken or d ~= d
			stretch = math.max(stretch, d / s.lengths[q])
		end
	end
	check(not broken and stretch < 1.2, id .. ": na tempestade o pano não estica nem rasga", string.format("%.2f", stretch))
end

print("NAVIO")
workspace:SetAttribute("Weather", "Sol")
local maps = Instance.new("Folder") -- o VehicleSkin espera por ela
maps.Name = "Maps"
maps.Parent = workspace
local boats = Instance.new("Folder")
boats.Name = "Boats"
boats.Parent = workspace
local p = SIM.addPlayer("Marujo", 1)
SIM.setupClient(p, 1600, 900)
local boat = require(game:GetService("ServerScriptService").World.Boats.BoatFactory).build(BoatConfig.get("Navio"), CFrame.new(1700, SeaConfig.Water, -1300), BoatConfig.Colors[1])
boat.Parent = boats
workspace.CurrentCamera.CFrame = CFrame.new(boat.Chassis.Position + V(0, 30, 90))
for _, s in ipairs(GAME.client) do
	if s.Name == "VehicleSkin" or s.Name == "SailClient" then
		SIM.runScript(s)
	end
end
SIM.frames(400)
local function live()
	local list = {}
	for _, x in ipairs(boat:GetDescendants()) do
		if x:GetAttribute("Live") then
			table.insert(list, x)
		end
	end
	return list
end
local list = live()
check(#list == 3, "de perto o navio usa velas com física", #list .. " peças")
local function shot()
	return SIM.meshOf[list[1]].batch.points
end
local before = shot()
SIM.frames(20)
local moved = 0
for i, q in ipairs(shot()) do
	moved = math.max(moved, (q - before[i]).Magnitude)
end
check(moved > 0.01, "o pano se mexe de um quadro para o outro", string.format("%.2f studs", moved))
local hidden = 0
for _, x in ipairs(boat.Skin:GetChildren()) do
	if x:IsA("BasePart") and x.Transparency == 1 and not x:GetAttribute("Live") then
		hidden += 1
	end
end
check(hidden >= 3, "a vela parada fica escondida", hidden)
workspace.CurrentCamera.CFrame = CFrame.new(boat.Chassis.Position + V(0, 30, 900))
SIM.frames(60)
local back = 0
for _, x in ipairs(boat.Skin:GetChildren()) do
	if x:IsA("BasePart") and x.Transparency == 1 then
		back += 1
	end
end
check(#live() == 0 and back < hidden, "de longe volta a vela parada, sem gastar conta")

print("CÉU")
local function light(id, name)
	local c, cover = Scenery.clouds(id, Weather.get(name))
	return (c.R + c.G + c.B) / 3, cover, math.max(c.R, c.G, c.B) - math.min(c.R, c.G, c.B)
end
for _, id in ipairs({ "Vila", "Mar" }) do
	local sun, open = light(id, "Sol")
	local gray, closed, tint = light(id, "Nublado")
	local storm = light(id, "Tempestade")
	check(sun > 0.85 and open < 0.7, id .. ": no sol, nuvens claras e pedaços de azul", string.format("%.2f", sun))
	check(gray < sun - 0.2 and closed >= 0.85 and tint < 0.12, id .. ": nublado fecha o céu e as nuvens ficam cinza", string.format("%.2f", gray))
	check(storm < gray, id .. ": na tempestade ficam ainda mais escuras", string.format("%.2f", storm))
end

print("TOMBO DA BALEIA")
local at = V(1700, SeaConfig.Water, 900)
SeaSplash.big(at, 1, 0, 1)
SIM.frames(50)
local top, count = 0, 0
for _, x in ipairs(workspace:GetChildren()) do
	if x.Name == "GiantSplash" then
		for _, e in ipairs(x:GetDescendants()) do
			if e.ClassName == "ParticleEmitter" then
				for _, burst in ipairs(rawget(e, "_bursts") or {}) do
					count += burst.n
				end
				if e.Name == "Wall" then
					top = math.max(top, e.Speed.Max ^ 2 / (2 * -e.Acceleration.Y))
				end
			end
		end
	end
end
check(top > 100, "a água sobe bem mais que o tamanho da baleia (uns 40 studs)", string.format("%.0f studs", top))
check(count > 300 and count < 900, "muita água, sem exagerar nas partículas", count)
SIM.frames(400)
for _ = 1, 6 do
	SeaSplash.big(at, 1, 0, 1)
end
SIM.frames(400)
local rigs, raining = 0, false
for _, x in ipairs(workspace:GetChildren()) do
	if x.Name == "GiantSplash" then
		rigs += 1
	elseif x.Name == "GiantRain" then
		raining = raining or x.Shower.Rate > 0
	end
end
check(rigs == 2 and not raining, "as peças são reaproveitadas e a chuva para", rigs)

print(string.format("\nRESULTADO VENTO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
if bad > 0 or #SIM.errors > 0 then
	error("testes de vento falharam")
end
