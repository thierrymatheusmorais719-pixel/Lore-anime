--!strict
-- VfxAizen (ModuleScript) — ReplicatedStorage > Modules > VfxAizen
-- OS GOLPES DO AIZEN (Hipnose): Z o reflexo que quebra, X o trovão do Raikouhou, C o caixão negro (Kurohitsugi), V a ilusão completa (Kyouka Suigetsu) e F o escudo. Desenho próprio, feito
-- de peças de verdade: vidro, paredes e lanças. O arquivo do dono do jogo só traz a cena do Despertar (CenaAizen). Dano, alcance e proteção são do servidor (Elementos.Coreo). Só no CLIENTE.

local Audio = require(script.Parent:WaitForChild("Audio"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))
local kit, V, CF, ANG, TAU = K.kit, K.V, K.CF, K.ANG, K.TAU
local sin, cos, rad, clamp = math.sin, math.cos, math.rad, math.clamp
local rgb = Color3.fromRGB

local VfxAizen = {}
local VIOLET, PALE, NIGHT, INK = rgb(132, 62, 226), rgb(222, 200, 255), rgb(14, 8, 24), rgb(52, 18, 92)
local GLASS, GOLD, BOLT = rgb(196, 226, 240), rgb(255, 222, 96), rgb(255, 246, 190)

-- corre ao lado do golpe: quem chama não espera ela acabar
local function animate(time: number, fn: (t: number) -> ())
	task.spawn(K.Formas.animate, time, fn)
end
local function body(s: K.Scene): CFrame
	local root = s.model and s.model:FindFirstChild("HumanoidRootPart")
	return K.aim(if root and root:IsA("BasePart") then root.Position else s.pos, s.dir)
end
local function hear(s: K.Scene, at: Vector3?): Vector3?
	return if s.mine and not at then nil else at or body(s).Position
end
local function stands(s: K.Scene): boolean
	return s.model == nil or (s.model.Parent ~= nil and s.model:FindFirstChild("HumanoidRootPart") ~= nil)
end
local function big(s: K.Scene): number
	return if s.ability.Awake then 1.25 else 1
end
-- espera até o segundo t do golpe; false = o corpo sumiu
local function clock(s: K.Scene): (t: number) -> boolean
	local began = os.clock()
	return function(t: number): boolean
		task.wait(math.max(0, t - (os.clock() - began)))
		return stands(s)
	end
end

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
-- cacos de espelho: placas finas que voam girando e caem. `cf` = o plano que quebrou
local function shards(cf: CFrame, wide: number, tall: number, count: number, force: number)
	local n = K.many(count)
	local seeds = {}
	for i = 1, n do
		local x, y = math.random() - 0.5, math.random() - 0.5
		seeds[i] = { at = V(x * wide, y * tall, 0), go = V(x * 1.4, y + 0.5, (math.random() - 0.5) * 1.6) * force, spin = math.random() * 9 + 3, turn = math.random() * TAU, size = 0.35 + math.random() * 1.1 }
	end
	for i, one in ipairs(seeds) do
		local p = kit.solid(Enum.PartType.Block, Enum.Material.Glass, if i % 3 == 0 then PALE else GLASS, V(one.size, one.size * 1.5, 0.06), cf * CF(one.at), 1)
		p.Transparency, p.Reflectance = 0.25, 0.35
		one.part = p
	end
	animate(0.8, function(t)
		local sec = t * 0.8
		for _, one in ipairs(seeds) do
			local p: Part = one.part
			p.CFrame = CF((cf * CF(one.at + one.go * sec)).Position - V(0, 20 * sec * sec, 0)) * cf.Rotation * ANG(one.turn + sec * one.spin, sec * one.spin * 0.7, one.turn)
			p.Transparency = 0.25 + 0.75 * clamp((t - 0.6) / 0.4, 0, 1)
		end
	end)
end
-- uma cópia lisa do corpo na pose de agora, feita de vidro: a ilusão
local function mirror(s: K.Scene, to: CFrame, life: number): (() -> ())?
	local model = s.model
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not model or not root or not root:IsA("BasePart") then
		return nil
	end
	local parts: { Part } = {}
	for _, name in ipairs({ "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }) do
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local p = kit.solid(Enum.PartType.Block, Enum.Material.Glass, PALE, if name == "Head" then V(1.2, 1.2, 1.2) else limb.Size, to * root.CFrame:ToObjectSpace(limb.CFrame), life + 0.2)
			p.Transparency, p.Reflectance = 0.35, 0.25
			table.insert(parts, p)
		end
	end
	return function()
		for _, p in ipairs(parts) do
			p:Destroy()
		end
		shards(to, 2.6, 4.6, 9, 9)
	end
end
local function cut(cf: CFrame, radius: number, time: number)
	kit.slash(cf * CF(0, -0.12, 0) * ANG(0, -0.16, 0), INK, radius * 1.1, radius * 0.22, time * 1.25)
	kit.slash(cf, VIOLET, radius, radius * 0.13, time)
	kit.slash(cf * CF(0, 0.12, 0) * ANG(0, 0.1, 0), PALE, radius * 1.04, radius * 0.045, time * 0.8)
end

--------------------------------------------------------------------------------
-- Z  REFLEXO QUEBRADO: deixa um reflexo para trás, passa pelo inimigo e o reflexo quebra junto com o corte
--------------------------------------------------------------------------------
local function reflexo(s: K.Scene)
	local to = clock(s)
	local here = body(s)
	if s.model then
		Espada.swing(s.model, 0.5)
	end
	Audio.play("AizenPasso", 0.8, 1, hear(s))
	local broke = mirror(s, here, 0.5)
	if to(0.34) then
		local now = body(s)
		Audio.play("AizenCorte", 1, 1, hear(s))
		local line = (now.Position - here.Position).Magnitude
		local mid = K.aim(here.Position:Lerp(now.Position, 0.6), s.dir)
		cut(mid * ANG(0, 0, rad(14)), (6 + line * 0.12) * big(s), 0.3)
		cut(mid * CF(0, 0.6, -2) * ANG(0, 2.4, rad(-22)), 6 * big(s), 0.34)
		K.hit(s, 0.7, nil, true)
	end
	if broke then
		Audio.play("AizenVidro", 0.7, 1.1, here.Position)
		broke()
	end
end

--------------------------------------------------------------------------------
-- X  RAIKOUHOU (Despertar: FRAGOR): uma esfera de luz na mão que corre em raio até estourar longe
--------------------------------------------------------------------------------
local function trovao(s: K.Scene)
	local to = clock(s)
	local dark = s.ability.Awake
	local c, hot = if dark then VIOLET else GOLD, if dark then PALE else BOLT
	local cast = s.ability.CastTime
	Audio.play("AizenLuz", 0.8, 1, hear(s))
	local function palm(): Vector3
		return (body(s) * CF(0.6, 1, -2.4)).Position
	end
	K.swarm({ n = 1, mesh = "Esfera", life = cast + 0.05, size = 2.4 * big(s), color = hot, at = function() return CF(palm()) end, scale = function(t) return t ^ 1.5 end })
	K.swarm({ n = K.many(8), mesh = "Gota", life = cast, size = 0.5, color = c, trail = 0.2, glow = c, at = function(i, t)
		local q = (t * 2 + i * 0.13) % 1
		local p = palm()
		local spot = p + K.polar(i * 2.4 + q * 3, 4 * (1 - q), sin(i * 3) * 2.4 * (1 - q))
		return K.aim(spot, p - spot + V(0, 0.01, 0))
	end, scale = function(t, i) return sin(((t * 2 + i * 0.13) % 1) * math.pi) end })
	if not to(cast) then
		return
	end
	local list: { any } = (s.ability :: any).Batidas
	local here = body(s)
	local goal = (here * CF(0, -0.4, -list[2].Frente)).Position
	local from = palm()
	Audio.play("AizenTrovao", 1, if dark then 0.8 else 1, hear(s))
	for i = 1, 3 do
		local side = here.RightVector * (i - 2) * 1.6
		kit.bolt(from, goal + side, if i == 2 then hot else c, if i == 2 then 1.5 else 0.8, 0.3, 4)
	end
	kit.flash(from, hot, 1.6)
	K.hit(s, 0.7, nil, true)
	if not to(list[2].Em) then
		return
	end
	local floor = K.floor(goal)
	goal = floor + V(0, 1.5, 0)
	local size = s.ability.Size * big(s)
	if dark then
		VfxGolpes.hit("Escuro", CF(goal), size * 1.5, VIOLET)
	else
		VfxGolpes.hit("FogoGrande", CF(goal), size * 1.4, GOLD)
	end
	kit.flash(goal, hot, 3)
	kit.groundRing(floor, c, size * 1.1, 0.45, 1.2)
	for i = 1, 5 do
		local a = i / 5 * TAU
		kit.bolt(goal + V(0, 1, 0), floor + K.polar(a, size * 0.8), if i % 2 == 0 then hot else c, 0.6, 0.35, 2)
	end
	kit.debris(floor, size * 0.5, 8, 30, 1.1)
	kit.scorch(floor, size * 0.7, 3)
	K.hit(s, 1.1, goal, true)
end

--------------------------------------------------------------------------------
-- C  KUROHITSUGI, O CAIXÃO NEGRO: as paredes sobem do chão em volta do alvo, a tampa fecha, as lanças entram e tudo racha
--------------------------------------------------------------------------------
local function caixao(s: K.Scene)
	local to = clock(s)
	local list: { any } = (s.ability :: any).Batidas
	local last = list[#list]
	local place = body(s) * CF(0, 0, -last.Frente)
	local floor = K.floor(place.Position)
	local size = last.Raio * 1.15 * big(s) -- largura da caixa
	local tall = size * 1.7
	local base = K.aim(floor, s.dir)
	local close, spear, burst = s.ability.CastTime, s.ability.CastTime + 0.12, last.Em
	Audio.play("AizenEscuro", 1, 0.95, hear(s, floor))
	kit.groundRing(floor, VIOLET, size * 0.9, close, 0.8)
	local walls: { { part: Part, home: CFrame, size: Vector3 } } = {}
	local life = burst + 0.7
	local function panel(home: CFrame, dims: Vector3, color: Color3, material: Enum.Material)
		local p = kit.solid(Enum.PartType.Block, material, color, dims, base * home * CF(0, -tall, 0), life)
		table.insert(walls, { part = p, home = home, size = dims })
	end
	for i = 0, 3 do -- quatro paredes e um fio de luz roxa em cada canto
		local turn = ANG(0, i * math.pi / 2, 0)
		panel(turn * CF(0, tall / 2, -size / 2), V(size, tall, 0.5), NIGHT, Enum.Material.SmoothPlastic)
		panel(turn * CF(size / 2, tall / 2, -size / 2), V(0.35, tall, 0.35), VIOLET, Enum.Material.Neon)
	end
	panel(CF(0, tall, 0), V(size + 0.5, 0.5, size + 0.5), NIGHT, Enum.Material.SmoothPlastic)
	local spears: { { part: Part, dir: Vector3, at: Vector3 } } = {}
	for i = 1, K.many(12) do
		local a, h = i * 2.399, tall * (0.12 + 0.76 * ((i * 0.618) % 1))
		local out = V(cos(a), 0.25 * sin(i * 1.7), sin(a)).Unit
		local p = kit.solid(Enum.PartType.Block, Enum.Material.Neon, if i % 3 == 0 then VIOLET else INK, V(0.4, 0.4, size * 1.5), CF(0, -500, 0), life)
		table.insert(spears, { part = p, dir = out, at = floor + V(0, h, 0) })
	end
	local broke = false
	animate(life, function(t)
		local sec = t * life
		local up = 1 - (1 - clamp(sec / (close * 0.85), 0, 1)) ^ 3
		local gone = clamp((sec - burst) / 0.6, 0, 1)
		for i, w in ipairs(walls) do
			local push = w.home.LookVector * gone * size * 0.7 * (if i == #walls then 0 else 1) + V(0, if i == #walls then gone * tall * 0.5 else 0, 0)
			w.part.CFrame = base * (CF(push) * w.home) * CF(0, -tall * (1 - up), 0) * ANG(gone * 0.9, 0, gone * 0.5 * (if i % 2 == 0 then 1 else -1))
			w.part.Transparency = gone
		end
		local stab = clamp((sec - spear) / 0.16, 0, 1)
		for _, one in ipairs(spears) do
			local p = one.at + one.dir * (size * (2.2 - 1.7 * stab))
			one.part.CFrame = CFrame.lookAt(p, one.at)
			one.part.Transparency = if stab <= 0 then 1 else gone
		end
	end)
	if not to(spear) then
		return
	end
	Audio.play("AizenLancas", 0.9, 1, hear(s, floor))
	K.hit(s, 0.7, floor, true)
	if to(burst) and not broke then
		broke = true
		Audio.play("AizenEsmaga", 1, 1, hear(s, floor))
		VfxGolpes.hit("Escuro", CF(floor + V(0, tall * 0.4, 0)), size * 1.9, VIOLET)
		kit.groundRing(floor, VIOLET, size * 1.5, 0.5, 1.4)
		kit.debris(floor, size * 0.6, 10, 34, 1.2)
		kit.scorch(floor, size * 0.8, 3)
		K.hit(s, 1.6, floor, true)
	end
end

--------------------------------------------------------------------------------
-- V  KYOUKA SUIGETSU: o mundo em volta vira espelho, os reflexos cortam de todos os lados e o espelho quebra inteiro
--------------------------------------------------------------------------------
local function ilusao(s: K.Scene)
	local to = clock(s)
	local list: { any } = (s.ability :: any).Batidas
	local last = list[#list]
	local center = body(s)
	local floor = K.floor(center.Position)
	local radius = last.Raio * 0.85
	Audio.play("AizenLuz", 1, 0.75, hear(s))
	local panes: { { part: Part, home: CFrame } } = {}
	local count = math.max(6, K.many(12))
	local tall = radius * 1.1
	for i = 1, count do -- a parede de espelhos nasce do chão em roda
		local face = CF(floor) * ANG(0, i / count * TAU, 0) * CF(0, tall / 2, -radius)
		local p = kit.solid(Enum.PartType.Block, Enum.Material.Glass, GLASS, V(radius * TAU / count * 0.86, tall, 0.14), face * CF(0, -tall, 0), last.Em + 0.1)
		p.Transparency, p.Reflectance = 0.62, 0.4
		panes[i] = { part = p, home = face }
	end
	animate(s.ability.CastTime, function(t)
		for i, one in ipairs(panes) do
			local up = 1 - (1 - clamp(t * 1.5 - i / count * 0.5, 0, 1)) ^ 3
			one.part.CFrame = one.home * CF(0, -tall * (1 - up), 0)
		end
	end)
	for i, b in ipairs(list) do
		if not to(b.Em) then
			break
		end
		if i < #list then
			local a = i * 2.399
			local spot = floor + K.polar(a, radius * 0.55) + V(0, 3, 0)
			local face = K.aim(spot, floor - spot)
			local gone = mirror(s, face, 0.3)
			Audio.play("AizenCorte", 0.7, 0.9 + i * 0.07, hear(s))
			cut(face * CF(0, 0, -3) * ANG(0, 0, rad(i * 47)), radius * 0.6, 0.28)
			K.hit(s, 0.35, nil, true)
			if gone then
				task.delay(0.22, gone)
			end
		else
			Audio.play("AizenVidro", 1, 0.85, hear(s))
			for k, one in ipairs(panes) do
				one.part:Destroy()
				if k % 2 == 0 then
					shards(one.home, radius * 0.6, tall, 9, 15)
				end
			end
			for k = 1, 3 do
				cut(K.aim(center.Position, s.dir) * ANG(0, k * 2.1, rad(k * 60)), radius * (0.8 + k * 0.1), 0.36)
			end
			kit.groundRing(floor, VIOLET, radius * 1.2, 0.5, 1.4)
			K.hit(s, 1.8, nil, true)
		end
	end
	for _, one in ipairs(panes) do
		one.part:Destroy()
	end
end

--------------------------------------------------------------------------------
-- F  DANKUU (Despertar: A VONTADE DA HOUGYOKU): placas de luz fecham em volta do corpo e ficam enquanto a proteção dura
--------------------------------------------------------------------------------
local function escudo(s: K.Scene)
	local to = clock(s)
	local gift = (s.ability :: any).Bencao
	Audio.play("AizenEscudo", 0.9, 1, hear(s))
	local floor = body(s).Position + kit.GROUND
	kit.groundRing(floor, VIOLET, 9, s.ability.CastTime, 0.8)
	if not to(s.ability.CastTime) then
		return
	end
	local n = 4
	local c = if s.ability.Awake then VIOLET else GLASS
	local plates: { Part } = {}
	for i = 1, n do
		local p = kit.solid(Enum.PartType.Block, Enum.Material.ForceField, c, V(2.6, 4.4, 0.12), CF(0, -500, 0), gift.Tempo + 0.2)
		p.Transparency = 0.2
		plates[i] = p
	end
	K.hit(s, 0.6, nil, true)
	animate(gift.Tempo, function(t)
		if not stands(s) or (s.model and s.model:GetAttribute("EmCena")) then
			for _, p in ipairs(plates) do
				p.Transparency = 1
			end
			return
		end
		local at = body(s).Position
		local open = math.min(1, t * gift.Tempo / 0.25)
		for i, p in ipairs(plates) do
			p.CFrame = CF(at) * ANG(0, i / n * TAU + t * gift.Tempo * 0.9, 0) * CF(0, 0, -3.4 * open)
			p.Transparency = 0.2 + 0.8 * clamp((t - 0.94) / 0.06, 0, 1)
		end
	end)
end

VfxAizen.Draw = {} :: { [string]: K.Draw }
VfxAizen.Poses = {} :: { [string]: any }
local P = PosePoderes.P
local STAND = P(4, 4, V(0, 0, 0), V(0, 0, 0), V(6, 0, 8), 12, V(4, 0, -8), 12)
local CAST = { Keys = { -- um braço só, sem pressa, a palma para a frente
	{ 0.5, P(6, 6, V(2, 22, 0), V(-2, -18, 0), V(8, 0, 12), 20, V(48, 0, -10), 70) },
	{ 1, P(10, 10, V(-4, 34, 0), V(4, -30, 0), V(-6, 0, 14), 18, V(94, 0, 0), 0), true },
	{ 1.5, P(10, 10, V(-2, 32, 0), V(2, -28, 0), V(-4, 0, 14), 18, V(92, 0, 0), 4) },
	{ 1.9, STAND } }, Legs = true, Shake = 0.3 }
local LIFT = { Keys = { -- ergue a mão devagar e fecha o punho
	{ 0.7, P(4, 4, V(4, 0, 0), V(10, 0, 0), V(8, 0, 10), 16, V(80, 0, -16), 60) },
	{ 1, P(4, 4, V(6, 0, 0), V(12, 0, 0), V(6, 0, 10), 16, V(150, 0, -10), 10), true },
	{ 1.35, P(8, 8, V(-6, 0, 0), V(-6, 0, 0), V(6, 0, 12), 20, V(84, 0, 0), 24), true },
	{ 1.9, STAND } }, Legs = true, Shake = 0.3 }
for slot, one in pairs({ Z = reflexo, X = trovao, C = caixao, V = ilusao, F = escudo } :: { [string]: K.Draw }) do
	for _, stage in ipairs({ "Base", "Alta" }) do
		local id = "Hipnose" .. stage .. slot
		VfxAizen.Draw[id] = one
		VfxAizen.Poses[id] = if slot == "X" then CAST elseif slot == "C" or slot == "F" then LIFT else nil
	end
end

return VfxAizen
