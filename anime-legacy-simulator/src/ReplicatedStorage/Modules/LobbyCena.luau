--!strict
-- LobbyCena (ModuleScript) — ReplicatedStorage > Modules > LobbyCena
-- O Santuário das Nove Marés, a cena 3D da tela inicial: o portal, a água, os faróis, a baleia e o personagem do jogador, com a
-- câmera e a luz. Tudo é criado só na tela de quem está no menu e apagado ao entrar no jogo. As malhas vêm de SeaMeshes.Lobby
-- (tools/fauna/lobby.py). Quem abre, move a cada quadro (step) e fecha é o MainMenu. No gráfico Baixo saem reflexo, baleia e luzes.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Modules = script.Parent
local CrewConfig = require(Modules:WaitForChild("CrewConfig"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local LobbyConfig = require(Modules:WaitForChild("LobbyConfig"))
local LobbyPose = require(Modules:WaitForChild("LobbyPose"))
local Olhar = require(Modules:WaitForChild("Olhar"))
local Scenery = require(Modules:WaitForChild("Scenery"))
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))
local SeaPose = require(Modules:WaitForChild("SeaPose"))
local kit = require(Modules:WaitForChild("Vfx")).kit

local LobbyCena = {}
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi = math.sin, math.cos, math.pi
local TEX, seq = kit.TEX, kit.seq
local C = LobbyConfig.Colors
local PLACE: CFrame = LobbyConfig.Place
local R = LobbyConfig.Radius
local FLOOR: Vector3 = LobbyConfig.Floor
local NEON = Enum.Material.Neon

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

export type Cena = {
	step: (dt: number) -> (), -- move a cena e a câmera
	shot: (name: string) -> (), -- leva a câmera até outra tomada
	hero: (cheer: boolean) -> (), -- refaz o personagem (herói ou faixa mudou)
	leave: (inside: () -> (), done: () -> ()) -> (), -- entra no portal: `inside` no clarão, `done` quando a câmera chega ao jogo
	close: () -> (),
	avatar: () -> Model?,
	folder: Folder,
}

--------------------------------------------------------------------------------
-- O PERSONAGEM: cópia do avatar do jogador, parada no lugar (só a pose se mexe)
--------------------------------------------------------------------------------
local DROP: { [string]: boolean } = { Script = true, LocalScript = true, BillboardGui = true, Highlight = true, Sound = true, ForceField = true, Tool = true, ProximityPrompt = true, ClickDetector = true, AlignPosition = true, AlignOrientation = true, LinearVelocity = true, BodyVelocity = true, BodyGyro = true }
type Tail = { weld: Weld, base: CFrame, phase: number }
type Avatar = { model: Model, root: BasePart, stand: number, tails: { Tail }, r15: boolean, sampleAt: number }

local function copyOf(player: Player): Avatar?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local first = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not hum or not first or not first:IsA("BasePart") or not char:FindFirstChild("Head") then
		return nil
	end
	local was = char.Archivable
	char.Archivable = true
	local model = char:Clone()
	char.Archivable = was
	if not model then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local mind = model:FindFirstChildOfClass("Humanoid")
	if not root or not mind then
		model:Destroy()
		return nil
	end
	local tails: { Tail } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if DROP[d.ClassName] then
			d:Destroy() -- a cópia não roda script, não faz som e não tem nome em cima
		elseif d:IsA("BasePart") then
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.Anchored = d == root
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Weld") and d.Parent and d.Parent.Name == "Gola" and (d.Parent :: BasePart).Size.Y > 1 then
			table.insert(tails, { weld = d, base = d.C0, phase = #tails * 1.4 }) -- as pontas da faixa voam ao vento
		end
	end
	mind.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	mind.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	mind.BreakJointsOnDeath, mind.RequiresNeck = false, false
	mind.EvaluateStateMachine = false
	model.Name = "Personagem"
	local r15 = mind.RigType == Enum.HumanoidRigType.R15
	local stand = root.Size.Y / 2 + (if r15 then mind.HipHeight else 2 * root.Size.Y / 2)
	return { model = model, root = root, stand = stand, tails = tails, r15 = r15 or HeroMoves.r6(model), sampleAt = os.clock() }
end

--------------------------------------------------------------------------------
-- A CENA
--------------------------------------------------------------------------------
type Mover = { part: BasePart, base: CFrame, offset: CFrame, move: (t: number) -> CFrame }

function LobbyCena.open(player: Player): Cena
	local folder = Instance.new("Folder")
	folder.Name = "Santuario"
	local still = GuiService.ReducedMotionEnabled
	local level = Graphics.Current
	local rich, fine = level.Lights, level.Effects >= 1
	local amount = level.Effects * (if player:GetAttribute("FxLow") then 0.5 else 1)
	local closed = false
	local clock, rush = 0, 1 -- `rush`: rapidez do redemoinho
	local spin = 0
	local movers: { Mover } = {}
	local glows: { { part: BasePart, base: number, wave: number, speed: number, phase: number } } = {}
	local lights: { { light: PointLight, base: number, phase: number } } = {}

	local function host(at: Vector3, size: Vector3?, name: string?): Part
		local p = Instance.new("Part")
		p.Name = name or "Ponto"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size = size or V(0.2, 0.2, 0.2)
		p.Transparency = 1
		p.CFrame = PLACE * CF(at)
		p.Parent = folder
		return p
	end
	local function lamp(at: Vector3, color: Color3, range: number, power: number, always: boolean?): PointLight?
		if not rich and not always then
			return nil
		end
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = color, range, power
		l.Parent = host(at)
		table.insert(lights, { light = l, base = power, phase = #lights * 1.7 })
		return l
	end
	local function dust(at: Instance, texture: string, color: Color3, props: { [string]: any }): ParticleEmitter
		local e = kit.emitter(at, texture, color, props)
		e.Rate *= amount
		return e
	end

	-- água: um espelho escuro. Por baixo dela, uma cópia do portal de cabeça para baixo faz o reflexo
	local water = host(V(0, LobbyConfig.Water - 0.5, 0), V(2000, 1, 2000), "Agua")
	water.Material, water.Color, water.Reflectance, water.Transparency = Enum.Material.SmoothPlastic, Color3.fromRGB(10, 38, 66), 0.12, if fine then 0.32 else 0
	local bed = host(V(0, -96, 0), V(2000, 1, 2000), "Fundo")
	bed.Material, bed.Color, bed.Transparency = Enum.Material.SmoothPlastic, Color3.fromRGB(4, 12, 26), 0

	local function put(name: string, at: CFrame, scale: number, move: ((t: number) -> CFrame)?): BasePart?
		local piece = SeaMesh.pieces("Lobby")[name]
		if closed or not piece then
			return nil
		end
		local part, offset = SeaMesh.clone(piece, scale, folder)
		part.Name = "Lobby" .. name
		part.CastShadow = false
		part.CFrame = PLACE * at * offset
		if move and not still then
			table.insert(movers, { part = part, base = PLACE * at, offset = offset, move = move })
		end
		return part
	end
	local function shine(part: BasePart?, base: number, wave: number, speed: number, phase: number)
		if part then
			part.Material = NEON
			part.Transparency = base
			table.insert(glows, { part = part, base = base, wave = wave, speed = speed, phase = phase })
		end
	end

	local center: Vector3 = LobbyConfig.Portal
	local function gate(at: CFrame, copy: boolean)
		local dim = if copy then 0.35 else 0
		put("Aro", at, 1)
		shine(put("Runas", at, 1), dim, 0.28, 1.6, 0)
		shine(put("Poco", at, 1), dim, 0, 0, 0)
		if not copy then
			shine(put("Mare1", at, 1, function()
				return ANG(0, 0, spin * 0.22)
			end), 0.3, 0.12, 0.9, 1)
		end
		shine(put("Mare2", at, 1, function(t)
			return CF(0, 0, sin(t * 0.9) * 0.4) * ANG(0, 0, spin * 0.4)
		end), 0.12 + dim, 0.1, 1.3, 2)
		shine(put("Mare3", at, 1, function(t)
			return CF(0, 0, sin(t * 1.3 + 1) * 0.5) * ANG(0, 0, spin * 0.66)
		end), dim, 0.18, 2.1, 0)
	end

	-- reserva: se o Roblox não liberar malhas criadas pelo jogo, o portal e o piso são montados com peças comuns
	local function plain()
		local function block(at: CFrame, size: Vector3, color: Color3, glow: number?, round: boolean?): Part
			local p = host(Vector3.zero, size, "Reserva")
			p.CFrame, p.Color, p.Transparency = PLACE * at, color, 0
			p.Material = if glow then NEON else Enum.Material.Slate
			if round then
				p.Shape = Enum.PartType.Cylinder
			end
			if glow then
				shine(p, glow, 0.15, 1.6, 0)
			end
			return p
		end
		local flat = ANG(0, 0, pi / 2) -- cilindro deitado
		for i = 0, 35 do
			local a = i / 36 * 2 * pi
			local spot = CF(center) * ANG(0, 0, a)
			block(spot * CF(R + 3, 0, 0), V(5.4, (R + 6) * 2 * pi / 36, 7), if i % 4 == 0 then C.Gold:Lerp(C.Night, 0.35) else Color3.fromRGB(66 + i % 3 * 12, 78 + i % 3 * 12, 104 + i % 3 * 12))
			block(spot * CF(R, 0, -1), V(0.8, R * 2 * pi / 36 + 0.2, 4), C.Teal, 0)
		end
		block(CF(center) * ANG(0, pi / 2, 0), V(0.6, R * 2, R * 2), Color3.fromRGB(24, 84, 150), 0.1, true) -- o redemoinho de partículas gira na frente
		for i = 0, 3 do
			block(CF(0, -3 + i * 1.6, 0) * flat, V(1.7, 56 - i * 8, 56 - i * 8), Color3.fromRGB(70 + i * 10, 84 + i * 10, 112 + i * 10), nil, true)
		end
		block(CF(FLOOR - V(0, 1.9, 0)) * flat, V(3.7, 26, 26), Color3.fromRGB(74, 88, 116), nil, true)
		block(CF(FLOOR - V(0, 1.02, 0)) * flat, V(2.02, 21, 21), C.Teal, 0.2, true)
		block(CF(FLOOR - V(0, 1, 0)) * flat, V(2.04, 20.4, 20.4), Color3.fromRGB(92, 106, 134), nil, true)
		for n = 1, 8 do
			block(CF(sin(n * 1.9) * 1.6, -0.9, -95 + (n - 1) * 8.6) * ANG(0, n * 1.1, 0) * flat, V(0.9, 6, 6), Color3.fromRGB(66, 78, 104), nil, true)
		end
	end

	-- as malhas podem demorar um instante; luz, água e partículas já estão lá enquanto isso
	local whale: SeaPose.Rig? = nil
	local ready = false
	task.spawn(function()
		local _, first = next(SeaMesh.pieces("Lobby"))
		if closed then
			return
		end
		if not first or first.part:FindFirstChildOfClass("SpecialMesh") then -- o SeaMesh só tem bolas no lugar das malhas
			plain()
			ready = true
			return
		end
		gate(CF(center), false)
		put("Escada", CF(0, 0, 0), 1)
		put("Piso", CF(FLOOR - V(0, 0.75, 0)), 1)
		shine(put("PisoLuz", CF(FLOOR - V(0, 0.75, 0)), 1), 0.1, 0.25, 1.2, 0)
		for i, side in ipairs({ 1, -1 }) do
			local at = CF(side * 49, -5, -6) * ANG(0, if side > 0 then 0 else pi, 0) * CFrame.identity
			put("Onda", at, 1.12)
			shine(put("OndaLuz", at, 1.12), 0.15, 0.2, 1.7, i * 2)
			put("Pico1", CF(side * 118, -8, 70 + i * 26) * ANG(0, i * 2.1, 0), 1.15 + i * 0.12)
			put("Pico2", CF(side * 176, -8, 130 - i * 44) * ANG(0, i * 1.3, 0), 1.5)
			for n, z in ipairs({ -98, -72, -46 }) do -- faróis dos dois lados do caminho
				local spot = CF(side * (15 + n * 2.5), -0.6, z)
				put("Farol", spot, 1)
				shine(put("FarolLuz", spot, 1), 0, 0.14, 2.3, n + i * 1.3)
			end
			for n = 1, 4 do -- rochas que flutuam em volta do portal
				local a = 0.25 + n * 0.55
				local r = 47 + n % 2 * 9
				local spot = CF(side * cos(a) * r, 26 + sin(a) * r * 0.86, -14 + n * 7) * ANG(n, n * 2 + i, i)
				local phase = n * 1.7 + i
				put("Rocha" .. (n % 3 + 1), spot, 0.75 + n % 3 * 0.35, function(t)
					return ANG(0, t * 0.06, 0) + V(0, sin(t * 0.5 + phase) * 1.5, 0)
				end)
			end
		end
		for n = 1, 8 do -- o caminho de lajes, que sobe e desce de leve sobre a água
			local spot = CF(sin(n * 1.9) * 1.6, -0.5, -95 + (n - 1) * 8.6) * ANG(0, n * 1.1, 0)
			put("Laje", spot, 1 + n % 2 * 0.15, function(t)
				return CF(0, sin(t * 0.8 + n * 0.9) * 0.22, 0) * ANG(sin(t * 0.6 + n) * 0.02, 0, 0)
			end)
		end
		if fine then
			gate(CF(center * V(1, 0, 1) + V(0, 2 * LobbyConfig.Water - center.Y, 0)) * ANG(0, 0, pi), true)
		end
		ready = true
		if rich and not still then
			local rig = SeaPose.new("Baleia", 1.7, folder)
			if closed then
				SeaPose.destroy(rig)
			else
				whale = rig
			end
		end
	end)

	-- luz: o portal pinta tudo de azul-esverdeado por trás e um farol quente ilumina o rosto do personagem
	local portalLight = lamp(center + V(0, 0, -16), C.Teal, 60, 5.5)
	lamp(center + V(0, -22, -30), C.Teal, 60, 3.4)
	lamp(FLOOR + V(-5.5, 6.5, -8), Color3.fromRGB(255, 224, 188), 22, 2.3, true) -- principal, na frente
	lamp(FLOOR + V(5, 7, 8), C.Teal, 20, 5, true) -- contorno, por trás
	lamp(V(17.5, 9, -98), C.Gold, 26, 2.2)
	lamp(V(-17.5, 9, -98), C.Gold, 26, 2.2)

	-- o portal: halo, energia que gira, faíscas sugadas para dentro
	local mouth = host(center + V(0, 0, -3), V(R * 2, R * 2, 0.4), "Boca")
	local middle = kit.at(mouth)
	dust(middle, TEX.glow, C.Teal, { Rate = 1.4 / amount, Lifetime = NumberRange.new(2.4), Speed = NumberRange.new(0), Size = seq(0, 58, 0.5, 74, 1, 60), Transparency = seq(0, 1, 0.5, 0.8, 1, 1), RotSpeed = NumberRange.new(10), LightEmission = 1, ZOffset = -6 })
	dust(middle, TEX.vortex, C.Foam, { Rate = 1.6 / amount, Lifetime = NumberRange.new(2), Speed = NumberRange.new(0), Size = seq(0, 46, 1, 12), Transparency = seq(0, 1, 0.4, 0.62, 1, 1), RotSpeed = NumberRange.new(95, 130), LightEmission = 1 })
	dust(middle, TEX.glow, C.White, { Rate = 3 / amount, Lifetime = NumberRange.new(0.9), Speed = NumberRange.new(0), Size = seq(0, 9, 0.5, 13, 1, 8), Transparency = seq(0, 1, 0.5, 0.35, 1, 1), LightEmission = 1, ZOffset = 1 })
	local pull = dust(mouth, TEX.star, C.Foam, { Rate = 46, Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(9, 15), Size = seq(0, 0, 0.3, 1.1, 1, 0.2), Transparency = seq(0, 1, 0.2, 0.1, 1, 0.6), LightEmission = 1, RotSpeed = NumberRange.new(-90, 90) })
	pull.Shape, pull.ShapeStyle, pull.ShapeInOut = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Inward
	pull.EmissionDirection = Enum.NormalId.Front
	-- anéis de energia correndo pelo aro
	local hoops: { { host: BasePart, speed: number } } = {}
	for i, ring in ipairs({ { 27.4, 0.9, C.Teal, 0.8 }, { 25.4, 0.35, C.Foam, -1.3 }, { 30.4, 0.5, C.Gold, 0.45 } } :: { { any } }) do
		local ball = host(center + V(0, 0, -3.6 - i * 0.5))
		local dots = {}
		for k = 0, 3 do
			local a = k * pi / 2
			local dot = kit.at(ball)
			dot.CFrame = ANG(0, 0, a + pi / 2) + V(cos(a), sin(a), 0) * ring[1]
			dots[k + 1] = dot
		end
		for k = 1, 4 do
			local b = kit.beam(ball, dots[k], dots[k % 4 + 1], ColorSequence.new(ring[3]), ring[2] * 2.2, ring[2] * 2.2, seq(0, 0.35, 0.5, if k % 2 == 0 then 0.15 else 0.75, 1, 0.35), TEX.energy)
			b.CurveSize0, b.CurveSize1, b.Segments = ring[1] * kit.ARC, ring[1] * kit.ARC, 14
			b.TextureMode, b.TextureLength, b.TextureSpeed = Enum.TextureMode.Wrap, 16, 0.8 * math.sign(ring[4])
		end
		table.insert(hoops, { host = ball, speed = ring[4] })
	end
	-- a maré corre de runa em runa: um clarão que dá a volta no aro
	local runes: { ParticleEmitter } = {}
	for i = 0, 8 do
		local a = pi - (i * 5 + 2.5) / 45 * 2 * pi
		table.insert(runes, dust(kit.at(host(center + V(cos(a) * 31.2, sin(a) * 31.2, -6))), TEX.glow, C.Teal, { Rate = 0, Lifetime = NumberRange.new(1.1), Speed = NumberRange.new(0), Size = seq(0, 4, 0.2, 13, 1, 8), Transparency = seq(0, 0.6, 0.2, 0.25, 1, 1), LightEmission = 1 }))
	end
	-- distorção: uma lâmina de vidro quase invisível na frente do redemoinho torce o que se vê por trás
	local lens: Part? = nil
	if fine then
		local glass = host(center + V(0, 0, -2.2), V(0.6, R * 1.5, R * 1.5), "Lente")
		glass.Shape, glass.Material, glass.Color, glass.Transparency = Enum.PartType.Cylinder, Enum.Material.Glass, C.Foam, 0.93
		glass.CFrame = PLACE * CF(center + V(0, 0, -2.2)) * ANG(0, pi / 2, 0)
		lens = glass
	end

	-- ar: gotas que sobem da água, luzes soltas, bruma rente ao mar e ondulações em volta do piso
	dust(host(V(0, 0, -62), V(70, 1, 90)), TEX.glow, C.Teal, { Rate = 26, Lifetime = NumberRange.new(5, 9), Speed = NumberRange.new(1, 2.6), EmissionDirection = Enum.NormalId.Top, Size = seq(0, 0, 0.2, 0.42, 1, 0), Transparency = seq(0, 1, 0.2, 0.15, 1, 0.5), LightEmission = 1, Acceleration = V(0, 0.35, 0.9) }).SpreadAngle = Vector2.new(12, 12)
	dust(host(FLOOR + V(0, 4, -2), V(26, 10, 18)), TEX.glow, C.Gold, { Rate = 7, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.2, 0.7), Size = seq(0, 0, 0.3, 0.13, 1, 0), Transparency = seq(0, 1, 0.3, 0, 1, 0.6), LightEmission = 1, Acceleration = V(0.12, 0.08, 0) })
	dust(host(V(0, 1, -20), V(260, 1, 120)), TEX.smoke, Color3.fromRGB(120, 190, 214), { Rate = 7, Lifetime = NumberRange.new(9, 14), Speed = NumberRange.new(0.5, 1.4), Size = seq(0, 22, 1, 44), Transparency = seq(0, 1, 0.4, 0.9, 1, 1), RotSpeed = NumberRange.new(-6, 6), LightEmission = 0.3, Acceleration = V(0.5, 0, 0) })
	dust(kit.at(host(V(FLOOR.X, LobbyConfig.Water + 0.1, FLOOR.Z))), TEX.ring, C.Foam, { Rate = 0.55 / amount, Lifetime = NumberRange.new(5), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Size = seq(0, 26, 1, 62), Transparency = seq(0, 1, 0.15, 0.72, 1, 1), LightEmission = 0.8 })
	-- a luz do portal deitada na água, com o brilho correndo
	local far, close = kit.at(host(V(0, LobbyConfig.Water + 0.12, -14))), kit.at(host(V(0, LobbyConfig.Water + 0.12, -104)))
	for _, a in ipairs({ far, close }) do
		a.CFrame = CFrame.fromMatrix(Vector3.zero, V(0, 0, -1), V(1, 0, 0))
	end
	for i, w in ipairs({ 40, 15 }) do
		local b = kit.beam(far.Parent :: Instance, far, close, ColorSequence.new(C.Teal, C.Deep), w, w * 0.6, seq(0, 0.55, 0.5, 0.72, 1, 1), TEX.smoke)
		b.FaceCamera, b.LightEmission, b.TextureMode, b.TextureLength, b.TextureSpeed = false, 1, Enum.TextureMode.Wrap, 34, 0.12 * i
	end

	--------------------------------------------------------------------------------
	-- personagem
	--------------------------------------------------------------------------------
	local avatar: Avatar? = nil
	local pointer = Vector2.zero
	local cheerAt = -10
	local leaveAt: number? = nil
	local ground = CF(FLOOR)
	local tint = dust(kit.at(host(FLOOR + V(0, 0.2, 0))), TEX.glow, C.Teal, { Rate = 0, Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(7, 15), SpreadAngle = Vector2.new(38, 38), EmissionDirection = Enum.NormalId.Top, Drag = 2, Size = seq(0, 0.7, 1, 0), LightEmission = 1 })
	local wave = dust(kit.at(host(FLOOR + V(0, 0.15, 0))), TEX.ring, C.Teal, { Rate = 0, Lifetime = NumberRange.new(0.8), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Size = seq(0, 2, 1, 25), Transparency = seq(0, 0.1, 1, 1), LightEmission = 1 })
	local function heroNow(): (CrewConfig.Hero, number)
		return CrewConfig.hero(player:GetAttribute("Hero"))
	end
	local function sample(_: number): any
		local _, index = heroNow()
		local since = clock - cheerAt
		if leaveAt then
			local t = clock - leaveAt - LobbyConfig.Leave.Turn * 0.5
			if t > 0 then
				return LobbyPose.rush(t, LobbyConfig.Leave.Jump - LobbyConfig.Leave.Turn * 0.5)
			end
		elseif since < LobbyPose.CheerTime then
			return LobbyPose.cheer(since, index, pointer)
		end
		return LobbyPose.idle(clock, index, pointer)
	end
	local function dress(cheer: boolean)
		local new = copyOf(player)
		if not new then
			return
		end
		if avatar then
			avatar.model:Destroy()
		end
		avatar = new
		new.root.CFrame = PLACE * ground * CF(0, new.stand, 0)
		new.model.Parent = folder
		if new.r15 then
			new.r15 = HeroMoves.play(new.model, sample, math.huge, true)
		end
		local hero = heroNow()
		tint.Color, wave.Color = ColorSequence.new(hero.Color, C.White), ColorSequence.new(hero.Color)
		local hand = new.model:FindFirstChild("RightHand")
		if hand and hand:IsA("BasePart") then
			dust(kit.at(hand), TEX.glow, hero.Color, { Rate = 13, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(0.4, 1.4), Acceleration = V(0, 2.4, 0), Size = seq(0, 0.42, 1, 0), Transparency = seq(0, 0.25, 1, 1), LightEmission = 0.9 })
		end
		if cheer then
			cheerAt = clock
		end
		tint:Emit(math.ceil(26 * amount))
		wave:Emit(1)
	end
	local pending = 0
	local function hero(cheer: boolean)
		pending += 1
		local mine = pending
		task.delay(0.12, function() -- o CrewClient veste a faixa nova no personagem de verdade antes da cópia
			if mine == pending and not closed and not leaveAt then
				dress(cheer)
			end
		end)
	end
	task.spawn(function() -- a primeira cópia espera a roupa carregar
		local limit = os.clock() + 8
		while not closed and os.clock() < limit and not (player.Character and player.Character.Parent and player:HasAppearanceLoaded()) do
			task.wait(0.1)
		end
		while not closed and not leaveAt and not avatar do
			dress(false)
			task.wait(0.25)
		end
		task.wait(1.2)
		if not closed and not leaveAt and avatar then
			hero(false) -- acessórios que chegaram por último
		end
	end)

	--------------------------------------------------------------------------------
	-- câmera
	--------------------------------------------------------------------------------
	local camera = workspace.CurrentCamera :: Camera
	local before = camera.FieldOfView
	local goal: LobbyConfig.Shot = LobbyConfig.Shots.Inicio
	local now = if still then goal else LobbyConfig.Shots.Chegada
	local eye, look, fov = now.Eye, now.Look, now.Fov
	local wide = 0 -- quanto a tela é mais estreita que 16:9: a câmera abre para caber
	camera.CameraType = Enum.CameraType.Scriptable
	Scenery.hold(LobbyConfig.Look, 0)

	local function aim(dt: number)
		if still then
			eye, look, fov = goal.Eye, goal.Look, goal.Fov
		else
			local slow = if clock < 3.4 then 0.35 + 0.65 * ease(clock / 3.4) else 1
			local k = 1 - math.exp(-dt * LobbyConfig.Glide * slow)
			eye, look, fov = eye:Lerp(goal.Eye, k), look:Lerp(goal.Look, k), fov + (goal.Fov - fov) * k
			if UserInputService.MouseEnabled then
				local at, size = UserInputService:GetMouseLocation(), camera.ViewportSize
				local want = Vector2.new(math.clamp(at.X / math.max(1, size.X) * 2 - 1, -1, 1), math.clamp(1 - at.Y / math.max(1, size.Y) * 2, -1, 1))
				pointer = pointer:Lerp(want, 1 - math.exp(-dt * 4))
			end
		end
		local size = camera.ViewportSize
		wide = math.clamp(1.78 - size.X / math.max(1, size.Y), 0, 1.2)
		local d = LobbyConfig.Drift
		local side = LobbyConfig.Parallax
		local float = if still then Vector3.zero else V(sin(clock * 0.37) * d - pointer.X * side.X, sin(clock * 0.53) * d * 0.45 + pointer.Y * side.Y, 0)
		camera.CFrame = PLACE * CFrame.lookAt(eye + float, look)
		camera.FieldOfView = math.min(fov + wide * 22, 90)
	end

	-- JOGAR: corrida, salto, clarão e descida até o jogador
	local insideCall: (() -> ())?, doneCall: (() -> ())? = nil, nil
	local landAt: number? = nil
	local chase: { eye: Vector3, look: Vector3, fov: number }? = nil
	local function body(): BasePart?
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root else nil
	end
	local function run(t: number, dt: number)
		local plan = LobbyConfig.Leave
		local from = chase :: any
		local u = math.clamp((t - plan.Turn * 0.5) / (plan.Inside - plan.Turn * 0.5), 0, 1)
		local go = u * u * (1.6 - 0.6 * u)
		local spot = FLOOR:Lerp(V(0, FLOOR.Y, 1), go)
		local air = math.clamp((t - plan.Jump) / (plan.Inside - plan.Jump), 0, 1)
		spot += V(0, (center.Y - 6 - FLOOR.Y) * sin(air * pi / 2), 0)
		if avatar then
			local turn = pi * ease(t / plan.Turn)
			avatar.root.CFrame = PLACE * CF(spot) * ANG(0, turn, 0) * CF(0, avatar.stand, 0)
		end
		rush = 1 + 7 * ease(t / plan.Inside)
		local k = ease(t / (plan.Inside * 0.55))
		local behind = spot + V(1.2 * (1 - air), 4.2 + air * 4, -15 + 7 * u)
		local deep = ease((t - plan.Inside + 0.35) / 0.9) -- entra no redemoinho
		local at = from.eye:Lerp(behind, k):Lerp(center + V(0, 0, 6), deep)
		local to = from.look:Lerp(center + V(0, 0, 14), k)
		local shake = if player:GetAttribute("Shake") == "Zero" then 0 else ease(t / plan.Inside) * 0.16
		camera.CFrame = PLACE * CFrame.lookAt(at, to) * ANG(sin(t * 41) * shake * 0.05, sin(t * 37) * shake * 0.05, u * u * 0.22)
		camera.FieldOfView = from.fov + (100 - from.fov) * ease((t - 0.2) / (plan.Inside - 0.2))
		eye, look, fov = at, to, camera.FieldOfView
		return dt
	end
	local function finish()
		local call = doneCall
		doneCall = nil
		camera.FieldOfView = before
		camera.CameraType = Enum.CameraType.Custom
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			camera.CameraSubject = hum
		end
		if call then
			call()
		end
	end
	local function world() -- sai do santuário: a luz e a ilha voltam a ser as do jogo
		Scenery.hold(nil, 0)
		Olhar.At = nil
		folder.Parent = nil
		local call = insideCall
		insideCall = nil
		if call then
			call()
		end
	end
	local function land(t: number, root: BasePart)
		local u = ease(t / LobbyConfig.Leave.Land)
		local flat = root.CFrame.LookVector * V(1, 0, 1)
		local ahead = if flat.Magnitude > 0.1 then flat.Unit else V(0, 0, -1)
		local head = root.Position + V(0, 1.5, 0)
		-- termina onde a câmera normal do Roblox começa: 12,5 studs atrás, um pouco acima
		local last = CFrame.lookAt(head - ahead * 12 + V(0, 3.6, 0), head)
		local first = CFrame.lookAt(head - ahead * 34 + V(0, 46, 0), head + ahead * 10)
		camera.CFrame = first:Lerp(last, u)
		camera.FieldOfView = 96 + (before - 96) * u
	end

	--------------------------------------------------------------------------------
	-- cada quadro
	--------------------------------------------------------------------------------
	local runeClock, runeAt = 0, 0
	local function live(dt: number)
		spin += dt * rush
		for _, m in ipairs(movers) do
			m.part.CFrame = m.base * m.move(clock) * m.offset
		end
		for _, g in ipairs(glows) do
			if g.wave > 0 then
				g.part.Transparency = math.clamp(g.base + g.wave * (0.5 + 0.5 * sin(clock * g.speed + g.phase)), 0, 1)
			end
		end
		for _, l in ipairs(lights) do
			l.light.Brightness = l.base * (1 + 0.1 * sin(clock * 2.3 + l.phase) + 0.05 * sin(clock * 7.1 + l.phase * 2))
		end
		if portalLight then
			portalLight.Brightness *= 1 + (rush - 1) * 0.12
		end
		for _, h in ipairs(hoops) do
			h.host.CFrame = PLACE * CF(center + V(0, 0, -4)) * ANG(0, 0, spin * h.speed)
		end
		if lens then
			local k = 1 + 0.05 * sin(clock * 1.9)
			lens.CFrame = PLACE * CF(center + V(sin(clock * 0.7) * 0.8, cos(clock * 0.9) * 0.8, -2.2)) * ANG(0, pi / 2 + sin(clock * 0.8) * 0.05, 0)
			lens.Size = V(0.6, R * 1.5 * k, R * 1.5 * k)
		end
		runeClock += dt * rush
		if ready and runeClock > 0.42 then
			runeClock = 0
			runeAt = runeAt % #runes + 1
			runes[runeAt]:Emit(1)
		end
		if whale then -- dá a volta por trás do portal, nadando no ar
			local a = clock * 0.055 + 0.6
			local function path(q: number): Vector3
				return V(cos(q) * 128, 50 + sin(q * 2 + 1) * 13, 64 + sin(q) * 58)
			end
			local at = path(a)
			SeaPose.swim(whale, PLACE * CFrame.lookAt(at, path(a + 0.03)), dt, 0.35)
			SeaPose.flush()
		end
		if avatar then
			for _, tail in ipairs(avatar.tails) do
				local flow = sin(clock * 2.6 + tail.phase) * 0.12 + sin(clock * 1.1 + tail.phase) * 0.1
				tail.weld.C0 = tail.base * ANG(-0.42 - rush * 0.05 + flow, 0, flow * 0.8)
			end
			if not avatar.r15 and not leaveAt then -- corpo diferente, sem poses de junta: ele inteiro respira de leve
				avatar.root.CFrame = PLACE * ground * CF(0, avatar.stand + sin(clock * 1.7) * 0.03, 0) * ANG(0, sin(clock * 0.6) * 0.12, 0)
			end
		end
	end

	local cena: Cena
	cena = {
		folder = folder,
		avatar = function()
			return if avatar then avatar.model else nil
		end,
		step = function(dt: number)
			if closed then
				return
			end
			dt = math.min(dt, 0.1)
			clock += dt
			local root = body()
			if landAt then
				if root then
					land(clock - landAt, root)
				end
				if not root or clock - landAt >= LobbyConfig.Leave.Land then
					landAt = nil
					cena.close()
					finish()
				end
				return
			end
			if root then
				Olhar.At = root.Position
			end
			live(dt)
			if not leaveAt then
				aim(dt)
				return
			end
			local t = clock - leaveAt
			local plan = LobbyConfig.Leave
			local inside = if still then 0.35 else plan.Inside
			if not still then
				run(t, dt)
			end
			-- dentro do portal: se o personagem ainda está carregando, o redemoinho continua girando até ele chegar
			if t >= inside + 0.15 and (root or t > plan.Patience) then
				world()
				if still or not root then
					cena.close()
					finish()
				else
					landAt = clock
					land(0, root)
				end
			end
		end,
		shot = function(name: string)
			goal = LobbyConfig.Shots[name] or LobbyConfig.Shots.Inicio
		end,
		hero = hero,
		leave = function(inside: () -> (), done: () -> ())
			if leaveAt then
				return
			end
			insideCall, doneCall = inside, done
			chase = { eye = eye, look = look, fov = fov + wide * 22 }
			leaveAt = clock
			tint:Emit(math.ceil(30 * amount))
			wave:Emit(1)
			pull.Rate *= 3
		end,
		close = function()
			if closed then
				return
			end
			closed = true
			if Scenery.held() then
				Scenery.hold(nil, 0)
			end
			Olhar.At = nil
			if avatar then
				HeroMoves.stop(avatar.model)
			end
			folder:Destroy()
		end,
	}
	folder.Parent = workspace
	return cena
end

return LobbyCena
