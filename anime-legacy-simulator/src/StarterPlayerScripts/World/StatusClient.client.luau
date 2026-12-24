--!strict
-- StatusClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > StatusClient
-- Desenha os efeitos de estado (fogo, gelo, sangue, estrelas, choque, veneno) em quem está com eles. Lê os atributos "FX_<efeito>"
-- que o servidor põe no modelo (hora em que acaba). Só olha quem está perto da câmera e reaproveita as peças.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local MoveConfig = require(Modules:WaitForChild("MoveConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Vfx = require(Modules:WaitForChild("Vfx"))
local kit = Vfx.kit
local TEX = kit.TEX
local V = Vector3.new
local RANGE = 170

type Shown = { parts: { Instance }, icon: Instance? }
local shown: { [Model]: { [string]: Shown } } = {}

local function draw(model: Model, root: BasePart, kind: string, scale: number): Shown
	local spec = MoveConfig.Status[kind]
	local color = spec.Color
	local parts: { Instance } = {}
	local a = kit.at(root)
	table.insert(parts, a)
	if kind == "Queimadura" then
		table.insert(parts, kit.emitter(a, TEX.energy, color, { Rate = 34, Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(3, 7), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(35, 35), LockedToPart = false,
			Size = kit.seq(0, 1.5 * scale, 0.4, 2.1 * scale, 1, 0.2), Transparency = kit.seq(0, 0.35, 1, 1), Acceleration = V(0, 9, 0), Brightness = 3 }))
		table.insert(parts, kit.emitter(a, TEX.star, Color3.fromRGB(255, 210, 120), { Rate = 10, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(4, 9), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(50, 50), Size = kit.seq(0, 0.22, 1, 0), Brightness = 4 }))
	elseif kind == "Congelamento" then
		local ice = Instance.new("Highlight")
		ice.FillColor, ice.FillTransparency = color, 0.35
		ice.OutlineColor, ice.OutlineTransparency = Color3.new(1, 1, 1), 0.2
		ice.DepthMode = Enum.HighlightDepthMode.Occluded
		ice.Adornee = model
		ice.Parent = root
		table.insert(parts, ice)
		for i = 1, 6 do -- lascas de gelo nos pés
			local q = i / 6 * math.pi * 2
			local h = (1.6 + i % 3 * 0.7) * scale
			local at = root.CFrame * CFrame.new(math.cos(q) * 1.9 * scale, -3 * scale + h * 0.3, math.sin(q) * 1.9 * scale) * CFrame.Angles(math.sin(q) * 0.5, q, -math.cos(q) * 0.5)
			local shard = kit.solid(Enum.PartType.Wedge, Enum.Material.Ice, color, V(0.7 * scale, h, 0.8 * scale), at, 6)
			shard.Transparency = 0.2
			table.insert(parts, shard)
		end
		table.insert(parts, kit.emitter(a, TEX.smoke, Color3.fromRGB(220, 244, 255), { Rate = 8, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(0.5, 2), Size = kit.seq(0, 1 * scale, 1, 3 * scale), Transparency = kit.seq(0, 0.7, 1, 1), Acceleration = V(0, -3, 0) }))
	elseif kind == "Sangramento" then
		table.insert(parts, kit.emitter(a, TEX.glow, color, { Rate = 16, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(2, 6), Acceleration = V(0, -46, 0), Size = kit.seq(0, 0.3, 1, 0.12), Transparency = kit.seq(0, 0, 0.8, 0.2, 1, 1), LightEmission = 0, LightInfluence = 1 }))
	elseif kind == "Atordoado" then -- estrelas rodando em cima da cabeça
		local top = kit.at(root, V(0, 3.1 * scale, 0))
		table.insert(parts, top)
		table.insert(parts, kit.emitter(top, TEX.star, color, { Rate = 12, Lifetime = NumberRange.new(0.6), Speed = NumberRange.new(3 * scale), SpreadAngle = Vector2.new(180, 0), EmissionDirection = Enum.NormalId.Front, Size = kit.seq(0, 0.2, 0.3, 0.7, 1, 0), Brightness = 4, LockedToPart = true, RotSpeed = NumberRange.new(200) }))
	elseif kind == "Eletrificado" then
		table.insert(parts, kit.emitter(a, TEX.star, color, { Rate = 18, Lifetime = NumberRange.new(0.1, 0.25), Speed = NumberRange.new(4, 16), Size = kit.seq(0, 0.6, 1, 0), Squash = kit.seq(0, 2, 1, 3), Orientation = Enum.ParticleOrientation.VelocityParallel, Brightness = 5 }))
	elseif kind == "Veneno" then
		table.insert(parts, kit.emitter(a, TEX.smoke, color, { Rate = 12, Lifetime = NumberRange.new(0.8, 1.5), Speed = NumberRange.new(1, 3), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(60, 60), Size = kit.seq(0, 0.6 * scale, 1, 2.2 * scale), Transparency = kit.seq(0, 0.45, 1, 1), Brightness = 1.4 }))
	end
	return { parts = parts }
end

local function erase(entry: Shown)
	for _, p in ipairs(entry.parts) do
		if p:IsA("ParticleEmitter") then
			p.Enabled = false
			task.delay(1.6, function()
				p:Destroy()
			end)
		elseif not p:IsA("Attachment") then
			p:Destroy()
		else
			task.delay(1.7, function()
				p:Destroy()
			end)
		end
	end
end

local function look(model: Model, now: number)
	local mine = shown[model]
	for kind in pairs(MoveConfig.Status) do
		local finish = model:GetAttribute("FX_" .. kind)
		local on = type(finish) == "number" and finish > now
		if on and not (mine and mine[kind]) then
			local root = model.PrimaryPart
			if root then
				local config = GameConfig.getEnemy(model:GetAttribute("EnemyId") :: any)
				local list: { [string]: Shown } = mine or {}
				mine, shown[model] = list, list
				list[kind] = draw(model, root, kind, if config then config.Scale else 1)
			end
		elseif not on and mine and mine[kind] then
			erase(mine[kind])
			mine[kind] = nil
		end
	end
	if mine and next(mine) == nil then
		shown[model] = nil
	end
end

local enemies = workspace:WaitForChild("Enemies")
while true do
	task.wait(0.12)
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local now = workspace:GetServerTimeNow()
	for _, model in ipairs(enemies:GetChildren()) do
		if model:IsA("Model") and model.PrimaryPart and (shown[model] or (model.PrimaryPart.Position - eye).Magnitude < RANGE) then
			look(model, now)
		end
	end
	for _, who in ipairs(Players:GetPlayers()) do
		if who.Character then
			look(who.Character, now)
		end
	end
	for model, list in pairs(shown) do
		if not model.Parent then
			for _, entry in pairs(list) do
				erase(entry)
			end
			shown[model] = nil
		end
	end
end
