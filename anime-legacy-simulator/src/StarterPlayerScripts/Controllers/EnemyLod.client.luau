--!strict
-- EnemyLod (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > EnemyLod
-- Inimigo comum muito longe da câmera (menos de 10 pontinhos de altura na tela) não é desenhado. Ele continua existindo: missões,
-- bússola e combate o enxergam normalmente. Chefes, feras e bichos do mar aparecem sempre.

local Modules = game:GetService("ReplicatedStorage"):WaitForChild("Modules")
local Graphics = require(Modules:WaitForChild("Graphics"))
local Olhar = require(Modules:WaitForChild("Olhar"))

local FAR, SLACK = 520, 40
local PER_STEP = 24 -- inimigos trocados por vez
local folder = workspace:WaitForChild("Enemies")
local hidden: { [Instance]: boolean } = {}

local function show(model: Instance, on: boolean)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = if on then 0 else 1
		end
	end
	hidden[model] = if on then nil else true
end

folder.ChildRemoved:Connect(function(model)
	hidden[model] = nil
end)

while true do
	local camera = workspace.CurrentCamera
	if camera then
		local eye, limit, changed = Olhar.of(camera), FAR * math.min(1, Graphics.Current.Range), 0
		for _, model in ipairs(folder:GetChildren()) do
			local root = model:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and not model:GetAttribute("IsBoss") and model:FindFirstChild("UpperTorso") then
				local distance = (root.Position - eye).Magnitude
				local off = hidden[model] == true
				if (off and distance < limit) or (not off and distance > limit + SLACK) then
					show(model, off)
					changed += 1
					if changed >= PER_STEP then
						break -- o resto na próxima volta
					end
				end
			end
		end
	end
	task.wait(0.25)
end
