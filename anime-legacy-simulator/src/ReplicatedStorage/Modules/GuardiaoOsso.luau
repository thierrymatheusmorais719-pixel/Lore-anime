--!strict
-- GuardiaoOsso (ModuleScript) — ReplicatedStorage > Modules > GuardiaoOsso
-- A forma imperfeita do Vigia: meio corpo de ossos de energia roxa, crânio de chifres e olhos amarelos, as costelas atrás de quem chama, um braço já
-- com carne protegendo a frente e o outro só de osso. O modelo é a malha SeaMeshes/Imperfeito (tools/fauna/imperfeito.py). Roda só no CLIENTE.
-- Aparelho que não monta malhas vê a reserva feita de peças (Vigia de Marfim), descrita em `bones()`.
--
-- PARA CONTINUAR O MODELO: cada osso é uma linha de `bones()`, sempre com nome e grupo (Tronco, Cabeca, BracoD, BracoE). Um osso novo é só
-- mais uma linha rod(...) ou knob(...); ele já acompanha a animação do grupo. Medidas em studs, com a frente em -Z e a base em Y = 0.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local kit = Vfx.kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos = math.rad, math.sin, math.cos

local GuardiaoOsso = {}
GuardiaoOsso.Ivory = Color3.fromRGB(240, 232, 250) -- osso
GuardiaoOsso.Lilac = Color3.fromRGB(196, 160, 255) -- roxo claro
GuardiaoOsso.Deep = Color3.fromRGB(134, 92, 214) -- fundo dos olhos e das juntas
GuardiaoOsso.Violet = Color3.fromRGB(150, 62, 240) -- a labareda em volta da forma imperfeita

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

-- A FORMA IMPERFEITA (malha) ---------------------------------------------------------------------------------------------------------------
local SIZE = 1.25 -- a malha foi feita na medida do jogador; aqui ela cresce um pouco
local ORDER = { "Tronco", "Cabeca", "Queixo", "Glow", "BracoD", "AnteD", "BracoE", "AnteE" } -- quem segura vem antes
local ready, dressed = false, false
local PLATE = { "Tronco", "Cabeca", "Glow", "BracoD", "AnteD", "Dedos", "Fogo", "BracoE", "Escudo" } -- as peças da armadura
local PLATE_SIZE = 2.1 -- a armadura é maior que os ossos
local function whole(species: string, order: { string }): boolean
	local pieces = SeaMesh.pieces(species)
	for _, name in ipairs(order) do
		if not pieces[name] or not pieces[name].part:IsA("MeshPart") then
			return false
		end
	end
	return true
end
function GuardiaoOsso.preload()
	ready = whole("Imperfeito", ORDER)
end
function GuardiaoOsso.preloadPlate()
	dressed = whole("Armadura", PLATE)
end
function GuardiaoOsso.plateReady(): boolean
	return dressed
end
-- na armadura quem chama fica de pé na frente do peito, entre o escudo e a mão do fogo
function GuardiaoOsso.plateBack(scale: number): number
	return 3.5 * scale * PLATE_SIZE
end
function GuardiaoOsso.ready(): boolean
	return ready
end
-- quanto o guardião fica atrás de quem chama: na malha, as costelas já nascem atrás do jogador
function GuardiaoOsso.back(): number
	return if ready then 0.3 else 3
end

export type Handle = { punch: (step: number) -> () } -- step 1 = o braço de carne, 2 = o de osso
local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
-- o giro de cada peça, em graus. A malha parada já é a pose de guarda; `open` = braços abertos antes de fechar, `roar` = o grito
-- `pull` e `throw` (0 a 1) = o soco: puxa e solta; `right` = qual braço
local function guard(name: string, open: number, roar: number, clock: number, pull: number, throw: number, right: boolean): CFrame
	local breath = sin(clock * 2.1)
	if pull > 0 or throw > 0 then
		local s = if right then 1 else -1
		local mine = string.sub(name, -1) == (if right then "D" else "E")
		if name == "Tronco" then
			return ANG(rad(4 * pull - 14 * throw), rad(s * (-20 * pull + 26 * throw)), 0)
		elseif name == "Cabeca" then
			return ANG(rad(-6 * pull + 8 * throw), rad(s * (14 * pull - 18 * throw)), 0)
		elseif name == "Queixo" then
			return ANG(rad(-18 * throw - 2), 0, 0)
		elseif mine and string.sub(name, 1, 5) == "Braco" then
			return ANG(rad(-46 * pull + (if right then 58 else 34) * throw), rad(s * (-20 * pull + (if right then -26 else 8) * throw)), rad(s * 18 * pull))
		elseif mine then
			return ANG(rad(38 * pull - 10 * throw), rad(s * (-30 * pull + (if right then -48 else 4) * throw)), 0) -- o braço de carne descansa cruzado na frente: precisa abrir para esticar
		end
	end
	if name == "Tronco" then
		return ANG(rad(7 * open - 3 * roar + breath * 0.9), rad(sin(clock * 0.9) * 1.2), 0)
	elseif name == "Cabeca" then
		return ANG(rad(-14 * open + 13 * roar - breath * 1.4), rad(sin(clock * 1.3) * 3), rad(sin(clock * 1.1) * 1.5))
	elseif name == "Queixo" then
		return ANG(rad(-25 * roar - 2 - breath * 1.5), 0, 0)
	elseif name == "BracoD" then
		return ANG(rad(24 * open + breath * 1.4), rad(-34 * open), rad(26 * open + breath))
	elseif name == "AnteD" then
		return ANG(rad(22 * open), rad(-62 * open + breath * 1.6), 0)
	elseif name == "BracoE" then
		return ANG(rad(30 * open - breath * 1.6), rad(22 * open), rad(-24 * open - breath))
	elseif name == "AnteE" then
		return ANG(rad(34 * open + breath * 2.4), rad(10 * open), 0)
	end
	return CFrame.identity
end

-- a armadura parada já é a pose de guarda, com o escudo na frente. Golpe da direita = a palma do fogo negro; da esquerda = a batida do escudo
local function plate(name: string, open: number, roar: number, clock: number, pull: number, throw: number, right: boolean): CFrame
	local breath, sway = sin(clock * 1.7), sin(clock * 0.8)
	local fire = if name == "Fogo" then ANG(rad(sin(clock * 9) * 4), rad(clock * 70 % 360), rad(cos(clock * 7.3) * 4)) else CFrame.identity
	if pull > 0 or throw > 0 then
		local s = if right then 1 else -1
		if name == "Tronco" then
			return ANG(rad(5 * pull - 13 * throw), rad(s * (-22 * pull + 26 * throw)), 0)
		elseif name == "Cabeca" then
			return ANG(rad(-6 * pull + 9 * throw), rad(s * (16 * pull - 20 * throw)), 0)
		elseif name == "BracoD" and right then
			return CF(0, 0, 1.6 * pull - 3.4 * throw) * ANG(rad(-26 * pull + 16 * throw), rad(-26 * pull - 8 * throw), rad(14 * pull))
		elseif name == "AnteD" and right then
			return ANG(rad(-14 * pull + 14 * throw), rad(-6 * throw), 0)
		elseif name == "Dedos" and right then
			return ANG(rad(-26 * pull + 38 * throw), 0, 0)
		elseif name == "BracoE" and not right then
			return CF(0, 0, 1.2 * pull - 2.4 * throw) * ANG(rad(-22 * pull + 10 * throw), rad(20 * pull + 4 * throw), 0)
		elseif name == "Escudo" and not right then
			return CF(0, 0, 1.4 * pull - 4.5 * throw) * ANG(rad(-8 * pull + 6 * throw), rad(14 * pull + 20 * throw), 0)
		end
		return fire
	end
	if name == "Tronco" then
		return ANG(rad(8 * open - 4 * roar + breath * 1.1), rad(sway * 1.6), 0)
	elseif name == "Cabeca" then
		return ANG(rad(-16 * open + 12 * roar - breath * 1.3), rad(sin(clock * 0.6) * 5), rad(sway * 1.4))
	elseif name == "BracoD" then
		return ANG(rad(26 * open - 6 * roar + breath * 1.5), rad(-30 * open), rad(20 * open + breath))
	elseif name == "AnteD" then
		return ANG(rad(18 * open + breath * 2), rad(-20 * open), 0)
	elseif name == "Dedos" then
		return ANG(rad(16 * open + sin(clock * 1.7 + 0.8) * 4), 0, 0)
	elseif name == "BracoE" then
		return ANG(rad(20 * open - breath * 1.2), rad(34 * open), rad(-16 * open - breath * 0.8))
	elseif name == "Escudo" then
		return ANG(rad(10 * open + breath * 1.4), rad(26 * open + sway * 1.5), 0)
	end
	return fire
end

local function showMesh(place: CFrame | () -> CFrame?, scale: number, blow: number, life: number, onBlow: ((CFrame) -> ())?, armored: boolean?, veil: (() -> number)?): Handle
	local ORDER = if armored then PLATE else ORDER
	local SIZE = if armored then PLATE_SIZE else SIZE
	local move: (string, number, number, number, number, number, boolean) -> CFrame = guard
	if armored then
		move = plate
	end
	local tall = SIZE / 1.25
	local punchAt, right = -9, true
	local at: CFrame = if typeof(place) == "CFrame" then place else (place :: () -> CFrame?)() or CFrame.identity
	local pieces, low = SeaMesh.pieces(if armored then "Armadura" else "Imperfeito"), Graphics.Current.Effects < 0.6
	local model = Instance.new("Model")
	model.Name = if armored then "Armadura" else "Imperfeito"
	local parts: { BasePart }, centers: { CFrame } = {}, {}
	for i, name in ipairs(ORDER) do
		local part, center = SeaMesh.clone(pieces[name], scale * SIZE, model)
		part.Name, part.CastShadow, part.Transparency = name, false, 1
		parts[i], centers[i] = part, center
	end
	model.Parent = kit.folder()
	local host = kit.anchor(at * CF(0, 6 * scale, 2 * scale), life + 1.4)
	local lamp = kit.light(host, GuardiaoOsso.Violet, 20 * scale * tall, life, true)
	if lamp then
		lamp.Brightness = 1.8
	end
	-- a energia que sobe em labareda em volta dos ossos, por trás deles
	local flames = {}
	for _, spot in ipairs({ { V(0, 6.5, 2.6), 3 }, { V(3, 7.6, 2), 2 }, { V(-3, 7.6, 2), 2 }, { V(0, 10.5, 1.2), 2 } }) do
		local wide = (spot[2] :: number) * scale * tall
		table.insert(flames, kit.emitter(kit.at(host, ((spot[1] :: Vector3) - V(0, 6, 2)) * scale * SIZE), kit.TEX.energy, GuardiaoOsso.Lilac, { Rate = if low then 7 else 20, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(3 * scale, 6 * scale),
			SpreadAngle = Vector2.new(28, 28), Rotation = NumberRange.new(-25, 25), ZOffset = -2 * scale, LightEmission = 0.9, LightInfluence = 0, Size = kit.seq(0, wide * 0.7, 0.35, wide * 1.25, 1, wide * 0.4), Transparency = kit.seq(0, 1, 0.25, 0.3, 0.7, 0.6, 1, 1) }))
	end
	for i, part in ipairs(parts) do -- a aura roxa colada nos ossos
		local big = part.Size.Magnitude
		if not ({ Glow = 1, Queixo = 1, Fogo = 1, Dedos = 1 })[ORDER[i]] and not (low and i > 2) then
			table.insert(flames, kit.emitter(part, kit.TEX.glow, GuardiaoOsso.Violet, { Rate = if low then 3 else 7, Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(0), LockedToPart = true, ZOffset = -1.5 * scale, LightEmission = 0.35, LightInfluence = 0,
				Size = kit.seq(0, big * 0.35, 0.5, big * 0.6, 1, big * 0.5), Transparency = kit.seq(0, 1, 0.4, 0.5, 1, 1) }))
		end
	end
	for i, part in ipairs(parts) do
		if ORDER[i] == "Fogo" then -- o fogo negro na palma: línguas pretas com a borda roxa
			local size = part.Size.Y
			table.insert(flames, kit.emitter(part, kit.TEX.energy, GuardiaoOsso.Violet, { Rate = if low then 4 else 9, Lifetime = NumberRange.new(0.35, 0.6), Speed = NumberRange.new(size * 0.5, size), SpreadAngle = Vector2.new(20, 20), LightEmission = 0.6, LightInfluence = 0,
				ZOffset = -1, Size = kit.seq(0, size * 0.5, 0.4, size * 0.8, 1, 0), Transparency = kit.seq(0, 0.6, 0.6, 0.5, 1, 1) }))
			table.insert(flames, kit.emitter(part, kit.TEX.energy, Color3.fromRGB(8, 3, 16), { Rate = if low then 5 else 11, Lifetime = NumberRange.new(0.35, 0.6), Speed = NumberRange.new(size * 0.5, size), SpreadAngle = Vector2.new(16, 16), LightEmission = 0, LightInfluence = 0,
				Size = kit.seq(0, size * 0.35, 0.35, size * 0.45, 1, 0), Transparency = kit.seq(0, 0.2, 0.6, 0.35, 1, 1) }))
		end
	end
	local rim = Instance.new("Highlight") -- traço escuro em volta, como no desenho
	rim.FillTransparency, rim.OutlineTransparency, rim.OutlineColor = 1, 0.15, Color3.fromRGB(48, 14, 92)
	rim.DepthMode, rim.Adornee = Enum.HighlightDepthMode.Occluded, model
	rim.Parent = host
	local frames = table.create(#ORDER, CFrame.identity)
	local world: { [string]: CFrame } = {}
	local started, struck, stop, seen = os.clock(), false, os.clock() + life, 0
	task.spawn(function()
		while true do
			local clock = os.clock()
			if typeof(place) ~= "CFrame" then
				local now = (place :: () -> CFrame?)()
				at = now or at
				if not now then
					stop = math.min(stop, clock + 0.35)
				end
				host.CFrame = at * CF(0, 6 * scale, 2 * scale)
			end
			if clock >= stop or not model.Parent then
				break
			end
			local t = clock - started
			local rise = 1 - (1 - math.clamp(t / (blow * 0.6), 0, 1)) ^ 3
			local open = ease(t / (blow * 0.5)) * (1 - ease((t - blow * 0.62) / (blow * 0.38))) -- abre os braços e fecha a guarda na hora da batida
			local roar = ease((t - blow * 0.7) / 0.2) * (1 - ease((t - blow - 0.7) / 0.5))
			local k = scale * SIZE
			local p = clock - punchAt -- o soco: 0,16 s puxando, 0,12 s soltando, 0,35 s voltando
			local back = 1 - ease((p - 0.4) / 0.28)
			local throw = ease((p - 0.18) / 0.12) * back
			local pull = ease(p / 0.16) * (1 - ease((p - 0.18) / 0.12))
			for i, name in ipairs(ORDER) do
				local piece = pieces[name]
				local up = piece.parent
				local from = if up and pieces[up] then world[up] * CF((piece.joint - pieces[up].joint) * k) else at * CF(0, -5 * k * (1 - rise), 0) * CF(piece.joint * k)
				world[name] = from * move(name, open, roar, clock, pull, throw, right)
				frames[i] = world[name] * centers[i]
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			local alpha = math.max(1 - t / (blow * 0.4), 1 - (stop - clock) / 0.35, 0)
			if veil then -- a câmera do dono passa por dentro do corpo: ele fica translúcido para não tapar a luta
				seen += (veil() - seen) * 0.15
			end
			for _, bit in ipairs(parts) do
				bit.Transparency = math.clamp(math.max(alpha, seen), 0, 1)
			end
			if not struck and t >= blow then
				struck = true
				if onBlow then
					onBlow(at * CF(0, 0, -4 * scale))
				end
			end
			task.wait()
		end
		for _, f in ipairs(flames) do
			f.Enabled = false
		end
		rim:Destroy()
		model:Destroy()
	end)
	return { punch = function(step: number)
		punchAt, right = os.clock(), step == 1
	end }
end

-- a forma de armadura, no mesmo jeito da de ossos. `veil` = quanto ela fica translúcida agora (0 a 1), só na tela do dono. nil = o aparelho não montou o modelo
function GuardiaoOsso.showPlate(place: () -> CFrame?, scale: number, blow: number, life: number, veil: (() -> number)?): Handle?
	return if dressed then showMesh(place, scale, blow, life, nil, true, veil) else nil
end

-- desenha o guardião em `at` (CFrame no chão, olhando para o inimigo; ou uma função que devolve o lugar de agora, nil = pode sumir). `blow` = quando as mãos batem, em segundos.
function GuardiaoOsso.show(place: CFrame | () -> CFrame?, scale: number, blow: number, life: number, onBlow: ((CFrame) -> ())?): Handle?
	if ready then
		return showMesh(place, scale, blow, life, onBlow)
	end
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
	return nil -- a reserva de peças não soca
end

-- quantos ossos ele tem (o orçamento de peças)
function GuardiaoOsso.count(): number
	return #bones()
end

return GuardiaoOsso
