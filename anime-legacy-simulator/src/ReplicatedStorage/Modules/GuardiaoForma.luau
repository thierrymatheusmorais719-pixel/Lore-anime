--!strict
-- GuardiaoForma (ModuleScript) — ReplicatedStorage > Modules > GuardiaoForma
-- O nascimento dos guardiões: uma parede de labareda sobe atrás, as peças surgem uma a uma, de baixo para cima, brancas de tão quentes e soltando faíscas; depois o branco esfria,
-- a cor aparece num estouro e os olhos acendem por último. Só desenho, no CLIENTE. Quem usa: GuardiaoOsso, GuardiaoDesperto, GuardiaoDono, VigiaAlado e Colosso, que continuam donos do modelo.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local kit = Vfx.kit
local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)

local GuardiaoForma = {}
GuardiaoForma.Built = 0.62 -- em que ponto da chegada (0 a 1) a última peça já está no lugar
GuardiaoForma.Eyes = 0.84 -- quando os olhos acendem
export type Forge = {
	seen: (i: number) -> number, -- 1 = a peça já nasceu, 0 = ainda não
	step: (base: CFrame) -> (), -- uma vez por quadro, com o chão embaixo dele
	done: () -> boolean,
}
type Options = { host: BasePart, rim: Highlight, parts: { BasePart }, centers: { Vector3 }, names: { string }, color: Color3, pale: Color3, tall: number, blow: number, low: boolean, lamp: PointLight?,
	wait: number?, foot: number? } -- `wait` = segundos até começar; `foot` = altura do chão medida a partir do `host` (padrão: meio corpo abaixo)

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- O CASULO: fitas de luz que brotam em volta do guardião, sobem torcendo e se fecham em cima dele enquanto as peças aparecem; quando ele fica pronto, abrem como uma flor e somem
local OPEN = 0.45 -- quanto a abertura dura, em partes da chegada
local function cocoon(o: Options): (t: number, base: CFrame) -> ()
	local count = if o.low then 5 else 9
	local bud: BasePart? = nil
	local ribbons: { { a: Attachment, b: Attachment, beam: Beam } } = {}
	local over = false
	local function axis(at: Vector3, way: Vector3): CFrame -- a curva da fita sai pelo eixo X do ponto
		return CFrame.lookAt(at, at + way) * CFrame.Angles(0, math.pi / 2, 0)
	end
	return function(t: number, base: CFrame)
		if over or t < 0 then
			return
		end
		if t >= 1 + OPEN then
			over = true
			if bud then
				bud:Destroy()
			end
			return
		end
		local host = bud
		if not host then
			host = kit.anchor(base, o.blow * (1 + OPEN) + 1)
			host.Name = "Casulo"
			bud = host
			for i = 1, count do
				local a, b = kit.at(host), kit.at(host)
				local tone = if i % 3 == 0 then o.pale else o.color
				local e = kit.beam(host, a, b, ColorSequence.new(tone, o.pale), o.tall * 0.1, o.tall * 0.012, kit.seq(0, 1, 1, 1))
				e.LightEmission, e.Segments = 0.25, 20
				ribbons[i] = { a = a, b = b, beam = e }
			end
		end
		(host :: BasePart).CFrame = base
		local up, open = ease(t / GuardiaoForma.Built), ease((t - 1) / OPEN)
		local tall = o.tall * (0.12 + 1.03 * up) * (1 - 0.45 * open)
		local wide = o.tall * (0.34 + 0.16 * math.sin(math.pi * math.min(1, up)) + 0.1 * open)
		local tip = o.tall * (0.3 - 0.24 * up + 0.95 * open)
		local veil = 0.3 + 0.7 * math.max(open, 1 - math.min(1, t * 8))
		local alpha = kit.seq(0, 1, 0.15, veil, 0.8, math.min(1, veil + 0.1), 1, math.min(1, veil + 0.4))
		for i, r in ipairs(ribbons) do
			local turn = i / count * math.pi * 2 + t * 1.5
			local low, high = V(math.cos(turn), 0, math.sin(turn)), V(math.cos(turn + 1.1 * up), 0, math.sin(turn + 1.1 * up))
			r.a.CFrame = axis(low * wide, (V(0, 1, 0) + low * 0.5).Unit)
			r.b.CFrame = axis(high * tip + V(0, tall, 0), (V(0, 1, 0) + high * (-0.9 + 2 * open)).Unit)
			r.beam.CurveSize0, r.beam.CurveSize1 = tall * 0.45, tall * 0.4
			r.beam.Transparency = alpha
		end
	end
end

-- `centers` = o meio de cada peça, para saber quem nasce primeiro; `rim` = o contorno que o modelo já tem: o branco usa o mesmo, sem gastar outro
function GuardiaoForma.begin(o: Options): Forge
	local count, started = #o.parts, os.clock() + (o.wait or 0)
	local aura = cocoon(o)
	local rank: { number }, order: { number } = table.create(count, 0), {}
	local eyes: { [number]: boolean } = {}
	for i = 1, count do
		if o.names[i] == "Glow" or o.names[i] == "Olhos" then
			eyes[i] = true
		else
			table.insert(order, i)
		end
	end
	table.sort(order, function(a: number, b: number): boolean
		local x, y = o.centers[a].Y + math.abs(o.centers[a].X) * 0.35, o.centers[b].Y + math.abs(o.centers[b].X) * 0.35 -- o meio antes das pontas
		return if x ~= y then x < y else a < b
	end)
	for place, i in ipairs(order) do
		rank[i] = 0.06 + (GuardiaoForma.Built - 0.06) * (place - 1) / math.max(1, #order - 1)
	end
	for i in pairs(eyes) do
		rank[i] = GuardiaoForma.Eyes
	end

	-- a parede de labareda e o chão aceso
	local wall: { ParticleEmitter } = {}
	local wide = o.tall * 0.34
	for i, x in ipairs(if o.low then { 0 } else { -1, 0, 1 }) do
		local spot = kit.at(o.host, V(0, 0, 0))
		spot.Name = "Parede" .. i
		spot.Position = o.host.CFrame:VectorToObjectSpace(V(0, 0, 0)) + V(x * wide, (o.foot or -o.tall * 0.5) + o.tall * 0.1, o.tall * 0.16)
		for n, color in ipairs({ o.color, o.pale }) do
			table.insert(wall, kit.emitter(spot, kit.TEX.energy, color, { Rate = (if o.low then 12 else 30) / n, Lifetime = NumberRange.new(0.45, 0.85), Speed = NumberRange.new(o.tall * 0.55, o.tall * 1.05), SpreadAngle = Vector2.new(16, 16), Rotation = NumberRange.new(-20, 20),
				ZOffset = -o.tall * 0.12, LightEmission = 0.6, LightInfluence = 0, Size = kit.seq(0, o.tall * 0.12, 0.3, o.tall * (if n == 1 then 0.34 else 0.2), 1, 0), Transparency = kit.seq(0, 0.35, 0.35, 0.2, 1, 1) }))
		end
	end
	local spark = kit.at(o.host, V(0, 0, 0)) -- um emissor só, que pula de peça em peça
	local chips = kit.emitter(spark, kit.TEX.glow, o.pale, { Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(o.tall * 0.25, o.tall * 0.8), SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, -o.tall * 0.9, 0), Drag = 1.5, LightEmission = 1, LightInfluence = 0,
		Size = kit.seq(0, o.tall * 0.022, 0.6, o.tall * 0.014, 1, 0), Transparency = kit.seq(0, 0, 0.7, 0.2, 1, 1) })
	chips.Enabled = false
	if o.wait then
		for _, f in ipairs(wall) do
			f.Enabled = false
		end
	end
	local lit = o.wait == nil

	local outline = o.rim.OutlineColor
	local born: { [number]: boolean } = {}
	local ended, pulse = false, 0
	local glow = if o.lamp then o.lamp.Brightness else 0
	local function part(): number
		return (os.clock() - started) / math.max(0.05, o.blow)
	end
	return { seen = function(i: number): number
		return if part() >= rank[i] then 1 else 0
	end, step = function(base: CFrame)
		local t = part()
		aura(t, base)
		if ended or t < 0 then
			return
		end
		if not lit then
			lit = true
			for _, f in ipairs(wall) do
				f.Enabled = true
			end
		end
		for i, p in ipairs(o.parts) do
			if not born[i] and t >= rank[i] then
				born[i] = true
				local own = p.Color -- a peça nasce em brasa e esfria para a cor dela
				p.Color = WHITE
				kit.tween(p, 0.55, { Color = own }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				if kit.visible(p.Position) then
					spark.Position = o.host.CFrame:PointToObjectSpace(p.Position)
					chips:Emit(if o.low then 2 else 6)
				end
			end
		end
		if t * 5 > pulse and t < 0.9 then -- ondas de luz no chão enquanto ele se forma
			pulse += 1
			kit.groundRing(base.Position + V(0, 0.3, 0), if pulse % 2 == 0 then o.pale else o.color, o.tall * (0.5 + 0.13 * pulse), 0.45, o.tall * 0.03)
		end
		-- branco enquanto se monta; esfria do meio para o fim
		local heat = 1 - ease((t - GuardiaoForma.Built * 0.75) / (1.05 - GuardiaoForma.Built * 0.75))
		o.rim.FillColor = WHITE:Lerp(o.pale, ease(t / GuardiaoForma.Built))
		o.rim.FillTransparency = 1 - 0.92 * heat
		o.rim.OutlineColor = WHITE:Lerp(outline, 1 - heat)
		if o.lamp then
			o.lamp.Brightness = glow * (1 + 3.5 * heat)
		end
		if t >= 0.9 then
			for _, f in ipairs(wall) do
				f.Enabled = false
			end
		end
		if t >= 1.05 then
			ended = true
			o.rim.FillTransparency, o.rim.OutlineColor = 1, outline
			if o.lamp then
				o.lamp.Brightness = glow
			end
			spark.Position = V(0, 0, 0)
			chips:Emit(if o.low then 10 else 34) -- o estouro final
		end
	end, done = function(): boolean
		return ended
	end }
end

return GuardiaoForma
