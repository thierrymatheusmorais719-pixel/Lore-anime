--!strict
-- VfxExplosaoRosa (ModuleScript) — ReplicatedStorage > Modules > VfxExplosaoRosa
-- A explosão da Bijudama: o arquivo do dono do jogo (ReplicatedStorage > Modelos > ExplosaoRosa, feito por tools/modelos/converter.py), nas cores do anime: miolo branco, borda amarelo bem claro e brilho dourado. (O nome ficou de quando ela era rosa.)
-- O arquivo traz as peças paradas, sem script: a ordem e o movimento são daqui.
--   1. Toque: a bola pequena com riscos, que aperta e incha   2. Orbe: a esfera grande com estrelas, anéis, cones de vento e as ondas no chão
--   3. Coluna: a coluna de luz sobe até o céu, com vento girando, fumaça e pedras; no fim ela afina e some
-- Um laço só move tudo. Só desenho, no CLIENTE. Quem chama é o VfxDomoLuz (Bijudama do Naruto e da raposa do mapa).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local K = require(script.Parent:WaitForChild("LutaKit"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit, Formas, V, CF, ANG = K.kit, K.Formas, K.V, K.CF, K.ANG

local VfxExplosaoRosa = {}
VfxExplosaoRosa.Name = "ExplosaoRosa"
VfxExplosaoRosa.Wide = 34 -- 1 raio de explosão vale 34 studs do arquivo: a esfera fica com 3 raios de largura e as ondas, com 6
VfxExplosaoRosa.Beam = 0.42 -- quando a coluna sobe, em partes da duração
local MOST = 2048 -- lado máximo de uma peça no Roblox
local BEAM, FOOT = 91, Color3.fromRGB(255, 232, 158) -- largura do miolo da coluna no arquivo e a cor do pé dela
local FEWER, THICKER = 0.45, 1.7 -- a coluna pede mais de mil partículas por segundo, quase todas transparentes: menos da metade delas, menos transparentes, dá o mesmo desenho

type Phase = { from: number, to: number, burn: number } -- em partes da duração: começa, acaba e para de soltar partículas
local PHASE: { [string]: Phase } = {
	Toque = { from = 0, to = 0.12, burn = 0.09 },
	Orbe = { from = 0.07, to = 0.47, burn = 0.41 },
	Coluna = { from = VfxExplosaoRosa.Beam, to = 1, burn = 0.86 },
}
-- como cada malha se mexe: tamanho no começo e no fim (deitado, em pé), voltas por segundo, quanto demora para abrir e quando começa a sumir (0 a 1 da parte dela)
type Move = { a: Vector3, b: Vector3, spin: number, open: number, fade: number, late: number?, up: number? }
local MOVE: { [string]: Move } = {
	Sphere = { a = V(0.2, 0.2, 0.2), b = V(1.5, 1.5, 1.5), spin = 0, open = 0.9, fade = 0.75 },
	MeshAround = { a = V(0.35, 0.35, 0.35), b = V(1.45, 1.45, 1.45), spin = 2.4, open = 0.9, fade = 0.75 },
	Layer = { a = V(0.15, 0.15, 0.15), b = V(1.12, 1.12, 1.12), spin = 1.6, open = 0.35, fade = 0.72 },
	Layer2 = { a = V(0.15, 0.15, 0.15), b = V(1.15, 1, 1.15), spin = -2.2, open = 0.35, fade = 0.72 },
	Wind1 = { a = V(0.25, 0.4, 0.25), b = V(1.5, 1.2, 1.5), spin = 0.9, open = 0.8, fade = 0.35 },
	Wind2 = { a = V(0.25, 0.4, 0.25), b = V(1.45, 1.2, 1.45), spin = -0.7, open = 0.8, fade = 0.35 },
	Shockwave1 = { a = V(0.2, 0.5, 0.2), b = V(1.7, 1.1, 1.7), spin = 0.3, open = 0.95, fade = 0.45 },
	Shockwave2 = { a = V(0.2, 0.5, 0.2), b = V(1.45, 1.1, 1.45), spin = -0.4, open = 0.95, fade = 0.4 },
	Shockwave3 = { a = V(0.3, 0.6, 0.3), b = V(1.5, 0.8, 1.5), spin = 0.2, open = 0.7, fade = 0.3 },
	BeamWind2 = { a = V(0.6, 0.5, 0.6), b = V(1, 1, 1), spin = 2.6, open = 0.2, fade = 0.72 },
	BeamWindMesh = { a = V(0.5, 0.5, 0.5), b = V(1.05, 1, 1.05), spin = -1.9, open = 0.3, fade = 0.7 },
	BeamWind3 = { a = V(0.4, 0.4, 0.4), b = V(1.15, 1, 1.15), spin = 1.5, open = 0.35, fade = 0.7, late = 0.08 },
	-- os dois tubos são o susto do instante em que a coluna sobe: aparecem e somem na hora
	HollowedCylinderBlue = { a = V(0.75, 1, 0.75), b = V(1.2, 1, 1.2), spin = 0, open = 0.2, fade = 0.02 },
	HollowedCylinderBlack = { a = V(0.9, 1, 0.9), b = V(1.05, 1, 1.05), spin = 0, open = 0.05, fade = 0.01 },
}
-- quanto cada uma aparece, quando não é como veio: os tubos vêm invisíveis (o arquivo diz no nome quanto aparecem); os ventos vêm cheios e tampavam a luta
local SEEN: { [string]: number } = { HollowedCylinderBlue = 0.65, HollowedCylinderBlack = 0.3, BeamWind2 = 0.35, BeamWindMesh = 0.35, BeamWind3 = 0.35, Shockwave1 = 0.25, Shockwave3 = 0.35 }
local GONE: { [string]: number } = { HollowedCylinderBlue = 0.16, HollowedCylinderBlack = 0.06, Shockwave3 = 0.75 } -- quando terminam de sumir

type Mesh = { p: BasePart, at: CFrame, size: Vector3, alpha: number, m: Move, gone: number, ph: Phase }
type Strip = { b: Beam, w0: number, w1: number, ph: Phase }
type Spout = { e: ParticleEmitter, ph: Phase, once: number, done: boolean }

local function ramp(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function grown(seq: NumberSequence, k: number): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)
	end
	return NumberSequence.new(list)
end
local function thicker(seq: NumberSequence, k: number): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, math.clamp(1 - (1 - p.Value) * k, 0, 1))
	end
	return NumberSequence.new(list)
end
local function span(r: NumberRange, k: number): NumberRange
	return NumberRange.new(r.Min * k, r.Max * k)
end

-- o modelo já chegou? Não espera: na hora da explosão, ou ele está aqui ou entra a cúpula de reserva
function VfxExplosaoRosa.ready(): boolean
	local shelf = ReplicatedStorage:FindFirstChild("Modelos")
	return shelf ~= nil and shelf:FindFirstChild(VfxExplosaoRosa.Name) ~= nil
end

-- toca a explosão inteira no chão `ground`. Segura quem chama até acabar; devolve falso se o modelo ainda não chegou
function VfxExplosaoRosa.play(ground: Vector3, radius: number, time: number): boolean
	local model = if VfxExplosaoRosa.ready() then Modelos.copy(VfxExplosaoRosa.Name) else nil
	if not model then
		return false
	end
	local k, pace = radius / VfxExplosaoRosa.Wide, math.max(1, 4 / time) -- mais curta que 4 segundos, tudo acelera; mais longa, as partículas ficam no ritmo do arquivo e só continuam saindo
	local quality = math.min(1, Graphics.Current.Effects)
	local meshes: { Mesh }, strips: { Strip }, spouts: { Spout } = {}, {}, {}
	local tops: { { a: Attachment, at: Vector3 } } = {} -- a ponta da coluna, que sobe
	for _, group in ipairs(model:GetChildren()) do
		local ph = PHASE[group.Name]
		for _, d in ipairs(group:GetDescendants()) do
			if d:IsA("BasePart") then
				local at = CF(ground) * CF(d.CFrame.Position * k) * d.CFrame.Rotation
				local m = MOVE[d.Name]
				local size = d.Size * k
				if m then
					local alpha = SEEN[d.Name] or d.Transparency
					table.insert(meshes, { p = d, at = at, size = size, alpha = alpha, m = m, gone = GONE[d.Name] or 1, ph = ph })
					d.Transparency = 1
				else
					d.Transparency = 1 -- as outras peças só carregam partículas e feixes
				end
				d.CFrame, d.Size = at, V(math.min(size.X, MOST), math.min(size.Y, MOST), math.min(size.Z, MOST))
			elseif d:IsA("Attachment") then
				d.CFrame = CF(d.CFrame.Position * k) * d.CFrame.Rotation
				if d.Name == "." then
					table.insert(tops, { a = d, at = d.Position })
				end
			elseif d:IsA("ParticleEmitter") then
				local once = if d.Name == "Uma" then math.max(1, math.floor(d.Rate + 0.5)) else 0
				d.Size, d.Speed, d.Acceleration, d.ZOffset = grown(d.Size, k), span(d.Speed, k * pace), d.Acceleration * k * pace * pace, d.ZOffset * k
				d.Lifetime, d.Drag, d.RotSpeed = span(d.Lifetime, 1 / pace), d.Drag * pace, span(d.RotSpeed, pace)
				if once > 0 then -- as que nascem uma vez só precisam durar a parte inteira
					d.Lifetime = if group.Name == "Orbe" then NumberRange.new((ph.to - ph.from) * time * 0.92) else span(d.Lifetime, math.max(1, time / 4))
				else
					local many = group.Name == "Coluna" and d.Rate >= 40
					d.Rate *= quality * pace * (if many then FEWER else 1)
					if many and d.Transparency.Keypoints[1].Value > 0.5 then
						d.Transparency = thicker(d.Transparency, THICKER)
					end
				end
				if d.Lifetime.Max > time * (1 - ph.from) + 0.6 then
					d.Lifetime = NumberRange.new(time * (1 - ph.from)) -- a rachadura do arquivo dura 7 segundos: aqui acaba junto com a explosão
				end
				table.insert(spouts, { e = d, ph = ph, once = once, done = false })
			elseif d:IsA("Beam") then
				d.CurveSize0, d.CurveSize1, d.ZOffset = d.CurveSize0 * k, d.CurveSize1 * k, d.ZOffset * k
				if d.TextureMode ~= Enum.TextureMode.Stretch then
					d.TextureLength *= k
				end
				table.insert(strips, { b = d, w0 = d.Width0 * k, w1 = d.Width1 * k, ph = ph })
				d.Width0, d.Width1 = 0, 0
			end
		end
	end
	-- o pé da coluna: o feixe é uma folha virada para a câmera e acabava num corte reto no chão; um disco de luz da mesma largura arredonda a base
	local foot = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, FOOT, V(1, 1, 1), CF(ground), time + 1)
	foot.Name, foot.Transparency = "PeDaColuna", 1
	model.Parent = kit.folder()
	task.delay(time + 1.6, model.Destroy, model) -- aconteça o que acontecer, não fica nada para trás
	local born = os.clock()
	Formas.animate(time, function()
		local now = (os.clock() - born) / time
		for _, q in ipairs(meshes) do
			local t = ramp(now, q.ph.from + (q.m.late or 0), q.ph.to)
			local out = ramp(t, q.m.fade, q.gone)
			if t <= 0 or out >= 1 then
				q.p.Transparency = 1
				continue
			end
			local scale = q.m.a:Lerp(q.m.b, K.out(ramp(t, 0, q.m.open)))
			local turned = q.at.Rotation:Inverse() * scale -- as malhas deitadas no arquivo também crescem certo: a escala é do mundo, não da peça
			local s = V(q.size.X * math.abs(turned.X), q.size.Y * math.abs(turned.Y), q.size.Z * math.abs(turned.Z))
			q.p.Size = V(math.clamp(s.X, 0.1, MOST), math.clamp(s.Y, 0.1, MOST), math.clamp(s.Z, 0.1, MOST))
			q.p.CFrame = CF(q.at.Position) * ANG(0, now * time * q.m.spin * math.pi, 0) * q.at.Rotation
			q.p.Transparency = q.alpha + (1 - q.alpha) * out
		end
		for _, q in ipairs(spouts) do
			if q.once > 0 then
				if not q.done and now >= q.ph.from then
					q.done = true
					q.e:Emit(q.once)
				end
			else
				local on = now >= q.ph.from and now < q.ph.burn
				if q.e.Enabled ~= on then
					q.e.Enabled = on
				end
			end
		end
		local rise = K.out(ramp(now, PHASE.Coluna.from, PHASE.Coluna.from + 0.05))
		for _, q in ipairs(tops) do
			q.a.Position = q.at * math.max(0.02, rise)
		end
		local function open(ph: Phase): number -- a largura dos feixes: abre com um tranco, treme e no fim afina
			return K.out(ramp(now, ph.from, ph.from + 0.045)) * (1 - ramp(now, ph.burn, ph.to) ^ 1.5) * (1 + 0.03 * math.sin(now * time * 41))
		end
		local base = open(PHASE.Coluna)
		foot.Transparency = if base > 0.01 then 0.3 else 1
		foot.Size, foot.CFrame = V(math.max(0.2, k * 1.2), math.clamp(BEAM * k * base, 0.1, MOST), math.clamp(BEAM * k * base, 0.1, MOST)), CF(ground + Vector3.yAxis * k * 0.6) * ANG(0, 0, math.pi / 2)
		for _, q in ipairs(strips) do
			local wide = open(q.ph)
			q.b.Enabled = wide > 0.01
			q.b.Width0, q.b.Width1 = q.w0 * wide, q.w1 * wide
		end
	end)
	for _, q in ipairs(spouts) do
		q.e.Enabled = false
	end
	for _, q in ipairs(meshes) do
		q.p.Transparency = 1
	end
	for _, q in ipairs(strips) do
		q.b.Enabled = false
	end
	foot:Destroy()
	task.wait(0.6) -- tempo das últimas partículas
	model:Destroy()
	return true
end

return VfxExplosaoRosa
