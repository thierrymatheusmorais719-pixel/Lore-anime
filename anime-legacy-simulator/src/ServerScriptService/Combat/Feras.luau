--!strict
-- Feras (ModuleScript) — ServerScriptService > Combat > Feras
-- Corpo das feras da floresta (lobos, tigres e ursos). É uma caixa invisível com Humanoid: anda, persegue, bate e leva golpe
-- como qualquer inimigo. Quem desenha o bicho é o FerasClient, na tela de cada jogador.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BeastConfig = require(Modules:WaitForChild("BeastConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local Feras = {}

function Feras.of(config: GameConfig.Enemy): BeastConfig.Beast?
	return BeastConfig.of(config.Beast)
end

-- o meio do corpo fica a 3 x Scale do chão, como nos outros inimigos
function Feras.create(config: GameConfig.Enemy): Model
	local model = Instance.new("Model")
	local k = config.Scale
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(3, 3, 5) * k
	root.Transparency = 1
	root.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0)
	root.Parent = model
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.RequiresNeck = false
	humanoid.AutomaticScalingEnabled = false
	humanoid.HipHeight = 1.5 * k
	humanoid.Parent = model
	model:SetAttribute("Beast", config.Beast)
	model:SetAttribute("Foot", 3 * k) -- do meio da caixa até o chão
	return model
end

-- a pancada do boss: ele se ergue e cai com as duas patas. O golpe comum já avisa pelo atributo Windup
function Feras.slam(model: Model, seconds: number)
	model:SetAttribute("Slam", workspace:GetServerTimeNow() + seconds)
end

return Feras
