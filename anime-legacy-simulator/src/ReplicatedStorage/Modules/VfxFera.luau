--!strict
-- VfxFera (ModuleScript) — ReplicatedStorage > Modules > VfxFera
-- OS GOLPES da forma de quatro caudas do Vendaval, na tela de quem está vendo: a sequência de garras do clique, as Mãos da Fera (Z), o Martelo de Concreto (X), a Fúria (V) e a
-- Broca (F). Quem se mexe é o corpo dela mesmo (QuatroCaudas.act): as caudas do modelo agarram, erguem e batem. As peças (mão, punho, garras e o bloco em seis cacos) são desenhos
-- próprios do jogo (SeaMeshes.FeraGolpes). Dano, alcance e quem fica preso são do servidor (Elementos); os tempos daqui são os mesmos de lá.

local Audio = require(script.Parent:WaitForChild("Audio"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local QuatroCaudas = require(script.Parent:WaitForChild("QuatroCaudas"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local VfxGarra = require(script.Parent:WaitForChild("VfxGarra"))
local kit, Formas = K.kit, K.Formas
local V, CF, ANG, rand = K.V, K.CF, K.ANG, K.rand
local sin, cos, clamp, pi, rad = math.sin, math.cos, math.clamp, math.pi, math.rad
local INK, BLOOD, HOT, PALE = Color3.fromRGB(16, 0, 4), Color3.fromRGB(196, 12, 18), Color3.fromRGB(255, 96, 52), Color3.fromRGB(255, 236, 222)
local CEMENT = Color3.fromRGB(168, 163, 152)

local VfxFera = {}

local function soft(q: number): number
	q = clamp(q, 0, 1)
	return q * q * (3 - 2 * q)
end
local function pass(t: number, a: number, b: number): number -- 0 antes de a, 1 depois de b
	return clamp((t - a) / (b - a), 0, 1)
end

--------------------------------------------------------------------------------
-- PEÇAS: um laço só move todas as de um golpe. `at(i, t)` = lugar, tamanho e transparência; t em segundos
--------------------------------------------------------------------------------
type Place = (i: number, t: number) -> (CFrame, number, number)
local function props(names: { string }, life: number, at: Place, neon: boolean?)
	task.spawn(function()
		local pieces = SeaMesh.pieces("FeraGolpes")
		local home = Instance.new("Folder")
		home.Name = "FeraGolpe"
		local parts: { BasePart }, frames: { CFrame }, sizes: { number }, bases: { any } = {}, {}, {}, {}
		for i, name in ipairs(names) do
			local piece = pieces[name]
			if piece then
				local part = SeaMesh.clone(piece, 1, home)
				part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = name, true, false, false, false, not neon
				part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
				table.insert(parts, part)
				table.insert(bases, { piece = piece, i = i })
				table.insert(sizes, 0)
			end
		end
		local born = os.clock()
		local function draw()
			local t = os.clock() - born
			for n, part in ipairs(parts) do
				local b = bases[n]
				local cf, size, clear = at(b.i, t)
				size = math.max(size, 0.02)
				if math.abs(size - sizes[n]) > 0.01 * size then
					sizes[n] = size
					part.Size = b.piece.size * size
				end
				if math.abs(part.Transparency - clear) > 0.02 then
					part.Transparency = clear
				end
				frames[n] = cf * CF(b.piece.center * size)
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		draw()
		home.Parent = kit.folder()
		while home.Parent and os.clock() - born < life do
			task.wait()
			draw()
		end
		home:Destroy()
	end)
end

-- RASGO: as quatro garras no ar, com contorno preto. `cf` olha para onde o golpe vai; `roll` = inclinação do corte
local function rip(cf: CFrame, size: number, roll: number, flip: number, life: number, follow: (() -> Vector3)?)
	props({ "Rasgo" }, life, function(_, t)
		local q = t / life
		local go = 1 - (1 - math.min(1, q / 0.55)) ^ 3
		local here = if follow then CF(follow()) * cf.Rotation else cf
		-- some só no finzinho: meio transparente, o contorno preto tomaria a cor toda
		return here * ANG(0, 0, roll) * ANG(0, 0, if flip < 0 then pi else 0) * ANG(0, 1.15 - 1.75 * go, 0) * CF(0, 0, size * 0.25), size * (0.62 + 0.38 * go) * (1 - 0.35 * pass(q, 0.6, 1) ^ 2), pass(q, 0.84, 1)
	end, true)
end
-- anel de vento branco, em pé no meio do caminho (`axis` = para onde o vento vai)
local function gust(at: Vector3, axis: Vector3, from: number, to: number, life: number)
	kit.ring(K.aim(at, axis) * ANG(rad(90), 0, 0), PALE, from, to, life, math.max(0.18, to * 0.05))
end
-- riscos pretos e vermelhos de velocidade, de um ponto ao outro
local function dashes(from: Vector3, to: Vector3, n: number, spread: number, wide: number, life: number)
	local host = kit.anchor(CF(from), life + 0.1)
	for i = 1, n do
		local off = V(rand(-1, 1), rand(-0.7, 1), rand(-1, 1)) * spread
		local a, b = kit.at(host, off), kit.at(host, (to - from) * rand(0.75, 1.05) + off * 0.5)
		local dark = i % 3 ~= 0
		local line = kit.beam(host, a, b, ColorSequence.new(if dark then INK else BLOOD), 0, wide * rand(0.5, 1.2), NumberSequence.new(if dark then 0.1 else 0))
		line.LightEmission, line.Segments = if dark then 0 else 0.8, 1
		kit.tween(a, life, { Position = b.Position }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		kit.tween(line, life, { Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
end
-- o chão sente: poeira, pedras, rachaduras e onda
local function slam(ground: Vector3, radius: number, power: number)
	local soil = kit.soil(ground)
	kit.dust(ground, radius, soil.color)
	kit.cracks(ground, radius * 0.95, BLOOD, math.floor(6 + 4 * power), 1.6)
	kit.debris(ground, radius * 0.4, math.floor(5 + 7 * power), 30 + 16 * power, 1 + 0.4 * power)
	kit.groundRing(ground + V(0, 0.3, 0), PALE, radius * 1.25, 0.34, 1 + power * 0.4)
end
local function shake(s: any, at: Vector3, power: number, time: number)
	local lens = s.mine
	if lens then
		lens.shake(power, time)
		lens.punch(2 + power * 2, 0.22)
	else
		K.hit(s, power * 0.5, at)
	end
end
-- cacos soltos: voam, giram, quicam uma vez e param no chão até sumir
local function scatter(names: { string }, frames: { CFrame }, sizes: number, from: Vector3, force: number, floor: number, life: number)
	local shot = {}
	for i, cf in ipairs(frames) do
		local out = (cf.Position - from) * V(1, 0, 1)
		out = if out.Magnitude > 0.2 then out.Unit else V(rand(-1, 1), 0, rand(-1, 1)).Unit
		shot[i] = { p = cf.Position, v = out * force * rand(0.55, 1.05) + V(0, force * rand(0.65, 1.15), 0), r = cf.Rotation, axis = V(rand(-1, 1), rand(-1, 1), rand(-1, 1) + 0.01).Unit, spin = rand(5, 12), hops = 0 }
	end
	local rest = sizes * 0.42
	props(names, life, function(i, t)
		local b = shot[i]
		local dt = math.min(t - (b.last or 0), 0.06)
		b.last = t
		if b.hops < 3 then
			b.v += V(0, -92 * dt, 0)
			b.p += b.v * dt
			b.r = CFrame.fromAxisAngle(b.axis, b.spin * dt) * b.r
			if b.p.Y < floor + rest and b.v.Y < 0 then
				b.p, b.hops = V(b.p.X, floor + rest, b.p.Z), b.hops + 1
				b.v, b.spin = b.v * V(0.45, -0.3, 0.45), b.spin * 0.45
			end
		end
		local last = pass(t, life - 0.5, life)
		return CF(b.p - V(0, rest * 2 * last, 0)) * b.r, sizes * (1 - 0.5 * last), 0
	end)
end

--------------------------------------------------------------------------------
-- CLIQUE: garras que alternam de lado, seis rasgos seguidos, um de baixo para cima e o final com as duas patas
--------------------------------------------------------------------------------
local function lunge(model: Model?, turn: number, leap: number, time: number)
	QuatroCaudas.act(model, { Time = time, body = function(t, home)
		local q = sin(pi * clamp(t / time, 0, 1))
		return home * CF(0, leap * q, -1.3 * q) * ANG(0, turn * sin(2 * pi * clamp(t / time, 0, 1)), 0)
	end })
end
-- a patada de fogo do arquivo do dono (VfxGarra); se o modelo não chegou, o rasgo desenhado aqui
local function paw(at: Vector3, dir: Vector3, size: number, swipe: VfxGarra.Swipe, life: number, heat: number, boom: boolean?)
	if not VfxGarra.swipe(at, dir, size, swipe, life, heat, boom) and kit.visible(at) then
		rip(K.aim(at, dir), size * 0.9, rad((swipe.from + swipe.to) / 2), if swipe.from > 90 then 1 else -1, life)
	end
end
local COMBO = { VfxGarra.Down, VfxGarra.Back, VfxGarra.Wide }
function VfxFera.luta(model: Model?): any
	return K.luta({
		blow = function(here, dir, step, _color)
			local flip = if step % 2 == 0 then -1 else 1
			if step >= 5 then -- de baixo para cima
				lunge(model, 0.15, 2.6, 0.34)
				paw(here + dir * 3 + V(0, 1.6, 0), dir, 10, VfxGarra.Up, 0.34, 1.6, true)
				gust(here + dir * 4, V(0, 1, 0), 2, 8, 0.32)
				kit.dust(K.floor(here + dir * 4), 6, kit.soil(here).color)
			else
				lunge(model, flip * 0.42, 0.5, 0.26)
				paw(here + dir * 3 + V(0, 0.7, 0), dir, 7.6 + step * 0.5, COMBO[clamp(step, 1, 3)], 0.3, 1)
			end
		end,
		flurry = function(here, dir, n, _color)
			local flip = if n % 2 == 0 then -1 else 1
			lunge(model, flip * 0.5, 0.3, 0.14)
			paw(here + dir * rand(2.8, 3.8) + V(0, rand(0, 1.6), 0), dir, rand(6.4, 7.8), if flip > 0 then VfxGarra.Down else VfxGarra.Back, 0.24, 0.6)
			dashes(here + dir * 1.5, here + dir * 9, 3, 2.2, 0.3, 0.16)
			if n % 2 == 0 then
				gust(here + dir * 5.5, dir, 1.4, 5, 0.22)
			end
		end,
		final = function(center, ground, dir, radius, _color)
			lunge(model, 0, 1.2, 0.36)
			paw(center - dir * 1.4 + V(0, 1, 0), dir, 11, VfxGarra.Down, 0.4, 2, true) -- as duas patas, cruzadas
			paw(center - dir * 1.2 + V(0, 1, 0), dir, 11, VfxGarra.Back, 0.4, 2)
			Formas.spikes(center, INK, 9, 1.5, radius * 0.8, 0.7, 0.26)
			gust(center, dir, 3, radius * 0.8, 0.34)
			slam(ground, radius, 1.1)
		end,
	})
end

--------------------------------------------------------------------------------
-- Z: MÃOS DA FERA. O braço de chakra corre, agarra quem encontrar primeiro e duas mãos brotam do chão e esmagam ali
--------------------------------------------------------------------------------
type Grab = { spot: Vector3?, at: number }
local grabs: { [Model]: Grab } = setmetatable({}, { __mode = "k" }) :: any
local function wrist(cf: CFrame, up: Vector3, out: Vector3): CFrame -- dedos para `up`, a palma virada contra `out`
	return CFrame.fromMatrix(cf.Position, out:Cross(-up), out, -up)
end
local function crush(s: any)
	local a = s.ability
	local wait, size = a.Esmaga.Wait, a.Esmaga.Size
	local ground = K.floor(s.pos)
	local side = K.side(s.dir)
	if s.model and grabs[s.model] then
		grabs[s.model].spot = s.pos
	end
	Audio.play("FeraPedra", 0.7, 1.2, ground)
	kit.cracks(ground, size * 0.8, BLOOD, 7, 1.2)
	kit.dust(ground, size * 0.6, kit.soil(ground).color)
	kit.debris(ground, size * 0.3, 7, 34, 1)
	props({ "Mao", "Mao" }, wait + 0.75, function(i, t)
		local way = side * (if i == 1 then 1 else -1)
		local rise, shut, gone = K.out(pass(t, 0, wait * 0.6)), pass(t, wait * 0.62, wait) ^ 2, soft(pass(t, wait + 0.3, wait + 0.75))
		local high = -9 + 13.2 * rise - 1.6 * shut - 12 * gone
		local lean = 0.3 - 0.95 * shut -- abre para fora e fecha em cima dele
		local up = (V(0, 1, 0) * cos(lean) + way * sin(lean)).Unit
		local out = (way * cos(lean) - V(0, 1, 0) * sin(lean)).Unit
		return wrist(CF(ground + way * (size * (0.62 - 0.36 * shut)) + V(0, high, 0)), up, out), size * 0.33, 0
	end)
	task.wait(wait)
	Audio.play("FeraBate", 0.9, 1.05, ground)
	slam(ground, size, 1.2)
	Formas.spikes(ground + V(0, 3.4, 0), INK, 10, 1, size * 0.95, 0.8, 0.28)
	gust(ground + V(0, 3.4, 0), V(0, 1, 0), 3, size * 1.1, 0.34)
	kit.sparks(ground + V(0, 3.4, 0), HOT, 16, 40)
	shake(s, ground, 1.1, 0.3)
end
function VfxFera.maos(s: any)
	if s.more == "esmaga" then
		return crush(s)
	end
	local a = s.ability
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local run, wide = a.Range / a.Speed, a.Size
	local grab: Grab = { spot = nil, at = 0 }
	if s.model then
		grabs[s.model] = grab
	end
	local side = K.side(s.dir)
	local root = s.pos + V(0, 0.4, 0) + side * 1.2
	QuatroCaudas.act(s.model, { Time = cast + run + 0.7, rear = function(t) return if t < cast + run + 0.3 then 0.85 else 0 end, body = function(t, home) -- recua, solta o braço e volta
		return home * CF(0, 0, 1.4 * soft(t / cast) * (1 - pass(t, cast, cast + 0.07)) - 1.5 * pass(t, cast, cast + 0.07) * (1 - pass(t, cast + run, cast + run + 0.4)))
	end, slash = function(t, arm)
		return if arm < 0 then 0.5 else -0.9 + 2.6 * K.out(pass(t, cast * 0.7, cast + 0.08))
	end })
	kit.dust(K.floor(s.pos), 5, kit.soil(s.pos).color)
	task.wait(cast)
	shake(s, s.pos + s.dir * 6, 0.5, 0.2)
	local far = root + s.dir * a.Range
	local total = run + 0.75
	local function hand(t: number): Vector3 -- para em quem pegou; depois volta
		local reach = root:Lerp(far, math.min(1, t / run))
		local spot = grab.spot
		if spot then
			if grab.at == 0 then
				grab.at = t
			end
			reach = reach:Lerp(spot + V(0, 1, 0), pass(t, grab.at, grab.at + 0.08))
		end
		return reach:Lerp(root, soft(pass(t, total - 0.34, total)))
	end
	QuatroCaudas.rope(total, 0.6, function(u, q)
		local t = q * total
		local tip = hand(t)
		local wave = sin(u * pi)
		local loose = 1 - 0.6 * pass(t, run, run + 0.2)
		return root:Lerp(tip, u) + V(0, wave * (1.3 + 0.9 * sin(t * 15 + u * 5)) * loose, 0) + side * (sin(u * 8 - t * 20) * wave * 0.9 * loose), 1.75 * (1 - 0.95 * pass(t, total - 0.2, total))
	end)
	props({ "Mao" }, total, function(_, t)
		local tip = hand(t)
		local fold = pass(t, run, run + 0.1) * (if grab.spot then 0.6 else 0.2)
		return K.aim(tip, s.dir) * ANG(-fold, 0, sin(t * 14) * 0.1), wide * 0.36 * (0.5 + 0.5 * pass(t, 0, 0.1)) * (1 - 0.8 * pass(t, total - 0.2, total)), 0
	end)
	dashes(root, root + s.dir * a.Range * 0.6, 6, 2.4, 0.45, 0.3)
	local rings = 5
	for i = 1, rings do -- o ar abre em anéis por onde a mão passa
		local at = root + s.dir * a.Range * i / (rings + 1)
		if grab.spot and (at - s.pos):Dot(s.dir) > (grab.spot - s.pos):Dot(s.dir) then
			break
		end
		gust(at, s.dir, 1.6, wide * (0.75 + 0.12 * i), 0.36)
		kit.dust(K.floor(at), wide * 0.6, kit.soil(at).color)
		task.wait(run / rings)
	end
end

--------------------------------------------------------------------------------
-- X: MARTELO DE CONCRETO. As caudas entram no chão, arrancam um bloco com ferro e tudo, erguem e batem na cabeça do inimigo até ele se partir
--------------------------------------------------------------------------------
local CACOS = { "Caco1", "Caco2", "Caco3", "Caco4", "Caco5", "Caco6" }
local HEART = { V(0.62, 0.09, -0.6), V(-0.5, -0.07, -0.72), V(-0.02, 0.05, 0.05), V(0.74, -0.09, 0.52), V(-0.72, 0.11, 0.32), V(-0.1, -0.05, 0.84) } -- o meio de cada caco, para eles se afastarem
local GRIP = { V(-1, 0.1, 0.55), V(-0.95, 0.35, -0.5), V(0.95, 0.35, -0.5), V(1, 0.1, 0.55) } -- onde cada cauda segura
function VfxFera.martelo(s: any)
	local a = s.ability
	local cast, hits, gap = if type(s.time) == "number" then s.time else a.CastTime, a.Hits, a.Interval
	local radius = if type(s.more) == "number" then s.more else a.Size
	local ground = K.floor(s.pos)
	local home = K.floor(s.pos - s.dir * math.max(2, a.Range * 0.52)) -- o buraco de onde ele sai: entre ela e o alvo
	local size = clamp(radius * 0.4, 4, 7.5)
	local last = cast + (hits - 1) * gap
	local face = K.aim(V(0, 0, 0), s.dir).Rotation
	local side = K.side(s.dir)
	local head = ground + V(0, 4.6 + size * 0.45, 0) -- a parte de baixo do bloco para na cabeça
	local high = ground - s.dir * (size * 0.75) + V(0, 12 + size * 1.9, 0)
	local function block(t: number): CFrame
		local buried = CF(home - V(0, size * 0.62, 0)) * face
		if t < cast then -- treme preso, solta de uma vez e sobe de lado
			local tug, up = pass(t, 0.22, 0.42), K.out(pass(t, 0.42, cast - 0.17))
			local low = buried * CF(sin(t * 90) * 0.12 * tug * (1 - up), size * 0.2 * tug, 0) * ANG(0.1 * tug, 0, 0)
			local top = CF(high) * face * ANG(0.75, 0.25, 0.1)
			local lift = low:Lerp(top, up)
			lift += V(0, sin(up * pi) * 2.5, 0) + side * (sin(up * pi) * 3)
			local fall = pass(t, cast - 0.13, cast) ^ 2
			return lift:Lerp(CF(head) * face, fall)
		end
		local n = math.min(hits - 1, math.floor((t - cast) / gap))
		local q = (t - cast - n * gap) / gap
		if n >= hits - 1 then
			return CF(head) * face
		end
		local up = K.out(pass(q, 0.1, 0.6)) * (1 - pass(q, 0.79, 1) ^ 2)
		local goal = if n == hits - 2 then head - V(0, 2.2, 0) else head
		return CF(head:Lerp(goal, pass(q, 0.7, 1)):Lerp(high + V(0, 1.5 * n, 0), up)) * face * ANG(0.62 * up, (if n % 2 == 0 then -0.3 else 0.3) * up, 0)
	end
	local open = { 0, 0.05, 0.12, 0.18 } -- quanto os cacos já se separaram depois de cada batida
	local function beat(t: number): number
		return if t < cast then 0 else math.min(hits, math.floor((t - cast) / gap) + 1)
	end
	QuatroCaudas.act(s.model, { Time = last + 0.75, tail = function(i, t)
		local cf = block(math.min(t, last))
		local g = GRIP[5 - i]
		local tip = (cf * CF(g * size)).Position
		local back = 1 - soft(pass(t, last + 0.08, last + 0.7))
		if t > last then
			tip = tip:Lerp(ground + V(0, 1, 0) + side * ((i - 2.5) * 3), pass(t, last, last + 0.1))
		end
		local out = side * (if g.X > 0 then 1 else -1) * size * 1.1
		return tip, tip - s.dir * (size * 0.55) + out + V(0, 3.4, 0), soft(pass(t, 0.02, 0.26)) * back, 1.35
	end, rear = function(t)
		return if t < 0.2 then 0 elseif t < cast - 0.1 then 0.8 elseif t < last then 0.45 else 0
	end, slash = function(t, arm) -- os braços abrem para equilibrar o peso
		return 0.5 + 0.25 * sin(t * 9 + arm)
	end, body = function(t, base)
		local q = if t < cast then 0 else sin(pi * pass((t - cast) % gap, 0, gap * 0.45)) * (if t < last + gap * 0.45 then 1 else 0)
		return base * CF(0, -0.5 * q, 0.5 * soft(t / cast) * (1 - pass(t, last, last + 0.5))) * ANG(-0.16 * q, 0, 0)
	end })
	props(CACOS, last + 0.02, function(i, t)
		local wide = open[math.min(#open, beat(t) + 1)] * size
		local jolt = if t > cast and (t - cast) % gap < 0.1 then 0.12 else 0
		return block(t) * CF(HEART[i] * wide) * ANG(HEART[i].Z * wide * 0.03, rand(-jolt, jolt) * 0.3, HEART[i].X * wide * 0.03), size, 0
	end)
	-- arrancando
	task.wait(0.22)
	Audio.play("FeraPedra", 0.8, 0.95, home)
	kit.cracks(home, size * 1.7, BLOOD, 9, last + 1)
	kit.dust(home, size * 1.2, kit.soil(home).color)
	shake(s, home, 0.45, 0.25)
	task.wait(0.22)
	kit.scorch(home, size * 1.25, last + 3) -- a marca de onde ele saiu
	kit.debris(home, size * 0.8, 14, 38, 1.4)
	kit.rocks(home, size * 1.25, 8, 1.6)
	kit.dust(home, size * 1.8, kit.soil(home).color)
	gust(home + V(0, 2, 0), V(0, 1, 0), size * 0.8, size * 2.2, 0.36)
	task.wait(cast - 0.44)
	for n = 1, hits do
		local final = n == hits
		local at = ground + V(0, 4.6, 0)
		Audio.play("FeraBate", if final then 1 else 0.8, 1.05 - n * 0.08, ground)
		Formas.spikes(at, INK, if final then 14 else 8, 1.4, radius * (if final then 1.15 else 0.7), if final then 1 else 0.6, 0.26)
		gust(at, V(0, 1, 0), 3, radius * (if final then 1.5 else 0.9), 0.36)
		kit.smoke(kit.at(kit.anchor(CF(at), 2.6)), radius * 0.5, size * (if final then 0.8 else 0.5), if final then 14 else 7, 1, CEMENT) -- pó de cimento
		slam(ground, radius * (0.6 + 0.2 * n), 0.4 + 0.5 * n)
		shake(s, ground, 0.6 + 0.45 * n, 0.22 + 0.08 * n)
		if final then
			local frames, big = {}, block(last)
			for i, h in ipairs(HEART) do
				frames[i] = big * CF(h * size * 1.2)
			end
			Audio.play("FeraPedra", 1, 0.8, ground)
			scatter(CACOS, frames, size * 0.86, at - V(0, 2, 0), 30, ground.Y, 3.2)
			local bits, spots = {}, {}
			for i = 1, K.many(8) do
				bits[i], spots[i] = CACOS[i % 6 + 1], CF(at + V(rand(-1, 1), rand(0, 1), rand(-1, 1)) * size) * ANG(i, i * 2, 0)
			end
			scatter(bits, spots, size * 0.3, at - V(0, 2, 0), 46, ground.Y, 2.4)
			Formas.crater(ground, radius * 0.75, BLOOD, 3)
			if s.mine then
				s.mine.impact(0.7, at, BLOOD)
			end
		else
			local bits, spots = {}, {}
			for i = 1, 4 do
				bits[i], spots[i] = CACOS[(i + n) % 6 + 1], CF(at + V(rand(-1, 1), 0.3, rand(-1, 1)) * size) * ANG(i, n, 0)
			end
			scatter(bits, spots, size * 0.24, at, 34, ground.Y, 1.8) -- lascas que pulam a cada batida
			task.wait(gap)
		end
	end
end

--------------------------------------------------------------------------------
-- V: FÚRIA DA FERA. Avança, joga para o alto, rasga por todos os lados e crava no chão
--------------------------------------------------------------------------------
type Dive = { at: number, spot: Vector3 }
local dives: { [Model]: Dive } = setmetatable({}, { __mode = "k" }) :: any
function VfxFera.furia(s: any)
	if s.more == "crava" then
		local ground = K.floor(s.pos)
		if s.model then
			dives[s.model] = { at = os.clock(), spot = s.pos }
		end
		task.wait(0.18)
		local radius = s.ability.Size
		Audio.play("FeraBate", 1, 0.85, ground)
		slam(ground, radius, 1.8)
		Formas.crater(ground, radius * 0.7, BLOOD, 2.6)
		Formas.spikes(ground + V(0, 2, 0), INK, 14, 2, radius * 1.15, 1.1, 0.3)
		for i = 1, 3 do
			gust(ground + V(0, 0.8 + i * 2.4, 0), V(0, 1, 0), 3, radius * (1.7 - i * 0.35), 0.3 + i * 0.07)
		end
		rip(CF(ground + V(0, 3, 0)) * K.aim(V(0, 0, 0), s.dir).Rotation, radius * 0.85, 0.25, 1, 0.45)
		rip(CF(ground + V(0, 3, 0)) * K.aim(V(0, 0, 0), -s.dir).Rotation, radius * 0.85, -0.25, 1, 0.45)
		kit.sparks(ground + V(0, 2, 0), HOT, 24, 54)
		shake(s, ground, 1.8, 0.45)
		if s.mine then
			s.mine.impact(0.8, ground, BLOOD)
		end
		return
	end
	local a = s.ability
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local foe = if typeof(s.more) == "Instance" and s.more:IsA("Model") then s.more else nil
	local mark = foe and (foe:FindFirstChild("HumanoidRootPart") or foe.PrimaryPart)
	local lost = s.pos + s.dir * a.Range * 0.5
	local reach = if foe then clamp(foe:GetExtentsSize().Magnitude * 0.3, 2.5, 16) else 3
	local function there(): Vector3
		if mark and mark:IsA("BasePart") and mark.Parent then
			lost = mark.Position
		end
		return lost
	end
	if s.model then
		dives[s.model] = nil
	end
	local total = cast + a.Hits * a.Interval
	local spots = {}
	for i = 0, a.Hits + 2 do -- cada pulo vai para outro lado dele, uma vez por cima e outra por baixo
		spots[i] = V(cos(i * 2.35), if i % 2 == 0 then 0.42 else -0.12, sin(i * 2.35)) * (reach + 4.2)
	end
	local function jump(t: number): Vector3
		local n = clamp((t - cast) / a.Interval, 0, a.Hits + 1.99)
		local i = math.floor(n)
		return (spots[i] :: Vector3):Lerp(spots[i + 1], K.out(n - i))
	end
	local leap: Vector3? = nil
	QuatroCaudas.act(s.model, { Time = total + 1.1, rear = function(t) return if t < total then 1 else 0 end, slash = function(t, arm)
		return if t < cast then 0.4 else 1.3 + 1.5 * sin(t / a.Interval * pi + (if arm > 0 then 0 else pi))
	end, body = function(t, home)
		local goal = there()
		if t < cast then -- agacha e dispara
			local q = pass(t, cast * 0.3, cast) ^ 2
			return CFrame.lookAt(s.pos:Lerp(goal + jump(cast), q), goal * V(1, 0, 1) + V(0, s.pos:Lerp(goal, q).Y, 0) + s.dir * 0.1)
		end
		local dive = s.model and dives[s.model]
		if not dive then
			if t > total + 0.3 then -- o aviso não veio (o golpe foi cortado): volta para o lugar
				return CFrame.lookAt((goal + jump(total)):Lerp(home.Position, soft(pass(t, total + 0.3, total + 0.7))), home.Position + home.LookVector * 60)
			end
			local p = goal + jump(t)
			leap = p
			local look = goal - p
			return CFrame.lookAt(p, p + V(look.X, look.Y * 0.4, look.Z)) * ANG(0, 0, sin(t * 21) * 0.3)
		end
		local d = os.clock() - dive.at
		local from = leap or home.Position
		local hit = dive.spot
		if d < 0.18 then -- por cima dele, até o chão
			local q = d / 0.18
			return CFrame.lookAt(from:Lerp(hit + V(0, 9, 0), math.min(1, q * 2)):Lerp(hit + V(0, 1, 0), pass(q, 0.45, 1) ^ 2), hit - V(0, 3, 0) + s.dir * 2) * ANG(-0.5, 0, 0)
		end
		local q = soft(pass(d, 0.42, 0.85))
		local rest = CFrame.lookAt(hit, hit + s.dir)
		return rest:Lerp(home, q) + V(0, sin(q * pi) * 4, 0)
	end })
	slam(K.floor(s.pos), 7, 0.4)
	dashes(s.pos - s.dir * 2, there(), 9, 2.6, 0.55, cast + 0.1)
	task.wait(cast)
	shake(s, there(), 0.6, 0.2)
	gust(there() - V(0, 1, 0), V(0, 1, 0), 2, reach + 9, 0.34)
	kit.dust(K.floor(there()), reach + 5, kit.soil(there()).color)
	for i = 1, a.Hits do
		if s.model and dives[s.model] then
			break
		end
		local goal = there()
		local from = goal + (spots[i] :: Vector3)
		local look = K.aim(from:Lerp(goal, 0.35), (goal - from) * V(1, 0.4, 1))
		local flip = if i % 2 == 0 then -1 else 1
		rip(look, clamp(reach * 1.15 + 3, 5.5, 14), flip * rand(0.15, 1), flip, 0.24)
		dashes(from, goal * 2 - from, 3, 1.6, 0.36, 0.16)
		kit.sparks(goal, HOT, 6, 26)
		if i % 3 == 0 then
			gust(goal, goal - from, 2, reach + 5.5, 0.26)
			Formas.spikes(goal, INK, 6, 1, reach + 4, 0.5, 0.2)
			shake(s, goal, 0.35, 0.12)
		end
		if i % 2 == 0 then
			Audio.play("FeraGarra", 0.55, 0.95 + i * 0.03, goal)
		end
		task.wait(a.Interval)
	end
end

--------------------------------------------------------------------------------
-- F: BROCA CARMESIM. Ela sobe girando como uma broca, as caudas abrem em hélice, puxa quem está perto e estoura
--------------------------------------------------------------------------------
function VfxFera.broca(s: any)
	local a = s.ability
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local radius = if type(s.more) == "number" then s.more else a.Size
	local ground = K.floor(s.pos)
	local last = cast + (a.Hits - 1) * a.Interval
	local function turn(t: number): number -- pega velocidade e trava no estouro
		local q = math.min(t, last)
		return -(9 * q * q + 5 * q)
	end
	local function up(t: number): number
		return 4.2 * soft(pass(t, cast * 0.4, cast + 0.1)) * (1 - pass(t, last - 0.12, last) ^ 2)
	end
	QuatroCaudas.act(s.model, { Time = last + 0.6, body = function(t, home)
		local tuck = soft(pass(t, 0, cast)) * (1 - soft(pass(t, last - 0.05, last + 0.2)))
		return CF(home.Position + V(0, up(t), 0)) * ANG(0, turn(t) * tuck, 0) * home.Rotation * ANG(-1.1 * tuck, 0, 0)
	end, tail = function(i, t)
		local w = soft(pass(t, 0, cast)) * (1 - soft(pass(t, last + 0.12, last + 0.55)))
		local spin = turn(t) + i * pi / 2
		local wide = radius * (0.42 + 0.3 * pass(t, last - 0.06, last + 0.06))
		local base = s.pos + V(0, up(t), 0)
		return base + K.polar(-spin, wide, -2 + (i % 2) * 1.4 - 1.2 * pass(t, last - 0.1, last)), base + K.polar(-spin + 0.95, wide * 0.8, 3), w, 1.1
	end })
	kit.dust(ground, radius * 0.5, kit.soil(ground).color)
	-- as garras viram um cone de rasgos em volta dela, estreito no chão e largo em cima
	props({ "Rasgo", "Rasgo", "Rasgo", "Rasgo", "Rasgo", "Rasgo" }, last + 0.1, function(i, t)
		local level = math.floor((i - 1) / 2)
		local show = pass(t, cast * 0.45 + level * 0.08, cast + level * 0.08)
		return CF(ground + V(0, 0.9 + level * 2.6, 0)) * ANG(0, turn(t) * (1.25 - level * 0.12) + i * pi + level * 0.8, 0) * ANG(0.1, 0, 0.12 - level * 0.05), radius * (0.3 + level * 0.17) * (0.02 + 0.98 * show), 0
	end, true)
	task.wait(cast)
	Audio.play("FeraBroca", 0.8, 1, ground)
	for i = 1, a.Hits - 1 do
		if i % 2 == 1 then
			Formas.spikes(ground + V(0, 1.4, 0), INK, 6, radius * 0.25, radius * 0.9, 0.6, 0.2)
			kit.debris(ground, radius * 0.3, 4, 30, 0.9)
			kit.dust(ground, radius * 0.75, kit.soil(ground).color)
			kit.groundRing(ground + V(0, 0.3, 0), HOT, radius * 0.8, 0.26, 0.8)
		else
			gust(ground + V(0, 1 + i * 0.7, 0), V(0, 1, 0), radius * 0.9, radius * 0.35, 0.24) -- o vento entra junto com quem é puxado
			shake(s, ground, 0.35, 0.12)
		end
		task.wait(a.Interval)
	end
	Audio.play("FeraBate", 1, 0.95, ground)
	slam(ground, radius, 1.6)
	local host = kit.anchor(CF(ground + V(0, 0.35, 0)), 1)
	for i = 1, 8 do -- o redemoinho preto e vermelho que fica no chão
		Formas.arc(host, CF(0, i * 0.03, 0), radius * (0.3 + i * 0.09), i * 1.9, 2.4, radius * 0.11, if i % 2 == 0 then BLOOD else INK, 0.1, 0.55 + i * 0.04)
	end
	kit.tween(host, 0.9, { CFrame = host.CFrame * ANG(0, -3.4, 0) }, Enum.EasingStyle.Quart)
	for i = 0, 3 do
		rip(CF(ground + V(0, 2.6, 0)) * ANG(0, i * pi / 2, 0), radius * 0.8, 0.12, 1, 0.42)
	end
	Formas.spikes(ground + V(0, 2, 0), INK, 14, 2, radius * 1.2, 1, 0.3)
	gust(ground + V(0, 1.5, 0), V(0, 1, 0), 3, radius * 1.45, 0.42)
	kit.sparks(ground + V(0, 2, 0), HOT, 22, 50)
	shake(s, ground, 1.4, 0.35)
end

return VfxFera
