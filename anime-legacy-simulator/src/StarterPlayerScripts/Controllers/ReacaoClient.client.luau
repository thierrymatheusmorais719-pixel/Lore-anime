--!strict
-- ReacaoClient (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > ReacaoClient
-- Combate no ar na sua tela: anima quem foi lançado ou derrubado, desenha o vento e o impacto e, quando foi VOCÊ quem lançou, leva o
-- seu corpo atrás do alvo (pule) e o segura no ar enquanto bate. Dano, altura e tempo são do servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Audio = require(Modules:WaitForChild("Audio"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Espada = require(Modules:WaitForChild("Espada"))
local Lutas = require(Modules:WaitForChild("Lutas"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local HeroPose = require(Modules:WaitForChild("HeroPose"))
local HitStop = require(Modules:WaitForChild("HitStop"))
local ImpactoSolo = require(Modules:WaitForChild("ImpactoSolo"))
local RastroMaos = require(Modules:WaitForChild("RastroMaos"))
local Reacao = require(Modules:WaitForChild("Reacao"))
local kit = require(Modules:WaitForChild("Vfx")).kit
local PowerEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PowerEffect") :: RemoteEvent

local player = Players.LocalPlayer
local enemies = workspace:WaitForChild("Enemies")
local Rules = GameConfig.Aereo
local WIND = Color3.fromRGB(226, 240, 255)
local V = Vector3.new

local function rootOf(model: Instance?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

--------------------------------------------------------------------------------
-- QUEM APANHA
--------------------------------------------------------------------------------
local function react(model: Model)
	local kind = model:GetAttribute("Reacao")
	if model:GetAttribute("Alive") == false then
		return -- derrotado: a queda final é do QuedaClient
	elseif type(kind) ~= "string" then
		HeroMoves.stop(model)
		return
	end
	local till = model:GetAttribute("ReacaoAte")
	local time = math.clamp((if type(till) == "number" then till else 0) - workspace:GetServerTimeNow(), 0.2, 3.5)
	HeroMoves.play(model, Reacao.pose(kind, time), time, true, "Stunned", 6)
	local root = rootOf(model)
	if not root or not kit.visible(root.Position) then
		return
	end
	local size = root.Size.Y / 2
	local ground = root.Position - V(0, 3 * size, 0)
	if kind == "Lancado" then -- coluna de vento que sobe com o corpo
		kit.dust(ground, 5 * size, WIND)
		for i = 1, 3 do
			task.delay(i * 0.07, function()
				if root.Parent then
					kit.ring(CFrame.new(root.Position - V(0, 2, 0)), WIND, 0.8 * size, (4.6 - i * 0.7) * size, 0.34, 0.35)
				end
			end)
		end
		kit.streaks(root.Position, WIND, 10, 30, 0.7)
	elseif kind == "Caido" then
		if model:GetAttribute("QuedaForte") == true then
			ImpactoSolo.play({ Position = ground, Radius = 8 * size, Intensity = 1.1, Duration = 2 })
			Audio.play("Slam", 0.7, 0.9, root.Position)
		else
			kit.dust(ground, 4 * size, kit.soil(ground).color)
			Audio.play("Slam", 0.3, 1.4, root.Position)
		end
	end
end
local function watch(model: Instance)
	if model:IsA("Model") then
		model:GetAttributeChangedSignal("Reacao"):Connect(function()
			react(model)
		end)
	end
end
enemies.ChildAdded:Connect(watch)
for _, model in ipairs(enemies:GetChildren()) do
	watch(model)
end
local function follow(who: Player)
	who.CharacterAdded:Connect(watch)
	if who.Character then
		watch(who.Character)
	end
end
Players.PlayerAdded:Connect(follow)
for _, who in ipairs(Players:GetPlayers()) do
	follow(who)
end

--------------------------------------------------------------------------------
-- VOCÊ NO AR
--------------------------------------------------------------------------------
-- segura o próprio corpo numa velocidade por `time` segundos; some sozinho mesmo se algo falhar
local hold: LinearVelocity? = nil
local function drift(root: BasePart, velocity: Vector3, time: number)
	if hold then
		hold:Destroy()
	end
	local grip = root:FindFirstChild("AereoGrip")
	if not grip then
		grip = Instance.new("Attachment");
		(grip :: Attachment).Name = "AereoGrip";
		(grip :: Attachment).Parent = root
	end
	local force = Instance.new("LinearVelocity")
	force.Attachment0 = grip :: Attachment
	force.MaxForce = 1e6
	force.VectorVelocity = velocity
	force.Parent = root
	hold = force
	task.delay(time, function()
		force:Destroy()
		if hold == force then
			hold = nil
		end
	end)
end
-- ao lado do alvo, um pouco abaixo, no lado em que você já está
local function besides(mine: BasePart, foe: BasePart): Vector3
	local away = (mine.Position - foe.Position) * V(1, 0, 1)
	return foe.Position + (if away.Magnitude > 0.1 then away.Unit else V(0, 0, 1)) * 4.2 - V(0, 0.6, 0)
end
local function face(mine: BasePart, foe: BasePart)
	local look = (foe.Position - mine.Position) * V(1, 0, 1)
	if look.Magnitude > 0.1 then
		mine.CFrame = CFrame.lookAt(mine.Position, mine.Position + look)
	end
end

local prey: Model? = nil
local chased = false
UserInputService.JumpRequest:Connect(function()
	local foe, mine = rootOf(prey), rootOf(player.Character)
	if not prey or not foe or not mine or chased or mine.Anchored or prey:GetAttribute("Reacao") ~= "Lancado" then
		return
	elseif (foe.Position - mine.Position).Magnitude > Rules.Lift + 16 then
		return
	end
	chased = true
	local path = besides(mine, foe) - mine.Position
	drift(mine, path / 0.16, 0.16)
	task.delay(0.17, function()
		if mine.Parent then
			drift(mine, Vector3.zero, 0.4) -- um instante parado no ar, para dar tempo do primeiro golpe
			face(mine, foe)
		end
	end)
	kit.dust(mine.Position - V(0, 3, 0), 4, WIND)
	kit.streaks(mine.Position, WIND, 12, 26, 0.7)
	Audio.play("Dash", 0.6, 1.2, mine.Position)
end)

local function mineLaunch(model: Model)
	prey, chased = model, false
end

PowerEffect.OnClientEvent:Connect(function(who: any, _power: any, kind: any, pos: any, model: any, count: any)
	if typeof(who) ~= "Instance" or not who:IsA("Player") or typeof(model) ~= "Instance" or not model:IsA("Model") then
		return
	end
	if kind == "Launch" then
		if who == player then
			mineLaunch(model)
		end
	elseif kind == "AirHit" and typeof(pos) == "Vector3" and type(count) == "number" then
		local mine, foe = rootOf(who.Character), rootOf(model)
		if not mine or not foe then
			return
		end
		local power = GameConfig.getPower(who:GetAttribute("EquippedPower") :: any)
		local color = if power then power.AuraColor else WIND
		local blow = ({ 1, 2, 3 })[(count - 1) % 3 + 1]
		local luta = Lutas.of(who)
		local blade = if luta or Espada.has(who.Character) then Espada.golpe(GameConfig.Chain[blow], blow, luta) else nil
		if blade or not HeroMoves.clip(who.Character, "Punch" .. blow, HeroPose.ComboTime, true) then
			HeroMoves.play(who.Character, function(t)
				return if blade then blade(t) else HeroPose.combo(blow, t / HeroPose.ComboTime)
			end, HeroPose.ComboTime, true)
		end
		Espada.swing(who.Character, 0.25)
		RastroMaos.play(who.Character :: Model, color, 0.3, nil)
		if who == player then
			drift(mine, (besides(mine, foe) - mine.Position) / 0.12, 0.12)
			face(mine, foe)
			task.delay(0.13, function()
				if mine.Parent then
					drift(mine, Vector3.zero, Rules.HitFloat * 0.75)
				end
			end)
		end
		task.delay(0.09, function()
			if foe.Parent and kit.visible(foe.Position) then
				kit.pop(foe.Position, color, 6 + count, 0.24)
				kit.ring(CFrame.lookAt(foe.Position, mine.Position) * CFrame.Angles(math.rad(90), 0, 0), WIND, 0.5, 4 + count, 0.26, 0.3)
				HitStop.clash(who.Character, model, 0.06)
				Audio.play("Hit", 0.7, 0.9 + count * 0.12, foe.Position)
			end
		end)
	end
end)
