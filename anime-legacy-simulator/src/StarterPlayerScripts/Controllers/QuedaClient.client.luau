--!strict
-- QuedaClient (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > QuedaClient
-- Mostra a animação de derrota de jogadores, inimigos e chefes: a queda, a poeira quando o corpo bate no chão e, nos inimigos,
-- o corpo se desfazendo em luz antes de sumir. É só visual: quem decide a derrota é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Audio = require(Modules:WaitForChild("Audio"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local HeroPose = require(Modules:WaitForChild("HeroPose"))
local Queda = require(Modules:WaitForChild("Queda"))
local kit = require(Modules:WaitForChild("Vfx")).kit

local player = Players.LocalPlayer
local enemies = workspace:WaitForChild("Enemies")
local DUST = Color3.fromRGB(176, 164, 146)

local function thuds(root: BasePart, name: string)
	local fall = Queda.Falls[name] or Queda.Falls.Costas
	local size = root.Size.Y / 2
	for i, at in ipairs(fall.Thuds) do
		task.delay(at, function()
			if not root.Parent or not kit.visible(root.Position) then
				return
			end
			local body = (root.Parent :: Instance):FindFirstChild("UpperTorso") or (root.Parent :: Instance):FindFirstChild("Torso")
			local spot = if body and body:IsA("BasePart") then body.Position else root.Position
			kit.dust(Vector3.new(spot.X, root.Position.Y - 3 * size + 0.1, spot.Z), 5 * size, DUST)
			Audio.play("Slam", if i == #fall.Thuds then 0.35 else 0.22, 1.5 / size, spot)
		end)
	end
end

-- o corpo fica transparente aos poucos, soltando pontos de luz
local function dissolve(model: Model, root: BasePart, wait: number)
	task.wait(wait)
	if not model.Parent then
		return
	end
	local parts: { any } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(parts, d)
		end
	end
	local body = (model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso"))
	if body and body:IsA("BasePart") and kit.visible(body.Position) then
		kit.energy(body.Position, Color3.fromRGB(255, 226, 160), 14, 5, 3, 7)
	end
	local start = os.clock()
	while model.Parent do
		local k = math.clamp((os.clock() - start) / Queda.Fade, 0, 1)
		for _, d in ipairs(parts) do
			d.LocalTransparencyModifier = k
		end
		task.wait()
	end
end

--------------------------------------------------------------------------------
-- INIMIGOS E CHEFES: o servidor manda a queda no atributo Fall e desliga o Alive
--------------------------------------------------------------------------------
local function enemy(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local link: RBXScriptConnection
	link = model:GetAttributeChangedSignal("Alive"):Connect(function()
		local name = model:GetAttribute("Fall")
		local root = model:FindFirstChild("HumanoidRootPart")
		if model:GetAttribute("Alive") ~= false or type(name) ~= "string" or not root or not root:IsA("BasePart") then
			return
		end
		link:Disconnect()
		if HeroMoves.fall(model, Queda.pose(name)) then
			thuds(root, name)
		end
		dissolve(model, root, Queda.Stay[if model:GetAttribute("IsBoss") == true then "Boss" else "Enemy"] - Queda.Fade - 0.1)
	end)
end
enemies.ChildAdded:Connect(enemy)
for _, model in ipairs(enemies:GetChildren()) do
	enemy(model)
end

--------------------------------------------------------------------------------
-- JOGADORES
--------------------------------------------------------------------------------
-- quem provavelmente deu o último golpe: o inimigo ou jogador mais perto
local function rival(char: Model, at: Vector3): Vector3?
	local best: Vector3?, gap = nil, 60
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

local function watch(who: Player)
	local function body(char: Model)
		local hum = char:WaitForChild("Humanoid", 10)
		local root = char:WaitForChild("HumanoidRootPart", 10)
		if not hum or not hum:IsA("Humanoid") or not root or not root:IsA("BasePart") then
			return
		end
		local before, drop = hum.Health, 0
		local link = hum.HealthChanged:Connect(function(now: number)
			if now < before then
				drop = before - now
			end
			before = now
		end)
		hum.Died:Once(function()
			link:Disconnect()
			local gap = Queda.gap(char, root)
			local grounded = hum.SeatPart == nil and gap ~= nil
			if grounded and who == player then -- sem esperar o servidor, para o corpo não começar a tombar pela física
				grounded = Queda.settle(char)
			end
			if not grounded then -- no ar, no mar ou no barco: o corpo fica mole e a física faz o resto
				HeroMoves.fall(char, HeroPose.defeat)
				return
			end
			local name = Queda.choose(root.CFrame, rival(char, root.Position), drop > hum.MaxHealth * 0.3, math.floor(root.Position.X + root.Position.Z))
			if HeroMoves.fall(char, Queda.pose(name)) then
				thuds(root, name)
			end
		end)
	end
	who.CharacterAdded:Connect(body)
	if who.Character then
		task.spawn(body, who.Character)
	end
end
Players.PlayerAdded:Connect(watch)
for _, who in ipairs(Players:GetPlayers()) do
	watch(who)
end
