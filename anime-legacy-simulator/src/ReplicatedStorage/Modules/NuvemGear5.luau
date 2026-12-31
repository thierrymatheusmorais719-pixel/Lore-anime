--!strict
-- NuvemGear5 (ModuleScript) — ReplicatedStorage > Modules > NuvemGear5
-- A NUVEM BRANCA que fica em volta do Luffy no Gear 5 e as MECHAS soltas do cabelo, as duas com FÍSICA de verdade.
--   Nuvem: uma corrente de pontos que passa por trás da nuca, cai pelos dois lados e enrola nas pontas. O meio é firme e as pontas são moles: quando ele corre
--   elas ficam para trás, quando cai elas sobem, na virada chicoteiam; se o corpo para, elas passam do ponto e voltam. Não atravessam o corpo nem o chão.
--   Cabelo: cada mecha gira na raiz com a mola dela (Borracha.sway).
-- As nuvens da loja do Roblox são uma peça dura só e não balançam; por isso a daqui é feita com malhas do jogo. Um laço para todos os jogadores. Só no CLIENTE.

local RunService = game:GetService("RunService")
local Borracha = require(script.Parent:WaitForChild("Borracha"))
local LutaKit = require(script.Parent:WaitForChild("LutaKit"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, rad = math.sin, math.cos, math.rad

local NuvemGear5 = {}
NuvemGear5.Half = 7 -- gomos de cada lado da nuca
NuvemGear5.Far = 170 -- studs: mais longe que isto nada balança
local STEP = 1 / 60 -- a conta é feita sempre neste passo: com FPS baixo ou alto ela balança igual
local WHITE, SHADE = Color3.new(1, 1, 1), Color3.fromRGB(236, 240, 250)
local LINKS = NuvemGear5.Half * 2

-- desenho da nuvem parada, no quadro do tronco, da nuca (0) até a ponta (1): por trás do pescoço, por cima do ombro e para baixo, abrindo no fim
local PATH = { V(0, 1.5, 1.15), V(0.8, 1.62, 1.12), V(1.6, 1.5, 0.75), V(2.12, 1.05, 0.2), V(2.3, 0.35, -0.1), V(2.24, -0.4, -0.05), V(2.36, -1.1, 0.12), V(2.86, -1.62, 0.2) }
local REST: { [number]: Vector3 }, LONG: { number }, WIDE: { number } = {}, {}, {}
for i = 0, LINKS do
	local k = i - NuvemGear5.Half
	local p = PATH[math.abs(k) + 1]
	REST[i] = if k < 0 then V(-p.X, p.Y, p.Z) else p
end
for i = 1, LINKS do
	local k = math.abs(i - 0.5 - NuvemGear5.Half) / NuvemGear5.Half
	LONG[i] = (REST[i] - REST[i - 1]).Magnitude
	WIDE[i] = 0.84 - 0.24 * k + (if i % 2 == 0 then 0.07 else 0)
end

type Lock = { weld: Weld, root: CFrame, tail: CFrame, side: Vector3, n: number }
type Set = { char: Model, torso: BasePart, head: BasePart, folder: Model, p: { [number]: Vector3 }, old: { [number]: Vector3 }, parts: { BasePart }, bulk: { Vector3 }, centers: { Vector3 }, locks: { Lock }, spare: number, clock: number, near: boolean, was: CFrame? }
local sets: { [Model]: Set } = {}

local function tidy(p: BasePart, parent: Instance, anchored: boolean)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = anchored, false, false, false, true, true
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = parent
end
-- uma malha do jogo; sem ela, uma bola do mesmo tamanho
local function piece(name: string, color: Color3): (BasePart, Vector3, Vector3)
	local part, size, center = nil, V(1.3, 1.3, 2.2), Vector3.zero
	if VfxMalha.has(name) then
		part, size, center = VfxMalha.copy(name)
	end
	if not part then
		local ball = Instance.new("Part")
		ball.Shape = Enum.PartType.Ball
		part = ball
	end
	local made = part :: BasePart
	made.Name, made.Color, made.Transparency = "Nika" .. name, color, 0
	return made, size, center
end

--------------------------------------------------------------------------------
-- FÍSICA
--------------------------------------------------------------------------------
local function solve(s: Set, frame: CFrame, floor: number, dt: number)
	s.clock += dt
	local half, p, old = NuvemGear5.Half, s.p, s.old
	local wind = frame:VectorToWorldSpace(V(math.noise(s.clock * 0.6, 5.3) * 7, 0, 2 + math.noise(s.clock * 0.8, 1.9) * 5))
	local was = s.was or frame
	s.was = frame
	for i = 0, LINKS do
		local k = math.abs(i - half) / half -- 0 na nuca, 1 na ponta
		local here = p[i]
		local speed = (here - old[i]) / dt
		local carry = (frame * REST[i] - was * REST[i]) / dt * (0.94 - 0.42 * k) -- quanto ela anda junto com o corpo: na nuca quase tudo, na ponta metade
		local side = if i < half then -1 else 1
		local wave = frame:VectorToWorldSpace(V(side * sin(s.clock * 2.3 - k * 3.4), cos(s.clock * 1.9 - k * 3 + side) * 0.8, sin(s.clock * 1.6 - k * 2.6 + side))) * (1 + 9 * k)
		local pull = (frame * REST[i] - here) * (260 * (1 - k) ^ 2 + 38) + (wind * k + wave) - (speed - carry) * (20 * (1 - k) + 4.6)
		old[i] = here
		p[i] = here + speed * dt + pull * dt * dt
	end
	for _ = 1, 4 do -- a nuvem cede um pouco (12%), mas não rasga
		for i = 1, LINKS do
			local gap = p[i] - p[i - 1]
			local far = math.max(gap.Magnitude, 0.001)
			local want = math.clamp(far, LONG[i] * 0.8, LONG[i] * 1.12)
			local fix = gap * ((far - want) / far)
			local inner = i <= half -- o lado da nuca pesa mais: quem se ajusta é a ponta
			p[i - 1] += fix * (if inner then 0.7 else 0.3)
			p[i] -= fix * (if inner then 0.3 else 0.7)
		end
	end
	for i = 0, LINKS do -- nem foge do corpo, nem entra nele, nem no chão
		local k = math.abs(i - half) / half
		local home = frame * REST[i]
		local loose, most = p[i] - home, 0.3 + 2.3 * k
		if loose.Magnitude > most then
			p[i] = home + loose.Unit * most
		end
		local at = frame:PointToObjectSpace(p[i])
		local wide = if at.Y > 1 then 0.95 else 1.75 -- cabeça; tronco com os braços
		local deep = if at.Y > 1 then 0.95 else 0.85
		if at.Y > -3 and at.Y < 2.4 then
			local d = math.sqrt((at.X / wide) ^ 2 + (at.Z / deep) ^ 2)
			if d < 1 and d > 0.01 then
				p[i] = frame * V(at.X / d, at.Y, at.Z / d)
			end
		end
		if p[i].Y < floor + 0.4 then
			p[i] = V(p[i].X, floor + 0.4, p[i].Z)
			old[i] = p[i]:Lerp(old[i], 0.6)
		end
	end
end
local function draw(s: Set, frame: CFrame)
	local up = frame.UpVector
	for i, part in ipairs(s.parts) do
		local a, b = s.p[i - 1], s.p[i]
		local way = b - a
		local left = i <= NuvemGear5.Half
		if left then -- os dois lados são desenhados da nuca para a ponta
			way = -way
		end
		local gap = way.Magnitude
		if gap > 0.02 and gap == gap then
			local dir = way / gap
			local out = (if math.abs(dir:Dot(up)) > 0.7 then frame.RightVector * (if left then -1 else 1) else up)
			out = (out - dir * out:Dot(dir)).Unit
			local wide = WIDE[i] * (1 + 0.06 * sin(s.clock * 2.6 + i)) * math.clamp((LONG[i] / gap) ^ 0.5, 0.8, 1.15) -- esticada, afina; apertada, estufa
			local long = gap * 0.98
			local size = V(wide, wide, long) -- o comprimento da malha é no Z, com a ponta enrolada em +Z
			part.Size = s.bulk[i] * size
			part.CFrame = CFrame.fromMatrix((a + b) / 2, out, dir:Cross(out), dir) * CF(s.centers[i] * size)
		end
	end
end
NuvemGear5.solve, NuvemGear5.draw = solve, draw

local function place(s: Set, frame: CFrame)
	for i = 0, LINKS do
		s.p[i] = frame * REST[i]
		s.old[i] = s.p[i]
	end
	s.was = frame
end
local function floorOf(s: Set, frame: CFrame): number
	local hum = s.char:FindFirstChildOfClass("Humanoid")
	return if hum and hum.FloorMaterial == Enum.Material.Air then -1e6 else frame.Position.Y - 2.92
end

--------------------------------------------------------------------------------
-- VESTIR
--------------------------------------------------------------------------------
-- raiz de cada mecha na cabeça: { giro em volta, inclinação para fora, altura, tamanho }
local LOCKS = { { 20, 14, 0.62, 1.5 }, { 60, 42, 0.55, 1.35 }, { 120, 48, 0.52, 1.5 }, { 180, 40, 0.55, 1.75 }, { 240, 50, 0.52, 1.5 }, { 300, 46, 0.55, 1.3 }, { 90, 82, 0.3, 1.2 }, { 145, 92, 0.16, 1.4 }, { 215, 94, 0.16, 1.4 }, { 270, 84, 0.3, 1.2 } }
local function comb(s: Set)
	for n, l in ipairs(LOCKS) do
		local part, bulk, center = piece("Mecha" .. (n % 2 + 1), if n % 3 == 0 then SHADE else WHITE)
		local size = V(1.15, 1, 1.15) * l[4]
		part.Size = bulk * size
		tidy(part, s.folder, false)
		local out = ANG(0, -rad(l[1]), 0) -- 0 = para a frente
		local lean = rad(l[2])
		local root = CF(0, l[3], 0) * out * CF(0, 0, -0.42 * sin(lean))
		local weld = Instance.new("Weld")
		local tail = out:Inverse() -- a mola trabalha nos eixos da cabeça; depois a mecha se deita para o lado dela
		-- a malha cresce em Z (vira para cima) e a ponta cai para fora
		local rest = out * ANG(-lean, 0, 0) * CF(center * size)
		weld.Part0, weld.Part1 = s.head, part
		weld.C0 = root * tail * rest
		weld.Parent = part
		s.locks[n] = { weld = weld, root = root * tail, tail = rest, side = (out * V(0, 0, -1)) * sin(lean), n = n }
	end
end

function NuvemGear5.off(char: Model)
	local s = sets[char]
	if s then
		sets[char] = nil
		s.folder:Destroy()
	end
end
-- veste. `burst` = a nuvem nasce abrindo para cima, como no meio da cena
function NuvemGear5.on(char: Model, burst: boolean?)
	if sets[char] or not char.Parent then
		return
	end
	local torso, head = char:FindFirstChild("Torso"), char:FindFirstChild("Head")
	if not torso or not head or not torso:IsA("BasePart") or not head:IsA("BasePart") then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "NuvemGear5"
	local s: Set = { char = char, torso = torso, head = head, folder = folder, p = {}, old = {}, parts = {}, bulk = {}, centers = {}, locks = {}, spare = 0, clock = math.random() * 20, near = true }
	place(s, torso.CFrame)
	if burst then
		for i = 0, LINKS do
			local k = math.abs(i - NuvemGear5.Half) / NuvemGear5.Half
			s.old[i] -= V(0, 0.3 * k, 0) + (s.p[i] - torso.Position) * V(1, 0, 1) * 0.09 * k
		end
	end
	for i = 1, LINKS do
		local tip = i == 1 or i == LINKS
		local part, bulk, center = piece(if tip then "Ponta" else "Gomo" .. (i % 3 + 1), if i % 4 == 0 then SHADE else WHITE)
		s.parts[i], s.bulk[i], s.centers[i] = part, bulk, center
		tidy(part, folder, true)
	end
	comb(s)
	draw(s, torso.CFrame)
	folder.Parent = char
	sets[char] = s
end
function NuvemGear5.has(char: Model): boolean
	return sets[char] ~= nil
end
function NuvemGear5.points(char: Model): { [number]: Vector3 }? -- para os testes
	local s = sets[char]
	return if s then s.p else nil
end

RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	for char, s in pairs(sets) do
		if not char.Parent or not s.torso.Parent or not s.head.Parent then
			NuvemGear5.off(char)
			continue
		end
		local frame = LutaKit.limb(s.torso) -- com a pose do golpe: no salto da cena ela sobe junto
		local far = if camera then (camera.CFrame.Position - frame.Position).Magnitude else 0
		local seen = far < NuvemGear5.Far and far >= 1.6
		if seen ~= s.near then
			s.near = seen
			for _, part in ipairs(s.parts) do
				part.LocalTransparencyModifier = if seen then 0 else 1
			end
			place(s, frame)
		end
		if not seen then
			continue
		end
		if (s.p[NuvemGear5.Half] - frame * REST[NuvemGear5.Half]).Magnitude > 14 then -- teleporte: vai junto, sem esticar pelo mapa
			place(s, frame)
		end
		s.spare = math.min(s.spare + dt, STEP * 4)
		local floor = floorOf(s, frame)
		while s.spare >= STEP do
			s.spare -= STEP
			solve(s, frame, floor, STEP)
		end
		draw(s, frame)
		local clock = os.clock()
		for _, l in ipairs(s.locks) do
			l.weld.C0 = l.root * Borracha.sway(s.head, l.n, l.side, clock) * l.tail
		end
	end
end)

return NuvemGear5
