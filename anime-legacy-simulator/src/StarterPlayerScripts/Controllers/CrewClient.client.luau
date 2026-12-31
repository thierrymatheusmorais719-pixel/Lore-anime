--!strict
-- CrewClient (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > CrewClient
-- O que se vê da Tripulação: a gola e a faixa de cada jogador, as caixas quebrando e o
-- aviso vermelho no chão antes de um inimigo bater. O dano é todo do servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Audio = require(Modules:WaitForChild("Audio"))
local CrewConfig = require(Modules:WaitForChild("CrewConfig"))
local k = require(Modules:WaitForChild("Vfx")).kit :: any
local CrewEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CrewEffect") :: RemoteEvent
local V, rgb = Vector3.new, Color3.fromRGB
local GOLD, FLOOR = rgb(255, 202, 119), V(0, -2.6, 0)

--------------------------------------------------------------------------------
-- GOLA E FAIXA: as pontas da faixa balançam com o andar
--------------------------------------------------------------------------------
type Scarf = { char: Model, torso: BasePart, tails: { { weld: Weld, base: CFrame, phase: number } } }
local scarves: { [Player]: Scarf } = {}

local function cloth(torso: BasePart, name: string, size: Vector3, color: Color3, at: CFrame, round: boolean): Weld
	local p = Instance.new("Part")
	p.Name = name
	p.Size, p.Color, p.Material = size, color, Enum.Material.Fabric
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, true, false
	if round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = torso, p, at
	weld.Parent = p
	p.Parent = torso
	return weld
end

local function dress(who: Player)
	local char = who.Character
	local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
	scarves[who] = nil
	if not char or not torso or not torso:IsA("BasePart") then
		return
	end
	for _, old in ipairs(torso:GetChildren()) do
		if old.Name == "Gola" then
			old:Destroy()
		end
	end
	local hero = CrewConfig.hero(who:GetAttribute("Hero"))
	local ribbon = CrewConfig.Colors[(who:GetAttribute("Cor") or 1) :: number] or CrewConfig.Colors[1]
	local size = torso.Size
	local dark = hero.Color:Lerp(Color3.new(0, 0, 0), 0.28)
	cloth(torso, "Gola", V(size.X * 0.82, 0.5, size.Z * 1.34), hero.Color, CFrame.new(0, size.Y * 0.47, 0), true)
	cloth(torso, "Gola", V(size.X * 0.92, 0.4, size.Z * 1.5), dark, CFrame.new(0, size.Y * 0.38, 0.02) * CFrame.Angles(0.12, 0, 0.06), true)
	cloth(torso, "Gola", V(0.42, 0.42, 0.36), ribbon, CFrame.new(0.3, size.Y * 0.4, size.Z * 0.66), true) -- nó
	local tails = {}
	for i = 1, 2 do
		local long = 1.5 + i * 0.35
		local base = CFrame.new(0.24 + i * 0.1, size.Y * 0.38, size.Z * 0.62 + i * 0.05) * CFrame.Angles(-0.25, 0, 0.16 * (i * 2 - 3))
		local weld = cloth(torso, "Gola", V(0.36, long, 0.07), if i == 1 then ribbon else ribbon:Lerp(Color3.new(0, 0, 0), 0.35), base, false)
		weld.C1 = CFrame.new(0, long / 2, 0) -- gira pela ponta de cima
		table.insert(tails, { weld = weld, base = base, phase = i * 1.4 })
	end
	scarves[who] = { char = char, torso = torso, tails = tails }
end

local function hook(who: Player)
	local function later()
		local char = who.Character
		if char and (char:FindFirstChild("Torso") or char:WaitForChild("UpperTorso", 8)) then
			dress(who)
		end
	end
	who.CharacterAdded:Connect(function()
		task.wait(0.7) -- depois da roupa carregar
		later()
	end)
	who:GetAttributeChangedSignal("Hero"):Connect(later)
	who:GetAttributeChangedSignal("Cor"):Connect(later)
	task.spawn(later)
end
Players.PlayerAdded:Connect(hook)
for _, who in ipairs(Players:GetPlayers()) do
	hook(who)
end
Players.PlayerRemoving:Connect(function(who)
	scarves[who] = nil
end)

RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local now = os.clock()
	for _, s in pairs(scarves) do
		if s.torso.Parent and (s.torso.Position - eye).Magnitude < 70 then
			local pace = math.min(1, s.torso.AssemblyLinearVelocity.Magnitude / 26)
			for _, tail in ipairs(s.tails) do
				local wave = math.sin(now * (2 + pace * 9) + tail.phase) * (0.05 + pace * 0.14)
				tail.weld.C0 = tail.base * CFrame.Angles(-pace * 1.05 + wave, 0, wave * 0.6)
			end
		end
	end
end)

--------------------------------------------------------------------------------
-- EFEITOS
--------------------------------------------------------------------------------
local function line(a: Vector3, b: Vector3, color: Color3, width: number, time: number)
	local d = b - a
	if d.Magnitude > 0.1 then
		k.cutLine((a + b) / 2, d.Unit, d.Magnitude, width, color, time)
	end
end
CrewEffect.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any)
	if kind == "Break" and typeof(a) == "Vector3" and k.visible(a) then
		k.debris(a, 3, 9, 26, 0.9)
		k.sparks(a, GOLD, 9, 25)
		Audio.play("Peso", 0.4, 1.5, a)
	elseif kind == "Claw" and typeof(a) == "Vector3" and typeof(b) == "Vector3" and k.visible(a) then
		k.groundRing(a + FLOOR, rgb(241, 66, 46), c, 0.44, 0.36)
		task.delay(0.33, function()
			line(a + V(0, 2, 0), b - V(0, 1, 0), GOLD, 0.64, 0.24)
		end)
	end
end)
