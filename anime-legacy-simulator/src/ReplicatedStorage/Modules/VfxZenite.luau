--!nonstrict
-- VfxZenite (ModuleScript) — ReplicatedStorage > Modules > VfxZenite
-- Cena do Meteoro Celestial (Guerra Índigo, tecla X): o céu escurece, as nuvens se abrem, o meteoro rompe a camada e cai, com câmera de
-- cinema para quem usou (dá para pular), sombra crescendo no chão, onda de choque, cratera e cogumelo de fumaça. Roda só no CLIENTE.
-- O tempo vem do relógio do servidor, então a batida na tela e o dano caem juntos. Quem está longe ou no modo leve vê menos peças.

local modules = script.Parent :: any
local k = require(modules.Vfx).kit
local shapes = require(modules.VfxFormas)
local meshes = require(modules.SeaMesh)
local moves = require(modules.HeroMoves)
local cine = require(modules.CameraCine)
local mixer = require(modules.Audio)
local graphics = require(modules.Graphics)
local me = game:GetService("Players").LocalPlayer
local run = game:GetService("RunService")
local debris = game:GetService("Debris")
local gui = game:GetService("GuiService")
local V, C, A, R = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local Y = Vector3.yAxis
local gold, hot, fire, red, ash = R(255, 184, 56), R(255, 247, 209), R(255, 86, 13), R(179, 27, 12), R(44, 37, 44)
local seq = k.seq
local tau = 2 * math.pi
local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function radial(a)
	return V(math.cos(a), 0, math.sin(a))
end
local function frame(p)
	return C(p) * A(0, 0, math.pi / 2)
end
local function disk(p, r, h, col, alpha, life)
	local x = k.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, col, V(h, r * 2, r * 2), frame(p), life)
	x.Transparency = alpha
	return x
end
local function plume(p, w, s, n, time, color)
	k.smoke(k.at(k.anchor(C(p), time + 0.7)), w, s, n, time, color)
end
local function path(u)
	-- fração do percurso. A tangente fica curta no rompimento da camada de nuvens.
	if u < 1.15 then
		return 0
	end
	if u < 2.15 then
		return 0.18 * smooth(u - 1.15)
	end
	if u < 2.85 then
		return 0.18 + 0.04 * (u - 2.15) / 0.7
	end
	return 0.22 + 0.78 * math.clamp((u - 2.85) / 1.75, 0, 1) ^ 2.72
end
local active = 0
local VfxZenite = {}
local FALL, FINISH = 4.6, 8 -- segundos: batida no chão (o servidor usa o mesmo número, GameConfig Fall) e fim da cena
local function direct(user, origin, ground, dir, start, predict)
	local cam = workspace.CurrentCamera
	if not cam or gui.ReducedMotionEnabled or me:GetAttribute("MenuLocal") or me:GetAttribute("Shake") == "Zero" or cine.Active then
		return nil
	end
	local side = dir:Cross(Y)
	local function at(s, y, z)
		return ground + side * s + Y * y + dir * z
	end
	local shots = {}
	local function shot(t, eye, look, fov, roll, cut)
		table.insert(shots, { At = t, Eye = eye, Look = look, Fov = fov, Roll = roll, Cut = cut })
	end
	shot(0, origin - dir * 9 + side * 4 + Y * 3, origin + Y * 1.6, 54, 0)
	shot(0.75, origin - dir * 17 + side * 6 - Y * 1.5, origin + Y * 6, 68, -4)
	shot(1.22, at(38, 4, -104), predict(1.22), 74, -7)
	shot(2.15, at(55, 13, -96), predict(2.15), 54, -3)
	shot(2.85, at(81, 32, -102), predict(2.85), 42, 1)
	for _, t in { 3.12, 3.43, 3.66, 3.89, 3.99 } do
		shot(t, at(92, 46, -92), predict(t), 47 + 16 * (t - 2.85), 3)
	end
	shot(4, at(-34, 3, -85), at(0, 42, 0), 78, -10, true)
	shot(4.59, at(-31, 3, -77), at(0, 17, 0), 68, -7)
	shot(4.64, at(-34, 4, -82), at(0, 16, 0), 86, -4)
	shot(5.22, at(-53, 14, -124), at(0, 35, 0), 76, 1)
	shot(6.65, at(-78, 43, -151), at(0, 53, 0), 62, 0)
	shot(7.95, at(-89, 53, -159), at(0, 39, 0), 69, 0)
	local age = math.max(0, workspace:GetServerTimeNow() - start)
	if age > 3.85 then
		return nil
	end
	for _, v in shots do
		v.At -= age
	end
	cine.play(shots, FINISH - age)
	if not cine.Active then
		return nil
	end
	local token = cine.Owner
	local saved = cam.FieldOfView
	local panel = Instance.new("ScreenGui")
	panel.Name = "ZeniteCamera"
	panel.DisplayOrder = 130
	panel.ResetOnSpawn = false
	panel.Parent = user:WaitForChild("PlayerGui")
	local skip = Instance.new("TextButton", panel)
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.new(1, -18, 0, 12)
	skip.Size = UDim2.fromOffset(146, 34)
	skip.BackgroundColor3 = R(23, 17, 28)
	skip.BackgroundTransparency = 0.16
	skip.TextColor3 = R(255, 222, 160)
	skip.Font = Enum.Font.GothamBold
	skip.TextSize = 13
	skip.Text = "Pular câmera   ›"
	Instance.new("UICorner", skip).CornerRadius = UDim.new(0, 7)
	local function stop()
		if cine.Active and cine.Owner == token then
			cine.stop()
			if workspace.CurrentCamera == cam then
				cam.FieldOfView = saved
			end
		end
		panel:Destroy()
	end
	skip.Activated:Connect(stop)
	debris:AddItem(panel, 8.2)
	return { panel = panel, stop = stop, token = token }
end
local function fireball(g, dir, r, low, ttl)
	local core = k.anchor(C(g), ttl + 3.4)
	core.Name = "ZeniteVoo"
	local dirCF = CFrame.lookAt(Vector3.zero, dir)
	local parts = {}
	local function add(part, off)
		part.CFrame = C(g) * off
		part.Parent = core
		table.insert(parts, { p = part, off = off })
	end
	for name, entry in pairs(meshes.pieces("Meteoro")) do
		local p, off = meshes.clone(entry, r / 10, core)
		p.Name = "Zenite" .. name
		if name == "Glow" then
			p.Material = Enum.Material.Neon
			p.Color = R(255, 202, 114)
		end
		add(p, off)
	end
	local att = k.at(core)
	local sources = {}
	local function emit(texture, props)
		local e = k.emitter(att, texture, fire, props)
		e.Enabled = false
		table.insert(sources, e)
	end
	emit(
		k.TEX.fireball,
		{
			Color = k.cooling(gold, fire),
			Rate = low and 14 or 39,
			Lifetime = NumberRange.new(0.36, 0.83),
			Speed = NumberRange.new(3, 13),
			Size = seq(0, r * 1.94, 0.48, r * 1.53, 1, 1),
			RotSpeed = NumberRange.new(-87, 87),
			Transparency = seq(0, 0.33, 0.7, 0.54, 1, 1),
			ZOffset = -r * 0.76,
			LightEmission = 0.76,
		}
	)
	emit(
		k.TEX.smoke,
		{
			Color = ColorSequence.new(ash, R(89, 75, 71)),
			Rate = low and 7 or 18,
			Lifetime = NumberRange.new(1.65, 3.1),
			Speed = NumberRange.new(1, 4),
			Size = seq(0, r * 1.28, 1, r * 3.38),
			Drag = 2.4,
			LightEmission = 0,
			LightInfluence = 0.75,
			Transparency = seq(0, 1, 0.11, 0.31, 0.75, 0.64, 1, 1),
			RotSpeed = NumberRange.new(-19, 19),
			ZOffset = -r * 1.35,
			LockedToPart = false,
		}
	)
	emit(
		k.TEX.star,
		{
			Color = ColorSequence.new(hot, fire),
			Rate = low and 18 or 62,
			Lifetime = NumberRange.new(0.34, 1.08),
			Speed = NumberRange.new(20, 53),
			Size = seq(0, 1.73, 1, 0),
			LightEmission = 1,
			Transparency = seq(0, 0, 0.75, 0.3, 1, 1),
		}
	)
	local beams = {}
	local function streak(a, b, w, v, color, alpha, tex)
		local e = k.beam(core, k.at(core, a), k.at(core, b), color, w, v, alpha, tex)
		e.Enabled = false
		table.insert(beams, e)
	end
	local count = low and 6 or 13
	for i = 1, count do
		local a = i * tau / count
		local d = V(math.cos(a), math.sin(a), 0)
		local side = V(-d.Y, d.X, 0)
		local rim = d * r * 1.06
		local nose = V(0, 0, -1.18 * r)
		streak(nose, rim - V(0, 0, 0.38 * r), r * 0.34, r * 0.49, ColorSequence.new(hot, fire), seq(0, 0.16, 0.45, 0.44, 1, 0.82), nil)
		streak(
			rim - V(0, 0, r * 0.42),
			d * r * 1.38 + side * r * 0.43 + V(0, 0, r * (2.1 + i % 4 * 0.66)),
			r * 0.58,
			0.24,
			ColorSequence.new(gold, red),
			seq(0, 0.32, 0.6, 0.48, 1, 1),
			k.TEX.energy
		)
	end
	local debrisList = {}
	for j = 1, low and 3 or 8 do
		local size = 1.8 + j % 3 * 1.41
		local p = k.solid(Enum.PartType.Block, Enum.Material.Slate, ash, V(size, size * 0.77, size * 1.12), C(g), ttl + 0.2)
		p.Transparency = 1
		p.Parent = core
		local a = k.at(p, V(0, 0.6, 0))
		local b = k.at(p, V(0, -0.6, 0))
		local trail = Instance.new("Trail", p)
		trail.Enabled = false
		trail.Attachment0 = a
		trail.Attachment1 = b
		trail.Lifetime = 0.32
		trail.Color = ColorSequence.new(gold, red)
		trail.LightEmission = 0.92
		trail.Transparency = NumberSequence.new(0.1, 1)
		table.insert(debrisList, p)
	end
	local lamp = Instance.new("PointLight", core)
	lamp.Color = fire
	lamp.Range = 60
	lamp.Enabled = false
	lamp.Shadows = false
	local function update(pos, t, u)
		local show = t >= 1.15 and t < FALL
		local cf = C(pos) * dirCF
		core.CFrame = cf
		for _, e in sources do
			e.Enabled = show
		end
		for _, e in beams do
			e.Enabled = show
		end
		lamp.Enabled = show and not low
		lamp.Brightness = 3 + u * 5 + 0.34 * math.sin(t * 21)
		local spin = cf * A(t * 0.54, t * 0.37, t * 0.29)
		for _, obj in parts do
			obj.p.Transparency = if show then 0 else 1
			obj.p.CFrame = spin * obj.off
		end
		for j, p in debrisList do
			p.Transparency = if show then 0 else 1
			p.Trail.Enabled = show
			local a = j * 2.4 + t * (0.86 + j * 0.08)
			local d = r * (1.22 + 0.17 * (j % 3) + u * 0.87)
			p.CFrame = cf * C(math.cos(a) * d, math.sin(a) * d, r * (0.27 + j % 3 * 0.44 + u * (1 + j % 4))) * A(t * 2, j + t * 3, j)
		end
	end
	return update
end
local function scatter(g, r, low)
	local pieces = {}
	for j = 1, low and 4 or 11 do
		local ray = radial(j * 2.39996)
		local sz = 1.65 + j % 4 * 0.81
		local pos = g + ray * r * 0.26 + Y * 2
		local p = k.solid(Enum.PartType.Block, Enum.Material.Slate, R(61, 43, 41), V(sz, sz * 0.71, sz * 1.29), C(pos), 2.7)
		local e = k.emitter(
			k.at(p),
			k.TEX.energy,
			fire,
			{ Rate = low and 4 or 10, Lifetime = NumberRange.new(0.22, 0.43), Size = seq(0, sz * 1.5, 1, 0), Speed = NumberRange.new(1, 5), Color = k.cooling(gold, red), LightEmission = 0.7 }
		)
		table.insert(pieces, { p, e, pos, ray * (31 + j % 5 * 8) + Y * (58 + j % 5 * 12) })
	end
	task.spawn(function()
		local start = os.clock()
		while #pieces > 0 do
			local t = os.clock() - start
			for i = #pieces, 1, -1 do
				local a = pieces[i]
				local pos = a[3] + a[4] * t - Y * (52 * t * t)
				if pos.Y < g.Y or t > 2.2 or not a[1].Parent then
					a[2].Enabled = false
					a[1].Transparency = 1
					table.remove(pieces, i)
				else
					a[1].CFrame = C(pos) * A(t * 6, t * 2 + i, t * 4)
				end
			end
			run.Heartbeat:Wait()
		end
	end)
end
local function waveLeaves(g, r)
	local params = OverlapParams.new()
	params.MaxParts = 420
	local trees = workspace:FindFirstChild("Islands")
	local sea = workspace:FindFirstChild("Sea")
	if not trees and not sea then
		return
	end
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = if trees and sea then { trees, sea } else { trees or sea }
	local items = {}
	for _, p in workspace:GetPartBoundsInRadius(g, r * 2.6, params) do
		if p.Anchored and not p.CanCollide and (p.Name == "LeafMesh" or p.Name == "Leaves" or p.Name == "Copa") then
			local d = (p.Position - g) * V(1, 0, 1)
			if d.Magnitude > 1 then
				table.insert(items, { p, p.CFrame, d.Unit, d.Magnitude / 119 })
			end
			if #items >= 24 then
				break
			end
		end
	end
	task.spawn(function()
		local st = os.clock()
		while #items > 0 do
			for i = #items, 1, -1 do
				local a = items[i]
				local t = os.clock() - st - a[4]
				if not a[1].Parent or t >= 0.64 then
					if a[1].Parent and a[5] and a[1].CFrame:FuzzyEq(a[5], 0.001) then
						a[1].CFrame = a[2]
					end
					table.remove(items, i)
				elseif t >= 0 then
					if a[5] and not a[1].CFrame:FuzzyEq(a[5], 0.001) then
						table.remove(items, i)
						continue
					end
					a[5] = a[2] + a[3] * (2.8 * math.sin(t * 9.82) * math.exp(-t * 4.8))
					a[1].CFrame = a[5]
				end
			end
			run.Heartbeat:Wait()
		end
	end)
end
local function blast(g, r, low)
	local q = g + Y * 3
	k.dome(q, fire, r * 1.22, 0.83)
	shapes.starburst(q, r * 0.49, gold, 0.23)
	k.sparks(q, gold, low and 20 or 64, 142)
	k.embers(q, fire, low and 12 or 44, 56, 14)
	k.dust(g, r * 1.3, R(148, 100, 70))
	shapes.crater(g, r * 0.75, fire, 6)
	k.scorch(g, r * 0.91, 6)
	k.cracks(g, r * 0.93, gold, low and 5 or 12, 4.5)
	local magma = disk(g + Y * 0.13, r * 0.48, 0.12, red, 0.32, 5.3)
	magma.Material = Enum.Material.Neon
	k.tween(magma, 5, { Color = ash, Transparency = 1 })
	for i = 1, low and 2 or 3 do
		task.delay((i - 1) * 0.12, function()
			k.groundRing(g + Y * 0.23, if i == 2 then gold else fire, r * ({ 1.32, 2.08, 2.76 })[i], ({ 0.42, 0.68, 1.02 })[i], 2.3 - 0.44 * i)
		end)
	end
	scatter(g, r, low)
	if not low then
		waveLeaves(g, r)
		local glass = k.solid(Enum.PartType.Ball, Enum.Material.Glass, R(255, 234, 197), Vector3.one * 18, C(q), 0.73)
		glass.Transparency = 0.94
		k.tween(glass, 0.64, { Size = Vector3.one * r * 3.25, Transparency = 1 })
		k.fireRing(g, r * 0.65, 10, 27, red, gold, 0.94)
	end
	task.delay(0.16, function()
		k.tongue(g, 105, V(0, 0, 0), fire, hot, 24, 1.34)
		local count = low and 4 or 10
		for i = 1, count do
			local a = tau * i / count
			k.tongue(g + radial(a) * 13, 69 + i % 4 * 8, radial(a + 1.55) * 23, red, gold, 10, 1.22)
		end
		for i = 0, 4 do
			task.delay(0.125 * i, function()
				local top = g + Y * (19 + i * 18)
				k.puffs(top, if i == 4 then 41 else 14, if i == 4 then 28 else 16, gold, fire, low and 3 or 7, 0.89)
				plume(top, if i == 4 then 36 else 12, if i == 4 then 32 else 21, low and 4 or 9, 2.66, ash)
			end)
		end
		if not low then
			for j = 1, 9 do
				task.delay(0.49 + j * 0.039, function()
					local a = j * tau / 9
					plume(g + Y * (88 + j % 3 * 5) + radial(a) * 35, 14, 24, 3, 2.48, R(66, 55, 54))
				end)
			end
		end
	end)
end
-- Amostras de efeitos já configuradas no jogo. Cada voz pertence só a esta habilidade.
local function sound(host, id, vol, speed, looped, bus)
	if me:GetAttribute("SomOff") then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = vol
	s.PlaybackSpeed = speed
	s.Looped = looped
	s.RollOffMinDistance = 72
	s.RollOffMaxDistance = 420
	s.SoundGroup = mixer.Buses[bus or "Efeitos"]
	s.Parent = host
	s:Play()
	return s
end
local function boom(host, gain)
	sound(host, "3149249837", 0.76 * gain, 0.86, false)
	sound(host, "1837830248", 0.9 * gain, 0.82, false, "Graves")
	task.delay(0.075, function()
		sound(host, "12222005", 0.28 * gain, 0.73, false)
	end)
	task.delay(0.38, function()
		sound(host, "1837830263", 0.38 * gain, 0.68, false, "Graves")
	end)
	task.delay(0.86, function()
		sound(host, "9043338036", 0.15 * gain, 0.67, false)
	end)
end
function VfxZenite.play(who, origin, delta, start)
	local mine = who == me
	local dir = delta.Magnitude > 0.01 and delta.Unit or V(0, 0, -1)
	local g = shapes.floor(origin + delta, origin.Y + k.GROUND.Y)
	local r = 38
	local eye = workspace.CurrentCamera
	if not eye then
		return
	end
	local distance = (eye.CFrame.Position - g).Magnitude
	local age = math.max(0, workspace:GetServerTimeNow() - start)
	if age >= FALL or (not mine and distance > graphics.Current.Far) then
		return
	end
	local low = me:GetAttribute("FxLow") or graphics.Current.Effects <= 0.5 or distance > 155 or active > 0
	local ttl = FALL - age
	k.sigil(g, fire, gold, r, ttl)
	if not mine and (active >= 2 or distance > 255) then
		task.delay(ttl, function()
			k.groundRing(g, fire, r, 0.55, 1.5)
		end)
		return
	end
	active += 1
	task.delay(FINISH, function()
		active = math.max(0, active - 1)
	end)
	local top = g - dir * 69 + Y * 226
	local final = g + Y * 21
	local function predict(t)
		return top:Lerp(final, path(t))
	end
	local host = k.anchor(C(g + Y * 3), ttl + 5.5)
	host.Name = "ZeniteSom"
	local shaft = Instance.new("PointLight", host)
	shaft.Range = 59
	shaft.Color = fire
	shaft.Brightness = 0
	shaft.Shadows = false
	shaft.Enabled = not low
	local shadow = {}
	for i = 1, low and 1 or 3 do
		shadow[i] = disk(g + Y * (0.06 + 0.012 * i), 2, 0.035, R(19, 12, 28), 1, ttl + 0.2)
	end
	local cam = if mine then direct(me, origin, g, dir, start, predict) else nil
	local grade = Instance.new("ColorCorrectionEffect", eye)
	grade.Name = "ZeniteTons"
	local bloom = Instance.new("BloomEffect", eye)
	bloom.Name = "ZeniteLuz"
	bloom.Intensity = 0
	bloom.Size = 35
	bloom.Threshold = 1.48
	local blur = Instance.new("BlurEffect", eye)
	blur.Name = "ZeniteFoco"
	blur.Size = 0
	for _, v in { grade, bloom, blur } do
		debris:AddItem(v, 8.25)
	end
	local reduced = gui.ReducedMotionEnabled or me:GetAttribute("Shake") == "Zero"
	local strength = if mine then 1 else math.clamp(1 - distance / 165, 0, 0.45)
	local shake = if reduced then 0 elseif me:GetAttribute("Shake") == "Metade" then 0.5 else 1
	local wind, roar
	local update
	local already = false
	local burst = false
	local stopped = false
	local clouds = {}
	for i = 1, if low then 5 else 10 do
		local a = i * tau / (if low then 5 else 10)
		local point = top + radial(a) * 58 - Y * (32 + math.sin(a * 3) * 8)
		local h = k.anchor(C(point), ttl + 1.3)
		local fog = k.emitter(
			k.at(h),
			k.TEX.smoke,
			ash,
			{
				Rate = 0,
				Speed = NumberRange.new(0),
				Lifetime = NumberRange.new(3.7, 4.7),
				Size = seq(0, 38, 0.2, 89, 1, 123),
				Transparency = seq(0, 1, 0.19, 0.28, 0.65, 0.47, 1, 1),
				LockedToPart = true,
				RotSpeed = NumberRange.new(-12, 12),
				LightEmission = 0,
				LightInfluence = 0.64,
			}
		)
		fog:Emit(3)
		clouds[i] = { h, point, radial(a) }
	end
	task.spawn(function()
		local ok, result = pcall(fireball, top, (final - top).Unit, 25, low, ttl)
		if ok then
			update = result
			if workspace:GetServerTimeNow() - start >= FALL then
				update(final, FALL, 1)
			end
		else
			warn("Zenite: ", result)
		end
	end)
	local function quiet()
		if wind then
			wind:Stop()
		end
		if roar then
			roar:Stop()
		end
	end
	local conn
	local function clean()
		if conn then
			conn:Disconnect()
		end
		quiet()
		if cam then
			cam.stop()
		end
		for _, v in { grade, bloom, blur } do
			v:Destroy()
		end
	end
	local function tickScene()
		local t = workspace:GetServerTimeNow() - start
		local after = t - FALL
		if t >= FINISH then
			clean()
			return
		end
		if cam and (not cine.Active or cine.Owner ~= cam.token or me:GetAttribute("MenuLocal") or workspace.CurrentCamera ~= eye or not cam.panel.Parent) then
			cam.stop()
			cam = nil
			strength = math.min(strength, 0.28)
		end
		local u = path(t)
		local pos = predict(t)
		if not already and t >= 1.15 and after < 0 then
			already = true
			k.ring(C(top - Y * 36), fire, 9, 103, 0.86, 2.8)
			k.ring(C(top - Y * 36), gold, 12, 72, 0.54, 1.4)
			k.flash(top - Y * 32, gold, 19)
			if t < 4.5 then
				wind = sound(host, "15674975792", 0.14, 0.56, true)
				roar = sound(host, "107073250463751", 0.09, 0.48, true)
			end
		end
		if t < 4.5 and not me:GetAttribute("SomOff") then
			if wind then
				wind.Volume = 0.12 + 0.33 * u
				wind.PlaybackSpeed = 0.58 + 0.69 * u
			end
			if roar then
				roar.Volume = 0.08 + 0.49 * u
				roar.PlaybackSpeed = 0.44 + 0.59 * u
			end
		elseif not stopped then
			quiet()
			stopped = true
		end
		if after < 0 then
			if update then
				update(pos, t, u)
			end
			local split = smooth((t - 1.83) / 0.87)
			for _, c in clouds do
				c[1].Position = c[2] + c[3] * split * 63
			end
			local shade = smooth((t - 3.52) / 1.07)
			for i, d in shadow do
				local width = (12 + shade * (r * 2.35)) * (1 - 0.16 * (i - 1))
				d.Size = V(0.035, width, width)
				d.CFrame = frame(g - dir * (1 - shade) * 10 + Y * (0.06 + 0.012 * i))
				d.Transparency = 1 - shade * (if low then 0.47 else 0.27)
			end
			shaft.Brightness = u ^ 4 * 5
			if cam and t >= 1.8 and t < 4.5 then
				cine.shake(shake * (0.075 + u * 0.26), 0.085)
			end
		elseif not burst then
			burst = true
			if update then
				update(final, FALL, 1)
			end
			for _, p in shadow do
				p:Destroy()
			end
			shaft.Brightness = 10
			k.tween(shaft, 0.59, { Brightness = 0 })
			if mine and me.Character and not reduced then
				moves.freeze(me.Character, 0.18)
			end
			boom(host, if mine then 1 else 0.64)
			if cam then
				cine.shake(2.3 * shake, 0.16)
			end
			task.spawn(blast, g, r, low)
			task.delay(0.16, function()
				if cam and cam.token == cine.Owner and cine.Active then
					cine.shake(0.91 * shake, 1.23)
				end
			end)
		end
		local dark = smooth(t / 0.91) * (1 - smooth((after - 0.16) / 2.68))
		local pulse = if after >= 0 then 1 - smooth(after / 0.18) else 0
		local tail = if after >= 0 then 1 - smooth(after / 1.22) else 0
		local flash = if reduced or low then 0.17 else 0.98
		grade.Brightness = strength * (-0.155 * dark + pulse * flash + tail * 0.09)
		grade.Contrast = strength * (0.16 * dark + 0.19 * tail)
		grade.Saturation = -0.24 * dark * strength
		grade.TintColor = R(255, 255, 255):Lerp(R(255, 183, 153), dark * strength * (1 - pulse))
		bloom.Intensity = if low or reduced then 0 else strength * (0.12 * dark + 0.78 * tail)
		blur.Size = if low or reduced then 0 else strength * 6 * pulse
	end
	conn = run.RenderStepped:Connect(function()
		local ok, err = pcall(tickScene)
		if not ok then
			clean()
			warn("Zenite: ", err)
		end
	end)
end
return VfxZenite
