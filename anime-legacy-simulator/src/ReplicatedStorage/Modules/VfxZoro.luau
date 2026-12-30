--!strict
-- VfxZoro (ModuleScript) — ReplicatedStorage > Modules > VfxZoro
-- Os golpes do clique do Zoro: os três cortes verdes do arquivo do dono do jogo (ReplicatedStorage > Modelos > CorteZoro1, 2 e 3, feitos por
-- tools/modelos) com as animações do mesmo arquivo (AnimationSystem > ZoroPack). Cada corte tem as faixas de luz que giram, as folhas de corte e as
-- brasas em volta. O clique é rápido, então as peças são reaproveitadas: nada é criado de novo a cada golpe. Só desenho: dano, alcance e tempo são do
-- servidor. Roda só no CLIENTE.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local kit = require(script.Parent:WaitForChild("Vfx")).kit

local VfxZoro = {}
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad

VfxZoro.Clips = { "Zoro1", "Zoro2", "Zoro3", "Zoro4", "Zoro5", "Zoro6" } -- animação de cada golpe da sequência
-- eixo em que a lâmina gira em cada animação (medido por tools/anim no arquivo), no espaço do personagem: o corte sai no mesmo plano da espada
local AXIS = { V(-0.39, -0.92, 0.06), V(0.41, 0.9, -0.12), V(-0.41, -0.91, 0.06) }
local STRIKE = 0.06 -- segundos do clique até a lâmina passar pela frente
local SPIN = { 147, 147, 160 } -- graus que as faixas giram
local WIDE = 0.62 -- faixas mais finas que as do arquivo: dá para ver o personagem e quem ele acerta
local TIME = 0.29 -- segundos do giro (o tempo do arquivo)
local MOST = 5 -- cortes de cada tipo ao mesmo tempo, somando todos os jogadores
local IDLE = 20 -- segundos sem uso até apagar as peças guardadas

type Piece = { part: BasePart, home: CFrame }
type Item = { e: ParticleEmitter, count: number, size: NumberSequence, speed: NumberRange, push: Vector3, z: number }
type Band = { beam: Beam, w0: number, w1: number, c0: number, c1: number, long: number, z: number }
type Pin = { spot: Attachment, home: CFrame }
type Rig = { model: Model, arcs: { Piece }, sheets: { Piece }, embers: { Piece }, items: { Item }, bands: { Band }, pins: { Pin }, scale: number, free: number, used: number }
local rigs: { [string]: { Rig } } = {}

local function grown(seq: NumberSequence, k: number): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)
	end
	return NumberSequence.new(list)
end

local function build(name: string): Rig?
	local model = Modelos.copy(name, 2)
	if not model or not model:IsA("Model") then
		return nil
	end
	local rig: Rig = { model = model, arcs = {}, sheets = {}, embers = {}, items = {}, bands = {}, pins = {}, scale = 0, free = 0, used = 0 }
	for _, part in ipairs(model:GetChildren()) do
		if part:IsA("BasePart") then
			part.CastShadow = false
			table.insert(if part.Name == "Arco" then rig.arcs elseif part.Name == "Folha" then rig.sheets else rig.embers, { part = part, home = part.CFrame })
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			table.insert(rig.items, { e = d, count = d.Rate, size = d.Size, speed = d.Speed, push = d.Acceleration, z = d.ZOffset })
		elseif d:IsA("Beam") then
			d.Enabled = false
			table.insert(rig.bands, { beam = d, w0 = d.Width0, w1 = d.Width1, c0 = d.CurveSize0, c1 = d.CurveSize1, long = d.TextureLength, z = d.ZOffset })
		elseif d:IsA("Attachment") then
			table.insert(rig.pins, { spot = d, home = d.CFrame })
		end
	end
	return rig
end

-- o tamanho só é refeito quando muda (o sexto golpe é maior que os outros)
local function resize(rig: Rig, k: number)
	if math.abs(rig.scale - k) < 0.02 then
		return
	end
	rig.scale = k
	for _, i in ipairs(rig.items) do
		i.e.Size, i.e.Speed = grown(i.size, k), NumberRange.new(i.speed.Min * k, i.speed.Max * k)
		i.e.Acceleration, i.e.ZOffset = i.push * k, i.z * k
	end
	for _, b in ipairs(rig.bands) do
		b.beam.CurveSize0, b.beam.CurveSize1, b.beam.TextureLength, b.beam.ZOffset = b.c0 * k, b.c1 * k, b.long * k, b.z * k
	end
	for _, p in ipairs(rig.pins) do
		p.spot.CFrame = CF(p.home.Position * k) * p.home.Rotation
	end
end

local function take(name: string): Rig?
	local list = rigs[name] or {}
	rigs[name] = list
	local now = os.clock()
	for i = #list, 1, -1 do
		if not list[i].model.Parent then
			table.remove(list, i)
		end
	end
	for _, rig in ipairs(list) do
		if now >= rig.free then
			return rig
		end
	end
	if #list >= MOST then
		return nil -- briga cheia: este corte fica só com a lâmina
	end
	local rig = build(name)
	if rig then
		rig.model.Parent = kit.folder()
		table.insert(list, rig)
	end
	return rig
end

-- um corte: `kind` 1 a 3, em volta de `where()`, virado para `dir`. `k` = tamanho em relação ao arquivo (lá o círculo tem 19 studs)
function VfxZoro.cut(kind: number, where: () -> Vector3?, dir: Vector3, k: number, roll: number?): boolean
	local here = where()
	if not here or not kit.visible(here) then
		return false
	end
	local rig = take("CorteZoro" .. kind)
	if not rig then
		return false
	end
	local now = os.clock()
	rig.free, rig.used = now + TIME + 0.1, now
	resize(rig, k)
	local flat = V(dir.X, 0, dir.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else V(0, 0, -1)
	local face = CFrame.lookAt(Vector3.zero, flat) * ANG(0, 0, rad(roll or 0))
	local up = face:VectorToWorldSpace(AXIS[kind]).Unit
	local ahead = flat - up * flat:Dot(up)
	local right = ahead.Unit:Cross(up)
	local plane = CFrame.fromMatrix(Vector3.zero, right, up, -ahead.Unit)
	local function set(list: { Piece }, at: CFrame)
		for _, p in ipairs(list) do
			p.part.CFrame = at * CF(p.home.Position * k) * p.home.Rotation
		end
	end
	local at = CF(here + flat * 0.6 + V(0, 0.3, 0)) * plane
	set(rig.arcs, at)
	set(rig.sheets, at)
	set(rig.embers, at)
	local share = math.min(1, Graphics.Current.Effects)
	for _, i in ipairs(rig.items) do
		local n = i.count * share
		local whole = math.floor(n)
		whole += if math.random() < n - whole then 1 else 0
		if whole > 0 then
			i.e:Emit(whole)
		end
	end
	for _, b in ipairs(rig.bands) do
		b.beam.Enabled = true
	end
	task.spawn(function()
		Formas.animate(TIME, function(t)
			local spot = where()
			if spot then
				at = CF(spot + flat * 0.6 + V(0, 0.3, 0)) * plane
			end
			local go = 1 - (1 - t) ^ 2
			set(rig.arcs, at * ANG(0, rad(SPIN[kind]) * go, 0))
			set(rig.sheets, at * ANG(0, rad(60) * go, 0))
			local wide = k * WIDE * math.min(1, 0.35 + t * 5) * (if t > 0.55 then (1 - t) / 0.45 else 1) -- abre rápido e afina até sumir
			for _, b in ipairs(rig.bands) do
				b.beam.Width0, b.beam.Width1 = b.w0 * wide, b.w1 * wide
			end
		end)
		for _, b in ipairs(rig.bands) do
			b.beam.Enabled = false
		end
		task.wait(IDLE)
		if os.clock() - rig.used >= IDLE - 0.5 then
			rig.model:Destroy()
		end
	end)
	return true
end

-- mesma assinatura dos outros jeitos de lutar (Lutas.Style.Draw)
function VfxZoro.draw(where: () -> Vector3?, target: Vector3, step: number, color: Color3, _landed: boolean, onBoom: (center: Vector3) -> ())
	local from, move = where(), GameConfig.Chain[step]
	if not from or not move then
		return
	end
	local dir = (target - from) * V(1, 0, 1)
	dir = if dir.Magnitude > 0.1 then dir.Unit else V(0, 0, -1)
	if move.Radius > 0 then -- o último: a espada erguida desce e abre o chão
		task.delay(move.Delay, function()
			local here = where()
			if not here then
				return
			end
			local center = here + dir * 5
			onBoom(center)
			VfxZoro.cut(3, where, dir, 0.92)
			if not kit.visible(center) then
				return
			end
			local ground = Formas.floor(center, here.Y - 3)
			Formas.windDome(ground + V(0, 1, 0), move.Radius * 0.9, 12, 0.9, color:Lerp(Color3.new(1, 1, 1), 0.7), 0.6)
			kit.sparks(ground + V(0, 0.6, 0), color, 20, 46)
			ImpactoSolo.play({ Position = ground, Radius = move.Radius * 0.65, Intensity = 1.1, Duration = 2.2, Glow = color })
		end)
	elseif move.Hits > 1 then
		for i = 1, move.Hits do
			task.delay((i - 1) * move.Interval + 0.03, VfxZoro.cut, if i % 2 == 1 then 1 else 2, where, dir, if i == move.Hits then 0.58 else 0.44, (i * 47) % 70 - 35)
		end
	else
		task.delay(STRIKE, VfxZoro.cut, if step == 1 then 1 elseif step == 3 then 3 else 2, where, dir, if step >= 3 then 0.6 else 0.5, if step == 5 then 42 else 0)
		if step == 5 then
			kit.dust(from + dir * 2.5 + kit.GROUND, 3.4, Color3.fromRGB(190, 182, 168))
		end
	end
end

return VfxZoro
