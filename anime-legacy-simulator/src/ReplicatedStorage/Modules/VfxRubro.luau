--!strict
-- VfxRubro (ModuleScript) — ReplicatedStorage > Modules > VfxRubro
-- O CLIQUE DO ICHIGO: os quatro cortes do arquivo "Crimson String" do dono do jogo (ReplicatedStorage > Modelos > CortesRubros, feitos por tools/modelos/pecas.py) com a animação do
-- mesmo arquivo (AnimationSystem > RubroPack). Cor, imagem, tamanho, quantidade e segundo de cada peça são os do arquivo (atributos EmitCount, EmitDelay, EffectDuration, Width...).
-- O rastro da lâmina sai em todo golpe; a batida (Contact, a luz e a névoa do chão e o clarão no alvo) só quando o servidor diz que acertou. O clique é rápido, então as peças são
-- reaproveitadas. Só desenho: dano, alcance e tempo são do servidor. Roda só no CLIENTE.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local kit = require(script.Parent:WaitForChild("Vfx")).kit

local VfxRubro = {}
local V = Vector3.new
VfxRubro.Clips = { "Rubro1", "Rubro2", "Rubro3", "Rubro4", "Rubro5", "Rubro6" } -- animação de cada golpe da sequência

local AFTER = { 0.1, 0.1, 0.1, 0.36 } -- segundos do começo de cada corte até ele bater (HitAfter do arquivo)
local CUT = { 1, 2, 3, 1, 2, 4 } -- golpe da sequência -> corte do arquivo
local REACH = 4.4 -- a que distância do corpo o arquivo desenha a batida
local MOST = 4 -- cópias de cada corte ao mesmo tempo, somando todos os jogadores
local IDLE = 20 -- segundos sem uso até apagar as peças guardadas
local STEPS = 5 -- em quantos passos a faixa some
local HIT = { Contact = true, ["Floor light"] = true, ["Floor mist"] = true } :: { [string]: boolean } -- só quando acerta

type Band = { beam: Beam, from: number, last: number, a0: number, a1: number, b0: number, b1: number, fade: { NumberSequence }, stage: number }
type Lamp = { light: PointLight, from: number, last: number, power: number }
type Puff = { e: ParticleEmitter, count: number, from: number }
type Half = { parts: { { part: BasePart, home: CFrame } }, puffs: { Puff }, bands: { Band }, lamps: { Lamp }, last: number, free: number, turn: number }
type Rig = { model: Model, blade: Half, hit: Half, used: number }
local rigs: { [number]: { Rig } } = {}

local function number(d: Instance, name: string, other: number): number
	local v = d:GetAttribute(name)
	return if type(v) == "number" then v else other
end
local function thinner(seq: NumberSequence, k: number): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, math.min(1, p.Value * k), 0)
	end
	return NumberSequence.new(list)
end

local function build(kind: number): Rig?
	local whole = Modelos.find("CortesRubros", 2)
	local mold = whole and whole:FindFirstChild("Corte" .. kind)
	if not mold or not mold:IsA("Model") then
		return nil
	end
	local model = mold:Clone()
	local function half(): Half
		return { parts = {}, puffs = {}, bands = {}, lamps = {}, last = 0, free = 0, turn = 0 }
	end
	local rig: Rig = { model = model, blade = half(), hit = half(), used = 0 }
	for _, part in ipairs(model:GetChildren()) do
		if part:IsA("BasePart") then
			local h = if HIT[part.Name] then rig.hit else rig.blade
			table.insert(h.parts, { part = part, home = part.CFrame })
			for _, d in ipairs(part:GetDescendants()) do
				local from = number(d, "EmitDelay", 0)
				if d:IsA("ParticleEmitter") then
					d.Enabled = false
					table.insert(h.puffs, { e = d, count = number(d, "EmitCount", 1), from = from })
					h.last = math.max(h.last, from)
				elseif d:IsA("Beam") then
					d.Enabled = false
					local k0, k1 = number(d, "Transparency_Scale_Start", 1), number(d, "Transparency_Scale_End", 1)
					local fade = {}
					for i = 0, STEPS - 1 do
						fade[i + 1] = thinner(d.Transparency, k0 + (k1 - k0) * i / (STEPS - 1))
					end
					local last = number(d, "EffectDuration", 0.3)
					table.insert(h.bands, { beam = d, from = from, last = last, a0 = number(d, "Width0_Start", d.Width0), a1 = number(d, "Width0_End", 0),
						b0 = number(d, "Width1_Start", d.Width1), b1 = number(d, "Width1_End", 0), fade = fade, stage = 0 })
					h.last = math.max(h.last, from + last)
				elseif d:IsA("PointLight") then
					d.Enabled = false
					local last = math.max(0.05, number(d, "EffectDuration", 0.3))
					table.insert(h.lamps, { light = d, from = from, last = last, power = d.Brightness })
					h.last = math.max(h.last, from + last)
				end
			end
		end
	end
	return rig
end

local function take(kind: number, which: string): Rig?
	local list = rigs[kind] or {}
	rigs[kind] = list
	local now = os.clock()
	for i = #list, 1, -1 do
		if not list[i].model.Parent then
			table.remove(list, i)
		end
	end
	for _, rig in ipairs(list) do
		if now >= (if which == "hit" then rig.hit else rig.blade).free then
			return rig
		end
	end
	if #list >= MOST then
		return nil -- briga cheia: este golpe fica só com a lâmina
	end
	local rig = build(kind)
	if rig then
		rig.model.Parent = kit.folder()
		table.insert(list, rig)
	end
	return rig
end

-- toca uma metade do corte (`which` = "blade" ou "hit") em `at`; `where` = lugar a cada quadro (o rastro acompanha o corpo)
local function play(kind: number, which: string, at: CFrame, where: (() -> CFrame?)?): boolean
	if Graphics.Current.Effects <= 0 or not kit.visible(at.Position) then
		return false
	end
	local rig = take(kind, which)
	if not rig then
		return false
	end
	local h = if which == "hit" then rig.hit else rig.blade
	local began = os.clock()
	h.free, rig.used = began + h.last + 0.05, began
	h.turn += 1
	local turn = h.turn
	local function place(cf: CFrame)
		for _, p in ipairs(h.parts) do
			p.part.CFrame = cf * p.home
		end
	end
	place(at)
	local share = math.clamp(Graphics.Current.Effects, 0.3, 1)
	for _, p in ipairs(h.puffs) do
		local n = if p.count <= 3 then p.count else math.max(2, math.floor(p.count * share + 0.5))
		task.delay(math.max(0.02, p.from), function()
			if rig.model.Parent then
				p.e:Emit(n)
			end
		end)
	end
	for _, b in ipairs(h.bands) do
		b.stage = 0
	end
	task.spawn(function()
		while h.turn == turn and rig.model.Parent do
			local t = os.clock() - began
			local cf = where and where()
			if cf then
				place(cf)
			end
			for _, b in ipairs(h.bands) do
				local u = (t - b.from) / b.last
				local on = u >= 0 and u < 1
				if on then
					b.beam.Width0, b.beam.Width1 = b.a0 + (b.a1 - b.a0) * u, b.b0 + (b.b1 - b.b0) * u
					local stage = math.floor(u * STEPS) + 1
					if stage ~= b.stage then
						b.stage = stage
						b.beam.Transparency = b.fade[math.min(stage, STEPS)]
					end
				end
				if b.beam.Enabled ~= on then
					b.beam.Enabled = on
				end
			end
			for _, l in ipairs(h.lamps) do
				local u = (t - l.from) / l.last
				l.light.Enabled = u >= 0 and u < 1
				l.light.Brightness = l.power * math.clamp(1 - u, 0, 1)
			end
			if t >= h.last then
				break
			end
			task.wait()
		end
		if h.turn ~= turn then
			return
		end
		for _, b in ipairs(h.bands) do
			b.beam.Enabled = false
		end
		for _, l in ipairs(h.lamps) do
			l.light.Enabled = false
		end
		task.wait(IDLE)
		if os.clock() - rig.used >= IDLE - 0.5 then
			rig.model:Destroy()
		end
	end)
	return true
end

local function face(from: Vector3, target: Vector3): Vector3
	local dir = (target - from) * V(1, 0, 1)
	return if dir.Magnitude > 0.1 then dir.Unit else V(0, 0, -1)
end

-- o rastro da lâmina do corte `kind` (1 a 4), em volta de quem corta
function VfxRubro.cut(kind: number, where: () -> Vector3?, dir: Vector3): boolean
	local function spot(): CFrame?
		local p = where()
		return if p then CFrame.lookAt(p, p + dir) else nil
	end
	local at = spot()
	return at ~= nil and play(kind, "blade", at, spot)
end

-- mesma assinatura dos outros jeitos de lutar (Lutas.Style.Draw)
function VfxRubro.draw(where: () -> Vector3?, target: Vector3, step: number, color: Color3, _landed: boolean, onBoom: (center: Vector3) -> ())
	local from, move = where(), GameConfig.Chain[step]
	if not from or not move then
		return
	end
	local dir = face(from, target)
	if move.Radius > 0 then -- o último: a pancada do arquivo, que racha o chão
		task.delay(math.max(0, move.Delay - AFTER[4]), VfxRubro.cut, 4, where, dir)
		task.delay(move.Delay, function()
			local here = where()
			if not here then
				return
			end
			local center = here + dir * 5
			onBoom(center)
			if kit.visible(center) then
				ImpactoSolo.play({ Position = Formas.floor(center, here.Y - 3), Radius = move.Radius * 0.6, Intensity = 1, Duration = 2.2, Glow = color })
			end
		end)
	elseif move.Hits > 1 then
		for i = 1, move.Hits do
			task.delay((i - 1) * move.Interval, VfxRubro.cut, if i % 2 == 1 then 1 else 2, where, dir)
		end
	else
		VfxRubro.cut(CUT[step], where, dir)
	end
end

-- o clarão no corpo de quem apanhou: vermelho, depois preto, e some (as cores e os segundos do arquivo)
local RED, BLACK = Color3.new(1, 0.102, 0.1412), Color3.new(0.0314, 0.0157, 0.0392)
local lit: { [Model]: Highlight } = {}
local function flash(target: Vector3)
	local found: Model?, best = nil, 6
	local enemies = workspace:FindFirstChild("Enemies")
	for _, model in ipairs(if enemies then enemies:GetChildren() else {}) do
		local root = model:IsA("Model") and model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local far = (root.Position - target).Magnitude
			if far < best then
				found, best = model, far
			end
		end
	end
	if not found or lit[found] then
		return
	end
	local body = found
	local h = Instance.new("Highlight")
	h.Name, h.DepthMode = "ClaraoRubro", Enum.HighlightDepthMode.Occluded
	h.FillColor, h.OutlineColor, h.FillTransparency, h.OutlineTransparency = RED, RED, 0, 0.45
	h.Parent = body
	lit[body] = h
	task.spawn(function()
		Formas.animate(0.3, function(u)
			local t = u * 0.3
			h.FillColor = RED:Lerp(BLACK, math.clamp((t - 0.033) / 0.05, 0, 1))
			local out = math.clamp((t - 0.12) / 0.18, 0, 1)
			h.FillTransparency, h.OutlineTransparency = out, 0.45 + 0.55 * out
		end)
		lit[body] = nil
		h:Destroy()
	end)
end

-- o golpe que ACERTOU: a batida do arquivo no lugar do alvo. `delay` = segundos do clique até bater
function VfxRubro.hit(from: Vector3, target: Vector3, step: number, delay: number)
	local move = GameConfig.Chain[step]
	if not move then
		return
	end
	local dir = face(from, target)
	local kind = CUT[step]
	local at = V(target.X, from.Y, target.Z) - dir * REACH
	for i = 1, move.Hits do
		local k = if move.Hits > 1 and i % 2 == 0 then 2 else kind
		task.delay(math.max(0, delay + (i - 1) * move.Interval - AFTER[k]), function()
			if play(k, "hit", CFrame.lookAt(at, at + dir)) then
				task.delay(AFTER[k], flash, target)
			end
		end)
	end
end

function VfxRubro.count(): number -- cópias guardadas agora (usado nos testes)
	local n = 0
	for _, list in pairs(rigs) do
		for _, rig in ipairs(list) do
			n += if rig.model.Parent then 1 else 0
		end
	end
	return n
end

return VfxRubro
