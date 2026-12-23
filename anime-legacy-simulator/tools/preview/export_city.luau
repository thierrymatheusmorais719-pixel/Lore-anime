-- Prévia da cidade SEM o Roblox Studio: monta o mapa e os carros com os scripts REAIS e exporta a cena "cidade"
-- (alguns carros são colocados na rua para a foto). Uso: CENA=cidade python3 tools/preview/make_preview.py ...
local RS = game:GetService("ReplicatedStorage")
for _, s in ipairs(GAME.server) do
	if s.Name == "MapBuilder" or s.Name == "MapService" or s.Name == "VehicleService" then
		SIM.runScript(s)
	end
end
SIM.run(1)
local map = require(RS.Modules.MapConfig).Maps[1]
local Scenery = require(RS.Modules.Scenery)
local Physics = require(RS.Modules.VehiclePhysics)
local VehicleConfig = require(RS.Modules.VehicleConfig)
local city = workspace.Maps[map.Id]
local cars = city.Vehicles:GetChildren()
local half = map.Pitch / 2
-- carro, x, z (a partir do centro), direção em graus
for _, p in ipairs({ { 2, 11, 60, 0 }, { 1, -11, -20, 180 }, { 3, 33, -11, 90 } }) do
	local car = cars[p[1]]
	local y = Physics.rideHeight(VehicleConfig.get(car:GetAttribute("VehicleId")))
	car:PivotTo(CFrame.new(map.Center + Vector3.new(p[2], y, p[3])) * CFrame.Angles(0, math.rad(p[4]), 0))
end
-- veste os carros com o modelo 3D, com o script real do cliente
SIM.setupClient(SIM.addPlayer("Jogador", 1), 1600, 900)
workspace.CurrentCamera.CFrame = CFrame.new(map.Center + Vector3.new(0, 20, 0))
for _, s in ipairs(GAME.client) do
	if s.Name == "VehicleSkin" then
		SIM.runScript(s)
	end
end
SIM.frames(300)
local function num(x)
	return string.format("%.3f", x)
end
local function list(...)
	local t = { ... }
	for i, v in ipairs(t) do
		t[i] = num(v)
	end
	return "[" .. table.concat(t, ",") .. "]"
end
local function c3(c)
	return string.format("[%d,%d,%d]", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
end
local parts, fx = {}, {}
local function add(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and (d.Transparency or 0) < 1 then
			local shape = if d.ClassName == "MeshPart" then "Mesh:" .. d.Parent.Parent.Name .. "/" .. d.Name elseif d.ClassName == "WedgePart" then "Wedge" elseif d:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid" elseif d.Shape then d.Shape.Name else "Block"
			local cf = d.CFrame
			table.insert(parts, string.format('{"s":"%s","z":%s,"p":%s,"r":%s,"c":%s,"m":"%s","t":%s}', shape, list(d.Size.X, d.Size.Y, d.Size.Z),
				list(cf.p.X, cf.p.Y, cf.p.Z), list(table.unpack(cf.r)), c3(d.Color), d.Material and d.Material.Name or "Plastic", num(d.Transparency or 0)))
		elseif d.ClassName == "PointLight" then
			local p = d.Parent.Position
			table.insert(fx, string.format('{"k":"light","p":%s,"c":%s,"r":%s,"b":%s}', list(p.X, p.Y, p.Z), c3(d.Color), num(d.Range), num(d.Brightness)))
		end
	end
end
add(city)
add(workspace.Islands.Vila)
local m = Scenery.Moods[map.Id]
local mood = string.format('{"haze":%s,"decay":%s,"shade":%s,"tint":%s,"clock":%s}', c3(m.Haze), c3(m.Decay), c3(m.Shade), c3(m.Tint), num(m.Clock))
print(string.format('SCENE cidade {"player":{"p":%s,"aura":[255,255,255],"awake":false,"hide":true},"parts":[%s],"boards":[],"fx":[%s],"vfx":[],"moods":[%s]}',
	list(map.Center.X, 0, map.Center.Z), table.concat(parts, ","), table.concat(fx, ","), table.concat({ mood, mood, mood, mood }, ",")))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
