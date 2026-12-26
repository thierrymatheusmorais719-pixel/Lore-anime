--!strict
-- GuardiaoOsso (ModuleScript) — ReplicatedStorage > Modules > GuardiaoOsso
-- Vigia de Marfim: guardião gigante só de ossos, meio corpo, com brilho lilás. Desenho próprio deste jogo: máscara comprida de garça, uma
-- lua deitada sobre a cabeça, colar de meias-luas e uma lanterna acesa dentro das costelas. Roda só no CLIENTE.
--
-- PARA CONTINUAR O MODELO: cada osso é uma linha de `bones()`, sempre com nome e grupo (Tronco, Cabeca, BracoD, BracoE). Um osso novo é só
-- mais uma linha rod(...) ou knob(...); ele já acompanha a animação do grupo. Medidas em studs, com a frente em -Z e a base em Y = 0.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos = math.rad, math.sin, math.cos

local GuardiaoOsso = {}
GuardiaoOsso.Ivory = Color3.fromRGB(240, 232, 250) -- osso
GuardiaoOsso.Lilac = Color3.fromRGB(196, 160, 255) -- roxo claro
GuardiaoOsso.Deep = Color3.fromRGB(134, 92, 214) -- fundo dos olhos e das juntas

type Bone = { name: string, group: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, glow: boolean }
-- onde cada grupo gira
local PIVOT: { [string]: Vector3 } = { Tronco = V(0, 0, 0), Cabeca = V(0, 15.2, 0), BracoD = V(4.6, 13.4, 0), BracoE = V(-4.6, 13.4, 0) }

local cache: { Bone }? = nil
local function bones(): { Bone }
	if cache then
		return cache
	end
	local list: { Bone } = {}
	local ivory, lilac, deep = GuardiaoOsso.Ivory, GuardiaoOsso.Lilac, GuardiaoOsso.Deep
	local function rod(name: string, group: string, a: Vector3, b: Vector3, thick: number, color: Color3?, glow: boolean?)
		local long = (b - a).Magnitude
		local up = if math.abs((b - a).Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
		table.insert(list, { name = name, group = group, shape = Enum.PartType.Cylinder, size = V(long, thick, thick), cf = CFrame.lookAt((a + b) / 2, b, up) * ANG(0, rad(90), 0), color = color or ivory, glow = glow == true })
	end
	local function knob(name: string, group: string, at: Vector3, size: number, color: Color3?, glow: boolean?)
		table.insert(list, { name = name, group = group, shape = Enum.PartType.Ball, size = V(size, size, size), cf = CF(at), color = color or ivory, glow = glow == true })
	end
	-- fileira de pontos: ossos curvos feitos de pedaços com as juntas arredondadas
	local function curve(name: string, group: string, points: { Vector3 }, from: number, to: number, color: Color3?, glow: boolean?)
		for i = 1, #points - 1 do
			local thick = from + (to - from) * (i - 1) / math.max(1, #points - 2)
			rod(name .. i, group, points[i], points[i + 1], thick, color, glow)
			knob(name .. "Junta" .. i, group, points[i], thick * 1.06, color, glow)
		end
	end

	-- TRONCO: coluna, costelas, clavículas, colar e a lanterna
	for i = 0, 8 do
		local y = 1.4 + i * 1.55
		local z = 1.5 + sin(i / 8 * math.pi) * 0.7
		knob("Vertebra" .. i, "Tronco", V(0, y, z), 1.25)
		rod("Espinho" .. i, "Tronco", V(0, y, z), V(0, y - 0.35, z + 1.5), 0.42)
	end
	for i = 1, 5 do
		local y, wide = 5 + i * 1.65, 3.1 + sin(i / 5 * math.pi * 0.8) * 1.5
		for _, s in ipairs({ -1, 1 }) do
			local points = {}
			for k = 0, 5 do
				local a = k / 5 * rad(158)
				points[k + 1] = V(s * sin(a) * wide, y - k * 0.26, 1.7 * cos(a) - (1 - cos(a)) * 0.55)
			end
			curve((if s > 0 then "CostelaD" else "CostelaE") .. i .. "_", "Tronco", points, 0.72, 0.4)
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		curve(if s > 0 then "ClaviculaD" else "ClaviculaE", "Tronco", { V(0, 13.9, -1.3), V(s * 2.4, 14.4, -1), V(s * 4.6, 13.5, 0) }, 0.7, 0.85)
	end
	for i = -3, 3 do -- colar de meias-luas soltas
		local a = i * rad(24)
		local at = V(sin(a) * 4.4, 13 - math.abs(i) * -0.35, -cos(a) * 3.4)
		rod("Colar" .. i + 4, "Tronco", at + V(-0.5, 0.3, 0), at + V(0.5, -0.3, 0), 0.4, lilac, true)
	end
	knob("Lanterna", "Tronco", V(0, 9, 0.1), 2.1, lilac, true)
	rod("LanternaArgola", "Tronco", V(0, 10, 0.1), V(0, 12.6, 0.9), 0.2, deep, true)

	-- CABEÇA: crânio, máscara comprida de garça, olhos e a lua deitada
	knob("Cranio", "Cabeca", V(0, 17.2, 0.3), 3.2)
	knob("Nuca", "Cabeca", V(0, 16.9, 1.3), 2.4)
	rod("Pescoco", "Cabeca", V(0, 14.4, 1.2), V(0, 16.4, 0.9), 1)
	curve("Bico", "Cabeca", { V(0, 17.1, -0.9), V(0, 16.5, -2.6), V(0, 15.5, -4.1), V(0, 14.2, -5) }, 1.5, 0.42)
	curve("Mandibula", "Cabeca", { V(0, 15.9, -0.4), V(0, 15.2, -2), V(0, 14.3, -3.3) }, 0.8, 0.4)
	for _, s in ipairs({ -1, 1 }) do
		local side = if s > 0 then "D" else "E"
		knob("Orbita" .. side, "Cabeca", V(s * 0.86, 17.4, -0.94), 1.1, deep)
		knob("Olho" .. side, "Cabeca", V(s * 0.94, 17.42, -1.3), 0.55, Color3.new(1, 1, 1), true)
		local moon = {}
		for k = 0, 6 do
			local a = rad(-90 + s * (6 + k * 15))
			moon[k + 1] = V(cos(a) * 3.7, 22.4 + sin(a) * 3.7, 0.3)
		end
		curve("Crescente" .. side, "Cabeca", moon, 0.95, 0.24, lilac, true)
	end

	-- BRAÇOS: ombro, braço, antebraço de dois ossos e três dedos compridos
	for _, s in ipairs({ -1, 1 }) do
		local g, side = if s > 0 then "BracoD" else "BracoE", if s > 0 then "D" else "E"
		local shoulder, elbow, wrist = V(s * 4.6, 13.4, 0), V(s * 7.2, 8.8, -0.6), V(s * 6.6, 3.6, -3.6)
		knob("Ombro" .. side, g, shoulder, 1.9)
		rod("Umero" .. side, g, shoulder, elbow, 0.95)
		knob("Cotovelo" .. side, g, elbow, 1.45)
		rod("Radio" .. side, g, elbow + V(0.34, 0, 0), wrist + V(0.3, 0, 0), 0.55)
		rod("Ulna" .. side, g, elbow - V(0.34, 0, 0), wrist - V(0.3, 0, 0), 0.55)
		knob("Pulso" .. side, g, wrist, 1.3)
		knob("PulsoLuz" .. side, g, wrist + V(0, 0.3, 0.5), 0.8, lilac, true)
		for f = -1, 1 do
			curve("Dedo" .. side .. f + 2 .. "_", g, { wrist + V(f * 0.5, -0.2, -0.4), wrist + V(f * 1.05, -1.2, -1.8), wrist + V(f * 1.15, -2.7, -2.6), wrist + V(f * 0.9, -3.9, -2.4) }, 0.6, 0.26)
		end
	end
	cache = list
	return list
end

-- pose de cada grupo no tempo t (0 a 1): sobe do chão, ergue os braços, bate as duas mãos e se desfaz
local function pose(group: string, t: number, blow: number, clock: number): CFrame
	local lift = math.clamp(t / (blow * 0.7), 0, 1)
	lift = 1 - (1 - lift) ^ 3
	local slam = math.clamp((t - blow * 0.72) / (blow * 0.28), 0, 1) ^ 3
	local rest = math.clamp((t - blow) / 0.18, 0, 1)
	local breath = sin(clock * 2.2) * 1.5
	if group == "Cabeca" then
		return ANG(rad(14 * lift - 30 * slam + 12 * rest + breath), 0, 0)
	elseif group == "BracoD" or group == "BracoE" then
		local s = if group == "BracoD" then 1 else -1
		return ANG(rad(128 * lift - 96 * slam - 22 * rest + breath), 0, rad(s * (20 * lift - 26 * slam)))
	end
	return ANG(rad(8 * lift - 24 * slam + 14 * rest), 0, 0)
end

-- desenha o guardião atrás de `at` (CFrame no chão, olhando para o inimigo; ou uma função que devolve o lugar de agora, nil = pode sumir). `blow` = quando as mãos batem, em segundos.
function GuardiaoOsso.show(place: CFrame | () -> CFrame?, scale: number, blow: number, life: number, onBlow: ((CFrame) -> ())?)
	local at: CFrame = if typeof(place) == "CFrame" then place else (place :: () -> CFrame?)() or CFrame.identity
	local span = math.min(life, 3) -- os gestos têm o mesmo ritmo mesmo quando ele fica muito tempo
	local low = Graphics.Current.Effects < 0.6
	local parts: { BasePart }, homes: { { cf: CFrame, group: string } } = {}, {}
	for _, b in ipairs(bones()) do
		if not (low and (string.find(b.name, "Junta") or string.find(b.name, "Espinho"))) then
			local p = kit.solid(b.shape, if b.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic, b.color, b.size * scale, at, life + 0.6)
			p.Name, p.CastShadow = b.name, false
			p.Transparency = 1
			table.insert(parts, p)
			table.insert(homes, { cf = b.cf, group = b.group })
		end
	end
	local host = kit.anchor(at * CF(0, 9 * scale, 0), life + 0.6)
	local lamp = kit.light(host, GuardiaoOsso.Lilac, 18 * scale, life, true)
	if lamp then
		lamp.Brightness = 1.6 -- só um tom lilás: forte, apagava o desenho dos ossos
	end
	local mist = kit.emitter(kit.at(host), kit.TEX.glow, GuardiaoOsso.Lilac, { Rate = if low then 8 else 20, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180),
		Size = kit.seq(0, 0.4 * scale, 0.4, 1.6 * scale, 1, 0), Transparency = kit.seq(0, 1, 0.3, 0.72, 1, 1) })
	local frames = table.create(#parts, CFrame.identity)
	local started, struck = os.clock(), false
	local stop = started + life
	task.spawn(function()
		while true do
			local clock = os.clock()
			if typeof(place) ~= "CFrame" then
				local now = (place :: () -> CFrame?)()
				at = now or at
				if not now then
					stop = math.min(stop, clock + span * 0.2)
				end
				host.CFrame = at * CF(0, 9 * scale, 0)
			end
			if clock >= stop then
				break
			end
			local t = math.min((clock - started) / span, math.max(0.8, 1 - (stop - clock) / span))
			local ratio = blow / span
			local rise = 1 - (1 - math.clamp(t / (ratio * 0.6), 0, 1)) ^ 3
			local base = at * CF(0, -9 * scale * (1 - rise), 0)
			local trunk = pose("Tronco", t, ratio, clock)
			local turn: { [string]: CFrame } = { Tronco = trunk }
			for _, group in ipairs({ "Cabeca", "BracoD", "BracoE" }) do
				local p = PIVOT[group]
				turn[group] = trunk * CF(p) * pose(group, t, ratio, clock) * CF(-p)
			end
			for i, home in ipairs(homes) do
				local cf = turn[home.group] * home.cf
				frames[i] = base * (CF(cf.Position * scale) * cf.Rotation)
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			local alpha = if t < ratio * 0.4 then 1 - t / (ratio * 0.4) elseif t > 0.8 then (t - 0.8) / 0.2 else 0
			for _, p in ipairs(parts) do
				p.Transparency = alpha
			end
			if not struck and clock - started >= blow then
				struck = true
				if onBlow then
					onBlow(at * CF(0, 0, -9 * scale))
				end
			end
			task.wait()
		end
		mist.Enabled = false
		for _, p in ipairs(parts) do
			p:Destroy()
		end
	end)
end

-- quantos ossos ele tem (o orçamento de peças)
function GuardiaoOsso.count(): number
	return #bones()
end

return GuardiaoOsso
