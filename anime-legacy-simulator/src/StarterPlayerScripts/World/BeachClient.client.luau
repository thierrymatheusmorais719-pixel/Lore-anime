--!strict
-- BeachClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > BeachClient
-- Pegadas na areia e na neve (somem com o vento; na areia molhada a onda apaga logo), areia levantada ao correr, água espirrada no raso
-- e o brilho do sol na água. Tudo reaproveitado e só na tela de cada um.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local SandConfig = require(Modules:WaitForChild("SandConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))
local Graphics = require(Modules:WaitForChild("Graphics"))

local S = SandConfig.Steps
local SMOKE, STAR = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/sparkles_main.dds"
local folder = Instance.new("Folder")
folder.Name = "Praia"
folder.Parent = workspace

local function ghost(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	return p
end

--------------------------------------------------------------------------------
-- PEGADAS
--------------------------------------------------------------------------------
type Print = { part: Part, born: number, life: number }
local prints: { Print } = {}
local nextPrint = 0
local HIDDEN = CFrame.new(0, -5000, 0)
local SNOW: { [Enum.Material]: boolean } = { [Enum.Material.Snow] = true, [Enum.Material.Glacier] = true }
local function stamp(cf: CFrame, wet: boolean, scale: number, snow: boolean)
	nextPrint = nextPrint % S.Max + 1
	local item = prints[nextPrint]
	if not item then
		local p = ghost("Pegada", Vector3.new(0.72, 0.05, 1.35))
		p.Shape = Enum.PartType.Block
		p.Material = Enum.Material.Sand
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = p
		p.Parent = folder
		item = { part = p, born = 0, life = 1 }
		prints[nextPrint] = item
	end
	item.born, item.life = os.clock(), if wet then S.WetLife else S.DryLife
	item.part.Size = Vector3.new(0.72, 0.05, 1.35) * scale
	item.part.Material = if snow then Enum.Material.Snow else Enum.Material.Sand
	item.part.Color = if snow then Color3.fromRGB(176, 192, 220) else (if wet then SandConfig.Wet else SandConfig.Dry):Lerp(Color3.new(0, 0, 0), 0.3)
	item.part.Transparency = 0.35
	item.part.CFrame = cf
end

local puffHost = ghost("AreiaNoAr", Vector3.new(1.2, 0.2, 1.2))
puffHost.Transparency = 1
puffHost.Parent = folder
local function puff(color: Color3, size: number, rise: number, texture: string, glow: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.35), NumberSequenceKeypoint.new(1, size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.35, 0.8)
	e.Speed = NumberRange.new(rise * 0.5, rise)
	e.SpreadAngle = Vector2.new(40, 40)
	e.Acceleration = Vector3.new(0, -rise * 1.6, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.LightInfluence, e.LightEmission = 1 - glow, glow
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = puffHost
	return e
end
local sand = puff(SandConfig.Dry, 1.7, 5, SMOKE, 0)
local powder = puff(Color3.fromRGB(246, 250, 255), 2, 6, SMOKE, 0)
local splash = puff(Color3.fromRGB(226, 246, 250), 1.3, 13, SMOKE, 0.15)

local walked: { [Player]: { at: Vector3, side: number } } = {}
Players.PlayerRemoving:Connect(function(p: Player)
	walked[p] = nil
end)
local function walk(p: Player, eye: Vector3)
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum or (root.Position - eye).Magnitude > S.Near then
		return
	end
	local mem = walked[p]
	if not mem then
		mem = { at = root.Position, side = 1 }
		walked[p] = mem
	end
	local move = (root.Position - mem.at) * Vector3.new(1, 0, 1)
	if move.Magnitude < S.Every then
		return
	end
	mem.at = root.Position
	mem.side = -mem.side
	local floor = hum.FloorMaterial
	local wet = floor == Enum.Material.Mud
	local snow = SNOW[floor] == true
	if (floor ~= Enum.Material.Sand and not wet and not snow) or move.Magnitude > 30 then
		return
	end
	local dir = move.Unit
	local foot = root.Position - Vector3.new(0, root.Size.Y / 2 * (if hum.RigType == Enum.HumanoidRigType.R6 then 3 else 1) + hum.HipHeight, 0)
	local spot = foot + Vector3.new(-dir.Z, 0, dir.X) * mem.side * 0.55 * root.Size.X / 2
	local fast = root.AssemblyLinearVelocity.Magnitude > 20
	puffHost.CFrame = CFrame.new(foot + Vector3.new(0, 0.2, 0))
	if not snow and foot.Y < SeaConfig.Water + SeaWaves.Rise * 0.5 + 0.2 then
		splash:Emit(if fast then 9 else 4) -- pisando na água rasa
		return
	end
	local ray = RaycastParams.new()
	ray.FilterDescendantsInstances = { char :: Instance, folder }
	ray.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(spot + Vector3.new(0, 2, 0), Vector3.new(0, -5, 0), ray)
	if hit then
		local up = hit.Normal
		local ahead = (dir - up * dir:Dot(up)).Unit
		stamp(CFrame.fromMatrix(hit.Position + up * 0.015, ahead:Cross(up), up, -ahead), wet, root.Size.X / 2, snow)
	end
	if snow then
		powder:Emit(if fast then 7 else 2)
	elseif fast and not wet then
		sand:Emit(5)
	end
end

--------------------------------------------------------------------------------
-- BRILHO DO SOL NA ÁGUA: faíscas entre a câmera e o sol
--------------------------------------------------------------------------------
local glintHost = ghost("BrilhoDoSol", Vector3.new(170, 0.2, 240))
glintHost.Transparency = 1
glintHost.Parent = folder
local glint = Instance.new("ParticleEmitter")
glint.Texture = STAR
glint.Color = ColorSequence.new(Color3.fromRGB(255, 246, 214))
glint.LightEmission, glint.LightInfluence = 1, 0
glint.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 1.5), NumberSequenceKeypoint.new(1, 0) })
glint.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(1, 1) })
glint.Lifetime = NumberRange.new(0.25, 0.7)
glint.Speed = NumberRange.new(0)
glint.Rotation = NumberRange.new(0, 90)
glint.ZOffset = 1
glint.Rate = 0
glint.Parent = glintHost
local function cloudy(): boolean
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	return clouds ~= nil and clouds.Cover > 0.85
end
local function shine(eye: Vector3)
	local sun = Lighting:GetSunDirection()
	local flat = sun * Vector3.new(1, 0, 1)
	local low = 1 - math.clamp((sun.Y - 0.1) / 0.9, 0, 1) -- sol baixo brilha mais
	local open = eye.Y > SeaConfig.Water + 1 and eye.Y < SeaConfig.Water + 160 and sun.Y > 0.02 and flat.Magnitude > 0.05 and not cloudy()
	glint.Rate = if open then math.floor((30 + 90 * low) * Graphics.Current.Effects) else 0
	if open then
		local mid = Vector3.new(eye.X, SeaConfig.Water + SeaWaves.Rise + 0.5, eye.Z) + flat.Unit * 165
		glintHost.CFrame = CFrame.lookAt(mid, mid + flat.Unit)
	end
end

local nextShine = 0
RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye, now = camera.CFrame.Position, os.clock()
	for _, p in ipairs(Players:GetPlayers()) do
		walk(p, eye)
	end
	for _, item in ipairs(prints) do
		local k = (now - item.born) / item.life
		if k < 1 then
			item.part.Transparency = 0.35 + 0.65 * math.max(0, k - 0.4) / 0.6
		elseif item.born > 0 then
			item.born = 0
			item.part.CFrame = HIDDEN
		end
	end
	if now >= nextShine then
		nextShine = now + 0.5
		shine(eye)
	end
end)
