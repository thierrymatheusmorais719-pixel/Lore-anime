--!strict
-- VfxOrbe (ModuleScript) — ReplicatedStorage > Modules > VfxOrbe
-- Esfera de energia em camadas, reutilizável por qualquer poder: miolo escuro com energia rodando dentro, estrela de luz no
-- centro, aros finos em órbita, cascas translúcidas, raios em zigue-zague na superfície e lascas pretas em volta.
-- Uso: local o = VfxOrbe.new(cf, { Color, Hot, Size, Life, ... }); o.move(cf, escala) a cada quadro; ela some sozinha em Life segundos.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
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
	Orbits: number?, -- aros girando (padrão 3)
	Shells: number?, -- cascas translúcidas em volta (padrão 1)
	Zigzags: number?, -- raios na superfície (padrão 0)
	Splinters: number?, -- lascas pretas (padrão 6)
	Second: Color3?, -- cor de alguns aros
}
export type Orb = { move: (cf: CFrame, scale: number) -> (), host: Part }

local STEPS = 15 -- pedaços de cada raio

function VfxOrbe.new(cf: CFrame, look: Look): Orb
	local size, life, color, hot = look.Size, look.Life, look.Color, look.Hot
	local r = size / 2
	local deep = color:Lerp(BLACK, 0.93)
	local host = kit.anchor(cf, life)
	-- o miolo é escuro: é o contraste com ele que faz a luz parecer forte
	local core = kit.solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, deep, V(0.1, 0.1, 0.1), cf, life)
	local skin = kit.solid(Enum.PartType.Ball, Enum.Material.ForceField, color, V(0.1, 0.1, 0.1), cf, life)
	skin.Transparency = 0.6 -- só um brilho na borda: o miolo tem de continuar escuro
	local shells = {}
	for i = 1, look.Shells or 1 do
		local shell = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, color, V(0.1, 0.1, 0.1), cf, life)
		shell.Transparency = 0.94 + i * 0.01
		table.insert(shells, shell)
	end
	-- `front` está sempre virado para a câmera: os contornos e os raios nunca ficam de lado
	local front = kit.anchor(cf, life)
	local FACE = CFrame.Angles(math.rad(90), 0, 0)
	local rims = { Formas.hoop(front, FACE, r * 1.03, size * 0.022, hot, 0.05, 1) }
	for i = 1, look.Shells or 1 do
		table.insert(rims, Formas.hoop(front, FACE, r * (1.12 + i * 0.27), size * 0.016, color:Lerp(hot, 0.4), 0.2 + i * 0.12, 0.5))
	end
	-- aros em órbita, cada um no seu eixo
	local orbits = {}
	for i = 1, look.Orbits or 3 do
		local ring = kit.anchor(cf, life)
		local tone = if look.Second and i % 2 == 0 then look.Second else hot
		table.insert(orbits, { host = ring, hoop = Formas.hoop(ring, CFrame.new(), r * (1.15 + 0.16 * i), size * 0.013, tone, 0.05, 1.5), axis = kit.randomDir(), speed = rand(2.2, 4.5) * (if i % 2 == 0 then -1 else 1), start = CFrame.Angles(rand(0, 6), rand(0, 6), rand(0, 6)) })
	end
	-- rede de fios finos colados na superfície: é ela que mostra que a bola gira
	for i = 1, 4 do
		local ring = kit.anchor(cf, life)
		table.insert(orbits, { host = ring, hoop = Formas.hoop(ring, CFrame.new(0, r * (i - 2.5) * 0.36, 0), r * 1.03 * math.sqrt(1 - ((i - 2.5) * 0.36) ^ 2), size * 0.007, color:Lerp(hot, 0.25), 0.3, 0.2), axis = kit.randomDir(), speed = 3, start = CFrame.Angles(0.5, 0, 0.4) })
	end
	-- raios em zigue-zague correndo de um lado a outro da superfície
	local bolts = {}
	for i = 1, look.Zigzags or 0 do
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
	-- energia rodando dentro do miolo
	local inner = kit.emitter(center, TEX.vortex, color, { Rate = 9, Lifetime = NumberRange.new(0.5), Speed = NumberRange.new(0), LockedToPart = true, Size = kit.seq(0, size * 0.98, 1, size * 0.75), RotSpeed = NumberRange.new(-260, 260),
		Transparency = kit.seq(0, 1, 0.3, 0.6, 1, 1), LightEmission = 1, Brightness = 2.4, ZOffset = r * 1.32 })
	local flames = kit.emitter(center, TEX.energy, hot, { Rate = 16, Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(size * 0.1, size * 0.5), LockedToPart = true, Size = kit.seq(0, size * 0.6, 1, size * 0.25), RotSpeed = NumberRange.new(-220, 220),
		Transparency = kit.seq(0, 0.4, 1, 1), Brightness = 4, ZOffset = r * 1.36 })
	-- estrela do centro
	local star = kit.emitter(center, TEX.star, WHITE, { Rate = 22, Lifetime = NumberRange.new(0.09, 0.16), Speed = NumberRange.new(0), LockedToPart = true, Rotation = NumberRange.new(-12, 12), Size = kit.seq(0, size * 0.7, 0.5, size * 1.15, 1, size * 0.6),
		Transparency = kit.seq(0, 0.1, 1, 0.3), Brightness = 4, ZOffset = r * 1.45 })
	local glare = kit.emitter(center, TEX.glow, hot, { Rate = 14, Lifetime = NumberRange.new(0.2), Speed = NumberRange.new(0), LockedToPart = true, Size = kit.seq(0, size * 0.3, 1, size * 0.38), Transparency = kit.seq(0, 0.15, 1, 0.6), Brightness = 3, ZOffset = r * 1.4 })
	-- névoa da cor da energia atrás de tudo e pontinhos de luz em volta
	local mist = kit.emitter(center, TEX.glow, color, { Rate = 12, Lifetime = NumberRange.new(0.35), Speed = NumberRange.new(0), Size = kit.seq(0, size * 1.9, 1, size * 2.4), Transparency = kit.seq(0, 0.6, 1, 1), ZOffset = -r })
	-- fumaça preta logo atrás da bola, para a luz destacar mesmo contra o céu claro
	local shade = kit.emitter(center, TEX.glow, BLACK, { Rate = 9, Lifetime = NumberRange.new(0.4), Speed = NumberRange.new(0), Size = kit.seq(0, size * 1.75, 1, size * 1.95), Transparency = kit.seq(0, 0.55, 0.6, 0.45, 1, 1), LightEmission = 0, ZOffset = -r * 0.8 })
	local specks = kit.emitter(host, TEX.glow, hot, { Rate = 26, Lifetime = NumberRange.new(0.3, 0.8), Speed = NumberRange.new(size * 0.4, size * 1.8), Drag = 2, Size = kit.seq(0, size * 0.045, 0.5, size * 0.06, 1, 0), LightEmission = 1, Brightness = 4,
		Transparency = kit.seq(0, 0, 0.7, 0.2, 1, 1), ZOffset = 0.5 })
	kit.light(host, color, size * 7, life)

	local t0, nextSpark = os.clock(), 0
	local function move(to: CFrame, scale: number)
		local s, now = math.max(0.02, scale), os.clock()
		local t = now - t0
		local pulse = 1 + 0.035 * math.sin(t * 31)
		host.CFrame, core.CFrame, skin.CFrame = to, to, to
		core.Size, skin.Size = V(size, size, size) * s, V(size, size, size) * 1.09 * s * pulse
		for i, shell in ipairs(shells) do
			local d = size * (1.12 + i * 0.27) * s * (1 + 0.04 * math.sin(t * 19 + i * 2))
			shell.CFrame, shell.Size = to, V(d, d, d)
		end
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
				for k, p in ipairs(bolt.pts) do
					local a = (k - 1) / STEPS * math.pi
					local bump = (if k % 2 == 0 then 1 else -1) * r * rand(0.03, 0.11)
					p.Position = V(-math.cos(a) * wide, y + bump + r * 0.18 * math.sin(a), -math.sin(a) * wide * 1.02) * 1.03 * s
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
		for _, e in ipairs({ inner, flames, star, glare, mist, shade, specks }) do
			e.Enabled = on
		end
	end
	move(cf, 0.05)
	return { move = move, host = host }
end

return VfxOrbe
