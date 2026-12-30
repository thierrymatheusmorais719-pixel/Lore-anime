--!strict
-- VfxOrbe (ModuleScript) — ReplicatedStorage > Modules > VfxOrbe
-- Esfera de energia reutilizável por qualquer poder. É luz de verdade: miolo de Neon quase branco, massa de energia fervendo,
-- coroa de chamas, brilho que vaza em volta e uma luz forte que ilumina o cenário enquanto ela existe.
-- Com Dark = true (Vazio Roxo) o miolo é escuro, com raios em zigue-zague, e a luz sai do centro e da coroa.
-- Uso: local o = VfxOrbe.new(cf, { Color, Hot, Size, Life, ... }); o.move(cf, escala) a cada quadro; ela some sozinha em Life segundos.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local OrbeModelo = require(script.Parent:WaitForChild("OrbeModelo"))
local kit = Vfx.kit
local TEX = kit.TEX

local VfxOrbe = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local V, rand = Vector3.new, Formas.rand

export type Look = {
	Color: Color3, -- cor da energia
	Hot: Color3, -- cor clara dos riscos
	Size: number, -- diâmetro do miolo, em studs
	Life: number,
	Dark: boolean?, -- miolo escuro (padrão: miolo de luz)
	Orbits: number?, -- aros girando (padrão 2)
	Zigzags: number?, -- raios na superfície (padrão 0)
	Splinters: number?, -- lascas pretas (padrão 6)
	Second: Color3?, -- cor de alguns aros
	Model: string?, -- esfera pronta do arquivo do dono do jogo (OrbeModelo); as outras opções ficam só de reserva
}
export type Orb = { move: (cf: CFrame, scale: number) -> (), host: Part, stop: () -> () } -- stop = some antes da hora, com todas as peças

local STEPS = 15 -- pedaços de cada raio

function VfxOrbe.new(cf: CFrame, look: Look): Orb
	local size, life, color, hot = look.Size, look.Life, look.Color, look.Hot
	local ready = if look.Model then OrbeModelo.new(look.Model, cf, size, life, color) else nil
	if ready then
		return ready
	end
	local r = size / 2
	local dark = look.Dark == true
	local host = kit.anchor(cf, life)
	local core = kit.solid(Enum.PartType.Ball, if dark then Enum.Material.SmoothPlastic else Enum.Material.Neon, if dark then color:Lerp(BLACK, 0.9) else color:Lerp(hot, 0.45), V(0.1, 0.1, 0.1), cf, life)
	-- massa esculpida que ferve no lugar da bola lisa, com fitas de energia correndo em volta (as de baixo escuras, para dar profundidade)
	local mass = VfxMalha.new("Nucleo", cf, V(0.1, 0.1, 0.1), { Color = if dark then color:Lerp(BLACK, 0.35) else color:Lerp(hot, 0.3), Life = life })
	local shells = {}
	if mass then
		core.Transparency = 1
		for i, layer in ipairs({ { "Rede", 1.08, hot, 2.6 }, { "Redemoinho", 1.24, look.Second or color, -3.7 }, { "Redemoinho", 1.13, color:Lerp(BLACK, 0.85), 1.7 } }) do
			local shape = VfxMalha.new(layer[1] :: string, cf, V(0.1, 0.1, 0.1), { Color = layer[3] :: Color3, Life = life, Matte = i == 3 })
			if shape then
				table.insert(shells, { shape = shape, size = layer[2] :: number, speed = layer[4] :: number, axis = kit.randomDir(), start = CFrame.Angles(rand(0, 6), rand(0, 6), 0) })
			end
		end
	end
	-- `front` está sempre virado para a câmera: o contorno e os raios nunca ficam de lado
	local front = kit.anchor(cf, life)
	local rims = {}
	if dark then
		table.insert(rims, Formas.hoop(front, CFrame.Angles(math.rad(90), 0, 0), r * 1.02, size * 0.03, hot, 0.05, 1))
	end
	-- aros em órbita, cada um no seu eixo
	local orbits = {}
	for i = 1, if #shells > 0 then 0 else look.Orbits or 2 do -- com a massa esculpida, as fitas dela já fazem este papel
		local ring = kit.anchor(cf, life)
		local tone = if look.Second and i % 2 == 0 then look.Second else hot
		table.insert(orbits, { host = ring, hoop = Formas.hoop(ring, CFrame.new(), r * (1.2 + 0.2 * i), size * 0.011, tone, 0.1, 1.5), axis = kit.randomDir(), speed = rand(2.2, 4.5) * (if i % 2 == 0 then -1 else 1), start = CFrame.Angles(rand(0, 6), rand(0, 6), rand(0, 6)) })
	end
	-- raios em zigue-zague correndo de um lado a outro da superfície
	local bolts = {}
	for i = 1, if mass then math.min(3, look.Zigzags or 0) else look.Zigzags or 0 do
		local pts, beams = {}, {}
		for k = 0, STEPS do
			pts[k + 1] = kit.at(front)
		end
		for k = 1, STEPS do
			for order, layer in ipairs({ { 0.055, color:Lerp(hot, 0.35), 0.35 }, { 0.02, WHITE, 0 } }) do
				local b = kit.beam(front, pts[k], pts[k + 1], ColorSequence.new(layer[2] :: Color3), size * (layer[1] :: number), size * (layer[1] :: number), NumberSequence.new(layer[3] :: number), if order == 1 then TEX.glow else nil)
				b.Segments, b.LightEmission, b.ZOffset = 1, 0.95, 1 + order * 0.1
				table.insert(beams, b)
			end
		end
		table.insert(bolts, { pts = pts, beams = beams, row = i, drift = rand(0, 6) })
	end
	-- lascas pretas, que piscam em volta como tinta de quadrinho
	local splinters = {}
	for i = 1, look.Splinters or 6 do
		local a, b = kit.at(front), kit.at(front)
		local s = kit.beam(front, a, b, ColorSequence.new(BLACK), size * 0.05, 0, NumberSequence.new(0.05, 0.25))
		s.Segments, s.LightEmission, s.ZOffset = 1, 0, 0.8
		table.insert(splinters, { a = a, b = b, turn = i })
	end
	local center = kit.at(host)
	local still = NumberRange.new(0)
	local lights: { ParticleEmitter } = {}
	local function glow(texture: string, tint: Color3, props: { [string]: any })
		props.LightEmission = props.LightEmission or 1
		table.insert(lights, kit.emitter(center, texture, tint, props))
	end
	-- energia fervendo por cima do miolo: chamas que giram, clareiam no centro e escurecem para a borda
	if not mass then -- com a massa esculpida, estas camadas só esconderiam o relevo
	glow(TEX.vortex, color:Lerp(hot, 0.4), { Rate = 10, Lifetime = NumberRange.new(0.5), Speed = still, LockedToPart = true, Size = kit.seq(0, size * 1.02, 1, size * 0.8), RotSpeed = NumberRange.new(-260, 260),
		Transparency = kit.seq(0, 1, 0.3, if dark then 0.5 else 0.3, 1, 1), Brightness = 3, ZOffset = r * 1.32 })
	glow(TEX.energy, hot, { Rate = 26, Lifetime = NumberRange.new(0.22, 0.45), Speed = NumberRange.new(size * 0.1, size * 0.5), LockedToPart = true, Size = kit.seq(0, size * 0.7, 1, size * 0.3), RotSpeed = NumberRange.new(-240, 240),
		Transparency = kit.seq(0, 0.25, 1, 1), Brightness = 5, ZOffset = r * 1.36 })
	end
	-- centro: branco que ofusca, com a estrela piscando
	glow(TEX.glow, WHITE, { Rate = 18, Lifetime = NumberRange.new(0.16), Speed = still, LockedToPart = true, Size = kit.seq(0, size * (if mass then 0.24 elseif dark then 0.42 else 0.9), 1, size * (if mass then 0.32 elseif dark then 0.55 else 1.05)), Transparency = kit.seq(0, 0, 1, 0.55), Brightness = 6, ZOffset = r * 1.42 })
	glow(TEX.star, hot:Lerp(WHITE, 0.6), { Rate = 22, Lifetime = NumberRange.new(0.09, 0.16), Speed = still, LockedToPart = true, Rotation = NumberRange.new(-12, 12), Size = if mass then kit.seq(0, size * 0.5, 0.5, size * 0.95, 1, size * 0.4) else kit.seq(0, size * 1.2, 0.5, size * 2.1, 1, size),
		Transparency = kit.seq(0, 0.1, 1, 0.4), Brightness = 5, ZOffset = r * 1.45 })
	-- coroa: línguas de fogo da cor do poder escapando pela borda
	glow(TEX.energy, color, { Rate = if mass then 16 else 38, Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(size * 0.7, size * 1.9), Drag = 3, Size = kit.seq(0, size * 0.85, 1, size * 0.35), RotSpeed = NumberRange.new(-200, 200),
		Transparency = kit.seq(0, 0.35, 1, 1), Brightness = 4, ZOffset = -r * 0.4 })
	-- brilho que vaza no ar: perto e forte, longe e fraco
	glow(TEX.glow, color, { Rate = 14, Lifetime = NumberRange.new(0.3), Speed = still, Size = kit.seq(0, size * 2, 1, size * 2.4), Transparency = kit.seq(0, if mass then 0.55 else 0.25, 1, 0.9), Brightness = if mass then 1.6 else 3, ZOffset = -r * 0.6 })
	glow(TEX.glow, color, { Rate = 8, Lifetime = NumberRange.new(0.45), Speed = still, Size = kit.seq(0, size * 4, 1, size * 4.8), Transparency = kit.seq(0, 1, 0.4, if mass then 0.82 else 0.68, 1, 1), Brightness = 2, ZOffset = -r })
	if dark then -- sombra logo atrás do miolo escuro, para a luz destacar contra o céu claro
		glow(TEX.glow, BLACK, { Rate = 9, Lifetime = NumberRange.new(0.4), Speed = still, Size = kit.seq(0, size * 1.6, 1, size * 1.8), Transparency = kit.seq(0, 0.6, 0.6, 0.5, 1, 1), LightEmission = 0, ZOffset = -r * 1.1 })
	end
	table.insert(lights, kit.emitter(host, TEX.glow, hot, { Rate = 34, Lifetime = NumberRange.new(0.3, 0.8), Speed = NumberRange.new(size * 0.4, size * 2), Drag = 2, Size = kit.seq(0, size * 0.05, 0.5, size * 0.07, 1, 0), LightEmission = 1, Brightness = 6,
		Transparency = kit.seq(0, 0, 0.7, 0.2, 1, 1), ZOffset = 0.5 }))
	local lamp = kit.light(host, color, size * 9, life, true)

	local t0, nextSpark = os.clock(), 0
	local function move(to: CFrame, scale: number)
		local s, now = math.max(0.02, scale), os.clock()
		local t = now - t0
		local pulse = 1 + 0.035 * math.sin(t * 31)
		host.CFrame, core.CFrame = to, to
		core.Size = V(size, size, size) * s * (if dark then 1 else 0.74 * pulse)
		if mass then
			mass.move(CFrame.new(to.Position) * CFrame.Angles(t * 1.9, t * 2.7, t * 1.3), V(1 + 0.05 * math.sin(t * 23), 1 + 0.05 * math.sin(t * 29 + 2), 1 + 0.05 * math.sin(t * 19 + 4)) * r * s)
			for _, q in ipairs(shells) do
				q.shape.move(CFrame.new(to.Position) * CFrame.fromAxisAngle(q.axis, t * q.speed) * q.start, V(1, 1, 1) * r * s * q.size)
			end
		end
		lamp.Brightness = (8.5 + 1.6 * math.sin(t * 37) + 0.9 * math.sin(t * 61)) * math.min(1, s) -- a luz treme como a de um raio
		local cam = workspace.CurrentCamera
		local eye = if cam then cam.CFrame.Position else to.Position + V(0, 0, 10)
		front.CFrame = if (eye - to.Position).Magnitude > 0.1 then CFrame.lookAt(to.Position, eye) else to
		for i, rim in ipairs(rims) do
			rim.size(s * (1 + 0.03 * math.sin(t * 24 + i)))
		end
		for _, o in ipairs(orbits) do
			o.host.CFrame = CFrame.new(to.Position) * CFrame.fromAxisAngle(o.axis, t * o.speed) * o.start
			o.hoop.size(s * (1 + 0.05 * math.sin(t * 9 + o.speed)))
		end
		if now >= nextSpark then -- raios e lascas mudam de forma umas 16 vezes por segundo
			nextSpark = now + 0.06
			for _, bolt in ipairs(bolts) do
				local y = r * 0.86 * math.sin(bolt.row / #bolts * 2.5 - 1.55 + 0.25 * math.sin(t * 5 + bolt.drift)) -- altura na esfera
				local wide = math.sqrt(math.max(0.02, r * r - y * y))
				local lean = CFrame.Angles(0, 0, if mass then bolt.drift + math.floor(t * 5) * 1.9 else 0) -- cada raio corre numa direção, que muda toda hora
				for k, p in ipairs(bolt.pts) do
					local a = (k - 1) / STEPS * math.pi
					local bump = if mass then r * rand(-0.13, 0.13) else (if k % 2 == 0 then 1 else -1) * r * rand(0.03, 0.11)
					p.Position = lean * V(-math.cos(a) * wide, y + bump + r * 0.18 * math.sin(a), -math.sin(a) * wide * 1.02) * 1.03 * s
				end
				local on = if math.random() < 0.85 then s else 0
				for k, b in ipairs(bolt.beams) do
					local w = size * (if k % 2 == 1 then 0.055 else 0.02) * on
					b.Width0, b.Width1 = w, w
				end
			end
			for _, q in ipairs(splinters) do
				local a = rand(0, 6.28)
				local dir = V(math.cos(a), math.sin(a), rand(-0.3, 0.3))
				local from = r * rand(0.95, 1.4)
				q.a.Position = dir * from * s
				q.b.Position = (dir * (from + r * rand(0.5, 1.5)) + V(rand(-0.3, 0.3), rand(-0.3, 0.3), 0) * r) * s
			end
		end
		local on = scale > 0.25
		for _, e in ipairs(lights) do
			e.Enabled = on
		end
	end
	move(cf, 0.05)
	local function stop()
		for _, p in ipairs({ host, core, front } :: { BasePart }) do
			p:Destroy()
		end
		if mass then
			mass.part:Destroy()
		end
		for _, q in ipairs(shells) do
			q.shape.part:Destroy()
		end
		for _, o in ipairs(orbits) do
			o.host:Destroy()
		end
	end
	return { move = move, host = host, stop = stop }
end

return VfxOrbe
