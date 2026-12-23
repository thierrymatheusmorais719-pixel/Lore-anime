-- Prévia do Vazio Roxo e dos golpes de combate (CENA=combate): efeitos, poses e câmera REAIS do jogo, num chão liso.
-- O corpo é um boneco simples no lugar do avatar. PART = "vazio" ou "socos" (escolhido pelo make_preview.py).
local RS = game:GetService("ReplicatedStorage")
local GameConfig = require(RS.Modules.GameConfig)
local rgb, V = Color3.fromRGB, Vector3.new
local p = SIM.addPlayer("Jogador", 1)
SIM.setupClient(p, 1600, 900)
if p.Character then
	p.Character:Destroy()
end
local land = Instance.new("Folder")
land.Name = "Islands"
land.Parent = workspace
local ground = Instance.new("Part")
ground.Size, ground.CFrame, ground.Color, ground.Material = V(1400, 2, 1400), CFrame.new(0, -1, 0), rgb(104, 112, 104), Enum.Material.Slate
ground.Parent = land
local me = SIM.makeR15(1)
me.Name = p.Name
me.Parent = workspace
me:PivotTo(CFrame.new(0, 3, 0))
p.Character = me
local fxFolder = Instance.new("Folder")
fxFolder.Name = "LocalFx"
fxFolder.Parent = workspace
require(RS.Modules.Vfx).start(fxFolder)
local HeroMoves, HeroPose = require(RS.Modules.HeroMoves), require(RS.Modules.HeroPose)
local ORIGIN, AHEAD = V(0, 3, 0), V(0, 0, -1)
local camera = workspace.CurrentCamera
camera.CFrame = CFrame.lookAt(V(5, 7, 14), V(0, 3, -4))

local function j(t, f)
	local o = {}
	for i, v in ipairs(t) do
		o[i] = string.format(f, v)
	end
	return "[" .. table.concat(o, ",") .. "]"
end
local function part(shape, size, cf, c, mat, t)
	return string.format('{"s":"%s","z":%s,"p":%s,"r":%s,"c":[%d,%d,%d],"m":"%s","t":%.3f}', shape, j({ size.X, size.Y, size.Z }, "%.3f"), j({ cf.p.X, cf.p.Y, cf.p.Z }, "%.3f"), j({ table.unpack(cf.r) }, "%.4f"), c.R * 255, c.G * 255, c.B * 255, mat, t)
end
local function export(name, eye, look, fov)
	local list = { part("Block", ground.Size, ground.CFrame, ground.Color, "Slate", 0) }
	for i = 1, 90 do -- pedrinhas no chão, para dar noção de tamanho e de movimento
		local a, r = i * 2.4, 12 + i * 1.7
		local s = 0.5 + i * 7 % 5 * 0.35
		table.insert(list, part("Block", V(s * 1.6, s, s), CFrame.new(math.cos(a) * r, s * 0.2, math.sin(a) * r - 30) * CFrame.Angles(a, a * 2, 0), rgb(88, 92, 90), "Slate", 0))
	end
	for _, d in ipairs(fxFolder:GetDescendants()) do
		if d:IsA("BasePart") and (d.Transparency or 0) < 1 then
			table.insert(list, part(d.Shape and d.Shape.Name or "Block", d.Size, d.CFrame, d.Color, d.Material.Name, d.Transparency or 0))
		end
	end
	local all, cfs = __MOCK_SOLVE(me)
	local LOOK = { UpperTorso = rgb(38, 42, 58), LowerTorso = rgb(30, 32, 44), RightUpperArm = rgb(38, 42, 58), LeftUpperArm = rgb(38, 42, 58), RightUpperLeg = rgb(30, 32, 44), LeftUpperLeg = rgb(30, 32, 44), RightLowerLeg = rgb(30, 32, 44), LeftLowerLeg = rgb(30, 32, 44) }
	for _, d in ipairs(all) do
		if d.Name ~= "HumanoidRootPart" and cfs[d] then
			table.insert(list, part(if d.Name == "Head" then "Head" else "Rounded", d.Size, cfs[d], LOOK[d.Name] or rgb(214, 208, 204), "Fabric", 0))
		end
	end
	if not eye then
		local cf = camera.CFrame
		eye, look, fov = cf.Position, cf.Position + cf.LookVector * 20, camera.FieldOfView
	end
	local g = game:GetService("Lighting"):FindFirstChild("VazioRoxoLuz")
	local grade = if g and g.TintColor then string.format('"grade":[%d,%d,%d,%.3f,%.3f],', g.TintColor.R * 255, g.TintColor.G * 255, g.TintColor.B * 255, g.Brightness, g.Contrast) else ""
	print(string.format('SCENE %s {%s"cam":{"p":%s,"l":%s,"f":%.1f},"player":{"p":[0,3,0],"aura":[255,255,255],"awake":false,"hide":true},"parts":[%s],"boards":[],"fx":[],"vfx":[%s],"moods":[{"haze":[196,206,236],"decay":[110,120,170],"shade":[120,126,160],"tint":[245,244,255],"clock":15.4}]}',
		name, grade, j({ eye.X, eye.Y, eye.Z }, "%.2f"), j({ look.X, look.Y, look.Z }, "%.2f"), fov, table.concat(list, ","), table.concat(SIM.exportFx({ fxFolder }), ",")))
end

local now = 0
local function to(frame)
	SIM.frames(frame - now)
	now = frame
end
if PART ~= "socos" then
	local power = GameConfig.getPower("InfinitoCeleste")
	local charge = power.Projectile.Charge
	HeroMoves.play(me, function(t)
		return HeroPose.void(if t < charge then t / charge else 1 + (t - charge))
	end, charge + 1, true)
	require(RS.Modules.VfxInfinito).merge(ORIGIN, AHEAD, power.UltimateLength, power.UltimateWidth, charge, power.Projectile.Speed, { sound = function() end, flash = function() end })
	local go, hit = math.floor(charge * 60), math.floor((charge + power.UltimateLength / power.Projectile.Speed) * 60)
	for i, frame in ipairs({ 38, 82, 122, 143, 160, go + 9, go + 40, hit + 8, hit + 24, hit + 60, hit + 120 }) do
		to(frame)
		if i <= 9 then
			export("vazio_" .. i)
		elseif i == 10 then
			export("vazio_10", V(16, 15, 24), V(0, 6, -80), 60)
		else
			export("vazio_11", V(20, 26, -62), V(0, 0, -92), 60)
		end
	end
else
	local Socos = require(RS.Modules.VfxSocos)
	local side, look = V(-13, 5.5, -1.5), V(0, 3.4, -5)
	for step = 1, 4 do
		HeroMoves.play(me, function(t)
			return HeroPose.combo(step, t / HeroPose.ComboTime)
		end, HeroPose.ComboTime, false)
		SIM.frames(4)
		Socos.combo(ORIGIN, ORIGIN + AHEAD * 7, step, rgb(150, 200, 255))
		SIM.frames(5)
		export("soco_" .. step, side, look, 55)
		SIM.frames(120)
	end
	local function where()
		return ORIGIN
	end
	for _, move in ipairs(GameConfig.Moves) do
		local punches = move.Hits * move.Interval
		HeroMoves.play(me, function(t)
			if t < punches then
				return HeroPose.barrage(math.floor(t / move.Interval) + 1, t % move.Interval / move.Interval, 1.3)
			elseif move.Id == "Rajada" then
				return HeroPose.combo(2, math.clamp((t - punches) / 0.6, 0, 1))
			end
			local u = (t - punches) / move.FinisherDelay
			return HeroPose.meteor(if u < 1 then u else 1 + (u - 1) * move.FinisherDelay / 0.7)
		end, punches + move.FinisherDelay + 0.6, true)
		if move.Id == "Rajada" then
			Socos.rajada(where, AHEAD, move)
			SIM.frames(math.floor(punches * 60) - 3)
			export("rajada_1", side, look, 60)
			SIM.frames(math.floor(move.FinisherDelay * 60) + 9)
			export("rajada_2", side, look, 66)
		else
			Socos.relampago(where, AHEAD, move, function() end)
			SIM.frames(math.floor(punches * 60) + 4)
			export("punho_1", side, look, 60)
			SIM.frames(math.floor(move.FinisherDelay * 60 * 0.62))
			export("punho_2", V(-20, 7, 3), V(0, 7, -5), 62)
			SIM.frames(math.floor(move.FinisherDelay * 60 * 0.38) + 6)
			export("punho_3", V(-31, 11, 13), V(0, 6, -6), 66)
			SIM.frames(20)
			export("punho_4", V(-31, 11, 13), V(0, 6, -6), 66)
		end
		SIM.frames(240)
	end
end
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
