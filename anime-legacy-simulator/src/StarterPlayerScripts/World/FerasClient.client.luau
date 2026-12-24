--!strict
-- FerasClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > FerasClient
-- Desenha as feras da floresta (inimigos com o atributo Beast) em volta da caixa invisível que o servidor move, e os bichos
-- mansos do Bosque: raposas, esquilos e corujas que passeiam e fogem de quem chega perto. Só o que está perto é montado.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BeastConfig = require(Modules:WaitForChild("BeastConfig"))
local BirdPose = require(Modules:WaitForChild("BirdPose"))
local LandPose = require(Modules:WaitForChild("LandPose"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaPose = require(Modules:WaitForChild("SeaPose"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))

local FLAT = Vector3.new(1, 0, 1)
local HOME = SeaConfig.get(BeastConfig.Home) :: SeaConfig.Isle

-- inclina o bicho junto com o morro. at = ponto no chão; longo = distância entre as patas da frente e as de trás
local function stand(at: Vector3, look: Vector3, long: number, pitch: number, dt: number): (CFrame, number)
	local x, z = at.X - HOME.Center.X, at.Z - HOME.Center.Z
	local want = 0
	if x * x + z * z < HOME.Radius * HOME.Radius * 1.4 then
		local ahead = SeaTerrain.ground(HOME, x + look.X * long, z + look.Z * long)
		local behind = SeaTerrain.ground(HOME, x - look.X * long, z - look.Z * long)
		want = math.clamp(math.atan2(ahead - behind, long * 2), -0.5, 0.5)
	end
	pitch += (want - pitch) * (1 - math.exp(-dt * 7))
	return CFrame.lookAt(at, at + look) * CFrame.Angles(pitch, 0, 0), pitch
end

--------------------------------------------------------------------------------
-- FERAS (inimigos)
--------------------------------------------------------------------------------
type View = { root: BasePart, beast: BeastConfig.Beast, foot: number, rig: SeaPose.Rig?, last: Vector3, speed: number, pitch: number, look: Vector3, fell: number }
local views: { [Model]: View } = {}

local function drop(model: Model)
	local view = views[model]
	views[model] = nil
	if view and view.rig then
		SeaPose.destroy(view.rig)
	end
end

local function raise(model: Model, root: BasePart, beast: BeastConfig.Beast)
	local view: View = { root = root, beast = beast, foot = (model:GetAttribute("Foot") or 3) :: number, rig = nil, last = root.Position, speed = 0, pitch = 0, look = root.CFrame.LookVector, fell = 0 }
	views[model] = view
	task.spawn(function()
		local rig = SeaPose.new(beast.Species, beast.Size, model) -- dentro do modelo: o brilho de fúria do boss pega nele
		if views[model] == view then
			view.rig = rig
		else
			SeaPose.destroy(rig)
		end
	end)
end

local WIND = 0.62 -- parte do golpe em que a pancada acontece (LandPose)
local function prowl(model: Model, view: View, rig: SeaPose.Rig, dt: number, now: number)
	local p = view.root.Position
	local moved = ((p - view.last) * FLAT).Magnitude / math.max(dt, 1 / 240)
	view.last = p
	view.speed += (math.min(moved, 60) - view.speed) * math.min(1, dt * 8)
	local flat = view.root.CFrame.LookVector * FLAT
	if flat.Magnitude > 0.1 then
		view.look = (view.look:Lerp(flat.Unit, math.min(1, dt * 9)) * FLAT).Unit
	end
	local cf
	cf, view.pitch = stand(p - Vector3.new(0, view.foot, 0), view.look, 3.4 * view.beast.Size, view.pitch, dt)
	local act: LandPose.Act = {}
	local hit, slam = model:GetAttribute("Windup"), model:GetAttribute("Slam")
	if type(slam) == "number" and slam - now < 1.6 and now - slam < 0.1 then
		act.slam = math.clamp(1 - (slam - now) / 1.6, 0, 1)
	elseif type(hit) == "number" and hit - now < 0.6 and now - hit < 0.4 then -- 0,55 s de aviso e 0,35 s voltando
		act.strike = if now < hit then WIND * (1 - (hit - now) / 0.55) else WIND + (1 - WIND) * (now - hit) / 0.35
	end
	if model:GetAttribute("Alive") == false then
		view.fell += dt / 0.55
		act.fall = math.min(view.fell, 1)
	end
	LandPose.step(rig, cf, dt, view.speed, act)
end

--------------------------------------------------------------------------------
-- BICHOS MANSOS
--------------------------------------------------------------------------------
type Tame = { kind: BeastConfig.Tame, rig: SeaPose.Rig?, home: Vector3, at: Vector3, yaw: number, pitch: number, speed: number, goal: Vector3?, rest: number, scare: number, height: number }
local tame: { Tame } = {}
local out = false -- estão montados?
local folder = Instance.new("Folder")
folder.Name = "TameAnimals"
folder.Parent = workspace

local function groundAt(p: Vector3): Vector3
	return Vector3.new(p.X, SeaTerrain.ground(HOME, p.X - HOME.Center.X, p.Z - HOME.Center.Z), p.Z)
end
local function free(p: Vector3): boolean -- em terra seca e longe das tocas das feras
	if p.Y < SeaConfig.Water + 4 then
		return false
	end
	for _, camp in ipairs(HOME.Camps) do
		if ((p - HOME.Center - Vector3.new(camp.X, 0, camp.Z)) * FLAT).Magnitude < camp.R + 34 then
			return false
		end
	end
	return true
end

local function settle()
	out = true
	local random = Random.new(11)
	for species, kind in pairs(BeastConfig.Tame) do
		for _ = 1, kind.Count do
			local spot: Vector3? = nil
			for _ = 1, 40 do
				local a, r = random:NextNumber(0, math.pi * 2), HOME.Radius * math.sqrt(random:NextNumber(0.02, 0.7))
				local p = groundAt(HOME.Center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
				if free(p) then
					spot = p
					break
				end
			end
			if spot then
				local one: Tame = { kind = kind, rig = nil, home = spot, at = spot, yaw = random:NextNumber(0, 6.28), pitch = 0, speed = 0, goal = nil, rest = random:NextNumber(0, 4), scare = 0, height = 0 }
				table.insert(tame, one)
				task.spawn(function()
					local rig = SeaPose.new(species, kind.Size, folder)
					if out and table.find(tame, one) then
						one.rig = rig
					else
						SeaPose.destroy(rig)
					end
				end)
			end
		end
	end
end
local function pack()
	out = false
	for _, one in ipairs(tame) do
		if one.rig then
			SeaPose.destroy(one.rig)
		end
	end
	table.clear(tame)
end

local function live(one: Tame, rig: SeaPose.Rig, dt: number, me: Vector3?)
	local kind = one.kind
	local gap = if me then (one.at - me) * FLAT else nil
	if gap and gap.Magnitude < kind.Shy and one.scare <= 0 then -- foge para o lado contrário
		one.scare = 2.4
		local away = if gap.Magnitude > 0.1 then gap.Unit else Vector3.xAxis
		local goal = groundAt(one.at + away * (if kind.Flies then 60 else 42) + Vector3.new(math.random(-14, 14), 0, math.random(-14, 14)))
		one.goal = if free(goal) then goal else one.home
	end
	one.scare = math.max(0, one.scare - dt)
	one.rest -= dt
	if not one.goal and one.rest <= 0 and kind.Walk > 0 then -- passeia perto de casa
		local a = math.random() * math.pi * 2
		local goal = groundAt(one.home + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(8, 26))
		one.goal = if free(goal) then goal else nil
		one.rest = 2 + math.random() * 6
	end
	local want, long = 0, 0
	local goal = one.goal
	if goal then
		local rel = (goal - one.at) * FLAT
		long = rel.Magnitude
		if long < 1 then
			one.goal, one.rest = nil, 2 + math.random() * 6
			if kind.Flies then
				one.home = one.at
			end
		else
			want = if kind.Flies or one.scare > 0 or kind.Walk == 0 then kind.Run else kind.Walk
			local turn = (math.atan2(-rel.X, -rel.Z) - one.yaw + math.pi) % (2 * math.pi) - math.pi
			one.yaw += math.clamp(turn, -7 * dt, 7 * dt)
			want *= math.clamp(1.2 - math.abs(turn), 0.15, 1) * math.clamp(long / 3, 0.25, 1)
		end
	end
	one.speed += (want - one.speed) * math.min(1, dt * 5)
	local look = CFrame.Angles(0, one.yaw, 0).LookVector
	if one.speed > 0.05 then
		one.at = groundAt(one.at + look * math.min(one.speed * dt, math.max(long, 0.01)))
	end
	if kind.Flies then
		local up = if one.goal then math.clamp(long * 0.45, 0, 13) else 0
		one.height += (up - one.height) * math.min(1, dt * 1.6)
		BirdPose.step(rig, CFrame.new(one.at + Vector3.new(0, one.height, 0)) * CFrame.Angles(0, one.yaw, 0), dt, one.height / 3)
	else
		local cf
		cf, one.pitch = stand(one.at, look, 1.4 * kind.Size, one.pitch, dt)
		LandPose.step(rig, cf, dt, one.speed, { sit = if one.goal then 0 else math.clamp((4 - one.rest) * 0.5, 0, 1) * math.clamp(one.rest, 0, 1) })
	end
end

--------------------------------------------------------------------------------
local enemies = workspace:WaitForChild("Enemies")
local look = 0
RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye, now = camera.CFrame.Position, workspace:GetServerTimeNow()
	look -= dt
	if look <= 0 then -- duas vezes por segundo: quem entra e quem sai de perto
		look = 0.5
		for _, model in ipairs(enemies:GetChildren()) do
			local beast = BeastConfig.of(model:GetAttribute("Beast"))
			local root = if beast and not views[model :: Model] then model:FindFirstChild("HumanoidRootPart") else nil
			if beast and root and root:IsA("BasePart") and (root.Position - eye).Magnitude < BeastConfig.Show then
				raise(model :: Model, root, beast)
			end
		end
		local near = ((eye - HOME.Center) * FLAT).Magnitude < HOME.Radius + BeastConfig.View
		if near and not out then
			settle()
		elseif not near and out then
			pack()
		end
	end
	local any = false
	for model, view in pairs(views) do
		if not model.Parent or (view.root.Position - eye).Magnitude > BeastConfig.Hide then
			drop(model)
		elseif view.rig then
			prowl(model, view, view.rig, dt, now)
			any = true
		end
	end
	if out then
		local char = game:GetService("Players").LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local me = if root and root:IsA("BasePart") then root.Position else nil
		for _, one in ipairs(tame) do
			if one.rig and (one.at - eye).Magnitude < BeastConfig.Show then
				live(one, one.rig, dt, me)
				any = true
			end
		end
	end
	if any then
		SeaPose.flush()
	end
end)
