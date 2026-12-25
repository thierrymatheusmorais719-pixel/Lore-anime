--!nonstrict
-- ImpactFx (ModuleScript) — ReplicatedStorage > Modules > ImpactFx
-- O acerto de cada golpe: brilho, estouro desenhado e faíscas da cor do elemento, cortes de luz, o inimigo piscando, uma pausa curtinha no golpe e um tranco
-- de câmera que perde força. No máximo 12 pontos de luz reaproveitados, então um grupo grande apanhando não derruba o FPS.
-- `new` recebe o que o ClientController empresta: som, tween, corte, anel, pausa e chão.

local ImpactFx = {}
local V, R = Vector3.new, Color3.fromRGB
local perfis = {
	-- pausa, amplitude, Hz, duração, partículas, tamanho do brilho
	Light = { 0.033, 0.085, 29, 0.105, 9, 1.8 },
	Rush = { 0.017, 0.05, 32, 0.075, 5, 1.2 },
	Medium = { 0.05, 0.17, 23, 0.145, 14, 2.5 },
	Heavy = { 0.095, 0.34, 17, 0.215, 21, 3.8 },
	Area = { 0.085, 0.26, 13, 0.30, 24, 4.3 },
	Block = { 0.017, 0.06, 34, 0.08, 6, 1.5 },
}
local tint = { Fire = R(255, 102, 44), Ice = R(90, 220, 255), Storm = R(183, 125, 255), Poison = R(150, 235, 68) }
function ImpactFx.new(api)
	local self = {}
	local pool = {}
	local folder = Instance.new("Folder") -- os 12 pontos de luz ficam guardados aqui e são reaproveitados
	folder.Name = "Impactos"
	folder.Parent = workspace
	local last = -1
	local now, peak, rate, duration = -1, 0, 0, 1
	local rng = Random.new()
	local function slot(t)
		for _, s in pool do
			if s.free <= t then
				return s
			end
		end
		if #pool >= 12 then
			return
		end
		local p = Instance.new("Part")
		p.Name = "Impacto"
		p.Anchored = true
		p.CastShadow = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.Neon
		p.Transparency = 1
		p.Shape = Enum.PartType.Ball
		p.Parent = folder
		local e = Instance.new("ParticleEmitter", p)
		e.Enabled = false
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.EmissionDirection = Enum.NormalId.Front
		e.SpreadAngle = Vector2.new(56, 56)
		e.Drag = 4
		e.LightEmission = 0.72
		e.LightInfluence = 0.1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45, 0.14), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(0.05, 1)
		local l = Instance.new("PointLight", p)
		l.Shadows = false
		l.Enabled = false
		local h = Instance.new("Highlight")
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.OutlineTransparency = 1
		h.Enabled = false
		h.Parent = folder
		local s = { part = p, spark = e, lamp = l, mark = h, free = 0 }
		table.insert(pool, s)
		return s
	end
	function self:offset()
		local t = os.clock() - now
		if t >= duration then
			return Vector3.zero
		end
		local a = t * rate * math.pi * 2
		return V(math.sin(a), math.sin(a * 0.79) * 0.72, math.sin(a * 0.53) * 0.28) * peak * (1 - t / duration) ^ 2
	end
	function self:wind(pos, big)
		api.sound("CorteAr", pos, big and 0.47 or 0.32, rng:NextNumber(0.94, 1.06))
	end
	function self:hit(x)
		local t = os.clock()
		local pos = x.pos
		local cam = workspace.CurrentCamera
		if not cam or not pos then
			return
		end
		local distance = (cam.CFrame.Position - pos).Magnitude
		if distance > 145 then
			return
		end
		local low = api.low() or distance > 68
		local q = perfis[x.profile] or perfis.Light
		local tone = if x.profile == "Block" then R(115, 222, 255) elseif x.crit then R(255, 167, 49) else tint[x.element] or x.color or R(255, 218, 145)
		if t - last >= 0.075 then
			last = t
			if x.profile ~= "Block" then
				api.sound(if x.crit or q[1] >= 0.067 then "Peso" else "Toque", pos, 0.62, rng:NextNumber(0.97, 1.03))
			end
			if not x.received then
				api.freeze(if x.crit then q[1] * 1.3 else q[1], x.target)
			end
			if t - now >= duration or q[2] >= peak * 0.65 then
				now, peak, rate, duration = t, q[2], q[3], q[4]
			end
		end
		local s = slot(t)
		if not s then
			return
		end
		s.free = t + 0.54
		local n = x.normal or Vector3.yAxis
		if n.Magnitude < 0.001 then
			n = Vector3.yAxis
		end
		n = n.Unit
		local p, e, h, l = s.part, s.spark, s.mark, s.lamp
		local drawn = api.pop and api.pop(pos + n * 0.8, tone, q[6] * (if x.crit then 3.4 else 2.5), if q[1] >= 0.067 then 0.32 else 0.22)
		p.Size = V(0.12, 0.12, 0.12)
		p.CFrame = CFrame.lookAt(pos, pos + n, if math.abs(n.Y) > 0.96 then Vector3.xAxis else Vector3.yAxis)
		p.Color = tone:Lerp(Color3.new(1, 1, 1), 0.72)
		p.Transparency = if low or drawn then 0.6 else 0.14 -- com o estouro desenhado, a bola de luz fica fraca
		local size = q[6] * (if x.crit then 1.25 else 1)
		api.tween(p, if low then 0.033 else 0.05, { Size = V(size, size, size), Transparency = 1 })
		if x.target and x.target.Parent then
			h.Adornee = x.target
			h.FillColor = p.Color
			h.FillTransparency = 0.26
			h.Enabled = true
			api.tween(h, 0.10, { FillTransparency = 1 })
		end
		e.Color = ColorSequence.new(p.Color, tone)
		e.Lifetime = NumberRange.new(0.18, 0.45)
		e.Speed = NumberRange.new(12, 31)
		e.Acceleration = V(0, if x.element == "Fire" then 32 elseif x.element == "Poison" then 6 elseif x.element == "Ice" then -96 else -56, 0)
		e:Emit(if low then 3 else q[5])
		if not low then
			if #pool <= 12 and table.find(pool, s) <= 3 then
				l.Color = tone
				l.Range = 7 + size
				l.Brightness = 1.55
				l.Enabled = true
				api.tween(l, 0.135, { Brightness = 0 })
			end
			local side = p.CFrame.RightVector
			local up = p.CFrame.UpVector
			for j = 1, if x.crit then 4 else 2 do
				local a = j * math.pi / (if x.crit then 4 else 2) + 0.44
				api.cut(pos, side * math.cos(a) + up * math.sin(a), size * (if j % 2 == 0 then 2.4 else 1.4), 0.16, tone, 0.145)
			end
			if size >= 3 then
				api.ring(p.CFrame * CFrame.Angles(math.pi / 2, 0, 0), tone, 0.4, size * 1.8, 0.27, 0.23)
				if api.ground then
					api.ground(pos, tone, size)
				end
			end
		end
		task.delay(0.16, function()
			if s.free ~= t + 0.54 then
				return
			end
			h.Enabled = false
			h.Adornee = nil
			l.Enabled = false
		end)
	end
	return self
end
return ImpactFx
