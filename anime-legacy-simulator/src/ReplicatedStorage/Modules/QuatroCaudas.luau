--!strict
-- QuatroCaudas (ModuleScript) — ReplicatedStorage > Modules > QuatroCaudas
-- O CORPO da forma de quatro caudas do Vendaval, na tela de quem está vendo: a fera de blocos escuros (SeaMeshes.QuatroCaudas) no lugar do personagem, de quatro patas.
-- O ANDAR é de bicho, por contas daqui: cada pata fica plantada no chão enquanto o corpo passa por cima dela, e o cotovelo e o joelho dobram sozinhos para alcançá-la; correndo ela
-- galopa (as de trás empurram, a cintura estica, as da frente recebem e o lombo encolhe); nas curvas o corpo deita e a cabeça vira antes; as caudas têm peso, atrasam e chicoteiam.
-- A boca abre de verdade: o queixo é uma peça. O corpo normal some só na tela (nada muda no servidor, nas juntas R6 nem nas colisões).
-- Um laço só move todos. De longe as caudas viram peças inteiras, bem mais leves. Quem liga e desliga é o SabioCliente.

local RunService = game:GetService("RunService")
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local VfxBijudama = require(script.Parent:WaitForChild("VfxBijudama"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local AURA = ColorSequence.new(Color3.fromRGB(255, 22, 16), Color3.fromRGB(150, 0, 12)) -- as chamas da aura, da base para a ponta
local FLARE = ColorSequence.new(Color3.fromRGB(255, 48, 30), Color3.fromRGB(205, 0, 12))
local V, CF = Vector3.new, CFrame.new
local sin, cos, clamp, pi = math.sin, math.cos, math.clamp, math.pi

local QuatroCaudas = {}
QuatroCaudas.Name = "QuatroCaudas"
QuatroCaudas.Far = 130 -- studs: daqui para longe, as caudas inteiras do arquivo
local LINKS = 36 -- fatias de cada cauda (Gomo1..36): a grossura de cada uma já vem na malha, tirada da mesma conta de `tail`
local LIMBS = { "Tronco", "Quadril", "BracoD", "AnteD", "MaoD", "BracoE", "AnteE", "MaoE", "PernaD", "CanelaD", "PeD", "PernaE", "CanelaE", "PeE", "Cabeca", "Queixo", "Goela", "Glow" }
local ARM, FORE, THIGH, SHIN, SOLE = 0.9, 0.92, 0.88, 0.92, 0.26 -- comprimento dos ossos e altura do pulso: os mesmos números de tools/fauna/fera_corpo.py
local WAIST, HINGE = V(0, -0.14, 0), V(0, -0.16, 0.3) -- onde a cintura dobra (a partir do meio do tronco) e onde o queixo gira (a partir do meio da cabeça)
local ROOTS = { V(0.32, -0.61112, 0.27), V(0.133, -0.41066, 0.257), V(-0.1664, -0.46206, 0.315), V(-0.3337, -0.651212, 0.283) } -- onde cada cauda nasce, a partir do meio do tronco
local MOUTH = V(0, -0.28, -0.66) -- a boca, a partir da junta da cabeça

type Bit = { part: BasePart, center: CFrame }
type Strand = { links: { BasePart }, wide: { Vector3 }, shape: { Vector3 }, off: { number } } -- fatias, medida atual, medida da malha e o quanto o centro dela foge do meio
-- UM GOLPE feito com o corpo dela (VfxFera). `t` = segundos desde o começo; os lugares são do mundo
export type Act = {
	Time: number,
	body: ((t: number, home: CFrame) -> CFrame)?, -- onde o corpo aparece (home = onde ele está de verdade)
	tail: ((i: number, t: number) -> (Vector3?, Vector3?, number, number))?, -- ponta da cauda i, para onde ela faz a curva, quanto do caminho já foi (0 a 1) e a grossura
	rear: ((t: number) -> number)?, -- 0 = de quatro, 1 = de pé
	slash: ((t: number, side: number) -> number)?, -- giro do braço (radianos), no lugar da pose do corpo
	mold: ((t: number, m: { [string]: CFrame }, k: number) -> ())?, -- mexe na pose pronta antes de ela aparecer (CenaQuatroCaudas)
	grow: ((i: number, t: number) -> number)?, -- quanto da cauda i já nasceu (0 a 1)
	face: ((t: number) -> (number, number))?, -- quanto os olhos e a boca estão acesos (0 a 1)
	jaw: ((t: number) -> number)?, -- quanto a boca está aberta (0 a 1)
	born: number?,
}
type Aim = { tip: Vector3, bend: Vector3, weight: number, fat: number }
type Form = {
	model: Model, root: BasePart, home: Model, k: number, limbs: { [string]: Bit }, whole: { Bit }, strands: { Strand }, parts: { BasePart }, frames: { CFrame },
	hidden: { any }, dirty: boolean, wire: RBXScriptConnection, far: boolean?, walk: number, run: number, jump: number, phase: number, dx: number, dz: number, blow: number, gather: number,
	kick: number, heldAt: number, orb: number, ball: Vector3, mouth: Vector3, fade: number, skip: number, last: number,
	act: Act?, aims: { Aim? }, aura: BasePart?, flame: boolean,
	yaw: number, off: number, turn: number, drive: number, last_pace: number, gait: number, air: number, landed: number, landing: number, falling: boolean, grown: { number }, tails: { Tail }, speed: Vector3, lit: number, ember: number, jaw: number, wind: number, head: CFrame,
}
type Tail = { p1: Vector3, p2: Vector3, p3: Vector3, o2: Vector3, v2: Vector3, o3: Vector3, v3: Vector3 } -- pontos da curva e o quanto a cauda ainda está atrasada em relação a eles
local forms: { [Model]: Form } = {}
local loop: RBXScriptConnection? = nil

local function ease(q: number): number
	q = clamp(q, 0, 1)
	return q * q * (3 - 2 * q)
end

-- A POSE de quatro patas. `t` = relógio; f.walk, f.run, f.jump = 0 a 1; f.phase = onde está o passo; `stance` = parte da volta em que a pata está no chão. Tudo a partir do meio do
-- corpo do jogador
local SHOULDER, HIP = V(1.42, 0.52, 0.04), V(0.5, -0.42, 0.02) -- onde as patas se prendem: o ombro no tronco, a bacia no quadril
local function pose(f: Form, t: number, stride: number, stance: number): { [string]: CFrame }
	local k, w, j, run, phase = f.k, f.walk, f.jump, f.run, f.phase
	local a = 2 * pi * phase
	local still = (1 - w) * (1 - j)
	local trot, gallop = (1 - run) * w, run * w
	local breath = sin(t * 2.3)
	local roam = sin(t * 0.71) + 0.55 * sin(t * 1.37 + 1.1) -- parada, ela procura: a cabeça vai para um lado, espera, e vai para o outro
	local search = clamp(roam * 1.7, -1, 1) * still
	local land = f.landed
	-- o lombo: parada, agachada e respirando; no passo, balança; no galope, a frente sobe quando as de trás empurram e desce quando as da frente recebem
	local high = 1.74 - 0.08 * still + 0.045 * breath * still + 0.07 * trot * cos(2 * a - 0.6) + gallop * (0.15 * cos(2 * a - 5.4) + 0.12 * cos(a - 5.8)) + 0.24 * j - 0.62 * land + 0.24 * f.blow
	local pitch = -1.47 + 0.03 * breath * still + 0.05 * trot * cos(2 * a) + 0.27 * gallop * cos(a - 1.45) + 0.42 * f.air * j + 0.1 * land + f.drive + 0.3 * f.blow
	local sway = 0.13 * trot * sin(a + 0.48) + 0.08 * sin(t * 0.93) * still
	local surge = -0.2 * gallop * cos(a - 2.5) + 0.1 * f.blow + 0.12 * land
	local twist = 0.15 * trot * cos(a) + 0.07 * gallop * sin(a) + 0.06 * search + f.wind -- os ombros vão para um lado e o quadril para o outro
	local roll = 0.1 * trot * sin(a) + 0.07 * gallop * sin(a + 0.9) + 0.04 * sin(t * 0.93 + 0.7) * still
	local m: { [string]: CFrame } = {}
	local floor = CF(0, -3 * k, 0)
	local lean = CFrame.Angles(0, 0, clamp(f.turn * (0.03 + 0.05 * w), -0.4, 0.4))
	local body = floor * lean * CF(sway * k, high * k, surge * k) * CFrame.Angles(0, twist, 0)
	m.Tronco = body * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, roll, 0)
	-- a cintura: no galope encolhe e estica como mola; andando e nas curvas o quadril chega depois do peito
	local curl = 0.3 + 0.03 * sin(t * 2.3 - 0.8) * still + 0.34 * gallop * cos(a - 4.4) + 0.05 * trot * cos(2 * a - 1.2) + 0.22 * land - 0.2 * j * f.air - 0.3 * f.drive - 0.12 * f.blow
	m.Quadril = m.Tronco * CF(WAIST * k) * CFrame.Angles(curl, 0, clamp(f.turn * 0.05, -0.3, 0.3) - 0.13 * trot * cos(a - 0.5) - 0.5 * f.wind) * CFrame.Angles(0, -1.6 * roll, 0)
	-- a cabeça sai do pescoço, mas olha para onde vai: vira antes do corpo e quase não sente o sobe e desce
	local neck = m.Tronco * V(0, 0.91 * k, 0)
	local nod = -0.06 + 0.05 * breath * still - 0.13 * gallop * cos(a - 2.3) - 0.05 * trot * cos(2 * a - 1) + 0.16 * f.gather + 0.14 * f.kick + 0.28 * f.air * j - 0.3 * land + 0.1 * search * sin(t * 1.9)
	local look = clamp(-f.off * 0.7 + f.turn * 0.09, -0.75, 0.75) + 0.5 * search - twist * 0.8
	m.Cabeca = CF(neck) * CFrame.Angles(0, look, 0) * CFrame.Angles(nod, 0, -0.16 * search + 0.05 * trot * sin(a)) * CF(0, (0.38 + 0.15 * f.gather + 0.1 * f.kick) * k, (-0.5 + 0.105 * f.kick) * k)
	-- uma pata: no apoio ela fica parada no chão enquanto o corpo avança; no fim do apoio o calcanhar solta primeiro; no ar ela vai buscar a frente e chega com os dedos levantados
	local function paw(front: boolean, side: number, delay: number): CFrame
		local q = (phase - delay) % 1
		local u = clamp((q - stance) / (1 - stance), 0, 1)
		local lift = sin(pi * u ^ 0.85) ^ 1.6 * w
		local offset = (stance * 0.5 - q + 0.62 * ease(u) + 0.38 * u) * stride * w
		local rest = if front then V(side * (1.72 - 0.3 * gallop), 0, -1.12 + 0.3 * gallop) else V(side * (0.98 - 0.22 * gallop), 0, 1.02 - 0.3 * gallop)
		local spot = rest + V(f.dx, 0, f.dz) * offset + V(0, lift * (if front then 0.5 + 0.4 * run else 0.4 + 0.34 * run), 0)
		local peel = (0.5 + 0.25 * run) * w * (if u > 0 then 1 - ease(u * 1.7) else clamp((q / stance - 0.66) / 0.34, 0, 1) ^ 2) - 0.34 * w * sin(pi * u) * u
		if j > 0 then -- no ar: subindo, tudo vai para trás; caindo, as da frente procuram o chão
			local up = clamp(f.air, -1, 1)
			spot = spot:Lerp(if front then V(side * 1.5, 0.95 - 0.4 * up, -1.7 + 1.1 * up) else V(side * 0.85, 0.7 + 0.1 * up, 1.5 + 0.55 * up), j)
			peel += (0.55 + 0.3 * up - peel) * j
		end
		return floor * CF(spot * k) * CFrame.Angles(0, side * -0.16, 0) * CF(0, 0, -0.42 * k) * CFrame.Angles(-peel, 0, 0) * CF(0, SOLE * k, 0.42 * k)
	end
	local delay, pair = 0.377 + 0.075 * run, 0.5 - 0.39 * run
	m.PeD, m.MaoD, m.PeE, m.MaoE = paw(false, 1, 0), paw(true, 1, delay), paw(false, -1, pair), paw(true, -1, pair + delay)
	for i, spot in ipairs(ROOTS) do
		local wave = pi * t + i * 1.43
		m["Cauda" .. i] = CF(m.Quadril * ((spot - WAIST) * k)) * CFrame.Angles(0.067 * sin(wave) + 0.076 * w * sin(2 * a - i * 0.48) - 0.22 * j - 0.16 * w * run, 0.103 * cos(wave) + 0.095 * w * sin(a - i * 0.39), 0)
	end
	return m
end
-- DOIS OSSOS até a pata: dá o lugar do cotovelo (ou do joelho). `pole` = para que lado a junta aponta; `knee` = 1 quando ela aponta para trás (braço), -1 para a frente (perna)
local function bend(m: { [string]: CFrame }, upper: string, lower: string, hand: string, socket: Vector3, l1: number, l2: number, pole: Vector3, knee: number)
	local goal = m[hand]
	local gap = goal.Position - socket
	local long, all = gap.Magnitude, l1 + l2
	local way = if long > 0.001 then gap / long else V(0, -1, 0)
	if long > all * 1.07 then -- não alcança: a pata sai do chão e vem junto
		long = all * 1.07
		goal = CF(socket + way * long) * goal.Rotation
		m[hand] = goal
	end
	local out = pole - way * pole:Dot(way)
	out = if out.Magnitude > 0.02 then out.Unit else V(0, 0, knee)
	local joint: Vector3
	if long >= all * 0.999 then
		joint = socket + way * (long * l1 / all) -- esticada até o fim, as peças ainda cedem um pouco
	else
		local near = clamp((l1 * l1 + long * long - l2 * l2) / (2 * l1 * math.max(long, 0.05)), -1, 1)
		joint = socket + way * (l1 * near) + out * (l1 * math.sqrt(1 - near * near))
	end
	local function limb(from: Vector3, to: Vector3): CFrame
		local up = (from - to).Unit
		local right = up:Cross(out * knee).Unit
		return CFrame.fromMatrix(from, right, up, right:Cross(up))
	end
	m[upper], m[lower] = limb(socket, joint), limb(joint, goal.Position)
end
local function solve(f: Form, m: { [string]: CFrame })
	local k = f.k
	for letter, side in pairs({ D = 1, E = -1 }) do
		local wild = f.blow
		bend(m, "Braco" .. letter, "Ante" .. letter, "Mao" .. letter, m.Tronco * (V(side * SHOULDER.X, SHOULDER.Y, SHOULDER.Z) * k), ARM * k, FORE * k, V(side * (0.3 + 0.8 * wild), 0.1 - 0.4 * wild, 1 - 0.7 * wild), 1)
		bend(m, "Perna" .. letter, "Canela" .. letter, "Pe" .. letter, m.Quadril * (V(side * HIP.X, HIP.Y, HIP.Z) * k), THIGH * k, SHIN * k, V(side * 0.4, 0.15, -1), -1)
	end
	local gape = CF(HINGE * k)
	m.Glow = m.Cabeca
	m.Queixo = m.Cabeca * gape * CFrame.Angles(-0.6 * f.jaw, 0, 0)
	m.Goela = m.Cabeca * gape * CFrame.Angles(-0.3 * f.jaw, 0, 0) * CF(-HINGE * k) * CF(0, -0.29 * k, -0.05 * k)
end

-- a grossura ao longo da cauda (u = 0 na base, 1 na ponta): a mesma conta que fez as fatias em tools/fauna/fera_corpo.py
local function girth(u: number): number
	return (0.27 + 0.2 * ease(u / 0.4)) * (1 - clamp((u - 0.66) / 0.34, 0, 1) ^ 1.7) + 0.012
end

-- para onde a cauda `i` quer ir agora: cada uma varre do chão até por cima do corpo no próprio tempo, a base primeiro e a ponta por último (é isso que faz o chicote). Correndo, elas
-- se deitam para trás e ondulam com o galope
local LOW, HIGH = { 16, 47, 53, 21 }, { 50, 16, 13, 47 } -- graus: altura do meio do balanço e o quanto abre para o lado
local function heading(side: number, open: number, rise: number): Vector3
	return V(side * sin(open) * cos(rise), sin(rise), cos(open) * cos(rise))
end
local function want(f: Form, i: number, t: number, start: Vector3): (Vector3, Vector3, Vector3)
	local side = if i <= 2 then 1 else -1
	local go = f.walk * (0.35 + 0.65 * f.run)
	local slow, beat = t * 2 * pi / 1.9 + i * 2.1 + 0.5 * sin(t * 0.6 + i), 2 * pi * f.phase + i * 0.9
	local function wave(late: number): number
		return (1 - go) * 36 * (sin(slow - late) + 0.22 * sin(2 * slow - late + 0.7)) + go * 19 * sin(beat - late)
	end
	local base = math.rad(LOW[i] * (1 - 0.62 * go)) - 0.45 * f.air * f.jump
	local open = math.rad(HIGH[i] * (1 - 0.6 * go) + (1 - go) * 15 * sin(slow * 0.5 + i * 1.7) + go * 8 * sin(beat * 1 + i * 2.1))
	local p1 = start + heading(side, open * 0.8, base + math.rad(8 + 0.55 * wave(0))) * 2.7
	local p2 = p1 + heading(side, open, base + math.rad(4 + 1.15 * wave(1.15))) * 3.1
	local p3 = p2 + heading(side, open * 1.25, base + math.rad(16 * (1 - go) + 1.7 * wave(2.5))) * 3.3
	return V(p1.X, math.max(p1.Y, 0.7), p1.Z), V(p2.X, math.max(p2.Y, 0.55), p2.Z), V(p3.X, math.max(p3.Y, 0.32), p3.Z)
end
-- O PESO das caudas: quando o corpo vira, arranca ou para, elas ficam para trás, passam do ponto e voltam. `spin` = quanto o corpo girou neste quadro; `jolt` = quanto a velocidade mudou
local function whip(f: Form, i: number, t: number, start: Vector3, dt: number, spin: number, jolt: Vector3)
	local tail = f.tails[i]
	local p1, p2, p3 = want(f, i, t, start)
	local back = CFrame.Angles(0, -spin, 0)
	tail.o2 += (back * p2 - p2) * 0.75
	tail.o3 += back * p3 - p3
	tail.v2 -= jolt * 0.28
	tail.v3 -= jolt * 0.6
	local n = math.ceil(dt / 0.03)
	for _ = 1, n do
		local h = dt / n
		tail.v2 += (tail.o2 * -120 - tail.v2 * 12) * h
		tail.v3 += ((tail.o3 - tail.o2 * 0.6) * -62 - tail.v3 * 7.5) * h
		tail.o2 += tail.v2 * h
		tail.o3 += tail.v3 * h
	end
	local function short(v: Vector3, most: number): Vector3
		return if v.Magnitude > most then v.Unit * most else v
	end
	tail.o2, tail.o3 = short(tail.o2, 2.4), short(tail.o3, 4.6)
	p2, p3 = p2 + tail.o2, p3 + tail.o3
	tail.p1, tail.p2, tail.p3 = p1, V(p2.X, math.max(p2.Y, 0.5), p2.Z), V(p3.X, math.max(p3.Y, 0.3), p3.Z)
end

-- um ponto da cauda `i` (u = 0 na base, 1 na ponta) e a grossura ali. Pés em y = 0. Carregando, ela dá a volta por cima e aponta para a esfera
local function tail(f: Form, i: number, t: number, start: Vector3, u: number, orb: number): (Vector3, number)
	local side, high = if i <= 2 then 1 else -1, i == 2 or i == 3
	local close = ease(f.gather * (1.25 + 0.05 * i) - 0.09 * (i - 1) - 0.12 * u) -- uma depois da outra, a base antes da ponta
	local row = f.tails[i]
	local p1, p2, p3 = row.p1, row.p2, row.p3
	if close > 0 then
		local a = t * pi * 0.75 + i * 1.45 - u * 4.7
		local swing = sin(a) + 0.27 * sin(2 * a + 0.4)
		local spread = 1.34 * sin(close * pi)
		p1 = p1:Lerp(V(side * ((if high then 1.8 else 4.82) + spread), if high then 8.82 else 2.76, 1.56), close)
		p2 = p2:Lerp(V(side * ((if high then 2.34 else 5.12) + spread) + 0.19 * swing, (if high then 7.55 else 1.14) + spread + 0.25 * swing, -4.76), close)
		p3 = p3:Lerp(f.ball + V(side * (if high then 0.52 else 0.96), if high then 0.84 else -0.26, 0.55 * clamp(orb - 1, 0, 1)).Unit * (orb + 0.05), close) -- a ponta encosta na casca da esfera
	end
	local fat = 1 - 0.29 * close
	local aim = f.aims[i]
	if aim then -- num golpe, a cauda de verdade vai até lá
		p1 = p1:Lerp(start:Lerp(aim.bend, 0.55), aim.weight)
		p2, p3, fat = p2:Lerp(aim.bend, aim.weight), p3:Lerp(aim.tip, aim.weight), fat + (aim.fat - fat) * aim.weight
	end
	local grown = f.grown[i]
	if grown < 1 then -- nascendo: curta e fina, sai do corpo já na direção certa
		p1, p2, p3 = start:Lerp(p1, grown), start:Lerp(p2, grown), start:Lerp(p3, grown)
		fat *= 0.25 + 0.75 * grown
	end
	local v = 1 - u
	return start * (v ^ 3) + p1 * (3 * u * v * v) + p2 * (3 * u * u * v) + p3 * (u ^ 3), girth(u) * fat
end

-- `count` fatias seguidas, da base para a ponta
local function strand(pieces: any, home: Instance, k: number, count: number): Strand
	local s: Strand = { links = {}, wide = {}, shape = {}, off = {} }
	for j = 1, count do
		local piece = pieces["Gomo" .. j]
		local part, center = SeaMesh.clone(piece, k, home)
		part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = "Gomo" .. j, true, false, false, false, j % 2 == 0
		s.links[j], s.wide[j], s.shape[j], s.off[j] = part, V(0, 0, 0), piece.size, center.Position.Z / k
	end
	return s
end
-- onde começa a fatia j: mais curtas perto da ponta, que é onde a cauda mais dobra (a mesma conta de tools/fauna/fera_corpo.py)
local function place(j: number): number
	local q = j / LINKS
	return q * (1.3 - 0.3 * q)
end
-- encosta as fatias umas nas outras ao longo de `curve` (u de 0 a 1 -> lugar e grossura), sem torcer: o lado de cada uma vem da anterior
local function lay(s: Strand, floor: CFrame, k: number, curve: (u: number) -> (Vector3, number), put: (part: BasePart, cf: CFrame) -> ())
	local top = place(#s.links)
	local a, ra = curve(0)
	local side = V(1, 0, 0)
	for j, link in ipairs(s.links) do
		local b, rb = curve(place(j) / top)
		local gap = b - a
		local long = gap.Magnitude
		if long < 0.004 then
			long, gap = 0.004, V(0, 0, -0.004)
		end
		local size = V((ra + rb) * k, (ra + rb) * k, long * k)
		if (size - s.wide[j]).Magnitude > 0.012 * k then -- mudar o tamanho custa mais que mover: só quando dá para ver
			s.wide[j] = size
			link.Size = s.shape[j] * size
		end
		local ahead = gap / long
		local flat = side - ahead * side:Dot(ahead)
		side = if flat.Magnitude > 0.01 then flat.Unit else ahead:Cross(if math.abs(ahead.Y) < 0.9 then V(0, 1, 0) else V(0, 0, 1)).Unit
		put(link, floor * CFrame.fromMatrix((a + b) / 2 * k, side, side:Cross(ahead), -ahead) * CF(0, 0, s.off[j] * size.Z))
		a, ra = b, rb
	end
end

-- UMA CAUDA SOLTA para os golpes: `curve(u, t)` dá o lugar no mundo e quantas vezes mais grossa que a do corpo ela é (t de 0 a 1 ao longo de `life`). `share` = parte da cauda usada
-- (1 = inteira, com a ponta fina). Devolve false se a malha ainda não chegou
function QuatroCaudas.rope(life: number, share: number, curve: (u: number, t: number) -> (Vector3, number)): boolean
	local pieces = if SeaMesh.loaded("QuatroCaudas") then SeaMesh.pieces("QuatroCaudas") else nil
	if not pieces or not pieces.Gomo1 or not pieces.Gomo1.part:IsA("MeshPart") then
		return false
	end
	local home = Instance.new("Folder")
	home.Name = "CaudaSolta"
	local count = math.floor(LINKS * share)
	local s, top = strand(pieces, home, 1, count), place(count)
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local born = os.clock()
	local function draw()
		local t = math.min(1, (os.clock() - born) / life)
		local n = 0
		lay(s, CF(), 1, function(u)
			local p, fat = curve(u, t)
			return p, girth(u * top) * fat
		end, function(part, cf)
			n += 1
			parts[n], frames[n] = part, cf
		end)
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	draw()
	home.Parent = K.kit.folder()
	task.spawn(function()
		while home.Parent and os.clock() - born < life do
			task.wait()
			draw()
		end
		home:Destroy()
	end)
	return true
end

-- o corpo normal some só nesta tela (LocalTransparencyModifier): a transparência de verdade de cada peça continua a mesma
local function veil(f: Form, amount: number)
	if f.dirty then
		f.dirty = false
		table.clear(f.hidden)
		for _, d in ipairs(f.model:GetDescendants()) do
			if d:IsA("BasePart") or d:IsA("Decal") then
				table.insert(f.hidden, d)
			end
		end
	end
	for _, d in ipairs(f.hidden) do
		if d.LocalTransparencyModifier ~= amount then
			d.LocalTransparencyModifier = amount
		end
	end
end

-- de onde o golpe tira o corpo: a rotação do braço de verdade, lida das juntas R6
local function limbOf(f: Form, joint: string): (CFrame?, CFrame?)
	local torso = f.model:FindFirstChild("Torso")
	local base, arm = f.root:FindFirstChild("RootJoint"), torso and torso:FindFirstChild(joint)
	if not base or not arm or not base:IsA("Motor6D") or not arm:IsA("Motor6D") then
		return nil, nil
	end
	local body = base.C0 * base.Transform * base.C1:Inverse()
	return body * arm.C0 * arm.Transform * arm.C1:Inverse(), body
end

local function step(f: Form, dt: number)
	local eye = workspace.CurrentCamera
	local away = if eye then (eye.CFrame.Position - f.root.Position).Magnitude else 0
	f.skip += 1
	f.last += dt
	if away > 700 and f.skip % 6 ~= 0 or away > QuatroCaudas.Far and f.skip % 2 ~= 0 then
		return -- longe, menos vezes por segundo
	end
	dt = math.min(f.last, 0.11)
	f.last = 0
	veil(f, 1)
	local k, now = f.k, os.clock()
	local speed = if f.root.Anchored then Vector3.zero else f.root.AssemblyLinearVelocity
	local flat = V(speed.X, 0, speed.Z)
	local pace = flat.Magnitude / k
	local human = f.model:FindFirstChildOfClass("Humanoid")
	local air = human ~= nil and human.FloorMaterial == Enum.Material.Air
	local soft = 1 - math.exp(-dt * 15)
	f.walk += ((if air then 0 else clamp((pace - 0.12) / 1.22, 0, 1)) - f.walk) * soft
	f.jump += ((if air then 1 else 0) - f.jump) * soft
	f.run += (ease((pace - 5.4) / 8.6) - f.run) * (1 - math.exp(-dt * 9))
	-- o corpo gira macio atrás de para onde o jogador virou; `turn` = com que pressa está virando
	local ahead = f.root.CFrame.LookVector
	local yaw = math.atan2(-ahead.X, -ahead.Z)
	local spin = (yaw - f.yaw + pi) % (2 * pi) - pi
	f.yaw = yaw
	if math.abs(spin) > 2.6 and pace < 0.5 or f.act ~= nil then -- foi virado de uma vez (golpe, teletransporte)
		f.off = 0
	else
		f.off = clamp(f.off - spin, -1.25, 1.25)
	end
	local before = f.off
	f.off *= math.exp(-dt * 10)
	local moved = f.off - before + (if f.act then spin else 0) -- quanto o corpo que aparece girou neste quadro
	f.turn += (clamp(moved / math.max(dt, 0.004), -7, 7) - f.turn) * (1 - math.exp(-dt * 9))
	-- arrancando, a frente sobe; freando, ela abaixa e as patas seguram
	local change = clamp((pace - f.last_pace) / math.max(dt, 0.004), -90, 90)
	f.last_pace = pace
	f.drive += (clamp(change * 0.0045, -0.3, 0.24) - f.drive) * (1 - math.exp(-dt * 8))
	local jolt = f.root.CFrame:VectorToObjectSpace(speed - f.speed) / k
	f.speed = speed
	if jolt.Magnitude > 45 then
		jolt = jolt.Unit * 45
	end
	-- no ar, e a mola de quando cai
	f.air += (clamp(speed.Y / (34 * k), -1, 1) - f.air) * (1 - math.exp(-dt * 10))
	if air then
		f.falling = f.falling or speed.Y < -14
	elseif f.falling then
		f.falling = false
		f.landing += 7
	end
	for _ = 1, 3 do
		f.landing += (f.landed * -190 - f.landing * 17) * dt / 3
		f.landed = clamp(f.landed + f.landing * dt / 3, -0.25, 1)
	end
	-- o tamanho da passada acompanha a pressa: a pata nunca escorrega no chão
	f.gait += (pace - f.gait) * (1 - math.exp(-dt * 9)) -- arrancando de repente a passada cresce aos poucos: sem isto a pata trocava de lugar num quadro só
	local beat = 1.3 + 1.15 * f.run + 0.022 * math.max(0, f.gait - 14)
	local stride = clamp(f.gait / beat, 1.6, 13)
	if pace > 0.12 and not air then
		local dir = f.root.CFrame:VectorToObjectSpace(flat.Unit)
		local swing = 1 - math.exp(-dt * 21)
		f.dx += (dir.X - f.dx) * swing
		f.dz += (dir.Z - f.dz) * swing
		f.phase = (f.phase + dt * math.min(pace / stride, 3.4)) % 1
	end
	local stance = math.min(0.6 - 0.18 * f.run, 2.7 / stride)
	local held = now - f.heldAt < 0.2
	f.gather += ((if held then 1 else 0) - f.gather) * (1 - math.exp(-dt * (if held then 3.2 else 4.5)))
	f.kick = math.max(0, f.kick - dt * 2.6)
	local act = f.act
	local age = if act then now - (act.born :: number) else 0
	if act and age > act.Time then
		act, f.act = nil, nil
	end
	f.blow += ((if act and act.rear then act.rear(age) elseif not held and HeroMoves.busy(f.model) then 1 else 0) - f.blow) * (1 - math.exp(-dt * 16))
	local t = now % 800
	local wind = if act and act.slash then clamp((act.slash(age, 1) - act.slash(age, -1)) * 0.14, -0.42, 0.42) * f.blow else 0
	f.wind += (wind - f.wind) * (1 - math.exp(-dt * 20)) -- o ombro vai junto com o braço que bate
	local gape = if act and act.jaw then act.jaw(age) else math.max(0.72 * f.gather, 1.3 * f.kick, 0.4 * f.blow, 0.05 + 0.04 * sin(t * 4.6) * (1 - f.walk) + 0.14 * f.run * f.walk)
	f.jaw += (clamp(gape, 0, 1) - f.jaw) * (1 - math.exp(-dt * 22))
	local m = pose(f, t, stride, stance)
	local shift = CF()
	if f.blow > 0.02 then
		for name, side in pairs({ MaoD = 1, MaoE = -1 }) do
			local shoulder = CF(m.Tronco * V(side * SHOULDER.X * k, SHOULDER.Y * k, 0))
			local swing: CFrame? = nil
			if act and act.slash then
				swing = CFrame.Angles(act.slash(age, side), 0, side * 0.25)
			else
				local arm, body = limbOf(f, if side > 0 then "Right Shoulder" else "Left Shoulder")
				if arm and body then
					swing = arm.Rotation
					shift = CF(body.Position * f.blow) -- o avanço e o pulo do golpe
				end
			end
			if swing then -- a mão acompanha a linha do braço, com as unhas para a frente
				m[name] = m[name]:Lerp(shoulder * swing * CF(0, -1.66 * k, 0) * CFrame.Angles(-1.35, 0, 0), f.blow)
			end
		end
	end
	if act and act.mold then
		act.mold(age, m, k)
	end
	solve(f, m)
	local base = f.root.CFrame * shift * CFrame.Angles(0, f.off, 0)
	if act and act.body then
		base = act.body(age, base)
	end
	local lit, mouth = 1, 1
	if act and act.face then
		lit, mouth = act.face(age)
	end
	if math.abs(lit - f.lit) > 0.02 or math.abs(mouth - f.ember) > 0.02 then
		f.lit, f.ember = lit, mouth
		f.limbs.Glow.part.Transparency, f.limbs.Goela.part.Transparency = 1 - lit, 1 - mouth
	end
	local ground = base * CF(0, -3 * k, 0)
	for i = 1, 4 do
		f.grown[i] = if act and act.grow then act.grow(i, age) else 1
		local tip, bend, weight, fat = nil :: Vector3?, nil :: Vector3?, 0, 1
		if act and act.tail then
			tip, bend, weight, fat = act.tail(i, age)
		end
		f.aims[i] = if tip and weight > 0.001 then { tip = ground:PointToObjectSpace(tip) / k, bend = ground:PointToObjectSpace(bend or tip) / k, weight = math.min(weight, 1), fat = fat } else nil
	end
	local n = 0
	local function put(part: BasePart, cf: CFrame)
		n += 1
		f.parts[n], f.frames[n] = part, cf
	end
	f.limbs.Goela.part.Size = V(0.82, 0.13 + 0.4 * f.jaw, 1.06) * k -- a luz de dentro da boca cresce com ela
	for name, bit in pairs(f.limbs) do
		put(bit.part, base * m[name] * bit.center)
	end
	-- só na tela do dono: vistas de trás as caudas ficam meio transparentes, para dar para enxergar a luta; em primeira pessoa o corpo todo some
	local own = game:GetService("Players").LocalPlayer
	if own and own.Character == f.model and eye then
		local back = f.root.CFrame:PointToObjectSpace(eye.CFrame.Position)
		local clear = if act and (act.tail or act.mold) then 0 elseif away < 2.2 * k then 1 elseif back.Z > 0 then 0.6 * clamp(back.Z / away * 1.6 - 0.5, 0, 1) else 0
		if math.abs(clear - f.fade) > 0.04 or clear ~= f.fade and (clear == 0 or clear == 1) then
			f.fade = clear
			for _, row in ipairs(f.strands) do
				for _, link in ipairs(row.links) do
					link.LocalTransparencyModifier = clear
				end
			end
			for _, bit in pairs(f.limbs) do
				bit.part.LocalTransparencyModifier = if clear == 1 then 1 else 0
			end
		end
	end
	f.head = base * m.Cabeca
	f.mouth = f.head * (MOUTH * k)
	local far = away > QuatroCaudas.Far and not act
	if far ~= f.far then
		f.far = far
		for i, bit in ipairs(f.whole) do
			bit.part.Transparency = if far then 0 else 1
			for _, link in ipairs(f.strands[i].links) do
				link.Transparency = if far then 1 else 0
			end
		end
	end
	if f.aura then
		local burn = not far and f.fade < 1 and f.lit > 0.5
		if burn ~= f.flame then
			f.flame = burn
			for _, d in ipairs(f.aura:GetDescendants()) do
				if d:IsA("ParticleEmitter") then
					d.Enabled = burn
				end
			end
		end
		put(f.aura, base * CF(0, -1.7 * k, 0.2 * k))
	end
	if far then
		for i, bit in ipairs(f.whole) do
			put(bit.part, base * m["Cauda" .. i] * bit.center)
		end
	else
		for i in ipairs(f.strands) do
			local start = m["Cauda" .. i].Position / k + V(0, 3, 0)
			whip(f, i, t, start, dt, moved, jolt)
			lay(f.strands[i], ground, k, function(u)
				return tail(f, i, t, start, u, f.orb)
			end, put)
		end
	end
	for i = #f.parts, n + 1, -1 do
		f.parts[i], f.frames[i] = nil, nil
	end
	workspace:BulkMoveTo(f.parts, f.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function QuatroCaudas.drop(model: Model)
	local f = forms[model]
	if not f then
		return
	end
	forms[model] = nil
	VfxBijudama.Snouts[model] = nil
	f.wire:Disconnect()
	f.dirty = true
	veil(f, 0)
	f.home:Destroy()
	if not next(forms) and loop then
		loop:Disconnect()
		loop = nil
	end
end

-- põe a forma neste personagem. Devolve false se ele não é R6 ou se o Roblox não liberou as malhas (o corpo normal continua à vista)
function QuatroCaudas.wear(model: Model): boolean
	local root, torso = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild("Torso")
	if forms[model] then
		return true
	elseif not root or not root:IsA("BasePart") or not torso or not torso:IsA("BasePart") then
		return false
	end
	task.spawn(SeaMesh.pieces, "FeraGolpes") -- as peças dos golpes já ficam prontas
	local pieces = SeaMesh.pieces("QuatroCaudas") -- na primeira vez pode esperar a estante do servidor
	if not model.Parent or forms[model] or not pieces.Tronco or not pieces.Tronco.part:IsA("MeshPart") then
		return forms[model] ~= nil
	end
	local home = Instance.new("Model")
	home.Name = QuatroCaudas.Name
	local k = torso.Size.Y / 2
	local function make(name: string, hidden: boolean?): Bit
		local part, center = SeaMesh.clone(pieces[name], k, home)
		part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = name, true, false, false, false
		part.CastShadow = name == "Tronco" or name == "Cabeca"
		part.Transparency = if hidden then 1 else 0
		part.CFrame = root.CFrame
		return { part = part, center = center }
	end
	local f: Form = {
		model = model, root = root, home = home, k = k, limbs = {}, whole = {}, strands = {}, parts = {}, frames = {}, hidden = {}, dirty = true, wire = nil :: any, far = nil,
		walk = 0, run = 0, jump = 0, phase = 0, dx = 0, dz = -1, blow = 0, gather = 0, kick = 0, heldAt = -9, orb = 0.1, ball = V(0, 2, -3.79), mouth = root.Position, fade = 0, skip = 0, last = 0, act = nil, aims = {}, aura = nil, flame = false,
		yaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z), off = 0, turn = 0, drive = 0, last_pace = 0, gait = 0, air = 0, landed = 0, landing = 0, falling = false, grown = { 1, 1, 1, 1 }, tails = {},
		speed = root.AssemblyLinearVelocity, lit = 1, ember = 1, jaw = 0, wind = 0, head = root.CFrame,
	}
	for _, name in ipairs(LIMBS) do
		f.limbs[name] = make(name)
	end
	for i = 1, 4 do
		f.tails[i] = { p1 = V(0, 1, 2), p2 = V(0, 1, 4), p3 = V(0, 1, 6), o2 = V(0, 0, 0), v2 = V(0, 0, 0), o3 = V(0, 0, 0), v3 = V(0, 0, 0) }
		f.whole[i], f.strands[i] = make("Cauda" .. i, true), strand(pieces, home, k, LINKS)
	end
	local edge = Instance.new("Highlight") -- o fio vermelho em volta, como no arquivo
	edge.Name, edge.FillTransparency, edge.OutlineColor, edge.OutlineTransparency = "Contorno", 1, Color3.fromRGB(255, 26, 30), 0.25
	edge.DepthMode, edge.Adornee = Enum.HighlightDepthMode.Occluded, home
	edge.Parent = home
	home.Parent = K.kit.folder()
	f.wire = model.DescendantAdded:Connect(function()
		f.dirty = true
	end)
	forms[model] = f
	task.spawn(function() -- A AURA: as chamas vermelhas em ponta do pacote do dono (Modelos > AuraRubra), uma metade em cada ponta do corpo deitado
		local made = Modelos.copy("AuraRubra", 4)
		if not made or not made:IsA("BasePart") or forms[model] ~= f then
			return
		end
		made.Name, made.CFrame, made.CastShadow = "Aura", root.CFrame, false
		made.Size = V(3.4, 0.8, 5) * k -- as chamas nascem no corpo inteiro, da cabeça à raiz das caudas
		local share = 0.42 * math.clamp(Graphics.Current.Effects, 0.3, 1)
		for _, d in ipairs(made:GetDescendants()) do
			if d:IsA("ParticleEmitter") then
				-- a chama do arquivo tem fundo preto e só funciona somada à luz (de dia vira rosa); no lugar dela vão as duas chamas de fundo transparente do MESMO pacote
				local big, many = d.Rate < 80, d.Rate > 200
				d.Texture = if big then "rbxassetid://250186345" else "rbxassetid://1882230139"
				d.Color = if many then AURA else FLARE
				d.Rate *= share * (if many then 0.2 elseif big then 0.55 else 0.55) -- o arquivo pede 820 por segundo
				d.LightEmission = 0.3
				d.Orientation, d.Rotation = Enum.ParticleOrientation.FacingCameraWorldUp, NumberRange.new(-6, 6) -- sempre em pé, com a ponta para cima
				d.Lifetime, d.Drag, d.SpreadAngle = NumberRange.new(0.35, 0.6), 2, Vector2.new(8, 8)
				d.Speed = if big then NumberRange.new(2, 4) else NumberRange.new(5, 12)
				d.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, (if big then 3.2 else 2) * k), NumberSequenceKeypoint.new(0.4, (if big then 5.4 else 4) * k), NumberSequenceKeypoint.new(1, (if big then 4 else 1.4) * k) })
				d.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, if big then 0.45 else 0.12), NumberSequenceKeypoint.new(0.6, if big then 0.55 else 0.3), NumberSequenceKeypoint.new(1, 1) })
				d.ZOffset = if many then -0.3 else -1.2 -- queima atrás dela: o rosto e as patas continuam à vista
				d.Parent = made
			end
		end
		made.Parent = home
		f.aura = made
	end)
	VfxBijudama.Snouts[model] = {
		mouth = function()
			return f.mouth
		end,
		hold = function(at: Vector3, size: number) -- chamado a cada quadro enquanto a esfera existe na frente dele
			f.heldAt, f.orb = os.clock(), math.max(0.1, size / 2 / k)
			f.ball = (root.CFrame * CF(0, -3 * k, 0)):PointToObjectSpace(at) / k
		end,
		fire = function()
			f.heldAt, f.kick = -9, 1
		end,
	}
	step(f, 1 / 60)
	loop = loop or RunService.Heartbeat:Connect(function(dt: number)
		for owner, one in pairs(forms) do
			if not owner.Parent or not one.root.Parent or not one.home.Parent then
				QuatroCaudas.drop(owner)
			else
				step(one, dt or 1 / 60)
			end
		end
	end)
	return true
end
-- começa um golpe com o corpo dela; um novo toma o lugar do anterior
function QuatroCaudas.act(model: Model?, act: Act): boolean
	local f = if model then forms[model] else nil
	if not f then
		return false
	end
	act.born = os.clock()
	f.act = act
	return true
end
-- onde a cabeça está agora (o meio dela, olhando para -Z), para a câmera da cena
function QuatroCaudas.head(model: Model): CFrame?
	local f = forms[model]
	return if f then f.head else nil
end
function QuatroCaudas.worn(model: Model?): boolean
	return model ~= nil and forms[model] ~= nil
end

return QuatroCaudas
