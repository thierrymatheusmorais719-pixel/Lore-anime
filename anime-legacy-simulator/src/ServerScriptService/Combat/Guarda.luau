--!strict
-- Guarda (ModuleScript) — ServerScriptService > Combat > Guarda
-- Tudo que decide se um golpe entra num jogador: esquiva (i-frames), defesa perfeita, bloqueio com postura, quebra de guarda e as
-- guardas de poder (Utchira Gaeshi, Caminho Pretta, armaduras). Todo dano em jogador passa por aqui: inimigos, bosses, mar e PvP.
-- Só no SERVIDOR. Os números ficam em MoveConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local MoveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MoveConfig"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local Speeds = require(script.Parent:WaitForChild("Speeds"))
local Bencao = require(script.Parent:WaitForChild("Bencao"))
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent
local Block = MoveConfig.Block

local Guarda = {}
export type Guard = { finish: number, struck: () -> () }
export type Blow = {
	from: Vector3?, -- de onde veio (sem isto, vale como golpe de frente)
	heavy: boolean?, -- pancada de boss: gasta mais postura e passa mais dano
	parried: (() -> ())?, -- o que fazer com quem bateu quando a defesa é perfeita
	breaks: boolean?, -- acaba com a guarda de uma vez
}
type State = { up: boolean, raisedAt: number, loweredAt: number, posture: number, hitAt: number, safeUntil: number, stunUntil: number, armorUntil: number, perfect: boolean }
local guards: { [Player]: Guard } = {}
local states: { [Player]: State } = {}

local function of(player: Player): State
	local s = states[player]
	if not s then
		s = { up = false, raisedAt = 0, loweredAt = -9, posture = Block.Posture, hitAt = -9, safeUntil = 0, stunUntil = 0, armorUntil = 0, perfect = false }
		states[player] = s
	end
	return s
end
local function humanoidOf(player: Player): Humanoid?
	return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
end
local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function publish(player: Player, s: State)
	local shown = math.floor(s.posture + 0.5)
	if player:GetAttribute("Posture") ~= shown then
		player:SetAttribute("Posture", shown)
	end
end

--------------------------------------------------------------------------------
-- GUARDAS DE PODER: `struck` roda a cada golpe segurado
--------------------------------------------------------------------------------
function Guarda.raise(player: Player, time: number, struck: () -> ()): Guard
	local guard = { finish = os.clock() + time, struck = struck }
	guards[player] = guard
	player:SetAttribute("ShieldUntil", workspace:GetServerTimeNow() + time) -- o cliente usa para não aplicar o empurrão do boss
	return guard
end
function Guarda.drop(player: Player)
	guards[player] = nil
	if player.Parent then
		player:SetAttribute("ShieldUntil", 0)
	end
end

--------------------------------------------------------------------------------
-- BLOQUEIO, ESQUIVA E ATORDOAMENTO
--------------------------------------------------------------------------------
function Guarda.stunned(player: Player): boolean
	local s = states[player]
	return s ~= nil and os.clock() < s.stunUntil
end
function Guarda.blocking(player: Player): boolean
	local s = states[player]
	return s ~= nil and s.up
end

function Guarda.lower(player: Player)
	local s = of(player)
	if s.up then
		s.up = false
		s.loweredAt = os.clock()
		player:SetAttribute("Blocking", false)
		local hum = humanoidOf(player)
		if hum then
			Speeds.set(hum, "Block", 1)
		end
	end
end
-- ergue a guarda. Devolve false se não pode agora
function Guarda.lift(player: Player): boolean
	local s = of(player)
	local hum = humanoidOf(player)
	local now = os.clock()
	if s.up or now < s.stunUntil or not hum or hum.Health <= 0 or hum.SeatPart then
		return false
	end
	s.up = true
	s.perfect = now - s.loweredAt >= Block.ParryRest -- apertar sem parar não dá defesa perfeita toda hora
	s.raisedAt = now
	player:SetAttribute("Blocking", true)
	Speeds.set(hum, "Block", Block.Slow)
	return true
end

-- prende o jogador (guarda quebrada, gelo, atordoamento)
function Guarda.stun(player: Player, time: number)
	local s = of(player)
	if os.clock() < s.armorUntil then
		return -- armadura: ninguém interrompe
	end
	Guarda.lower(player)
	local finish = os.clock() + time
	if finish <= s.stunUntil then
		return
	end
	s.stunUntil = finish
	player:SetAttribute("StunUntil", workspace:GetServerTimeNow() + time)
	local hum = humanoidOf(player)
	if hum then
		Speeds.set(hum, "Stun", 0.05)
		task.delay(time, function()
			if os.clock() >= s.stunUntil - 0.02 then
				Speeds.set(hum, "Stun", 1)
			end
		end)
	end
end

-- HYPER ARMOR: conjurando um golpe forte, não é interrompido e leva metade do dano
function Guarda.armor(player: Player, time: number)
	local s = of(player)
	s.armorUntil = math.max(s.armorUntil, os.clock() + time)
end

-- invulnerável por `time` segundos (esquiva)
function Guarda.evade(player: Player, time: number)
	local s = of(player)
	s.safeUntil = math.max(s.safeUntil, os.clock() + time)
end

-- para o cliente do atingido não aplicar o empurrão de uma onda que ele defendeu
local function steady(player: Player)
	local stop = workspace:GetServerTimeNow() + 0.35
	if ((player:GetAttribute("ShieldUntil") or 0) :: number) < stop then
		player:SetAttribute("ShieldUntil", stop)
	end
end

-- Um golpe chegou em `player`. Devolve quanto do dano entra (0 a 1) e o que aconteceu
function Guarda.resolve(player: Player, blow: Blow?): (number, string)
	local now = os.clock()
	local guard = guards[player]
	if guard and now < guard.finish then
		guard.struck()
		return 0, "poder"
	end
	local s = states[player]
	if not s then
		return 1, "acerto"
	end
	if now < s.safeUntil then
		steady(player)
		return 0, "esquiva"
	end
	if now < s.armorUntil then
		steady(player)
		return 0.5, "armadura"
	end
	local root = rootOf(player)
	if not s.up or not root then
		return 1, "acerto"
	end
	local from = blow and blow.from
	if from then
		local side = (from - root.Position) * Vector3.new(1, 0, 1)
		if side.Magnitude > 0.5 and side.Unit:Dot(root.CFrame.LookVector) < Block.Angle then
			return 1, "acerto" -- veio pelas costas
		end
	end
	local spark = root.Position + root.CFrame.LookVector * 2 + Vector3.new(0, 0.6, 0)
	if s.perfect and now - s.raisedAt <= Block.ParryWindow then
		s.posture = math.min(Block.Posture, s.posture + 30)
		publish(player, s)
		steady(player)
		PowerEffect:FireAllClients(player, "", "Parry", spark)
		if Guarda.onParry then
			Guarda.onParry(player)
		end
		if blow and blow.parried then
			blow.parried()
		end
		return 0, "perfeita"
	end
	local heavy = blow ~= nil and blow.heavy == true
	s.posture -= if blow and blow.breaks then Block.Posture elseif heavy then Block.Heavy else Block.Light -- golpe que quebra a guarda acaba com ela de uma vez
	s.hitAt = now
	if s.posture <= 0 then
		s.posture = Block.Posture * 0.5
		publish(player, s)
		PowerEffect:FireAllClients(player, "", "GuardBreak", spark)
		Guarda.stun(player, Block.BreakStun)
		return 1, "quebra"
	end
	publish(player, s)
	PowerEffect:FireAllClients(player, "", "BlockHit", spark)
	return if heavy then Block.HeavyPass else Block.Pass, "bloqueio"
end
Guarda.onParry = nil :: ((player: Player) -> ())?

-- compatível com quem só quer saber se o golpe foi totalmente segurado
function Guarda.block(player: Player, blow: Blow?): boolean
	return (Guarda.resolve(player, blow)) <= 0
end

-- Dano em jogador (inimigos, bosses, bichos). Devolve o que aconteceu
function Guarda.hurt(root: BasePart, amount: number, blow: Blow?): string
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return "nada"
	end
	local owner = Players:GetPlayerFromCharacter(root.Parent :: Model)
	local what = "acerto"
	if owner then
		local pass
		pass, what = Guarda.resolve(owner, blow)
		amount *= pass * Bencao.guard(owner)
		if ((owner:GetAttribute("TitanUntil") or 0) :: number) > workspace:GetServerTimeNow() then
			amount *= 0.4 -- a armadura do Colosso segura boa parte
		elseif ((owner:GetAttribute("ImperfeitoUntil") or 0) :: number) > workspace:GetServerTimeNow() then
			amount *= GameConfig.imperfeitoGuard(owner) -- as costelas ou a armadura do guardião
		elseif ((owner:GetAttribute("GuardiaoUntil") or 0) :: number) > workspace:GetServerTimeNow() then
			amount *= GameConfig.guardianGuard(owner) -- o guardião do Despertar
		end
	end
	if amount > 0 then
		local before = humanoid.Health
		humanoid:TakeDamage(amount) -- respeita o ForceField de quem acabou de nascer
		if owner and humanoid.Health < before and (what == "acerto" or what == "armadura") then
			PowerEffect:FireClient(owner, owner, "", "Ferida", root.Position) -- a tela de quem apanhou responde
		end
	end
	return what
end

-- a postura volta quando ninguém bate
task.spawn(function()
	while true do
		local dt = task.wait(0.2)
		local now = os.clock()
		for player, s in pairs(states) do
			if s.posture < Block.Posture and now - s.hitAt > Block.RegenDelay then
				s.posture = math.min(Block.Posture, s.posture + Block.Regen * dt)
				publish(player, s)
			end
			local hum = humanoidOf(player)
			if s.up and (not hum or hum.Health <= 0 or hum.SeatPart) then
				Guarda.lower(player)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	Guarda.drop(player)
	states[player] = nil
end)

return Guarda
