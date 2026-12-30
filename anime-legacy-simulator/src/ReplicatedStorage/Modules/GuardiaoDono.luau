--!strict
-- GuardiaoDono (ModuleScript) — ReplicatedStorage > Modules > GuardiaoDono
-- Mostra os guardiões do Despertar (SeaMeshes/GuardiaoKakashi, GuardiaoShisui e GuardiaoItuchi), feitos a partir dos arquivos .blend do dono do jogo. A forma, a cor e a pose de
-- descanso são as do arquivo; aqui as partes giram nas juntas. Kakashi: GuardiaoCorpo. Shisui e Ituchi: GuardiaoGestos + GuardiaoAnima (molas). O sapo: GuardiaoSapo. A Kurama: GuardiaoRaposa.
-- Só desenho, no CLIENTE. Quem decide quando e onde é o GuardiaoCliente.

local RunService = game:GetService("RunService")
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local GuardiaoCorpo = require(script.Parent:WaitForChild("GuardiaoCorpo"))
local Anima = require(script.Parent:WaitForChild("GuardiaoAnima"))
local Gestos = require(script.Parent:WaitForChild("GuardiaoGestos"))
local GuardiaoSapo = require(script.Parent:WaitForChild("GuardiaoSapo"))
local GuardiaoRaposa = require(script.Parent:WaitForChild("GuardiaoRaposa"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local GuardiaoForma = require(script.Parent:WaitForChild("GuardiaoForma"))
local kit = Vfx.kit
local V, CF = Vector3.new, CFrame.new
local ZERO = Vector3.zero
local LEAVE = 0.6 -- segundos que ele leva para sair

local GuardiaoDono = {}
export type Handle = { gesture: (name: string, hit: number) -> (), jolt: (power: number) -> (), core: () -> Vector3, mouth: (() -> Vector3)? } -- mouth = de onde sai a Bijudama
local GIANT = "GuardiaoKakashi" -- o que anda com pernas de verdade
type Pose = { [string]: Vector3 } -- giro de cada parte em graus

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

-- `place` devolve o chão embaixo dele, virado para a frente (nil = pode sumir); `blow` = segundos até ele estar inteiro; `veil` = quanto ele some (0 a 1)
function GuardiaoDono.show(rule: GameConfig.Guardian, place: () -> CFrame?, blow: number, life: number, veil: (() -> number)?): Handle
	local species, scale, low = rule.Species, rule.Scale, Graphics.Current.Effects < 0.6
	local toad = rule.Toad == true
	local at = place() or CFrame.identity
	local model = Instance.new("Model")
	model.Name = species
	local hop = if toad then GuardiaoSapo.new(at, scale, blow) else nil
	local fox = if species == "Kurama" then GuardiaoRaposa.new(at, scale, blow, rule.Back) else nil
	local own = hop or fox -- estes já revezam os golpes sozinhos
	local body: any = if species == GIANT then GuardiaoCorpo.new(at, scale, blow) else own
	local rig: Anima.Rig? = (Gestos :: any)[species]
	local anima = if rig then Anima.new(rig, at, rule.Back) else nil
	if anima then
		Anima.enter(anima, os.clock(), blow)
	end
	local links, world, joints = Gestos.Parent[species], {} :: { [string]: CFrame }, { Corpo = Vector3.zero } :: { [string]: Vector3 }
	local side = 0
	type Limb = { part: BasePart, joint: Vector3, off: Vector3, size: Vector3, name: string, tail: string?, loose: boolean }
	local limbs: { Limb } = {}
	local parts, spots = {}, {} -- todas as peças andam numa chamada só: bem mais leve que uma por uma
	local hidden: { [string]: boolean }, nearest = {}, {} :: { [string]: number }
	for key, piece in pairs(SeaMesh.pieces(species)) do
		local name = string.match(key, "^(%a+)") :: string
		if not (low and name == "Faisca") then
			local part = SeaMesh.clone(piece, scale, model)
			part.Name, part.CastShadow, part.Transparency = key, toad, 1
			table.insert(limbs, { part = part, joint = piece.joint * scale, off = (piece.center - (if body then Vector3.zero else piece.joint)) * scale, size = piece.size * scale, name = if name == "Glow" then "Cabeca" else name, tail = if species == "Kurama" then string.match(name, "Cauda%u") else nil, loose = string.match(name, "Cauda%u[a-b]") == nil })
			parts[#limbs] = part
		end
	end
	for _, l in ipairs(limbs) do
		joints[l.name] = l.joint
	end
	model.Parent = kit.folder()
	local tall = rule.Height
	local host = kit.anchor(at * CF(0, tall * 0.45, 0), life + 1.6)
	local lamp = if toad then nil else kit.light(host, rule.Color, 60, life, true)
	if lamp then
		lamp.Brightness = 0.7
	end
	local flames = {}
	for _, x in ipairs(if toad then {} else { -0.28, 0, 0.28 }) do -- a energia sobe por trás dele
		table.insert(flames, kit.emitter(kit.at(host, V(x * tall, -tall * 0.2, tall * 0.12)), kit.TEX.energy, rule.Color, { Rate = if low then 3 else 8, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(6, 15),
			SpreadAngle = Vector2.new(24, 24), ZOffset = -5, LightEmission = 0.35, LightInfluence = 0, Size = kit.seq(0, tall * 0.07, 0.4, tall * 0.13, 1, 0), Transparency = kit.seq(0, 0.75, 0.4, 0.66, 1, 1) }))
	end
	local rim = Instance.new("Highlight")
	rim.Enabled = not toad
	rim.FillTransparency, rim.OutlineTransparency, rim.OutlineColor = 1, 1, rule.Pale
	rim.DepthMode, rim.Adornee, rim.Parent = Enum.HighlightDepthMode.Occluded, model, host

	local forge: GuardiaoForma.Forge? = nil -- o sapo e a raposa têm a chegada deles
	if not own then
		local places: { Vector3 }, names: { string } = {}, {}
		for i, l in ipairs(limbs) do
			places[i], names[i] = l.off + (if body then ZERO else l.joint), if string.sub(l.part.Name, 1, 4) == "Glow" then "Glow" else l.name
		end
		forge = GuardiaoForma.begin({ host = host, rim = rim, parts = parts, centers = places, names = names, color = rule.Color, pale = rule.Pale, tall = tall, blow = blow, low = low, lamp = lamp })
	end
	local born = os.clock()
	local gone: number? = nil
	local shaken, veiled, lean, grown = 0, 0, 0, -1
	local last, core = at.Position, at.Position + V(0, tall * 0.8, 0)
	local muzzle = core
	local pose: Pose = {}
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
		veiled += ((if veil then veil() else 0) - veiled) * math.min(1, dt * 16)
		veiled = if veiled < 0.02 then 0 elseif veiled > 0.98 then 1 else veiled

		-- o descanso: respira, olha em volta devagar e bate as asas
		local breath, beat = math.sin(now * 1.5), math.sin(now * (2.2 + lean * 1.6))
		pose.Corpo = V(breath * 0.8 - lean * 9, math.sin(now * 0.7) * 1.2, 0)
		pose.Cabeca = V(-breath * 1.2 + lean * 5, math.sin(now * 0.55) * 5, 0)
		pose.BracoD, pose.BracoE = V(breath * 1.6, 0, 0), V(-breath * 1.6, 0, 0)
		pose.AsaD, pose.AsaE = V(0, beat * 4, beat * 9), V(0, -beat * 4, -beat * 9)
		pose.PortaD, pose.PortaE = ZERO, ZERO
		local open = math.clamp(math.abs(if anima and anima.slot.PortaD then anima.x[anima.slot.PortaD + 2] else 0) / 57, 0, 1)
		local size = if toad then 1 elseif forge then 0.7 + 0.3 * rise else 0.2 + 0.8 * rise
		local float = if rule.Hover > 0 then rule.Hover + math.sin(now * 1.3) * 1.2 else 0
		local base = at * CF(math.sin(now * 46) * 0.4 * shaken, float * rise, 0) * turn(pose.Corpo)
		local grow = size ~= grown
		if body then -- cresce sem mudar a pose; cada parte vai com o osso dela
			base = body.step(at, dt, now) * CF(math.sin(now * 46) * 0.8 * shaken, 0, 0)
			for _, trod in ipairs(body.landed) do
				if not gone and kit.visible(trod) then
					local eye = workspace.CurrentCamera
					kit.dust(trod, tall * (if toad then 0.5 else 0.13), kit.soil(trod).color)
					kit.groundRing(trod + V(0, 0.4, 0), rule.Pale, tall * 0.16, 0.4, 0.7)
					Audio.play("Slam", 0.35, 0.5, trod)
					local far = if eye then (eye.CFrame.Position - trod).Magnitude else 999
					if far < tall * 2.4 then
						CameraCine.shake(0.35 * (1 - far / (tall * 2.4)), 0.2)
					end
				end
			end
		end
		if anima then -- as molas: cada parte vai atrás da que a segura
			Anima.step(anima, dt, at, rule.Back, now, out, scale)
			base = anima.base * CF(math.sin(now * 46) * 0.3 * shaken, float * rise, 0) * Anima.pose(anima, "Corpo", scale * size)
			world.Corpo = base
			for _, link in ipairs(links) do
				local name, up = link[1], link[2]
				local joint = joints[name]
				if joint then
					local hold = world[up] * CF((joint - joints[up]) * size)
					world[name] = if anima.slot[name] then hold * Anima.pose(anima, name, scale * size) else hold
				end
			end
		end
		grown = size
		local eye = workspace.CurrentCamera
		if fox and veil and eye then -- a cauda que passa entre a câmera do dono e ele some só na tela dele
			local from = eye.CFrame.Position
			local way = core - from
			table.clear(nearest)
			for i, l in ipairs(limbs) do
				if l.tail and l.loose and spots[i] then -- a raiz, na garupa, não conta
					local k = math.clamp((spots[i].Position - from):Dot(way) / math.max(1, way:Dot(way)), 0, 0.92)
					nearest[l.tail] = math.min(nearest[l.tail] or math.huge, (spots[i].Position - from - way * k).Magnitude)
				end
			end
			for tail, far in pairs(nearest) do
				hidden[tail] = far < scale * (if hidden[tail] then 8 else 6)
			end
		end
		for i, l in ipairs(limbs) do
			if grow then
				l.part.Size = l.size * size
			end
			local off, spin = l.off, if l.name == "Corpo" then nil else pose[l.name]
			if l.name == "Faisca" then
				off += V(0, math.sin(now * 1.6) * 0.6, 0)
			end
			local bone = if body then body.bones[l.name] else nil
			spots[i] = if anima then (world[l.name] or base) * CF(off * size) elseif bone then base * (CF(bone.Position * scale * size) * bone.Rotation) * CF(off * size) elseif spin then base * CF(l.joint * size) * turn(spin) * CF(off * size) else base * CF((l.joint + off) * size)
			local shown = if hop and (l.name == "Espada" or l.name == "Cabo") then (if hop.armed == (l.name == "Espada") then 1 else 0) elseif l.tail and hidden[l.tail] then 0 elseif l.name == "Agulhas" then (if open > 0.3 then 1 else 0) else 1 -- as agulhas só existem com o peito aberto, como no arquivo
			-- inteiro ou nada: meio transparente, o Roblox mistura as camadas da armadura e a pintura parece quebrada
			l.part.Transparency = 1 - (1 - veiled) * (if forge then forge.seen(i) else math.min(1, rise * 4)) * (1 - out) * shown
		end
		workspace:BulkMoveTo(parts, spots, Enum.BulkMoveMode.FireCFrameChanged)
		if forge then
			forge.step(at)
		end
		rim.OutlineTransparency = 1 - 0.35 * rise * (1 - out) * (1 - veiled)
		host.CFrame = base * CF(0, tall * 0.45, 0)
		core = if rule.Ride then base * ((if body then body.bones.Cabeca * rule.Ride else rule.Ride) * scale * size) else (base * CF(0, tall * 0.7, 0)).Position
		if fox then
			muzzle = base * (fox.bones.Cabeca * GuardiaoRaposa.Mouth * scale * size)
		end
	end)
	return { gesture = function(name: string, hit: number)
		if body then -- os cliques se revezam entre soco e martelo
			if name == "D" and not own then
				side += 1
			end
			body.gesture(if not own and side % 2 == 0 and (name == "D" or name == "E") then name .. "2" else name, hit)
			return
		end
		if anima then
			local clock, beat = os.clock(), math.max(0.12, hit)
			if name == "D" or name == "E" then -- cada braço alterna entre dois golpes
				Anima.strike(anima, if name == "D" then 1 else 2, clock, beat)
			elseif not Anima.play(anima, name, clock, beat) then
				Anima.play(anima, "Dois", clock, beat)
			end
			return
		end
	end, jolt = function(power: number)
		shaken = math.min(1.4, shaken + power)
		if anima then
			Anima.jolt(anima, power)
		elseif own then
			own.jolt(power)
		end
	end, core = function(): Vector3
		return core
	end, mouth = if fox then function(): Vector3
		return muzzle
	end else nil }
end

return GuardiaoDono
