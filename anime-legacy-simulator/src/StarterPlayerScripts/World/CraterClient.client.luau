--!strict
-- CraterClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > CraterClient
-- A parte da tela do buraco do meteoro: árvores, pedras e casas do lugar se despedaçam, o fundo fica em brasa e, depois de um
-- tempo, tudo volta aos poucos. O buraco em si e a colisão são do servidor (Crateras).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Cratera = require(Modules:WaitForChild("Cratera"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local Vfx = require(Modules:WaitForChild("Vfx"))
local Formas = require(Modules:WaitForChild("VfxFormas"))
local CraterEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CraterEffect") :: RemoteEvent
local kit = Vfx.kit
local V, rand = Vector3.new, Formas.rand
local FIRE, DARK, DUST = Color3.fromRGB(255, 104, 28), Color3.fromRGB(46, 32, 30), Color3.fromRGB(170, 146, 118)

-- pedaços do que foi destruído, com a cor e o material de cada peça
local function shatter(list: { BasePart }, ground: Vector3, radius: number, count: number)
	local bits: { any } = {}
	for i = 1, math.min(count, #list) do
		local src = list[math.random(1, #list)]
		if src.Transparency < 0.5 then
			local s = math.clamp(src.Size.Magnitude * 0.22, 0.8, 4)
			local p = kit.solid(Enum.PartType.Block, src.Material, src.Color, V(s * rand(0.5, 1), s * rand(0.4, 1.4), s * rand(0.5, 1)), src.CFrame, 3.2)
			local away = (src.Position - ground) * V(1, 0, 1)
			away = if away.Magnitude > 1 then away.Unit else V(1, 0, 0)
			table.insert(bits, { p = p, at = src.Position, v = away * radius * rand(0.7, 1.7) + V(0, rand(40, 95), 0), spin = V(rand(-6, 6), rand(-6, 6), rand(-6, 6)) })
		end
	end
	task.spawn(function()
		Formas.animate(3, function(k)
			local t = k * 3
			for _, b in ipairs(bits) do
				local at = b.at + b.v * t - V(0, 60 * t * t, 0)
				b.p.CFrame = CFrame.new(V(at.X, math.max(at.Y, ground.Y + 0.4 - math.max(0, t - 2.3) * 6), at.Z)) * CFrame.Angles(b.spin.X * t, b.spin.Y * t, b.spin.Z * t)
			end
		end)
	end)
end

local function embers(ground: Vector3, hole: number, depth: number, life: number)
	local bottom = ground - V(0, depth, 0)
	local pool = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, FIRE, V(0.3, hole * 0.6, hole * 0.6), CFrame.new(bottom + V(0, hole * 0.035, 0)) * CFrame.Angles(0, 0, math.pi / 2), life)
	kit.tween(pool, life * 0.8, { Color = DARK })
	local host = kit.anchor(CFrame.new(bottom + V(0, 2, 0)), life + 3)
	kit.light(host, FIRE, 40, life * 0.7, true)
	local smoke = kit.emitter(kit.at(host), kit.TEX.smoke, DARK, { Rate = 7, Lifetime = NumberRange.new(2.4, 4), Speed = NumberRange.new(5, 12), SpreadAngle = Vector2.new(22, 22),
		Size = kit.seq(0, hole * 0.2, 1, hole * 0.6), Transparency = kit.seq(0, 0.35, 0.5, 0.6, 1, 1), LightEmission = 0, LightInfluence = 1, RotSpeed = NumberRange.new(-20, 20) })
	task.delay(life * 0.6, function()
		smoke.Enabled = false
	end)
end

-- varredura: os pedaços do que foi arrancado giram e entram na esfera (atração)
local function suck(list: { BasePart }, center: Vector3, count: number)
	local bits: { any } = {}
	for _ = 1, math.min(count, #list) do
		local src = list[math.random(1, #list)]
		if src.Transparency < 0.5 then
			local s = math.clamp(src.Size.Magnitude * 0.16, 0.6, 2.4)
			local p = kit.solid(Enum.PartType.Block, src.Material, src.Color, V(s, s * rand(0.5, 1.3), s * rand(0.6, 1)), src.CFrame, 1.1)
			table.insert(bits, { p = p, from = V(src.Position.X, math.min(src.Position.Y, center.Y + 9), src.Position.Z), size = p.Size, late = rand(0, 0.3), spin = rand(3, 8) })
		end
	end
	task.spawn(function()
		Formas.animate(1, function(k)
			for _, b in ipairs(bits) do
				local t = math.clamp((k - b.late) / 0.7, 0, 1)
				local pull = t * t * t
				local turn = CFrame.Angles(0, pull * 4, 0) * ((b.from - center) * (1 - pull))
				b.p.CFrame = CFrame.new(center + turn + V(0, math.sin(t * math.pi) * 2.5, 0)) * CFrame.Angles(b.spin * t, b.spin * t * 1.3, 0)
				b.p.Size = b.size * math.max(0.05, 1 - pull)
			end
		end)
	end)
end

-- `widest` = varredura leve, sem buraco; `center` = para onde os pedaços são puxados (nil = voam para fora)
local function crater(ground: Vector3, hole: number, depth: number, scenery: number, widest: number?, center: Vector3?)
	local eye = workspace.CurrentCamera
	if not eye or (eye.CFrame.Position - ground).Magnitude > 900 then
		return -- longe demais para ver
	end
	local near = kit.visible(ground)
	local hidden: { { part: BasePart, was: number } } = {}
	local extras: { () -> () } = {} -- luz, fumaça, placa e desenho das peças que sumiram: apagam juntos e voltam juntos
	local function hide(p: BasePart)
		if p.LocalTransparencyModifier >= 1 then
			return
		end
		table.insert(hidden, { part = p, was = p.LocalTransparencyModifier })
		p.LocalTransparencyModifier = 1
		for _, d in ipairs(p:GetDescendants()) do
			if d:IsA("Decal") then
				local was = d.Transparency
				d.Transparency = 1
				table.insert(extras, function()
					d.Transparency = was
				end)
			elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("LayerCollector") then
				local item = d :: any
				if item.Enabled then
					item.Enabled = false
					table.insert(extras, function()
						item.Enabled = true
					end)
				end
			end
		end
	end
	local list = Cratera.pick(ground, scenery, true, widest)
	for _, p in ipairs(list) do
		hide(p)
	end
	-- enfeite que só agora chegou à tela (estava longe) não pode aparecer boiando no meio do buraco
	local links: { RBXScriptConnection } = {}
	for _, root in ipairs(if widest then {} else Cratera.roots()) do
		table.insert(links, root.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") and not d:IsA("UnionOperation") and math.max(d.Size.X, d.Size.Z) < 30 and ((d.Position - ground) * V(1, 0, 1)).Magnitude < scenery and math.abs(d.Position.Y - ground.Y) < 30 and not Cratera.keeps(d) then
				hide(d)
			end
		end))
	end
	if widest then
		if #hidden == 0 then
			return
		end
		if near then
			local fresh: { BasePart } = {} -- só o que caiu agora; o que um puxão de antes já levou não solta pedaço de novo
			for _, item in ipairs(hidden) do
				table.insert(fresh, item.part)
			end
			local few = if Graphics.Current.Effects <= 0.5 then 6 else 16
			if center then
				suck(fresh, center, few)
			else
				shatter(fresh, ground, scenery, few)
			end
			kit.dust(ground, scenery * 0.7, DUST)
		end
	elseif near then
		shatter(list, ground, scenery, if Graphics.Current.Effects <= 0.5 then 14 else 44)
		Formas.crater(ground, if hole > 0 then hole * 1.08 else scenery * 0.62, FIRE, Cratera.Life - 1, hole > 0)
		if hole > 0 then
			embers(ground, hole, depth, Cratera.Life)
		end
	end
	task.wait(Cratera.Life)
	local host = kit.anchor(CFrame.new(ground), Cratera.Close + 3)
	if not widest and kit.visible(ground) then -- poeira baixa cobre a volta do chão
		for i = 1, 8 do
			local a = i / 8 * 2 * math.pi
			kit.smoke(kit.at(host, V(math.cos(a), 0.05, math.sin(a)) * math.max(hole, 10) * 0.7), 5, 9, 4, Cratera.Close + 0.6, DUST)
		end
	end
	task.wait(Cratera.Close * 0.8)
	for _, link in ipairs(links) do
		link:Disconnect()
	end
	for step = 1, 12 do -- cada peça na sua vez, para não aparecer tudo de um golpe
		for i, item in ipairs(hidden) do
			if item.part.Parent then
				local k = math.clamp(step / 12 * 2 - (i % 7) / 7, 0, 1)
				item.part.LocalTransparencyModifier = 1 + (item.was - 1) * k
			end
		end
		task.wait(0.07)
	end
	for _, back in ipairs(extras) do
		back()
	end
end
CraterEffect.OnClientEvent:Connect(crater)
