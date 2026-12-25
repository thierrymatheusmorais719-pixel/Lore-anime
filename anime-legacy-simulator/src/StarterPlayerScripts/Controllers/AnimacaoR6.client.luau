--!strict
-- AnimacaoR6 (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > AnimacaoR6
-- Liga o sistema de animação R6 em cada personagem de jogador que aparece na sua tela: troca a animação padrão do Roblox pela nossa,
-- avisa quando alguém entra em combate, mostra a reação de quem apanha e desenha a poeira das curvas e dos pousos.
-- Não lê teclado: tudo vem do movimento do corpo, então funciona igual no PC, no celular e no controle. Só visual.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Controller = require(Modules:WaitForChild("AnimationSystem"):WaitForChild("R6AnimationController"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local Fx = require(Modules:WaitForChild("VfxMovimento"))
local Formas = require(Modules:WaitForChild("VfxFormas"))
local kit = require(Modules:WaitForChild("Vfx")).kit
local PowerEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PowerEffect") :: RemoteEvent

local Config = Controller.Config
local player = Players.LocalPlayer
local enemies = workspace:WaitForChild("Enemies")

--------------------------------------------------------------------------------
-- QUEM APANHA: leve ou médio, pela frente ou pelas costas (quem foi lançado ou derrubado é do ReacaoClient)
--------------------------------------------------------------------------------
local function rival(char: Model, at: Vector3): Vector3?
	local best: Vector3?, gap = nil, 40
	local function test(model: Instance?)
		local root = model and model ~= char and model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - at).Magnitude < gap then
			best, gap = root.Position, (root.Position - at).Magnitude
		end
	end
	for _, model in ipairs(enemies:GetChildren()) do
		if model:GetAttribute("Alive") ~= false then
			test(model)
		end
	end
	for _, other in ipairs(Players:GetPlayers()) do
		test(other.Character)
	end
	return best
end

local lastHurt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function hurt(who: Player, char: Model, root: BasePart, share: number)
	Controller.combat(char)
	if share < 0.004 or who:GetAttribute("Blocking") == true or char:GetAttribute("Reacao") ~= nil or os.clock() - (lastHurt[char] or -9) < 0.3 then
		return
	end
	lastHurt[char] = os.clock()
	local from = rival(char, root.Position)
	local behind = from ~= nil and root.CFrame:PointToObjectSpace(from).Z > 1
	HeroMoves.clip(char, if behind then "HurtBack" elseif share > 0.09 then "HurtMedium" else "HurtLight", nil, false, Config.Prioridade.Dano)
end

--------------------------------------------------------------------------------
-- CADA PERSONAGEM
--------------------------------------------------------------------------------
-- a animação padrão do Roblox roda só no computador do dono; desligada (não apagada) para não haver duas mandando no corpo
local function quiet(char: Model, humanoid: Humanoid)
	local animate = char:WaitForChild("Animate", 5)
	if animate and animate:IsA("LocalScript") then
		animate.Disabled = true
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	for _, track in ipairs(if animator then animator:GetPlayingAnimationTracks() else {}) do
		track:Stop(0)
	end
end

local links: { [Player]: { RBXScriptConnection } } = {}
local function release(who: Player)
	for _, link in ipairs(links[who] or {}) do
		link:Disconnect()
	end
	links[who] = nil
end

local warned = false
local function wear(who: Player, char: Model)
	release(who)
	local humanoid, root = char:WaitForChild("Humanoid", 10), char:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end
	if humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		if who == player and not warned then
			warned = true
			warn("Personagem em R15: as animações novas são para R6. No Studio: Home > Game Settings > Avatar > R6.")
		end
		return -- continua com a animação padrão e as poses antigas
	end
	local tries = 0
	while who.Character == char and not Controller.attach(char, who, Config.Ativo) do -- as peças podem chegar aos poucos
		tries += 1
		if tries > 160 then
			return
		end
		task.wait(0.05)
	end
	if who.Character ~= char then
		return
	end
	if who == player and Config.Ativo then
		task.spawn(quiet, char, humanoid)
	end
	local before = humanoid.Health
	release(who)
	links[who] = {
		humanoid.HealthChanged:Connect(function(now: number)
			local lost = before - now
			before = now
			if lost > 0 and now > 0 then
				hurt(who, char, root, lost / math.max(1, humanoid.MaxHealth))
			end
		end),
		who:GetAttributeChangedSignal("Blocking"):Connect(function()
			Controller.combat(char)
		end),
	}
end

local function follow(who: Player)
	who.CharacterAdded:Connect(function(char)
		wear(who, char)
	end)
	who.CharacterRemoving:Connect(function(char)
		release(who)
		Controller.detach(char)
	end)
	if who.Character then
		task.spawn(wear, who, who.Character)
	end
end
Players.PlayerAdded:Connect(follow)
Players.PlayerRemoving:Connect(release)
for _, who in ipairs(Players:GetPlayers()) do
	follow(who)
end

--------------------------------------------------------------------------------
-- COMBATE E POEIRA
--------------------------------------------------------------------------------
local CALM = { Gesto = true, Dash = true, AirJump = true, Rebirth = true, Spin = true, EnemyDown = true }
PowerEffect.OnClientEvent:Connect(function(who: any, _power: any, kind: any)
	if kind == "Gesto" and typeof(who) == "Instance" and who:IsA("Player") and Controller.Config.Pacote then -- /apontar no chat: as pernas continuam livres
		HeroMoves.clip(who.Character, "Point", nil, false, Config.Prioridade.Dano)
		return
	end
	if typeof(who) == "Instance" and who:IsA("Player") and type(kind) == "string" and not CALM[kind] then
		Controller.combat(who.Character)
	end
end)

Controller.Efeito = function(kind, actor, power)
	local root = actor.rig.root
	if not kit.visible(root.Position) then
		return
	end
	local ground = Formas.floor(root.Position, root.Position.Y - 3 * actor.rig.scale)
	if kind == "Curva" then
		kit.dust(ground, 2.2 + power, kit.soil(ground).color)
	elseif actor.player ~= player then -- o seu próprio pouso forte já é do MoveClient, com o tremor da câmera
		Fx.land(ground, power)
	end
end
