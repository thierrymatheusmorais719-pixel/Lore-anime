--!strict
-- SeaLifeClient (LocalScript) — StarterPlayer > StarterPlayerScripts > SeaLifeClient
-- Bichos do mar em volta da câmera: cardumes que saltam, tartarugas e polvos boiando, baleia que respira e salta, e o
-- desenho dos tubarões (que são inimigos do servidor). Os mansos existem só nesta tela, então não pesam no servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))
local SeaPose = require(Modules:WaitForChild("SeaPose"))
local SeaSplash = require(Modules:WaitForChild("SeaSplash"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))

local WATER = SeaConfig.Water
local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()

local folder = Instance.new("Folder")
folder.Name = "SeaLife"
folder.Parent = workspace

local function surfaceAt(x: number, z: number, now: number): number
	return WATER + (if SeaWaves.On then SeaWaves.height(x, z, now) else 0)
end

--------------------------------------------------------------------------------
-- ANIMAIS MANSOS
--------------------------------------------------------------------------------
type Member = { rig: SeaPose.Rig, side: Vector3, leap: number, wet: boolean }
type Herd = { kind: string, animal: SeaLifeConfig.Animal, members: { Member }, at: Vector3, yaw: number, turn: number, nextTurn: number, clock: number, shores: { any }, gone: boolean }
local herds: { Herd } = {}
local pending: { [string]: number } = {}

local function clearOf(kind: string): (number, number)
	local animal = SeaLifeConfig.Animals[kind]
	return animal.Coast, animal.Far * SeaLifeConfig.Forget
end

local function spawnHerd(kind: string, eye: Vector3)
	local animal = SeaLifeConfig.Animals[kind]
	for _ = 1, 6 do
		local a, d = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(animal.Near, animal.Far)
		local at = Vector3.new(eye.X + math.cos(a) * d, WATER, eye.Z + math.sin(a) * d)
		local reach = animal.Coast + 260
		local shores = SeaTerrain.shoresNear(at.X, at.Z, reach)
		if SeaTerrain.coastDistance(at.X, at.Z, shores) > animal.Coast + 12 and math.abs(at.X) < SeaConfig.Half and math.abs(at.Z) < SeaConfig.Half then
			local members: { Member } = {}
			for i = 1, animal.Group do -- a primeira vez espera a malha ficar pronta
				local rig = SeaPose.new(kind, animal.Size * rng:NextNumber(0.85, 1.15), animal.Joints, folder)
				local spread = if animal.Group > 1 then 4 + math.sqrt(i) * 3.4 else 0
				local b = i * 2.4
				table.insert(members, { rig = rig, side = Vector3.new(math.cos(b) * spread, -rng:NextNumber(0, 2.6), math.sin(b) * spread), leap = rng:NextNumber(0, 1), wet = true })
			end
			table.insert(herds, { kind = kind, animal = animal, members = members, at = at, yaw = rng:NextNumber(0, 6.28), turn = 0, nextTurn = 0, clock = rng:NextNumber(0, 30), shores = shores, gone = false })
			return
		end
	end
end

local function removeHerd(herd: Herd)
	herd.gone = true
	for _, m in ipairs(herd.members) do
		SeaPose.destroy(m.rig)
	end
end

local function steer(herd: Herd, dt: number, now: number, speed: number)
	if now > herd.nextTurn then
		herd.nextTurn = now + rng:NextNumber(3, 8)
		herd.turn = rng:NextNumber(-0.22, 0.22)
	end
	herd.yaw += herd.turn * dt
	local look = CFrame.Angles(0, herd.yaw, 0).LookVector
	local probe = herd.at + look * (18 + speed)
	if SeaTerrain.coastDistance(probe.X, probe.Z, herd.shores) < herd.animal.Coast then
		herd.yaw += dt * 1.6 -- costa à frente: vira
		look = CFrame.Angles(0, herd.yaw, 0).LookVector
	end
	herd.at += look * speed * dt
end

-- cardume: nada junto à superfície e, de tempos em tempos, cada peixe salta para fora d'água
local LEAP_EVERY, LEAP_TIME = 5.5, 1.1
local function moveShoal(herd: Herd, dt: number, now: number)
	steer(herd, dt, now, herd.animal.Speed)
	local frame = CFrame.Angles(0, herd.yaw, 0)
	for _, m in ipairs(herd.members) do
		local offset = frame:VectorToWorldSpace(m.side)
		local x, z = herd.at.X + offset.X, herd.at.Z + offset.Z
		local t = (now / LEAP_EVERY + m.leap * 0.35) % 1 * LEAP_EVERY
		local y, pitch = -1.7 + m.side.Y, 0
		local up = t < LEAP_TIME
		if up then
			local k = t / LEAP_TIME
			y += 4 * k * (1 - k) * (8 + 5 * m.leap)
			pitch = (1 - 2 * k) * 0.95
		end
		local cf = CFrame.new(x, surfaceAt(x, z, now) + y, z) * frame * CFrame.Angles(pitch, 0, 0)
		SeaPose.swim(m.rig, cf, now, if up then 1.3 else 0.5)
		if up == m.wet then -- entrou ou saiu da água
			m.wet = not up
			SeaSplash.at(Vector3.new(x, surfaceAt(x, z, now), z), 1.6, 5)
		end
	end
end

local function moveTurtle(herd: Herd, dt: number, now: number)
	steer(herd, dt, now, herd.animal.Speed)
	herd.clock += dt
	local cycle = herd.clock % 34 -- boia bastante tempo e dá um mergulho curto
	local dive = math.sin(math.clamp((cycle - 24) / 10, 0, 1) * math.pi)
	local y = 0.4 - dive * 9.8
	local pitch = -math.cos(math.clamp((cycle - 24) / 10, 0, 1) * math.pi) * dive * 0.5
	local x, z = herd.at.X, herd.at.Z
	local h, tiltX, tiltZ = 0, 0, 0
	if SeaWaves.On then
		h, tiltX, tiltZ = SeaWaves.float(herd.at, CFrame.Angles(0, herd.yaw, 0).LookVector, 10, 8, now)
	end
	SeaPose.swim(herd.members[1].rig, CFrame.new(x, WATER + h + y, z) * CFrame.Angles(0, herd.yaw, 0) * CFrame.Angles(pitch + tiltX * 0.8, 0, tiltZ * 0.8), now, 0.4)
end

local function moveOctopus(herd: Herd, dt: number, now: number)
	steer(herd, dt, now, herd.animal.Speed)
	local x, z = herd.at.X, herd.at.Z
	local h, tiltX, tiltZ = 0, 0, 0
	if SeaWaves.On then
		h, tiltX, tiltZ = SeaWaves.float(herd.at, CFrame.Angles(0, herd.yaw, 0).LookVector, 16, 16, now)
	end
	local bob = math.sin(now * 1.1) * 0.8 - 1
	SeaPose.swim(herd.members[1].rig, CFrame.new(x, WATER + h + bob, z) * CFrame.Angles(0, herd.yaw, 0) * CFrame.Angles(tiltX * 0.7, 0, tiltZ * 0.7), now, 0.3)
end

-- baleia: ciclo de 40 s — respira duas vezes com o dorso de fora, mergulha mostrando a cauda e volta num salto
local function moveWhale(herd: Herd, dt: number, now: number)
	herd.clock += dt
	local c, before = herd.clock % 40, (herd.clock - dt) % 40
	steer(herd, dt, now, herd.animal.Speed * (if c > 30 then 1.5 else 1))
	local size = herd.members[1].rig.Size
	local y, pitch, roll = 0, 0, 0
	if c < 18 then -- dorso de fora, ondulando
		y = -2.4 * size + math.sin(c / 9 * 2 * math.pi - 1.5) * 1.8 * size
		pitch = math.cos(c / 9 * 2 * math.pi - 1.5) * 0.09
	elseif c < 24 then -- mergulho: a cauda sobe por último
		local k = (c - 18) / 6
		y = -2.4 * size - k * k * 34 * size
		pitch = -math.sin(math.min(1, k * 1.15) * math.pi) * 0.85
	elseif c < 32 then
		y = -36 * size
	else -- salto
		local k = (c - 32) / 8
		local air = math.clamp((k - 0.15) / 0.62, 0, 1)
		y = -36 * size * math.max(0, 1 - k / 0.15) + math.sin(air * math.pi) * 27 * size - 20 * size * (1 - math.sin(air * math.pi)) * (if k < 0.8 then 1 else math.max(0.12, (1 - k) / 0.2))
		pitch = 0.95 * math.cos(air * math.pi) * (if k < 0.8 then 1 else (1 - k) / 0.2 * 0.9)
		roll = math.sin(air * math.pi) * 0.9
	end
	local x, z = herd.at.X, herd.at.Z
	local sea = surfaceAt(x, z, now)
	local cf = CFrame.new(x, sea + y, z) * CFrame.Angles(0, herd.yaw, 0) * CFrame.Angles(pitch, 0, roll)
	SeaPose.swim(herd.members[1].rig, cf, now, if c > 32 then 1 else 0.45)
	local function passed(mark: number): boolean
		return before < mark and c >= mark
	end
	if passed(2.5) or passed(11.5) then
		SeaSplash.blow((cf * CFrame.new(0, 4.4 * size, -14 * size)).Position, size)
	elseif passed(33.4) or passed(38.2) then
		SeaSplash.at(Vector3.new(x, sea, z), 15 * size, 26)
	elseif passed(21) then
		SeaSplash.at((cf * CFrame.new(0, 0, 20 * size)).Position * FLAT + Vector3.new(0, sea, 0), 6 * size, 10)
	end
end

local MOVES: { [string]: (Herd, number, number) -> () } = { Palhaco = moveShoal, Cirurgiao = moveShoal, Tartaruga = moveTurtle, Polvo = moveOctopus, Baleia = moveWhale }

--------------------------------------------------------------------------------
-- TUBARÕES: o servidor diz onde estão dez vezes por segundo; aqui o nado fica liso
--------------------------------------------------------------------------------
type SharkView = { rig: SeaPose.Rig?, cf: CFrame, bites: number, lunge: number, sink: number, busy: boolean }
local sharks: { [Model]: SharkView } = {}
local enemies = workspace:WaitForChild("Enemies")
enemies.ChildRemoved:Connect(function(child)
	local view = sharks[child :: Model]
	sharks[child :: Model] = nil
	if view and view.rig then
		SeaPose.destroy(view.rig)
	end
end)

local function moveShark(model: Model, root: BasePart, eye: Vector3, dt: number, now: number)
	local far = ((root.Position - eye) * FLAT).Magnitude
	local view = sharks[model]
	if not view then
		if far > 520 then
			return
		end
		view = { rig = nil, cf = root.CFrame, bites = (model:GetAttribute("Bites") or 0) :: number, lunge = 0, sink = 0, busy = false }
		sharks[model] = view
	end
	if far > 620 then -- longe demais para ver
		if view.rig then
			SeaPose.destroy(view.rig)
		end
		sharks[model] = nil
		return
	end
	if not view.rig then
		if not view.busy then
			view.busy = true
			task.spawn(function()
				local rig = SeaPose.new("Tubarao", SeaLifeConfig.Shark.Size, SeaLifeConfig.Shark.Joints, folder)
				if sharks[model] == view then
					view.rig = rig
				else
					SeaPose.destroy(rig)
				end
			end)
		end
		return
	end
	view.cf = view.cf:Lerp(root.CFrame, math.min(1, dt * 7))
	local bites = (model:GetAttribute("Bites") or 0) :: number
	if bites ~= view.bites then
		view.bites = bites
		view.lunge = 0.7
		SeaSplash.at(view.cf.Position * FLAT + Vector3.new(0, surfaceAt(view.cf.X, view.cf.Z, now), 0), 6, 14)
	end
	view.lunge = math.max(0, view.lunge - dt)
	local alive = model:GetAttribute("Alive") ~= false
	view.sink = if alive then 0 else view.sink + dt
	local chase = model:GetAttribute("Chase") == true
	local k = math.sin(view.lunge / 0.7 * math.pi)
	local p = view.cf.Position
	local size = SeaLifeConfig.Shark.Size
	-- a barbatana corta a superfície; no bote ele salta com a boca para cima
	local y = surfaceAt(p.X, p.Z, now) - (if chase then 3.6 else 4.6) * size + k * 7 - view.sink * 5
	local cf = CFrame.new(p.X, y, p.Z) * view.cf.Rotation * CFrame.Angles(k * 0.55, 0, math.min(view.sink * 1.6, math.pi)) * CFrame.new(0, 0, -k * 6)
	local rig = view.rig :: SeaPose.Rig
	-- a boca escancara no começo do bote, fecha no fim dele e fica entreaberta na perseguição
	local open = if not alive then 0.25 elseif view.lunge > 0 then math.sin(math.min(1, (view.lunge / 0.7) ^ 1.6 * 1.25) * math.pi / 2) else if chase then 0.3 else 0
	rig.Bite += (open - rig.Bite) * math.min(1, dt * 16)
	SeaPose.swim(rig, cf, now, if not alive then 0 elseif chase then 1.1 else 0.35)
end

--------------------------------------------------------------------------------
-- LAÇO
--------------------------------------------------------------------------------
local nextCheck, smooth = 0, 1 / 60
RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	dt = math.min(dt, 0.1)
	smooth += (dt - smooth) * 0.03
	local eye, now = camera.CFrame.Position, workspace:GetServerTimeNow()
	if now >= nextCheck then
		nextCheck = now + 0.6
		for i = #herds, 1, -1 do
			local _, forget = clearOf(herds[i].kind)
			if ((herds[i].at - eye) * FLAT).Magnitude > forget then
				removeHerd(herds[i])
				table.remove(herds, i)
			end
		end
		local busy = false
		for _, n in pairs(pending) do
			busy = busy or n > 0
		end
		if not busy and eye.Y < WATER + 260 then
			for kind, animal in pairs(SeaLifeConfig.Animals) do
				local have = 0
				for _, herd in ipairs(herds) do
					have += if herd.kind == kind then 1 else 0
				end
				local quota = if smooth > 1 / 28 then math.min(1, animal.Count) else animal.Count -- aparelho lento: menos bichos
				if have < quota then
					pending[kind] = 1 -- um grupo por vez
					task.spawn(function()
						spawnHerd(kind, eye)
						pending[kind] = 0
					end)
					break
				end
			end
		end
	end
	for _, herd in ipairs(herds) do
		MOVES[herd.kind](herd, dt, now)
	end
	for _, model in ipairs(enemies:GetChildren()) do
		if model:GetAttribute("EnemyId") == "Tubarao" and model:IsA("Model") then
			local root = model.PrimaryPart
			if root then
				moveShark(model, root, eye, dt, now)
			end
		end
	end
	SeaPose.flush()
end)
