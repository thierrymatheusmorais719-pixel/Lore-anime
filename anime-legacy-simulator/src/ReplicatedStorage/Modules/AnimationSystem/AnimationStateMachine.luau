--!strict
-- AnimationStateMachine (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > AnimationStateMachine
-- Decide em que estado o corpo está (parado, correndo, caindo, pousando...). Só a decisão: não toca no personagem.

local Config = require(script.Parent:WaitForChild("AnimationConfig"))
local Clips = require(script.Parent:WaitForChild("ProceduralPoseLibrary")).Clips
local Machine = {}

export type Senses = { speed: number, forward: number, side: number, rise: number, ground: boolean, combat: boolean, ride: boolean, sit: boolean, climb: boolean, swim: boolean, busy: boolean }
export type Memory = { state: string, t: number, air: number, fall: number, move: number, top: number, still: number, nextGesture: number, seed: number }

local IDLE = { Idle = true, CombatIdle = true, IdleAjusta = true, IdlePeso = true }
local AIR = { Jump = true, Rise = true, Apex = true, Fall = true, FallFast = true }
local MOVE = { Walk = true, Run = true, StrafeLeft = true, StrafeRight = true, Backpedal = true }
Machine.Idle, Machine.Air, Machine.Move = IDLE, AIR, MOVE

-- qual animação toca em cada estado (andar e correr para qualquer lado são uma mistura só: "Move")
function Machine.node(state: string): string
	return if MOVE[state] then "Move" else state
end

function Machine.new(seed: number): Memory
	return { state = "Idle", t = 0, air = 0, fall = 0, move = 0, top = 0, still = 0, nextGesture = Config.Variacao[1], seed = seed }
end

local function heading(m: Memory, s: Senses): string
	local angle = math.deg(math.abs(math.atan2(s.side, s.forward)))
	local front = if m.state == "Walk" or m.state == "Run" then 63 else 55 -- folga para não ficar trocando
	local back = if m.state == "Backpedal" then 117 else 125
	if angle > back then
		return "Backpedal"
	elseif angle > front then
		return if s.side > 0 then "StrafeRight" else "StrafeLeft"
	end
	return if s.speed > Config.EstadoCorrida - (if m.state == "Run" then 2 else 0) then "Run" else "Walk"
end

local function choose(m: Memory, s: Senses, dt: number): string
	local now = m.state
	if s.ride or s.sit or s.climb or s.swim then
		local plunge = s.swim and ((AIR[now] and m.fall < Config.Mergulho) or (now == "Dive" and m.t < Clips.Dive.Time)) -- caiu na água
		m.air, m.fall, m.move, m.top = 0, 0, 0, 0
		return if s.ride then "Ride" elseif s.sit then "Sit" elseif s.climb then "Climb" elseif plunge then "Dive" elseif s.speed > 3 then "Swim" else "SwimIdle"
	end
	if not s.ground then
		m.air += dt
		m.fall = math.min(m.fall, s.rise)
		if not AIR[now] then
			if s.rise > 14 then
				return "Jump"
			elseif m.air < Config.FolgaChao then
				return now
			end
		elseif now == "Jump" and m.t < Clips.Jump.Time and s.rise > (if Clips.JumpB then Config.CaindoRapido else 0) then -- o pulo do pacote vai do impulso até a descida
			return now
		end
		local ease = 3
		if s.rise > Config.Subindo - (if now == "Rise" then ease else 0) then
			return "Rise"
		elseif s.rise > Config.Caindo - (if now == "Apex" then ease else 0) then
			return "Apex"
		elseif s.rise > Config.CaindoRapido + (if now == "FallFast" then ease else 0) then
			return "Fall"
		end
		return "FallFast"
	end
	local fell, air = -m.fall, m.air
	m.air, m.fall = 0, 0
	local moving = s.speed > Config.Parado
	if AIR[now] and air > 0.1 then
		if fell > Config.PousoForte then
			return "LandHard"
		elseif fell > Config.PousoLeve then
			return "LandSoft"
		end
	end
	if moving then
		m.still = 0
		m.move += dt
		m.top = math.max(s.speed, m.top - dt * 40)
	else
		m.still += dt
	end
	if now == "LandHard" or now == "LandSoft" then
		local free = if now == "LandHard" then Config.PousoForteCancela else Config.PousoCancela
		if m.t < Clips[now].Time and not (moving and m.t > free) then
			return now
		end
	end
	if moving then
		if now == "RunStart" and m.t < Clips.RunStart.Time and s.forward > 0.5 then
			return now
		elseif (IDLE[now] or now == "RunStop" or now == "WalkStop") and s.speed > 6 and s.forward > 0.7 then
			return "RunStart"
		end
		return heading(m, s)
	end
	local ran = m.move > 0.3 and m.top > 12
	if (MOVE[now] or now == "RunStart") and ran and now ~= "Backpedal" then
		m.move = 0
		return if Clips.WalkStop and m.top < Config.EstadoCorrida then "WalkStop" else "RunStop"
	elseif (now == "RunStop" or now == "WalkStop") and m.t < Clips[now].Time then
		return now
	end
	m.move, m.top = 0, 0
	if s.combat then
		return "CombatIdle"
	elseif (now == "IdleAjusta" or now == "IdlePeso") and m.t < Clips[now].Time then
		return now
	elseif now == "Idle" and not s.busy and m.t > m.nextGesture then -- de vez em quando, um gesto
		m.seed = (m.seed * 73 + 19) % 1009
		m.nextGesture = Config.Variacao[1] + (Config.Variacao[2] - Config.Variacao[1]) * (m.seed / 1009)
		return if m.seed % 2 == 0 then "IdleAjusta" else "IdlePeso"
	end
	return "Idle"
end

function Machine.step(m: Memory, s: Senses, dt: number): (string, boolean)
	m.t += dt
	local nextState = choose(m, s, dt)
	local changed = nextState ~= m.state
	if changed then
		local same = MOVE[nextState] and MOVE[m.state]
		m.state = nextState
		if not same then
			m.t = 0
		end
	end
	return nextState, changed
end

return Machine
