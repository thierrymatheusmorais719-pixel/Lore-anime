--!strict
-- QuatroCaudas (ModuleScript) — ReplicatedStorage > Modules > QuatroCaudas
-- O CORPO da forma de quatro caudas do Vendaval, na tela de quem está vendo: o modelo do dono do jogo (SeaMeshes.QuatroCaudas) no lugar do personagem, de quatro patas.
-- Os passos, a corrida, o pulo e as caudas que se juntam na Bijudama seguem as contas do controlador que veio com o modelo. O que é daqui: os golpes (a pata da frente acompanha o braço
-- que está batendo), a carga da Bijudama do jogo (cresce enquanto se segura) e o corpo normal escondido só na tela (nada muda no servidor, nas juntas R6 nem nas colisões).
-- Um laço só move todos. De longe as caudas viram as peças inteiras do arquivo, bem mais leves. Quem liga e desliga é o SabioCliente.

local RunService = game:GetService("RunService")
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local VfxBijudama = require(script.Parent:WaitForChild("VfxBijudama"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local V, CF = Vector3.new, CFrame.new
local sin, cos, clamp, pi = math.sin, math.cos, math.clamp, math.pi

local QuatroCaudas = {}
QuatroCaudas.Name = "QuatroCaudas"
QuatroCaudas.Far = 130 -- studs: daqui para longe, as caudas inteiras do arquivo
local LINKS = 36 -- fatias de cada cauda (Gomo1..36): a grossura de cada uma já vem na malha, tirada da mesma conta de `tail`
local LIMBS = { "Tronco", "BracoD", "BracoE", "PernaD", "PernaE", "Cabeca", "Glow" }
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
	born: number?,
}
type Aim = { tip: Vector3, bend: Vector3, weight: number, fat: number }
type Form = {
	model: Model, root: BasePart, home: Model, k: number, limbs: { [string]: Bit }, whole: { Bit }, strands: { Strand }, parts: { BasePart }, frames: { CFrame },
	hidden: { any }, dirty: boolean, wire: RBXScriptConnection, far: boolean?, walk: number, run: number, jump: number, phase: number, dx: number, dz: number, blow: number, gather: number,
	kick: number, heldAt: number, orb: number, ball: Vector3, mouth: Vector3, fade: number, skip: number, last: number,
	act: Act?, aims: { Aim? },
}
local forms: { [Model]: Form } = {}
local loop: RBXScriptConnection? = nil

local function ease(q: number): number
	q = clamp(q, 0, 1)
	return q * q * (3 - 2 * q)
end

-- A POSE de quatro patas. `t` = relógio; f.walk, f.run, f.jump = 0 a 1; f.phase = onde está o passo. Frames a partir do meio do corpo do jogador
local function pose(f: Form, t: number, stride: number): { [string]: CFrame }
	local k, w, j, run, phase, dx, dz = f.k, f.walk, f.jump, f.run, f.phase, f.dx, f.dz
	local a = 2 * pi * phase
	local breath = sin(t * pi)
	local sway = (0.11 - 0.05 * run) * w * sin(a + 0.48)
	local rise = 0.039 * breath * (1 - w) - (0.067 + 0.064 * run) * w * sin(2 * a + 0.33) + 0.19 * j
	local function at(x: number, y: number, z: number, rx: number, ry: number, rz: number): CFrame
		return CF(x * k, (y - 3) * k, z * k) * CFrame.Angles(rx, ry, rz)
	end
	local m: { [string]: CFrame } = {}
	m.Tronco = at(sway, 1.82 + rise + 0.24 * f.blow, 0.1 * f.blow, -1.74 + 0.061 * w * cos(2 * a) + 0.1 * j + 0.3 * f.blow, 0.071 * w * sin(a), 0.113 * w * cos(a)) -- batendo, ele levanta a frente
	local neck = m.Tronco * V(0, 0.91 * k, 0)
	local lean = neck.X / k
	local head = 1.74 + 0.027 * breath * (1 - w) + 0.33 * rise + 0.14 * j - 0.13 * run * w + 0.23 * f.gather + 0.12 * f.kick + 0.42 * f.blow
	m.Cabeca = at(0.76 * lean, head, neck.Z / k - 0.528 + 0.105 * f.kick, -0.034 + 0.017 * sin(a) * w + 0.16 * f.gather + 0.14 * f.kick, -0.34 * lean, -0.018 * w * cos(a))
	m.Glow = m.Cabeca
	-- uma pata: no apoio ela fica parada no chão enquanto o corpo avança; no ar, sobe e volta para a frente
	local function paw(front: boolean, side: number, delay: number): CFrame
		local q = (phase - delay) % 1
		local stance = 0.6 - 0.25 * run
		local u = clamp((q - stance) / (1 - stance), 0, 1)
		local lift = sin(pi * u) ^ 2 * w
		local offset = (stance * 0.5 - q + ease(u)) * stride * w
		local x0, z0 = side * (if front then 1.16 else 0.54), if front then -0.55 else 0.66
		local x = x0 + dx * offset + side * ((if front then 0.45 else 0.18) + 0.13 * lift)
		local z = z0 + dz * offset + (if front then -0.86 else 0.92) * (1 + 0.21 * j)
		local vx, vz = x - x0 - sway - 0.32 * dx * offset, z - z0 - 0.23 * dz * offset
		local short = 1.66 / (1.66 ^ 6 + (vx * vx + vz * vz) ^ 3) ^ (1 / 6)
		local roll = math.asin(0.5 * vx * short)
		local pitch = math.asin(clamp(-0.5 * vz * short / cos(roll), -1, 1))
		local c, r = cos(pitch), if front then 0.052 else 0.044
		local high = (1 - r) * c * cos(roll) + (0.5 - r) * (math.abs(sin(pitch)) + c * math.abs(sin(roll))) + r
		return at(x - sin(roll), high + lift * ((if front then 0.32 else 0.26) + 0.19 * run) + j * 0.57, z + sin(pitch) * cos(roll), pitch, 0, roll)
	end
	local delay, pair = 0.377 + 0.052 * run, 0.5 - 0.36 * run
	m.PernaD, m.BracoD, m.PernaE, m.BracoE = paw(false, 1, 0), paw(true, 1, delay), paw(false, -1, pair), paw(true, -1, pair + delay)
	for i, spot in ipairs(ROOTS) do
		local wave = pi * t + i * 1.43
		m["Cauda" .. i] = CF(m.Tronco * (spot * k)) * CFrame.Angles(-0.38 + 0.067 * sin(wave) + 0.076 * w * sin(2 * a - i * 0.48) - 0.22 * j - 0.16 * w * run, 0.103 * cos(wave) + 0.095 * w * sin(a - i * 0.39), 0.056 * sin(wave + 0.95) + 0.05 * w * cos(a - i * 0.4))
	end
	return m
end

-- a grossura ao longo da cauda (u = 0 na base, 1 na ponta): a mesma conta que fez as fatias em tools/fauna/quatro_caudas.py
local function girth(u: number): number
	return 0.35 * (1 - u) + 0.675 * sin(pi * u) ^ 0.85 + 0.026
end

-- um ponto da cauda `i` (u = 0 na base, 1 na ponta) e a grossura ali. Pés em y = 0. Carregando, ela dá a volta por cima e aponta para a esfera
local function tail(f: Form, i: number, t: number, start: Vector3, u: number, orb: number): (Vector3, number)
	local side, high = if i <= 2 then 1 else -1, i == 2 or i == 3
	local a = t * pi * 0.75 + i * 1.45 - u * 4.7
	local speed = f.walk * f.run
	local swing = sin(a) + 0.27 * sin(2 * a + 0.4)
	local close = ease(f.gather * (1.25 + 0.05 * i) - 0.09 * (i - 1) - 0.12 * u) -- uma depois da outra, a base antes da ponta
	local reach, height = if high then 2.25 else 6.12, if high then 8.32 else 5.56
	local p1 = start + V(side * (if high then 0.76 else 2.7), if high then 2.34 else 0.38, 2.42)
	local p2 = V(side * (if high then 1.42 else 4.82) + swing * 0.48, height - 0.72 - speed * 2.25, 5.55 + speed * 0.35)
	local p3 = V(side * reach * (1 - 0.54 * speed) + swing * 0.98, height + 0.87 * cos(a) - speed * 2.86, 3.22 + speed * 5.24 + 0.62 * sin(a))
	if close > 0 then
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
-- onde começa a fatia j: mais curtas perto da ponta, que é onde a cauda mais dobra (a mesma conta de tools/fauna/quatro_caudas.py)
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
	local speed = f.root.AssemblyLinearVelocity
	local flat = V(speed.X, 0, speed.Z)
	local pace = flat.Magnitude / k
	local human = f.model:FindFirstChildOfClass("Humanoid")
	local air = human ~= nil and human.FloorMaterial == Enum.Material.Air
	local soft = 1 - math.exp(-dt * 15)
	f.walk += ((if air then 0 else clamp((pace - 0.12) / 1.22, 0, 1)) - f.walk) * soft
	f.jump += ((if air then 1 else 0) - f.jump) * soft
	f.run += (ease((pace - 5.4) / 8.6) - f.run) * (1 - math.exp(-dt * 9))
	local stride = 3.2 + 1.66 * f.run
	if pace > 0.12 and not air then
		local dir = f.root.CFrame:VectorToObjectSpace(flat.Unit)
		local turn = 1 - math.exp(-dt * 21)
		f.dx += (dir.X - f.dx) * turn
		f.dz += (dir.Z - f.dz) * turn
		stride *= 1 - 0.42 * math.abs(f.dx) - 0.16 * math.max(0, f.dz)
		f.phase = (f.phase + dt * math.min(pace / stride, 3.4)) % 1
	end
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
	local m = pose(f, t, stride)
	local shift = CF()
	if f.blow > 0.02 then
		for name, side in pairs({ BracoD = 1, BracoE = -1 }) do
			if act and act.slash then
				m[name] = m[name]:Lerp(CF(m.Tronco * V(side * 1.35 * k, 0.62 * k, 0)) * CFrame.Angles(act.slash(age, side), 0, side * 0.25) * CF(0, -0.55 * k, 0), f.blow)
				continue
			end
			local arm, body = limbOf(f, if side > 0 then "Right Shoulder" else "Left Shoulder")
			if arm and body then
				local shoulder = m.Tronco * V(side * 1.35 * k, 0.62 * k, 0)
				m[name] = m[name]:Lerp(CF(shoulder) * arm.Rotation * CF(0, -0.55 * k, 0), f.blow)
				shift = CF(body.Position * f.blow) -- o avanço e o pulo do golpe
			end
		end
	end
	local base = f.root.CFrame * shift
	if act and act.body then
		base = act.body(age, base)
	end
	local ground = base * CF(0, -3 * k, 0)
	for i = 1, 4 do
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
	for name, bit in pairs(f.limbs) do
		put(bit.part, base * m[name] * bit.center)
	end
	-- só na tela do dono: vistas de trás as caudas ficam meio transparentes, para dar para enxergar a luta; em primeira pessoa o corpo todo some
	local own = game:GetService("Players").LocalPlayer
	if own and own.Character == f.model and eye then
		local back = f.root.CFrame:PointToObjectSpace(eye.CFrame.Position)
		local want = if act and act.tail then 0 elseif away < 2.2 * k then 1 elseif back.Z > 0 then 0.6 * clamp(back.Z / away * 1.6 - 0.5, 0, 1) else 0
		if math.abs(want - f.fade) > 0.04 or want ~= f.fade and (want == 0 or want == 1) then
			f.fade = want
			for _, row in ipairs(f.strands) do
				for _, link in ipairs(row.links) do
					link.LocalTransparencyModifier = want
				end
			end
			for _, bit in pairs(f.limbs) do
				bit.part.LocalTransparencyModifier = if want == 1 then 1 else 0
			end
		end
	end
	f.mouth = base * m.Cabeca * (MOUTH * k)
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
	if far then
		for i, bit in ipairs(f.whole) do
			put(bit.part, base * m["Cauda" .. i] * bit.center)
		end
	else
		for i in ipairs(f.strands) do
			local start = m["Cauda" .. i].Position / k + V(0, 3, 0)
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
		walk = 0, run = 0, jump = 0, phase = 0, dx = 0, dz = -1, blow = 0, gather = 0, kick = 0, heldAt = -9, orb = 0.1, ball = V(0, 2, -3.79), mouth = root.Position, fade = 0, skip = 0, last = 0, act = nil, aims = {},
	}
	for _, name in ipairs(LIMBS) do
		f.limbs[name] = make(name)
	end
	for i = 1, 4 do
		f.whole[i], f.strands[i] = make("Cauda" .. i, true), strand(pieces, home, k, LINKS)
	end
	local edge = Instance.new("Highlight") -- o fio vermelho em volta, como no arquivo
	edge.Name, edge.FillTransparency, edge.OutlineColor, edge.OutlineTransparency = "Contorno", 1, Color3.fromRGB(255, 26, 30), 0.25
	edge.DepthMode, edge.Adornee = Enum.HighlightDepthMode.Occluded, home
	edge.Parent = home
	local lamp = Instance.new("PointLight")
	lamp.Name, lamp.Color, lamp.Brightness, lamp.Range, lamp.Shadows = "Reflexo", Color3.fromRGB(255, 30, 24), 1, 12 * k, false
	lamp.Parent = f.limbs.Tronco.part
	home.Parent = K.kit.folder()
	f.wire = model.DescendantAdded:Connect(function()
		f.dirty = true
	end)
	forms[model] = f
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
function QuatroCaudas.worn(model: Model?): boolean
	return model ~= nil and forms[model] ~= nil
end

return QuatroCaudas
