--!strict
-- StatusEffect (ModuleScript) — ServerScriptService > Combat > StatusEffect
-- Queimadura, Congelamento, Sangramento, Atordoado, Eletrificado, Veneno e Repulsão, em inimigos e (no PvP) em jogadores.
-- Um relógio só cuida de todos (step, chamado pelo CombatAndTrainServer). O cliente lê o atributo "FX_<efeito>" (hora do
-- servidor em que acaba) no modelo e desenha. Os números ficam em MoveConfig.Status.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MoveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MoveConfig"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Guarda = require(script.Parent:WaitForChild("Guarda"))
local Speeds = require(script.Parent:WaitForChild("Speeds"))

local StatusEffect = {}

export type Foe = { config: GameConfig.Enemy, model: Model, humanoid: Humanoid, root: BasePart, alive: boolean, heldUntil: number, slow: number? }
type Active = { kind: string, finish: number, nextTick: number, amount: number, source: Player }
type Victim = { foe: Foe?, player: Player?, list: { [string]: Active }, holdRest: number, last: Vector3 }

export type Tools = {
	damage: (player: Player, foe: Foe, amount: number, kind: string) -> number,
	push: (foe: Foe, from: Vector3, distance: number) -> (),
}
local tools: Tools
local victims: { [any]: Victim } = {}
function StatusEffect.start(t: Tools)
	tools = t
end

local function mark(victim: Victim, kind: string, finish: number?)
	local model = if victim.foe then victim.foe.model else (victim.player :: Player).Character
	if model then
		model:SetAttribute("FX_" .. kind, if finish then workspace:GetServerTimeNow() + (finish - os.clock()) else nil)
	end
end

local function victimOf(key: any, foe: Foe?, player: Player?): Victim
	local v = victims[key]
	if not v then
		v = { foe = foe, player = player, list = {}, holdRest = 0, last = Vector3.zero }
		victims[key] = v
	end
	return v
end

local function put(v: Victim, kind: string, amount: number, source: Player, now: number)
	local spec = MoveConfig.Status[kind]
	local old = v.list[kind]
	local boss = v.foe ~= nil and v.foe.config.IsBoss
	local time = spec.Duration * (if boss and spec.Hold > 0 then MoveConfig.BossHold else 1)
	-- repetir renova o tempo e guarda o dano maior: não acumula sem limite
	v.list[kind] = { kind = kind, finish = now + time, nextTick = if old then old.nextTick else now + spec.Tick, amount = math.max(amount * spec.Share, if old then old.amount else 0), source = source }
	mark(v, kind, now + time)
end

-- efeito num inimigo. `amount` = dano do golpe que causou; `from` = de onde veio (Repulsão)
function StatusEffect.apply(source: Player, foe: Foe, kind: string, amount: number, from: Vector3?): boolean
	local spec = MoveConfig.Status[kind]
	if not spec or not foe.alive then
		return false
	end
	local now = os.clock()
	local v = victimOf(foe, foe, nil)
	if spec.Push > 0 and from then
		tools.push(foe, from, spec.Push)
	end
	if spec.Hold > 0 and spec.Tick == 0 then
		if foe.config.IsBoss then
			if now < v.holdRest then
				return false -- boss não fica preso para sempre
			end
			v.holdRest = now + MoveConfig.BossRest
		end
		foe.heldUntil = math.max(foe.heldUntil, now + spec.Hold * (if foe.config.IsBoss then MoveConfig.BossHold else 1))
		foe.humanoid:MoveTo(foe.root.Position)
	end
	put(v, kind, amount, source, now)
	return true
end

-- efeito num jogador (PvP). O dano por pulso é parte da vida, nunca do Ki de quem bateu
function StatusEffect.strike(source: Player, victim: Player, kind: string): boolean
	local spec = MoveConfig.Status[kind]
	local char = victim.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not spec or not hum or hum.Health <= 0 then
		return false
	end
	local now = os.clock()
	local v = victimOf(victim, nil, victim)
	if spec.Hold > 0 and spec.Tick == 0 then
		if now < v.holdRest then
			return false
		end
		v.holdRest = now + MoveConfig.BossRest
		Guarda.stun(victim, spec.Hold * GameConfig.Pvp.StunFactor)
	end
	if spec.Slow < 1 then
		Speeds.set(hum, kind, spec.Slow)
	end
	put(v, kind, 0, source, now)
	return true
end

function StatusEffect.has(key: any, kind: string): boolean
	local v = victims[key]
	return v ~= nil and v.list[kind] ~= nil
end

function StatusEffect.clear(key: any)
	local v = victims[key]
	if v then
		for kind in pairs(v.list) do
			mark(v, kind, nil)
		end
		victims[key] = nil
	end
	if type(key) == "table" then
		key.slow = nil
	end
end

function StatusEffect.step(now: number)
	for key, v in pairs(victims) do
		local foe, player = v.foe, v.player
		local char = player and player.Character
		local hum = if foe then foe.humanoid else char and char:FindFirstChildOfClass("Humanoid")
		if (foe and not foe.alive) or (player and (not player.Parent or not hum or hum.Health <= 0)) then
			StatusEffect.clear(key)
			continue
		end
		local slow, left = 1, false
		for kind, active in pairs(v.list) do
			local spec = MoveConfig.Status[kind]
			if spec.Tick > 0 and now >= active.nextTick and active.nextTick <= active.finish + 0.01 then
				active.nextTick += spec.Tick
				local root = if foe then foe.root else char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local moved = root ~= nil and (root.Position - v.last).Magnitude > 2
				if root then
					v.last = root.Position
				end
				local times = if kind == "Sangramento" and moved then 2 else 1
				if foe then
					if spec.Hold > 0 and not foe.config.IsBoss then
						foe.heldUntil = math.max(foe.heldUntil, now + spec.Hold)
					end
					if active.source.Parent then
						tools.damage(active.source, foe, math.max(1, active.amount * times), "status")
					end
				elseif hum then
					hum:TakeDamage(hum.MaxHealth * MoveConfig.PlayerTick * times)
				end
			end
			if now >= active.finish then
				v.list[kind] = nil
				mark(v, kind, nil)
				if player and hum and spec.Slow < 1 then
					Speeds.set(hum, kind, 1)
				end
			else
				left = true
				slow = math.min(slow, spec.Slow)
			end
		end
		if foe then
			foe.slow = if slow < 1 then slow else nil
		end
		if not left and now >= v.holdRest then
			victims[key] = nil
		end
	end
end

return StatusEffect
