--!strict
-- Aereo (ModuleScript) — ServerScriptService > Combat > Aereo
-- Combate no ar: o quinto golpe da sequência lança o inimigo; quem lançou pula atrás e bate até GameConfig.Aereo.MaxHits vezes; o
-- clique seguinte crava o alvo no chão. Altura, tempo no ar e descanso têm limite, então não existe sequência infinita.
-- Tudo é decidido aqui. O cliente só desenha e segura o próprio personagem no ar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Reacoes = require(script.Parent:WaitForChild("Reacoes"))
local Rules = GameConfig.Aereo

local Aereo = {}
export type Flight = { owner: Player, hits: number, started: number, floatUntil: number, nextHit: number, slam: number?, knock: Vector3?, floor: number }
type State = { model: Model, root: BasePart, alive: boolean, heldUntil: number, moveId: number, aloft: Flight?, config: any }
local flying: { [State]: boolean } = {}

local roof = RaycastParams.new()
roof.FilterType = Enum.RaycastFilterType.Exclude

local function land(state: State, hard: boolean)
	state.aloft = nil
	flying[state] = nil
	Reacoes.rest(state.model, Rules.Rest)
	if state.alive then
		state.heldUntil = math.max(state.heldUntil, os.clock() + Rules.Down)
		state.model:SetAttribute("QuedaForte", hard)
		Reacoes.set(state.model, "Caido", Rules.Down)
	end
end

-- lança o inimigo para cima. Devolve falso se ele não pode ser lançado agora
function Aereo.launch(state: State, owner: Player): boolean
	if not state.alive or state.aloft or state.root.Anchored or not Reacoes.ready(state.model) then
		return false
	end
	local from = state.root.Position
	local lift = Rules.Lift
	roof.FilterDescendantsInstances = { state.model, owner.Character :: any }
	local hit = workspace:Raycast(from, Vector3.new(0, lift + 4, 0), roof)
	if hit then
		lift = math.min(lift, hit.Position.Y - from.Y - 4)
		if lift < 4 then
			return false -- teto baixo
		end
	end
	local now = os.clock()
	local flight: Flight = { owner = owner, hits = 0, started = now, floatUntil = now + Rules.Rise + Rules.Float, nextHit = now + 0.2, slam = nil, floor = from.Y }
	state.aloft = flight
	flying[state] = true
	state.moveId += 1 -- cancela empurrões antigos
	state.heldUntil = math.max(state.heldUntil, now + Rules.MaxTime + 1)
	Reacoes.set(state.model, "Lancado", Rules.MaxTime)
	task.spawn(function()
		local y, speed, hard, before = from.Y, 0, false, now
		while state.aloft == flight and state.model.Parent do
			local t = os.clock()
			local dt = math.clamp(t - before, 0, 0.1)
			before = t
			local top = from.Y + lift
			if flight.slam then
				hard = true
				y -= flight.slam * dt
			elseif not state.alive then
				y -= Rules.SlamSpeed * dt
			elseif t < flight.started + Rules.Rise then
				local k = (t - flight.started) / Rules.Rise
				y = from.Y + lift * (1 - (1 - k) ^ 2)
			elseif t < flight.floatUntil and t < flight.started + Rules.MaxTime then
				y = top + math.sin((t - flight.started) * 5) * 0.15
				speed = 0
			else
				speed += Rules.Gravity * dt
				y -= speed * dt
			end
			if state.root.Anchored and not state.alive then
				break -- já foi preso no chão pela animação de derrota
			end
			local at = state.root.Position
			state.model:PivotTo(state.model:GetPivot() + Vector3.new(0, math.max(y, from.Y) - at.Y, 0) + (flight.knock or Vector3.zero) * dt)
			state.root.AssemblyLinearVelocity = Vector3.zero
			if y <= from.Y and t > flight.started + 0.1 then
				break
			end
			task.wait()
		end
		if state.aloft == flight then
			land(state, hard)
			state.heldUntil = os.clock() + Rules.Down
		end
	end)
	return true
end

-- o inimigo que `player` lançou, se estiver perto o bastante
function Aereo.target(player: Player, root: BasePart): State?
	for state in pairs(flying) do
		local f = state.aloft
		if f and f.owner == player and state.alive and not f.slam and (state.root.Position - root.Position).Magnitude <= Rules.Reach then
			return state
		end
	end
	return nil
end

-- mais um golpe no ar: segura o alvo mais um pouco. "espera" = cedo demais; "fim" = acabou a conta, o próximo crava no chão
function Aereo.strike(state: State): "golpe" | "espera" | "fim"
	local f, now = state.aloft, os.clock()
	if not f or now < f.nextHit then
		return "espera"
	elseif f.hits >= Rules.MaxHits or now > f.started + Rules.MaxTime then
		return "fim"
	end
	f.hits += 1
	f.nextHit = now + Rules.HitEvery
	f.floatUntil = math.max(f.floatUntil, now + Rules.HitFloat)
	return "golpe"
end

-- crava no chão em `time` segundos. `knock` = deslocamento para o lado, em studs (para antes de paredes)
function Aereo.slam(state: State, time: number, knock: Vector3?)
	local f = state.aloft
	if f and not f.slam then
		if knock and knock.Magnitude > 0.5 then
			roof.FilterDescendantsInstances = { state.model, f.owner.Character :: any }
			local wall = workspace:Raycast(state.root.Position, knock, roof)
			f.knock = (if wall then knock.Unit * math.max(0, (wall.Position - state.root.Position).Magnitude - 3) else knock) / math.max(time, 0.06)
		end
		f.slam = math.max(20, (state.root.Position.Y - f.floor) / math.max(time, 0.06))
	end
end

return Aereo
