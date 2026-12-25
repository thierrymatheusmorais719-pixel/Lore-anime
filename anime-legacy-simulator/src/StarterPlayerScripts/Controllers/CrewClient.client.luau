--!strict
-- CrewClient (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > CrewClient
-- O que se vê da Tripulação: a gola e a faixa de cada jogador, as duas artes (J e U) dos três personagens, as caixas quebrando e o
-- aviso vermelho no chão antes de um inimigo bater. O dano é todo do servidor (Tripulacao.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Audio = require(Modules:WaitForChild("Audio"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local CameraFov = require(Modules:WaitForChild("CameraFov"))
local CrewConfig = require(Modules:WaitForChild("CrewConfig"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local k = require(Modules:WaitForChild("Vfx")).kit :: any
local CrewEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CrewEffect") :: RemoteEvent
local player = Players.LocalPlayer
local V, rgb = Vector3.new, Color3.fromRGB
local GOLD, WHITE, FLOOR = rgb(255, 202, 119), rgb(247, 242, 219), V(0, -2.6, 0)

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
-- ARTES
--------------------------------------------------------------------------------
local function line(a: Vector3, b: Vector3, color: Color3, width: number, time: number)
	local d = b - a
	if d.Magnitude > 0.1 then
		k.cutLine((a + b) / 2, d.Unit, d.Magnitude, width, color, time)
	end
end
local function round(i: number, n: number): Vector3
	local a = 2 * math.pi * i / n
	return V(math.sin(a), 0, math.cos(a))
end

type Burst = (floor: Vector3, center: Vector3, radius: number, tone: Color3, count: number, from: Vector3, to: Vector3) -> ()
local BURST: { Burst } = {
	function(floor, center, radius, tone, count) -- KAORI: domo e coroa de labaredas girando
		k.dome(center, tone, radius, 0.53)
		k.cracks(floor, radius, GOLD, 8, 2)
		for i = 1, count do
			local d = round(i, count)
			k.tongue(floor + d * radius * 0.61, radius * (0.54 + i % 3 * 0.23), d:Cross(Vector3.yAxis) * 9, tone, GOLD, 3.4, 0.65)
		end
	end,
	function(floor, _, radius, tone, count) -- NILO: cristais que rompem o chão em volta
		for i = 1, count do
			local d = round(i, count)
			local at = floor + d * radius * 0.74
			local spike = k.solid(Enum.PartType.Block, Enum.Material.Ice, tone, V(1, 1, 1), CFrame.new(at), 1.18)
			local lean = CFrame.lookAt(Vector3.zero, d) * CFrame.Angles(-0.37, 0, 0.1)
			k.tween(spike, 0.18, { CFrame = CFrame.new(at + V(0, 5, 0)) * lean, Size = V(2.6, 11 + i % 4, 2.7) })
			line(at, at + V(0, 14, 0) - d * 4, WHITE, 0.43, 0.39)
			task.delay(0.67, function()
				if spike.Parent then
					k.tween(spike, 0.42, { Transparency = 1, Size = V(0.2, 2, 0.2) })
				end
			end)
		end
		k.groundRing(floor, WHITE, radius, 0.6, 0.71)
	end,
	function(_, _, _, tone, count, from, to) -- YUNA: raios em fila até o fim da faixa
		local n = math.ceil(count / 3)
		local side = (to - from).Unit:Cross(Vector3.yAxis)
		for i = 1, n do
			local at = from:Lerp(to, i / n)
			k.bolt(at + V(0, 29, 0) + side * 3, at, tone, 0.69, 0.32, 2)
			k.sparks(at, WHITE, 16, 45)
		end
		line(from, to, WHITE, 0.92, 0.32)
	end,
}

local function cast(art: CrewConfig.Art, who: any, from: Vector3, to: Vector3, index: any)
	local hero, n = CrewConfig.hero(index)
	local flat = (to - from) * V(1, 0, 1)
	if flat.Magnitude < 0.1 then
		return
	end
	local dir = flat.Unit
	local _, center, radius = CrewConfig.area(n, art, from, dir)
	local big, mine, tone, time = art.Id == "Final", who == player, hero.Color, art.Delay
	local char = if typeof(who) == "Instance" and who:IsA("Player") then who.Character else nil
	HeroMoves.play(char, function(t)
		local u = math.clamp(t / time, 0, 1)
		return {
			RightShoulder = V(148 - 92 * u, 0, -33 + 64 * u), RightElbow = V(-44 * (1 - u), 0, 0), LeftShoulder = V(75 - 53 * u, 0, 14),
			Waist = V(-8 + 25 * u, -51 + 95 * u, 0), Root = V(0, -12, 0),
		}
	end, time + 0.22, false)
	Audio.play("Skill", 0.54, 0.83, if mine then nil else from)
	k.sigil(from + FLOOR, tone, WHITE, 8, time + 0.36)
	k.light(k.anchor(CFrame.new(from), time + 0.2), tone, 15, time)
	if hero.Shape == "Lane" then
		line(from, to, tone, 0.29, time)
	else
		k.groundRing(center + FLOOR, tone, radius, time, 0.46)
	end
	task.delay(time, function()
		local lite = player:GetAttribute("FxLow") == true
		local count = if lite then 5 elseif big then 14 else 9
		BURST[n](center + FLOOR, center, radius, tone, count, from, to)
		k.burst(center, tone, count, radius * 0.81, 0.49, 0.41, -0.45)
		if not lite then
			k.debris(center + FLOOR, radius * 0.68, 10, 27, 0.9)
		end
		Audio.play("Ultimate", 0.61, 1.1, if mine then nil else center)
		if mine then
			CameraFov.punch(4, 0.32)
			if CameraCine.Tremble then
				CameraCine.Tremble(if big then 0.6 else 0.3, 0.3)
			end
		end
	end)
end

CrewEffect.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any, d: any)
	local art = CrewConfig.art(kind)
	if art then
		if typeof(b) == "Vector3" and typeof(c) == "Vector3" and k.visible(b) then
			cast(art, a, b, c, d)
		end
	elseif kind == "Break" and typeof(a) == "Vector3" and k.visible(a) then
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
