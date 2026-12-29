--!strict
-- GuardiaoDono (ModuleScript) — ReplicatedStorage > Modules > GuardiaoDono
-- Mostra os guardiões do Despertar (SeaMeshes/GuardiaoKakashi, GuardiaoShisui e GuardiaoItuchi), feitos a partir dos arquivos .blend do dono do jogo. A forma, a cor e a pose de
-- descanso são as do arquivo; aqui as partes giram nas juntas: cabeça, braços com as armas, asas e as portas do peito (que abrem e mostram as agulhas).
-- Só desenho, no CLIENTE. Quem decide quando e onde é o GuardiaoCliente.

local RunService = game:GetService("RunService")
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local GuardiaoCorpo = require(script.Parent:WaitForChild("GuardiaoCorpo"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit = Vfx.kit
local V, CF = Vector3.new, CFrame.new
local ZERO = Vector3.zero
local LEAVE = 0.6 -- segundos que ele leva para sair

local GuardiaoDono = {}
export type Handle = { gesture: (name: string, hit: number) -> (), jolt: (power: number) -> (), core: () -> Vector3 }
local GIANT = "GuardiaoKakashi" -- o que anda com pernas de verdade
type Pose = { [string]: Vector3 } -- giro de cada parte em graus; Corpo = o corpo inteiro, com a base no chão
type Move = { wind: Pose, hit: Pose, back: number }

-- os gestos: preparar, bater e voltar. D = braço direito, E = esquerdo, Dois = os dois juntos, Portas = o peito abre (só o Esmeralda)
local MOVES: { [string]: { [string]: Move } } = {
	GuardiaoKakashi = {}, -- os gestos dele estão no GuardiaoCorpo, que tem todas as juntas
	GuardiaoShisui = {
		D = { wind = { BracoD = V(34, 8, 0), Corpo = V(5, -12, 0) }, hit = { BracoD = V(-62, 22, 0), Corpo = V(-15, 16, 0) }, back = 0.42 },
		E = { wind = { BracoE = V(52, 0, -10), Corpo = V(5, 12, 0) }, hit = { BracoE = V(-24, -34, 0), Corpo = V(-15, -18, 0) }, back = 0.42 },
		Dois = { wind = { BracoD = V(42, 0, 0), BracoE = V(60, 0, 0), Corpo = V(9, 0, 0) }, hit = { BracoD = V(-68, 14, 0), BracoE = V(-26, -20, 0), Corpo = V(-20, 0, 0) }, back = 0.65 },
		Portas = { wind = { PortaD = V(0, -57, 0), PortaE = V(0, 57, 0), Corpo = V(5, 0, 0) }, hit = { PortaD = V(0, -57, 0), PortaE = V(0, 57, 0), Corpo = V(-5, 0, 0) }, back = 0.9 },
	},
	GuardiaoItuchi = {
		D = { wind = { BracoD = V(40, 10, 0), Corpo = V(5, -12, 0) }, hit = { BracoD = V(-56, 20, 0), Corpo = V(-14, 16, 0) }, back = 0.42 },
		E = { wind = { BracoE = V(10, 26, 0), Corpo = V(3, 14, 0) }, hit = { BracoE = V(6, -34, 0), Corpo = V(-11, -22, 0) }, back = 0.42 },
		Dois = { wind = { BracoD = V(46, 0, 0), BracoE = V(24, 14, 0), Corpo = V(8, 0, 0) }, hit = { BracoD = V(-60, 12, 0), BracoE = V(-10, -26, 0), Corpo = V(-18, 0, 0) }, back = 0.65 },
	},
	Gamabunta = {
		D = { wind = { BracoD = V(66, 0, 8), Corpo = V(7, -9, 0), Cabeca = V(4, 0, 0) }, hit = { BracoD = V(-10, 16, 0), Corpo = V(-9, 12, 0), Cabeca = V(-4, 0, 0) }, back = 0.45 },
		E = { wind = { BracoE = V(66, 0, -8), Corpo = V(7, 9, 0), Cabeca = V(4, 0, 0) }, hit = { BracoE = V(-10, -16, 0), Corpo = V(-9, -12, 0), Cabeca = V(-4, 0, 0) }, back = 0.45 },
		Dois = { wind = { BracoD = V(74, 0, 10), BracoE = V(74, 0, -10), Corpo = V(13, 0, 0) }, hit = { BracoD = V(-8, 8, 0), BracoE = V(-8, -8, 0), Corpo = V(-12, 0, 0) }, back = 0.65 },
	},
}
GuardiaoDono.Moves = MOVES

local ready: { [string]: boolean } = {}
local loading: { [string]: boolean } = {}
-- monta o modelo uma vez; false = o aparelho não conseguiu
function GuardiaoDono.preload(species: string): boolean
	if not loading[species] then
		loading[species] = true
		local fine = false
		for _, piece in pairs(SeaMesh.pieces(species)) do
			if not piece.part:IsA("MeshPart") then
				return false
			end
			fine = true
		end
		ready[species] = fine
	end
	return ready[species] == true
end
function GuardiaoDono.ready(species: string): boolean
	return ready[species] == true
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function turn(d: Vector3): CFrame
	return CFrame.fromOrientation(math.rad(d.X), math.rad(d.Y), math.rad(d.Z))
end

-- `place` devolve o chão embaixo dele, virado para a frente (nil = pode sumir); `blow` = segundos até ele estar inteiro; `veil` = quanto ele fica translúcido (0 a 1)
function GuardiaoDono.show(rule: GameConfig.Guardian, place: () -> CFrame?, blow: number, life: number, veil: (() -> number)?): Handle
	local species, scale, low = rule.Species, rule.Scale, Graphics.Current.Effects < 0.6
	local moves, toad = MOVES[species], rule.Toad == true
	local at = place() or CFrame.identity
	local model = Instance.new("Model")
	model.Name = species
	local body = if species == GIANT then GuardiaoCorpo.new(at, scale, blow) else nil
	local side = 0
	type Limb = { part: BasePart, joint: Vector3, off: Vector3, size: Vector3, name: string, solid: number }
	local limbs: { Limb } = {}
	for key, piece in pairs(SeaMesh.pieces(species)) do
		local name = string.match(key, "^(%a+)") :: string
		if not (low and name == "Faisca") then
			local part = SeaMesh.clone(piece, scale, model)
			part.Name, part.CastShadow, part.Transparency = key, toad, 1
			table.insert(limbs, { part = part, joint = piece.joint * scale, off = (piece.center - (if body then Vector3.zero else piece.joint)) * scale, size = piece.size * scale, name = if name == "Glow" then "Cabeca" else name, solid = if name == "Glow" or toad then 0 else 0.05 })
		end
	end
	model.Parent = kit.folder()
	local tall = rule.Height
	local host = kit.anchor(at * CF(0, tall * 0.45, 0), life + 1.6)
	local lamp = if toad then nil else kit.light(host, rule.Color, 60, life, true)
	if lamp then
		lamp.Brightness = 1.6
	end
	local flames = {}
	for _, x in ipairs(if toad then {} else { -0.28, 0, 0.28 }) do -- a energia sobe por trás dele
		table.insert(flames, kit.emitter(kit.at(host, V(x * tall, -tall * 0.2, tall * 0.12)), kit.TEX.energy, rule.Color, { Rate = if low then 4 else 11, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(6, 15),
			SpreadAngle = Vector2.new(24, 24), ZOffset = -5, LightEmission = 0.8, LightInfluence = 0, Size = kit.seq(0, tall * 0.07, 0.4, tall * 0.13, 1, 0), Transparency = kit.seq(0, 0.75, 0.4, 0.66, 1, 1) }))
	end
	local rim = Instance.new("Highlight")
	rim.Enabled = not toad
	rim.FillTransparency, rim.OutlineTransparency, rim.OutlineColor = 1, 1, rule.Pale
	rim.DepthMode, rim.Adornee, rim.Parent = Enum.HighlightDepthMode.Occluded, model, host

	local born = os.clock()
	local gone: number? = nil
	local move: Move? = nil
	local struck, hitAt, shaken, veiled, lean, grown = -10, 0.4, 0, 0, 0, -1
	local last, core = at.Position, at.Position + V(0, tall * 0.8, 0)
	local pose: Pose = {}
	local stride, airborne = 0, false
	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		local spot = if gone then nil else place()
		if spot then
			at = spot
		elseif not gone then
			gone = now
			for _, f in ipairs(flames) do
				f.Enabled = false
			end
		end
		local out = if gone then ease((now - gone) / LEAVE) else 0
		if out >= 1 or now - born > life + 1.8 or not model.Parent then
			link:Disconnect()
			model:Destroy()
			return
		end
		local rise = ease((now - born) / (blow * 0.85)) -- cresce do chão
		local speed = ((at.Position - last) * V(1, 0, 1)).Magnitude / math.max(dt, 1 / 240)
		last = at.Position
		lean += (math.clamp(speed / 60, 0, 1) - lean) * math.min(1, dt * 5) -- ao andar ele só se inclina: os braços não balançam
		shaken = math.max(0, shaken - dt * 3)
		veiled += ((if veil then veil() else 0) - veiled) * math.min(1, dt * 8)

		-- o descanso: respira, olha em volta devagar e bate as asas
		local breath, beat = math.sin(now * 1.5), math.sin(now * (2.2 + lean * 1.6))
		pose.Corpo = V(breath * 0.8 - lean * 9, math.sin(now * 0.7) * 1.2, 0)
		pose.Cabeca = V(-breath * 1.2 + lean * 5, math.sin(now * 0.55) * 5, 0)
		pose.BracoD, pose.BracoE = V(breath * 1.6, 0, 0), V(-breath * 1.6, 0, 0)
		pose.AsaD, pose.AsaE = V(0, beat * 4, beat * 9), V(0, -beat * 4, -beat * 9)
		pose.PortaD, pose.PortaE = ZERO, ZERO
		local leap = 0
		if toad then -- o sapo anda aos pulos: as pernas esticam no ar e dobram na queda
			stride = if lean > 0.06 or leap > 0 then stride + dt * 1.9 else math.min(stride + dt * 1.9, math.ceil(stride))
			leap = math.sin(stride % 1 * math.pi)
			pose.PernaD, pose.PernaE = V(-34 * leap, 0, 0), V(-34 * leap, 0, 0)
			pose.BracoD, pose.BracoE = pose.BracoD + V(26 * leap, 0, 0), pose.BracoE + V(26 * leap, 0, 0)
			pose.Corpo = V(breath * 0.8 + 9 * math.cos(stride % 1 * math.pi) * math.min(1, leap * 3), 0, 0)
			if airborne and leap < 0.12 and not gone then
				local ground = at.Position
				kit.dust(ground, tall * 0.4, kit.soil(ground).color)
				shaken = math.max(shaken, 0.2)
			end
			airborne = leap >= 0.12
		end
		local push = 0
		if move then
			local t = now - struck
			if t > hitAt + move.back then
				move = nil
			else
				local wind = ease(t / (hitAt * 0.55))
				local hit = if t < hitAt * 0.6 then 0 else math.clamp((t - hitAt * 0.6) / (hitAt * 0.4), 0, 1) ^ 2
				local keep = 1 - ease((t - hitAt - move.back * 0.25) / (move.back * 0.75))
				for name, to in pairs(move.hit) do
					local from = move.wind[name] or ZERO
					pose[name] = (pose[name] or ZERO) + (from * wind):Lerp(to, hit) * keep
				end
				push = (hit - 0.2 * wind * (1 - hit)) * keep
			end
		end
		local open = math.clamp(math.abs(pose.PortaD.Y) / 57, 0, 1)
		local size = if toad then 1 else 0.2 + 0.8 * rise
		local fall = if toad then math.max(0, 1 - ((now - born) / blow) ^ 2) * 130 + leap * tall * 0.3 else 0 -- ele chega caindo do céu
		local float = if rule.Hover > 0 then rule.Hover + math.sin(now * 1.3) * 1.2 else 0
		local base = at * CF(math.sin(now * 46) * 0.4 * shaken, float * rise + fall, -tall * 0.14 * push) * turn(pose.Corpo)
		local grow = size ~= grown
		if body then -- cresce sem mudar a pose; cada parte vai com o osso dela
			base = body.step(at, dt, now) * CF(math.sin(now * 46) * 0.8 * shaken, 0, 0)
			for _, trod in ipairs(body.landed) do
				if not gone and kit.visible(trod) then
					local eye = workspace.CurrentCamera
					kit.dust(trod, tall * 0.13, kit.soil(trod).color)
					kit.groundRing(trod + V(0, 0.4, 0), rule.Pale, tall * 0.16, 0.4, 0.7)
					Audio.play("Slam", 0.35, 0.5, trod)
					local far = if eye then (eye.CFrame.Position - trod).Magnitude else 999
					if far < tall * 2.4 then
						CameraCine.shake(0.35 * (1 - far / (tall * 2.4)), 0.2)
					end
				end
			end
		end
		grown = size
		for _, l in ipairs(limbs) do
			if grow then
				l.part.Size = l.size * size
			end
			local off, spin = l.off, if l.name == "Corpo" then nil else pose[l.name]
			if l.name == "Faisca" then
				off += V(0, math.sin(now * 1.6) * 0.6, 0)
			end
			local bone = if body then body.bones[l.name] else nil
			l.part.CFrame = if bone then base * (CF(bone.Position * scale * size) * bone.Rotation) * CF(off * size) elseif spin then base * CF(l.joint * size) * turn(spin) * CF(off * size) else base * CF((l.joint + off) * size)
			local shown = if l.name == "Agulhas" then ease((open - 0.25) / 0.75) else 1 -- as agulhas só existem com o peito aberto, como no arquivo
			l.part.Transparency = 1 - (1 - math.max(l.solid, veiled)) * (if toad then math.min(1, rise * 4) else rise) * (1 - out) * shown
		end
		rim.OutlineTransparency = 1 - 0.55 * rise * (1 - out) * (1 - veiled)
		host.CFrame = base * CF(0, tall * 0.45, 0)
		core = if rule.Ride then base * ((if body then body.bones.Cabeca * rule.Ride else rule.Ride) * scale * size) else (base * CF(0, tall * 0.7, 0)).Position
	end)
	return { gesture = function(name: string, hit: number)
		if body then -- os cliques se revezam entre soco e martelo
			if name == "D" then
				side += 1
			end
			body.gesture(if side % 2 == 0 and (name == "D" or name == "E") then name .. "2" else name, hit)
			return
		end
		local found = moves[name] or moves.Dois
		move, struck, hitAt = found, os.clock(), math.max(0.12, hit)
	end, jolt = function(power: number)
		shaken = math.min(1.4, shaken + power)
	end, core = function(): Vector3
		return core
	end }
end

return GuardiaoDono
