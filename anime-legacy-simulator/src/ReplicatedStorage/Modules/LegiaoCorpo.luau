--!strict
-- LegiaoCorpo (ModuleScript) — ReplicatedStorage > Modules > LegiaoCorpo
-- Corpo dos guerreiros da Legião do Crepúsculo. O servidor move uma peça invisível por guerreiro (Workspace.Legiao); aqui cada cliente
-- monta a escultura, anima junta por junta e solta os efeitos do golpe na hora certa. Longe da câmera o corpo é guardado e não custa nada.

local RunService = game:GetService("RunService")
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local LegiaoConfig = require(script.Parent:WaitForChild("LegiaoConfig"))
local LegiaoPoses = require(script.Parent:WaitForChild("LegiaoPoses"))
local VfxRegente = require(script.Parent:WaitForChild("VfxRegente"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rad, exp = Vector3.new, math.rad, math.exp

local LegiaoCorpo = {}
type Pose = LegiaoPoses.Pose
type Limb = { part: BasePart, name: string, parent: string?, joint: Vector3, offset: CFrame }
type Body = {
	kind: string, info: LegiaoConfig.Unit, key: BasePart, model: Model?, limbs: { Limb }, parts: { BasePart }, frames: { CFrame }, at: Vector3, yaw: number, speed: number, stride: number, born: number,
	pose: Pose, from: Pose, blendAt: number, move: number, moveAt: number, hits: number, aim: Vector3, leaving: number?, diveAt: number, diveFrom: Vector3, trail: Trail?, emitters: { ParticleEmitter }, seed: number, swordLanded: boolean, building: boolean, shown: number,
}
-- o que quem usa o módulo empresta: som e tremor com distância
export type Stage = { noise: (pos: Vector3, name: string, volume: number, pitch: number) -> (), rumble: (pos: Vector3, power: number, time: number, reach: number) -> (), impact: (pos: Vector3) -> () }
local stage: Stage = { noise = function() end, rumble = function() end, impact = function() end }

local bodies: { [Instance]: Body } = {}
local cfs: { [string]: CFrame } = {}
-- comprimento da arma a partir da mão: ponta e começo do fio, para o rastro
local BLADE: { [string]: { number } } = { Sentinela = { 4.3, 0.6 }, Baluarte = { 5.4, 2.8 }, Augure = { 3.9, 1.2 }, Vesper = { 5.3, 1 } }
local HAND = V(1.2, 2.72, -0.02)
local LIMB_GLOW: { [string]: boolean } = { UpperGlow = true, ForeGlow = true, ShinGlow = true }
local HALO_SPIN: { [string]: number } = { Vesper = 14, Augure = -38 } -- graus por segundo do anel das costas
local LEGS = { "LThigh", "RThigh", "LShin", "RShin" }
local DEEP = 8 -- quanto o corpo fica abaixo do chão antes de subir

function LegiaoCorpo.preload()
	VfxRegente.preload()
	for kind in pairs(LegiaoConfig.Units) do
		SeaMesh.pieces("Legiao" .. kind)
		task.wait()
	end
end

local function heading(cf: CFrame): number -- para que lado olha, em volta do eixo Y
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end
local function turn(a: Vector3): CFrame
	return CFrame.fromOrientation(rad(a.X), rad(a.Y), rad(a.Z))
end

local function build(b: Body)
	local pieces = SeaMesh.pieces("Legiao" .. b.kind)
	if b.model or not b.key.Parent or not bodies[b.key] then
		return
	end
	local scale = b.info.Scale
	local model = Instance.new("Model")
	model.Name = "Legiao" .. b.kind
	local order = {}
	for name, piece in pairs(pieces) do
		table.insert(order, { name = name, piece = piece })
	end
	table.sort(order, function(x, y)
		return x.piece.order < y.piece.order
	end)
	for _, o in ipairs(order) do
		local name, piece = o.name, o.piece
		if not Graphics.Current.Shadows and LIMB_GLOW[string.sub(name, 2)] then
			continue -- gráfico baixo: só o peito, os olhos e a arma acendem
		end
		local part = SeaMesh.clone(piece, scale, model)
		part.Name = name
		local glow = string.find(name, "Glow") ~= nil
		part.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Reflectance = if glow then 0 elseif name == "Cape" then 0 else 0.06
		part.CastShadow = not glow and Graphics.Current.Shadows
		local parent, joint = piece.parent, piece.joint
		if name == "Weapon" or name == "WeaponGlow" then
			parent, joint = "RFore", HAND
		elseif name == "Shield" or name == "ShieldGlow" then
			parent, joint = "LFore", HAND * V(-1, 1, 1)
		end
		-- peças soltas (arma e escudo) já vêm com a pegada na origem; as do corpo vêm nas medidas do corpo inteiro
		local held = parent == "RFore" and joint == HAND or parent == "LFore" and piece.parent == nil
		table.insert(b.limbs, { part = part, name = name, parent = parent, joint = joint * scale, offset = CFrame.new((if held then piece.center else piece.center - joint) * scale) })
		table.insert(b.parts, part)
		if name == "Weapon" and BLADE[b.kind] then
			local reach = BLADE[b.kind]
			local shift = -piece.center
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = kit.at(part, (shift + V(0, 0, -reach[1])) * scale), kit.at(part, (shift + V(0, 0, -reach[2])) * scale)
			trail.Color, trail.Transparency = ColorSequence.new(VfxRegente.Violet, VfxRegente.Dusk), kit.seq(0, 0.15, 0.5, 0.5, 1, 1)
			trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.MinLength = 0.28, 0.6, 0, 0.05
			trail.Enabled = false
			trail.Parent = part
			b.trail = trail
			table.insert(b.emitters, kit.emitter(part, TEX.energy, VfxRegente.Violet, { Rate = 6, Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(0, 1), Acceleration = V(0, 7, 0), Size = kit.seq(0, 0.5 * scale, 1, 0), Transparency = kit.seq(0, 0.5, 1, 1), LightEmission = 1 }))
		elseif name == "Torso" then
			local rich = b.kind == "Vesper"
			-- fogo de sombra: fumaça preta por trás e línguas roxas que lambem a armadura
			table.insert(b.emitters, kit.emitter(part, TEX.smoke, VfxRegente.Dusk, { Rate = if rich then 14 else 8, Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(0.5, 2), Acceleration = V(0, 5, 0), Size = kit.seq(0, 1.1 * scale, 1, 2.6 * scale), Transparency = kit.seq(0, 1, 0.3, 0.6, 1, 1), LightEmission = 0, LightInfluence = 0.5, ZOffset = -1.2 }))
			table.insert(b.emitters, kit.emitter(part, TEX.energy, VfxRegente.Royal, { Rate = if rich then 12 else 7, Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(1, 3), Acceleration = V(0, 9, 0), Size = kit.seq(0, 0.9 * scale, 0.4, 1.2 * scale, 1, 0), Transparency = kit.seq(0, 1, 0.25, 0.45, 1, 1), LightEmission = 0.8, ZOffset = -0.9 }))
			table.insert(b.emitters, kit.emitter(part, TEX.glow, VfxRegente.Violet, { Rate = if rich then 9 else 4, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(1, 4), Acceleration = V(0, 5, 0), Size = kit.seq(0, 0.2, 1, 0), LightEmission = 1, Brightness = 2 }))
		elseif name == "EyesGlow" then -- os olhos riscam o ar quando o guerreiro se mexe
			for side = -1, 1, 2 do
				local x = piece.size.X * 0.34 * side
				local streak = Instance.new("Trail")
				streak.Attachment0, streak.Attachment1 = kit.at(part, V(x, 0.06, 0) * scale), kit.at(part, V(x, -0.06, 0) * scale)
				streak.Color, streak.Transparency = ColorSequence.new(VfxRegente.Pale, VfxRegente.Violet), kit.seq(0, 0.1, 0.4, 0.45, 1, 1)
				streak.WidthScale = kit.seq(0, 1, 1, 0)
				streak.Lifetime, streak.LightEmission, streak.LightInfluence, streak.MinLength, streak.FaceCamera = 0.38, 1, 0, 0.04, true
				streak.Parent = part
			end
		end
	end
	b.frames = table.create(#b.parts)
	b.model = model
	model.Parent = workspace:FindFirstChild("LocalFx") or workspace
end

local function numbers(text: any): { number }
	local out = {}
	for s in string.gmatch(tostring(text), "[^;]+") do
		table.insert(out, tonumber(s) or 0)
	end
	return out
end

local function snapshot(b: Body, now: number)
	table.clear(b.from)
	for name, value in pairs(b.pose) do
		if name ~= "Spin" then
			b.from[name] = value
		end
	end
	b.blendAt = now
end

local function add(key: Instance)
	local kind = key.Name
	local info = LegiaoConfig.Units[kind]
	if not key:IsA("BasePart") or not info or bodies[key] then
		return
	end
	local born = key:GetAttribute("Born")
	local yaw = heading(key.CFrame)
	local now = workspace:GetServerTimeNow()
	local b: Body = {
		kind = kind, info = info, key = key, model = nil, limbs = {}, parts = {}, frames = {}, at = key.Position, yaw = yaw, speed = 0, stride = 0, born = if type(born) == "number" then born else now, pose = {}, from = {}, blendAt = 0,
		move = 0, moveAt = 0, hits = 0, aim = key.Position, leaving = nil, diveAt = 0, diveFrom = key.Position, trail = nil, emitters = {}, seed = math.random() * 20, swordLanded = false, building = false, shown = 1,
	}
	bodies[key] = b
	key:GetAttributeChangedSignal("Act"):Connect(function()
		local n = numbers(key:GetAttribute("Act"))
		snapshot(b, workspace:GetServerTimeNow())
		b.move, b.moveAt, b.hits, b.aim = n[1] or 0, n[2] or 0, 0, V(n[3] or 0, n[4] or 0, n[5] or 0)
	end)
	key:GetAttributeChangedSignal("Dive"):Connect(function()
		local n = numbers(key:GetAttribute("Dive"))
		b.diveAt, b.diveFrom, b.move = n[1] or 0, V(n[2] or 0, n[3] or 0, n[4] or 0), 0
		VfxRegente.gate(b.diveFrom, 2.6 * info.Scale, 0.1)
		task.defer(function() -- a peça já está no lugar novo
			VfxRegente.gate(key.Position, 3 * info.Scale, 0.35)
		end)
	end)
	key:GetAttributeChangedSignal("Leaving"):Connect(function()
		snapshot(b, workspace:GetServerTimeNow())
		b.leaving = workspace:GetServerTimeNow()
		b.move = 0
		VfxRegente.gate(b.at, 3 * info.Scale, 0.4)
		VfxRegente.dissolve(b.at, 6.6 * info.Scale)
	end)
	if now - b.born < 1.5 then
		local big = kind == "Vesper"
		VfxRegente.gate(b.at, (if big then 6 else 3.4) * info.Scale, if big then 1.7 else 0.7, true)
		stage.noise(b.at, if big then "RegenteEclipse" else "RegentePortal", if big then 0.9 else 0.4, 0.95 + math.random() * 0.1)
		if big then
			stage.rumble(b.at, 0.9, 1.2, 130)
		end
	end
end

local function drop(key: Instance)
	local b = bodies[key]
	bodies[key] = nil
	if b and b.model then
		b.model:Destroy()
	end
end

-- quanto o corpo está fora do chão (0 = todo embaixo, 1 = em pé no lugar)
local function risen(b: Body, now: number): number
	local span = if b.kind == "Vesper" then 1.4 else b.info.Rise * 0.62
	local k = math.clamp((now - b.born) / span, 0, 1)
	return 1 - (1 - k) ^ 2.2
end

local function pose(b: Body, now: number)
	local into, info = b.pose, b.info
	local rest = LegiaoPoses.Rest[b.kind]
	local age = now - b.born
	if b.leaving then
		table.clear(into)
		for name, value in pairs(LegiaoPoses.Leave) do
			into[name] = value
		end
	elseif age < info.Rise then
		local keys = LegiaoPoses.Rise[b.kind]
		LegiaoPoses.sample(keys, age / info.Rise, rest, math.max(0.02, 1 - keys[#keys].At), into)
	else
		local move = info.Moves[b.move]
		local t = now - b.moveAt
		if move and t < move.Time then
			local keys = LegiaoPoses.Moves[b.kind][b.move]
			LegiaoPoses.sample(keys, t, rest, math.max(0.05, move.Time - keys[#keys].At), into)
		else
			if b.move ~= 0 then
				b.move = 0
			end
			LegiaoPoses.motion(b.kind, now + b.seed, b.stride, math.clamp(b.speed / (info.Speed * 0.8), 0, 1), into)
		end
	end
	local k = (now - b.blendAt) / 0.13
	if k < 1 then -- saída macia da pose anterior
		for name, old in pairs(b.from) do
			into[name] = old:Lerp(into[name] or Vector3.zero, LegiaoPoses.smooth(k))
		end
	end
end

-- acertos: efeito, som e tremor no instante em que o servidor dá o dano
local function strikes(b: Body, now: number)
	local move = b.info.Moves[b.move]
	if not move then
		if b.trail and b.trail.Enabled then
			b.trail.Enabled = false
		end
		return
	end
	local t = now - b.moveAt
	local cutting = false
	for i, at in ipairs(move.Hits) do
		cutting = cutting or (t > at - 0.16 and t < at + 0.07)
		if i > b.hits and t >= at then
			b.hits = i
			if t < at + 0.35 then
				local face = CFrame.new(b.at) * CFrame.Angles(0, b.yaw, 0)
				VfxRegente.strike(b.kind, b.move, i, face, b.aim, b.info.Scale)
				if move.Heavy and i == #move.Hits then
					stage.noise(b.at, "Slam", if b.kind == "Vesper" then 0.8 else 0.45, 0.8)
					stage.rumble(b.at, if b.kind == "Vesper" then 1.5 else 0.7, 0.35, 90)
					if b.kind == "Vesper" and b.move >= 4 then
						stage.impact(b.at)
					end
				else
					stage.noise(b.at, if b.kind == "Punho" then "Peso" elseif b.kind == "Augure" and b.move == 1 then "RegentePortal" else "RegenteCorte", if b.kind == "Vesper" then 0.6 else 0.32, 0.92 + math.random() * 0.16)
				end
			end
		end
	end
	if b.trail and b.trail.Enabled ~= cutting then
		b.trail.Enabled = cutting
	end
end

local function solve(b: Body, now: number)
	local scale, p = b.info.Scale, b.pose
	local up = 0
	if b.leaving then
		up = -DEEP * 0.45 * math.clamp((now - b.leaving) / LegiaoConfig.LeaveTime, 0, 1) ^ 2
	else
		up = -DEEP * (1 - risen(b, now))
		local dive = now - b.diveAt
		if dive < 0.4 then
			up = if dive < 0.12 then -DEEP * (dive / 0.12) ^ 2 else -DEEP * (1 - (dive - 0.12) / 0.28) ^ 2
		end
	end
	local ground = if now - b.diveAt < 0.12 then b.diveFrom else b.at
	if b.kind == "Augure" then -- as pernas ficam dentro do manto
		for _, name in ipairs(LEGS) do
			p[name] = (p[name] or Vector3.zero) * 0.15
		end
	end
	local lift = (p.Up or Vector3.zero) + (p.Move or Vector3.zero)
	local base = CFrame.new(ground + V(0, up * scale, 0)) * CFrame.Angles(0, b.yaw + rad((p.Spin or Vector3.zero).Y), 0) * CFrame.new(lift * scale)
	table.clear(cfs)
	local flying: CFrame? = nil
	if b.kind == "Vesper" and now - b.born < 1.55 then -- o montante ainda está caindo do eclipse
		local k = math.clamp((now - b.born) / 1.55, 0, 1)
		flying = CFrame.new(ground + V(0, 8.4 * scale + 64 * (1 - k ^ 3), 0)) * CFrame.Angles(0, b.yaw + (1 - k) * 9, 0) * CFrame.Angles(rad(90), 0, 0)
	end
	for i, l in ipairs(b.limbs) do
		local name = l.name
		local cf: CFrame
		if flying and (name == "Weapon" or name == "WeaponGlow") then
			cf = flying
		elseif not l.parent then
			cf = base * CFrame.new(l.joint) * turn(p[name] or Vector3.zero)
		else
			local parent = cfs[l.parent] or base
			local key = if name == "WeaponGlow" then "Weapon" elseif name == "ShieldGlow" then "Shield" else name
			local origin = cfs["@" .. l.parent]
			local angle = p[key] or Vector3.zero
			if name == "Cape" then -- pano cai pelo peso: o tronco inclinado só leva um pouco dele junto
				local lean = (p.Torso or Vector3.zero).X
				angle = V(math.clamp(angle.X * 0.5 + lean * 0.3, -58, 4) - lean, 0, angle.Z)
			end
			if (name == "Halo" or name == "HaloGlow") and HALO_SPIN[b.kind] then
				angle = V(0, 0, (now * HALO_SPIN[b.kind]) % 360)
			end
			cf = parent * CFrame.new(l.joint - (if origin then origin.Position else Vector3.zero)) * turn(angle)
		end
		cfs[name], cfs["@" .. name] = cf, CFrame.new(l.joint)
		b.frames[i] = cf * l.offset
	end
end

RunService.RenderStepped:Connect(function(dt: number)
	if next(bodies) == nil then
		return
	end
	local now = workspace:GetServerTimeNow()
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local far = math.min(Graphics.Current.Far, 300)
	for key, b in pairs(bodies) do
		if not key.Parent then
			drop(key)
			continue
		end
		local goal = (key :: BasePart).Position
		local old = b.at
		local gap = goal - old
		if gap.Magnitude > 14 or now - b.diveAt < 0.12 then
			b.at = goal
			old = goal
		else
			b.at = old + gap * (1 - exp(-dt * 13)) -- o servidor manda dez posições por segundo; aqui vira movimento contínuo
		end
		local moved = ((b.at - old) * V(1, 0, 1)).Magnitude
		b.speed += (moved / math.max(dt, 0.001) - b.speed) * (1 - exp(-dt * 10))
		b.stride = (b.stride + moved / (1.55 * b.info.Scale)) % (math.pi * 2)
		local yaw = heading((key :: BasePart).CFrame)
		b.yaw += ((yaw - b.yaw + math.pi) % (math.pi * 2) - math.pi) * (1 - exp(-dt * 14))
		if (b.at - eye).Magnitude > far then
			if b.model and b.model.Parent then
				b.model.Parent = nil -- longe demais: guarda o corpo
			end
			continue
		end
		if not b.model then
			if not b.building then
				b.building = true
				task.spawn(build, b)
			end
			continue
		end
		if not b.model.Parent then
			b.model.Parent = workspace:FindFirstChild("LocalFx") or workspace
		end
		pose(b, now)
		strikes(b, now)
		solve(b, now)
		workspace:BulkMoveTo(b.parts, b.frames, Enum.BulkMoveMode.FireCFrameChanged)
		if b.kind == "Vesper" and not b.swordLanded and now - b.born >= 1.55 then
			b.swordLanded = true
			if now - b.born < 2 then
				kit.sparks(b.at + V(0, 8.4 * b.info.Scale, 0), VfxRegente.Pale, 26, 34)
				kit.groundRing(b.at + V(0, 0.1, 0), VfxRegente.Violet, 9, 0.45, 0.6)
				stage.noise(b.at, "RegenteLamina", 0.9, 0.9)
				stage.rumble(b.at, 1.3, 0.3, 120)
			end
		end
		local show = if b.leaving then 1 - math.clamp((now - b.leaving) / LegiaoConfig.LeaveTime, 0, 1) else 1
		if show ~= b.shown then
			b.shown = show
			for _, part in ipairs(b.parts) do
				part.Transparency = 1 - show
			end
			for _, e in ipairs(b.emitters) do
				e.Enabled = false
			end
		end
	end
end)

function LegiaoCorpo.start(tools: Stage)
	stage = tools
	task.spawn(function()
		local folder = workspace:WaitForChild(LegiaoConfig.Folder)
		folder.ChildAdded:Connect(add)
		folder.ChildRemoved:Connect(drop)
		for _, key in ipairs(folder:GetChildren()) do
			add(key)
		end
	end)
end
-- quantos corpos estão montados agora (testes)
function LegiaoCorpo.count(): number
	local n = 0
	for _, b in pairs(bodies) do
		n += if b.model then 1 else 0
	end
	return n
end

return LegiaoCorpo
