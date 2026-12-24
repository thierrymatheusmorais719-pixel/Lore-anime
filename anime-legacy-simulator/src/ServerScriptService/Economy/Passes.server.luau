--!strict
-- Passes (Script) — ServerScriptService > Economy > Passes
-- Enfeites dos Game Passes de CrewConfig.Passes. Quem confirma a compra é o Roblox; com Id = 0 o passe não existe e nada acontece.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CrewConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CrewConfig"))
local GOLD = Color3.fromRGB(255, 193, 64)

local GIVE: { [string]: (character: Model) -> () } = {}

function GIVE.Coroa(character)
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or head:FindFirstChild("Coroa") then
		return
	end
	local crown = Instance.new("Folder")
	crown.Name = "Coroa"
	crown.Parent = head
	for i = 1, 10 do
		local tip = i % 2 == 0
		local p = Instance.new("Part")
		p.Name = "Ponta"
		p.Size = Vector3.new(0.36, if tip then 0.56 else 0.32, 0.16)
		p.CFrame = head.CFrame * CFrame.new(0, head.Size.Y / 2 + 0.5, 0) * CFrame.Angles(0, i * math.pi / 5, 0) * CFrame.new(0, p.Size.Y / 2, 0.66)
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
		p.Color = if tip then GOLD else Color3.fromRGB(150, 236, 255)
		p.Material = if tip then Enum.Material.Metal else Enum.Material.Neon
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = head, p
		weld.Parent = p
		p.Parent = crown
	end
end

function GIVE.Rastro(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or root:FindFirstChild("Rastro") then
		return
	end
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(-0.6, -1, 0), Vector3.new(0.6, -1, 0)
	a.Parent, b.Parent = root, root
	local trail = Instance.new("Trail")
	trail.Name = "Rastro"
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Color = ColorSequence.new(GOLD)
	trail.LightEmission = 0.7
	trail.Lifetime = 0.32
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.Parent = root
end

local function grant(player: Player)
	local character = player.Character
	for _, pass in ipairs(CrewConfig.Passes) do
		if character and pass.Id > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if ok and owns and player.Character == character then
				GIVE[pass.Key](character)
			end
		end
	end
end

local function hook(player: Player)
	player.CharacterAppearanceLoaded:Connect(function()
		grant(player)
	end)
	task.spawn(grant, player)
end
Players.PlayerAdded:Connect(hook)
for _, player in ipairs(Players:GetPlayers()) do
	hook(player)
end
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
	if bought then
		grant(player)
	end
end)
