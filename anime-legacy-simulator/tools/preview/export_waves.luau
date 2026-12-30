-- Prévia das ondas SEM o Roblox Studio: o barco navega com os scripts REAIS do cliente e cada quadro do mar é exportado.
-- Uso: CENA=ondas python3 tools/preview/make_preview.py ...
local RS = game:GetService("ReplicatedStorage")
local SeaConfig = require(RS.Modules.SeaConfig)
local BoatConfig = require(RS.Modules.BoatConfig)
local Scenery = require(RS.Modules.Scenery)
local V = Vector3.new
workspace:SetAttribute("OceanReady", true)
local TEMPO = TEMPO or "Sol" -- CENA=tempestade: o mesmo mar com o WeatherClient real
local STORM = TEMPO ~= "Sol"
do
	local w = require(RS.Modules.WeatherConfig).get(TEMPO)
	workspace:SetAttribute("Weather", TEMPO)
	workspace:SetAttribute("WaveFrom", w.Waves)
	workspace:SetAttribute("WaveTo", w.Waves)
	workspace:SetAttribute("WaveAt", 0)
end
SIM.keepFaces = true
local maps = Instance.new("Folder")
maps.Name = "Maps"
maps.Parent = workspace
local folder = Instance.new("Folder")
folder.Name = "Boats"
folder.Parent = workspace
local p = SIM.addPlayer("Jogador", 1)
SIM.localPlayer = p
p.Character = SIM.makeCharacter(p)
SIM.setupClient(p, 1600, 900)
local boat = require(game:GetService("ServerScriptService").World.Boats.BoatFactory).build(BoatConfig.get("Navio"), CFrame.new(0, SeaConfig.Water, 4750) * CFrame.Angles(0, math.rad(60), 0), BoatConfig.Colors[1])
boat.Parent = folder
workspace.CurrentCamera.CFrame = CFrame.new(boat.Chassis.Position)
for _, s in ipairs(GAME.client) do
	if s.Name == "VehicleSkin" or (STORM and s.Name == "WeatherClient") or s.Name == "OceanClient" or s.Name == "WakeClient" or s.Name == "SailClient" or s.Name == "BoatClient" then
		SIM.runScript(s)
	end
end
SIM.frames(160)
local chassis = boat.Chassis
boat.DriverSeat.Occupant = p.Character.Humanoid
p.Character.Humanoid.SeatPart = boat.DriverSeat
chassis.Anchored = false

local function join(t, fmt)
	local out = {}
	for i, v in ipairs(t) do
		out[i] = string.format(fmt, v)
	end
	return "[" .. table.concat(out, ",") .. "]"
end
local function c3(c)
	return string.format("[%d,%d,%d]", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
end
local parts, live, sails = {}, {}, {}
for _, d in ipairs(boat:GetDescendants()) do
	if d:IsA("BasePart") and (d.Transparency or 0) < 1 then
		local weld = d:FindFirstChildOfClass("Weld")
		local cf = weld and weld.C0 or CFrame.new()
		if d:GetAttribute("Live") then -- vela com física: a malha vai quadro a quadro
			local w = SIM.meshOf[d]
			table.insert(live, { part = d, at = cf.p })
			local faces = {}
			for _, f in ipairs(w.keep) do
				for _, q in ipairs(f) do
					table.insert(faces, q - 1)
				end
			end
			table.insert(sails, string.format('{"c":%s,"f":%s}', c3(d.Color), join(faces, "%d")))
			continue
		end
		local shape = if d.ClassName == "MeshPart" then "Mesh:" .. boat:GetAttribute("VehicleId") .. "/" .. d.Name else "Block"
		table.insert(parts, string.format('{"b":1,"s":"%s","z":%s,"p":%s,"r":%s,"c":%s,"m":"%s","t":0}', shape, join({ d.Size.X, d.Size.Y, d.Size.Z }, "%.3f"),
			join({ cf.p.X, cf.p.Y, cf.p.Z }, "%.3f"), join({ table.unpack(cf.r) }, "%.4f"), c3(d.Color), d.Material and d.Material.Name or "Plastic"))
	end
end
local function wakeJson() -- rastro do WakeClient, ponto a ponto
	local part = workspace:FindFirstChild("BoatWake")
	local w = part and SIM.meshOf[part]
	if not w or not w.batch.points then
		return "null"
	end
	local xyz, uv = {}, {}
	for i, q in ipairs(w.batch.points) do
		local at = q + part.Position
		table.insert(xyz, at.X); table.insert(xyz, at.Y); table.insert(xyz, at.Z)
		table.insert(uv, w.batch.uvs[i].X); table.insert(uv, w.batch.uvs[i].Y)
	end
	return string.format('{"p":%s,"uv":%s,"a":%s}', join(xyz, "%.2f"), join(uv, "%.3f"), join(w.batch.alphas, "%.2f"))
end
local colorIds, colors = {}, {}
local frames, axis = {}, nil
boat.DriverSeat.ThrottleFloat = 0.6
for frame = 1, 480 do
	boat.DriverSeat.SteerFloat = if frame > 300 and frame < 380 then 0.25 else 0
	local flat = (chassis.CFrame.LookVector * V(1, 0, 1)).Unit
	local eye = chassis.Position - flat * 74 + flat:Cross(Vector3.yAxis) * -38 + V(0, 26, 0) -- a mesma câmera da foto
	workspace.CurrentCamera.CFrame = if STORM then CFrame.lookAt(eye, chassis.Position) else CFrame.new(chassis.Position)
	SIM.frames(1)
	local v = chassis.Push.VectorVelocity
	chassis.AssemblyLinearVelocity = v
	boat:PivotTo(CFrame.new(chassis.Position + v / 60) * chassis.Steer.CFrame.Rotation)
	if STORM and frame == 478 then -- espera um raio aceso dentro da foto
		local look = (chassis.Position - eye).Unit
		for _ = 1, 60 * 200 do
			SIM.frames(1)
			local h = workspace.WeatherFx:FindFirstChild("Lightning")
			local b = h and h:FindFirstChild("Bolt")
			local gap = h and (h.Position - eye) * V(1, 0, 1)
			if b and b.Transparency < 0.25 and gap.Magnitude < 1000 and gap.Unit:Dot((look * V(1, 0, 1)).Unit) > 0.88 then
				break
			end
		end
	end
	if frame > (if STORM then 476 else 180) and frame % 2 == 0 then -- 30 quadros por segundo
		local m, o = SIM.lastMesh.batch, workspace.OceanSurface.Position
		local side = math.sqrt(#m.points)
		local h, nx, nz, c, al, px, pz = {}, {}, {}, {}, {}, {}, {}
		for i, q in ipairs(m.points) do
			h[i], nx[i], nz[i] = q.Y, m.normals[i].X, m.normals[i].Z
			px[i], pz[i] = q.X, q.Z
			local color = m.colors[i]
			if not colorIds[color] then
				table.insert(colors, c3(color))
				colorIds[color] = #colors - 1
			end
			c[i] = colorIds[color]
			al[i] = m.alphas[i]
		end
		if not axis then
			axis = {}
			for i = 1, side do
				axis[i] = m.points[i].X
			end
		end
		local cloth = {}
		for i, s in ipairs(live) do
			local xyz = {}
			for _, q in ipairs(SIM.meshOf[s.part].batch.points) do
				table.insert(xyz, q.X + s.at.X); table.insert(xyz, q.Y + s.at.Y); table.insert(xyz, q.Z + s.at.Z)
			end
			for _, q in ipairs(SIM.meshOf[s.part].batch.normals) do
				table.insert(xyz, q.X); table.insert(xyz, q.Y); table.insert(xyz, q.Z)
			end
			cloth[i] = join(xyz, "%.2f")
		end
		local cf = chassis.CFrame
		local rates = {}
		for _, d in ipairs(chassis:GetDescendants()) do
			if d.ClassName == "ParticleEmitter" then
				table.insert(rates, d.Rate)
			end
		end
		table.insert(frames, string.format('{"o":%s,"b":%s,"r":%s,"px":%s,"pz":%s,"h":%s,"nx":%s,"nz":%s,"c":%s,"a":%s,"w":%s,"lv":[%s]}', join({ o.X, o.Y, o.Z }, "%.1f"), join({ cf.p.X, cf.p.Y, cf.p.Z }, "%.3f"),
			join({ table.unpack(cf.r) }, "%.4f"), join(px, "%.1f"), join(pz, "%.1f"), join(h, "%.2f"), join(nx, "%.2f"), join(nz, "%.2f"), join(c, "%d"), join(al, "%.2f"), wakeJson(), table.concat(cloth, ",")))
	end
end
local function hex(content, alpha) -- a imagem que o OceanClient fez, ponto a ponto
	local img, out = content.Object, {}
	for i = 0, buffer.len(img.pixels) - 1, 4 do
		table.insert(out, if alpha then string.format("%02x", buffer.readu8(img.pixels, i + 3)) else string.format("%02x%02x%02x", buffer.readu8(img.pixels, i), buffer.readu8(img.pixels, i + 1), buffer.readu8(img.pixels, i + 2)))
	end
	return table.concat(out)
end
local mood = Scenery.Moods.Mar
local vfx = if STORM then table.concat(SIM.exportFx({ workspace.WeatherFx }), ",") else ""
for _, d in ipairs(STORM and workspace.WeatherFx:GetDescendants() or {}) do -- raio, se houver
	if d.Name == "Bolt" and d.Transparency < 0.95 then
		local cf = d.CFrame
		table.insert(parts, string.format('{"s":"Block","z":%s,"p":%s,"r":%s,"c":[224,232,255],"m":"Neon","t":%.2f}', join({ d.Size.X, d.Size.Y, d.Size.Z }, "%.3f"), join({ cf.p.X, cf.p.Y, cf.p.Z }, "%.3f"), join({ table.unpack(cf.r) }, "%.4f"), d.Transparency))
	end
end
local weather = require(RS.Modules.WeatherConfig).get(TEMPO)
print(string.format('SCENE %s {"player":{"p":[%.1f,%.1f,%.1f],"aura":[255,255,255],"awake":false,"hide":true},"parts":[%s],"boards":[],"fx":[],"vfx":[%s],"waves":{"sails":[%s],"axis":%s,"colors":[%s],"tile":48,"foam":"%s","frames":[%s]},"moods":[{"haze":%s,"decay":%s,"shade":%s,"tint":%s,"clock":%.2f,"storm":{"sun":%.2f,"gray":%.2f},%s}]}',
	if STORM then "tempestade" else "ondas",	chassis.Position.X, SeaConfig.Water, chassis.Position.Z, table.concat(parts, ","), vfx, table.concat(sails, ","), join(axis, "%.2f"), table.concat(colors, ","), hex(require(RS.Modules.FoamTexture).get(), true), table.concat(frames, ","), c3(mood.Haze), c3(mood.Decay), c3(mood.Shade), c3(mood.Tint), mood.Clock, weather.Sun, weather.Gray, SIM.cloudJson("Mar", TEMPO)))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
