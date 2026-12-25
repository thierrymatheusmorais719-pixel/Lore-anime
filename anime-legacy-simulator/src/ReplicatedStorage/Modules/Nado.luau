--!strict
-- Nado (ModuleScript) — ReplicatedStorage > Modules > Nado
-- As regras da natação: onde é água, para onde o corpo vai e quanto ar sobra. Só contas: quem mexe no personagem é o NadoClient e
-- quem desconta o ar e a vida é o NadoService (servidor).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("NadoConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))

local Nado = {}
Nado.Active = false -- o jogador deste aparelho está nadando agora (quem preenche é o NadoClient)
Nado.Look = Vector3.new(0, 0, -1) -- para onde ele nada, com altura (a esquiva embaixo d'água usa)

local FLAT = Vector3.new(1, 0, 1)

-- altura da superfície em cima deste ponto; nil = aqui não existe mar
function Nado.surface(p: Vector3): number?
	if math.abs(p.X) > SeaConfig.Half + 300 or math.abs(p.Z) > SeaConfig.Half + 300 or p.Y < SeaConfig.Bed - 12 then
		return nil
	end
	return SeaConfig.Water + (if SeaWaves.On then SeaWaves.height(p.X, p.Z, workspace:GetServerTimeNow()) else 0)
end

-- este corpo pode nadar? (sentado, montado, preso ou voando, não)
function Nado.free(root: BasePart, hum: Humanoid, player: Player?): boolean
	if hum.Health <= 0 or hum.SeatPart or hum.PlatformStand or root.Anchored then
		return false
	end
	if player then
		local fly = player:GetAttribute("FlyUntil")
		if player:GetAttribute("Mount") or (type(fly) == "number" and fly > workspace:GetServerTimeNow()) then
			return false
		end
	end
	return true
end

-- os OUTROS jogadores: quem está nadando, pela posição. `ground` = distância da cintura até o chão (nil = longe)
function Nado.swims(root: BasePart, hum: Humanoid, player: Player?, ground: number?): boolean
	local top = Nado.surface(root.Position)
	if not top or root.Position.Y > top - 0.2 or not Nado.free(root, hum, player) then
		return false
	end
	return not (ground and ground < 3.3 and root.Position.Y > top - Config.Water.Enter - 0.6)
end

export type State = { spinUntil: number, spinReady: number, spinWay: Vector3, moving: number, press: number, release: number, tapped: boolean }
export type Input = {
	now: number, dt: number,
	go: Vector3, -- Humanoid.MoveDirection
	camera: CFrame,
	velocity: Vector3,
	up: boolean, -- segurando o pulo
	depth: number, -- quanto a cintura está abaixo da superfície
	speed: number, -- velocidade máxima agora
	air: number,
}
export type Result = { velocity: Vector3, facing: CFrame, turn: number, leap: boolean, spun: boolean, spinning: boolean, strafe: number, afloat: boolean, moving: boolean }

function Nado.state(): State
	return { spinUntil = 0, spinReady = 0, spinWay = Vector3.new(0, 0, -1), moving = 0, press = -9, release = -9, tapped = false }
end

-- apertou o pulo: dois toques curtos seguidos pedem o giro (segurar para subir não conta como toque)
function Nado.press(s: State, now: number)
	local Spin = Config.Spin
	local held = s.release - s.press
	if held > 0 and held <= Spin.TapHold and now - s.release <= Spin.TapGap then
		s.tapped = true
	end
	s.press = now
end
function Nado.letGo(s: State, now: number)
	s.release = now
end

function Nado.speed(walk: number): number
	return math.min(Config.Move.Max, Config.Move.Speed * walk / 16)
end

local function unit(v: Vector3, other: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else other
end
local function face(way: Vector3): CFrame
	local limit = math.sin(Config.Move.MaxPitch)
	local flat = unit(way * FLAT, Vector3.new(0, 0, -1))
	local y = math.clamp(way.Y, -limit, limit)
	return CFrame.lookAt(Vector3.zero, flat * math.sqrt(1 - y * y) + Vector3.new(0, y, 0))
end

function Nado.step(s: State, i: Input): Result
	local Move, Water, Spin = Config.Move, Config.Water, Config.Spin
	local look = i.camera.LookVector
	local flatLook = unit(look * FLAT, Vector3.new(0, 0, -1))
	local flatRight = unit(i.camera.RightVector * FLAT, Vector3.new(1, 0, 0))
	local ahead, strafe = i.go:Dot(flatLook), i.go:Dot(flatRight)
	local pushing = i.go.Magnitude > 0.05
	local near = i.depth < Water.Near
	local diving = pushing and ahead > 0.3 and look.Y < Water.Dive
	local afloat = near and not diving
	-- para a frente segue a câmera (olhou para baixo, desce); boiando, fica na linha d'água
	local way = if not pushing then Vector3.zero elseif afloat then unit(i.go * FLAT, flatLook) else unit(look * ahead + i.camera.RightVector * strafe, flatLook)
	if pushing then
		s.moving = i.now + 0.12
	end
	local moving = i.now < s.moving
	local power = math.min(1, i.go.Magnitude)

	local goal = way * i.speed * power
	local rate = if pushing or i.up then Move.Accel else Move.Brake
	if not pushing and not i.up and i.depth > Water.Float then -- parado: sem ar, sobe; perto da superfície, boia de volta devagar
		if i.air < Config.Breath.Low then
			goal = Vector3.new(0, Config.Breath.Rise, 0)
		elseif i.depth < Water.Buoy and look.Y > Water.Dive then
			goal = Vector3.new(0, Water.BuoyRise, 0)
		end
	end
	local v = i.velocity:Lerp(goal + (if i.up then Vector3.new(0, Move.Ascend, 0) else Vector3.zero), 1 - math.exp(-rate * i.dt))
	local leap = i.up and i.depth < Water.Float + 0.25
	if leap then
		v = Vector3.new(i.velocity.X, Move.Leap, i.velocity.Z)
	elseif afloat and not i.up then
		local spring = math.clamp((i.depth - Water.Float) * 5, -7, Move.Ascend)
		v = Vector3.new(v.X, i.velocity.Y + (spring - i.velocity.Y) * (1 - math.exp(-9 * i.dt)), v.Z)
	end

	-- GIRO: só nadando; soltou o direcional, o giro para junto
	local spun = false
	if s.tapped then
		s.tapped = false
		if moving and i.now >= s.spinReady and not leap then
			s.spinUntil, s.spinReady = i.now + Spin.Time, i.now + Spin.Rest
			s.spinWay = unit(way, flatLook)
			spun = true
		end
	end
	if not moving then
		s.spinUntil = 0
	end
	local spinning = i.now < s.spinUntil
	-- parado, o corpo acompanha a câmera; subindo ou boiando, fica em pé
	local facing = face(if spinning then s.spinWay elseif i.up and not pushing then flatLook elseif pushing then way elseif afloat then flatLook else look)
	if spinning then
		local t = math.clamp(1 - (s.spinUntil - i.now) / Spin.Time, 0, 1)
		facing *= CFrame.Angles(0, 0, t * t * (3 - 2 * t) * math.pi * 2)
	end
	return {
		velocity = v, facing = facing, turn = if spinning then Move.SpinTurn else Move.Turn, leap = leap, spun = spun, spinning = spinning,
		strafe = math.clamp(strafe, -1, 1), afloat = afloat, moving = moving,
	}
end

-- FÔLEGO: devolve o ar que sobra e a parte da vida máxima que se perde neste passo
function Nado.breathe(air: number, under: boolean, dt: number): (number, number)
	local Breath = Config.Breath
	local left = math.clamp(air + dt * (if under then -1 / Breath.Drain else 1 / Breath.Recover), 0, 1)
	return left, if under and left <= 0 then Breath.Damage * dt else 0
end

-- azul com ar de sobra, amarelo na metade, vermelho no fim
function Nado.color(air: number): Color3
	local Breath = Config.Breath
	if air >= 0.5 then
		return Breath.Warning:Lerp(Breath.Calm, math.clamp((air - 0.5) * 2, 0, 1))
	end
	return Breath.Critical:Lerp(Breath.Warning, math.clamp(air * 2, 0, 1))
end

return Nado
