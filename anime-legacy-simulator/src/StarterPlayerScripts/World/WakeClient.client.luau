--!strict
-- WakeClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > WakeClient
-- Rastro dos barcos na água, como na vida real: dois braços de espuma em V que saem da proa e se abrem, e no meio a
-- água revirada da popa, que fica para trás e some aos poucos. É uma fita 3D que lembra por onde o barco passou e
-- acompanha as ondas (SeaWaves). Sem permissão de malhas, ficam só as partículas do OceanClient.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BoatConfig = require(Modules:WaitForChild("BoatConfig"))
local FoamTexture = require(Modules:WaitForChild("FoamTexture"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))

local WATER = SeaConfig.Water
local ROWS, COLS = 46, 13 -- comprimento x largura da fita
local STEP = 7 -- studs entre duas lembranças do caminho
local LIFE = 11 -- segundos até a espuma sumir
local OPEN = 0.21 -- quanto o V abre por stud
local BOX = Vector3.new(720, 40, 720)
local MAX_BOATS, RANGE = 3, 650 -- só os barcos mais perto têm rastro 3D
local TILE = 74

type Mark = { x: number, z: number, side: Vector3, power: number, born: number, along: number }
type Wake = { chassis: BasePart, cfg: BoatConfig.Boat, mesh: any, part: MeshPart, ids: { number }, alphaIds: { number }, uvIds: { number },
	points: { Vector3 }, alphas: { number }, uvs: { Vector2 }, marks: { Mark }, last: Vector3, speed: number, idle: boolean }
local wakes: { [Instance]: Wake } = {}
local failed = false

local function build(boat: Instance, chassis: BasePart): Wake
	local mesh: any = AssetService:CreateEditableMesh()
	if not mesh then
		error("o Roblox não liberou a criação de malhas")
	end
	local ids, alphaIds, uvIds = table.create(ROWS * COLS), table.create(ROWS * COLS), table.create(ROWS * COLS)
	local points, alphas, uvs = table.create(ROWS * COLS), table.create(ROWS * COLS), table.create(ROWS * COLS)
	local up = mesh:AddNormal(Vector3.yAxis)
	for i = 1, ROWS * COLS do
		-- os dois primeiros pontos marcam os cantos da caixa: a malha nasce no tamanho certo
		points[i] = if i == 1 then -BOX / 2 elseif i == 2 then BOX / 2 else Vector3.zero
		alphas[i], uvs[i] = 0, Vector2.zero
		ids[i], alphaIds[i], uvIds[i] = mesh:AddVertex(points[i]), mesh:AddColor(Color3.new(1, 1, 1), 0), mesh:AddUV(Vector2.zero)
	end
	for r = 1, ROWS - 1 do
		for c = 1, COLS - 1 do
			local a = (r - 1) * COLS + c
			local b, d, e = a + 1, a + COLS, a + COLS + 1
			-- colunas da esquerda para a direita e linhas da proa para trás: virado para cima
			for _, t in ipairs({ { a, d, b }, { b, d, e } }) do
				local face = mesh:AddTriangle(ids[t[1]], ids[t[2]], ids[t[3]])
				mesh:SetFaceNormals(face, { up, up, up })
				mesh:SetFaceColors(face, { alphaIds[t[1]], alphaIds[t[2]], alphaIds[t[3]] })
				mesh:SetFaceUVs(face, { uvIds[t[1]], uvIds[t[2]], uvIds[t[3]] })
			end
		end
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	if not part then
		error("o Roblox não criou a MeshPart")
	end
	part.Name = "BoatWake"
	part.Size = BOX
	part.TextureContent = FoamTexture.get()
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = 0.02
	part.Anchored, part.CastShadow = true, false
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	return { chassis = chassis, cfg = BoatConfig.get(boat), mesh = mesh, part = part, ids = ids, alphaIds = alphaIds, uvIds = uvIds, points = points, alphas = alphas, uvs = uvs,
		marks = {}, last = chassis.Position, speed = 0, idle = true }
end

-- lugar de cada coluna (de -1 a 1 da metade da largura) e quanta espuma ela tem
local function shape(w: Wake, from: Vector3, now: number, eye: Vector3)
	local L, W = w.cfg.Length, w.cfg.Width
	local center = Vector3.new(from.X, WATER, from.Z)
	local marks = w.marks
	local count = #marks
	local head = marks[count].along
	for r = 1, ROWS do
		local mark = marks[math.max(1, count - r + 1)]
		local d = head - mark.along -- quanto o barco já andou desde ali
		local age = now - mark.born
		local fade = math.clamp(1 - age / LIFE, 0, 1) * mark.power
		if r > count - 1 or r == ROWS then
			fade = 0 -- a ponta mais velha some sem corte
		end
		local open = W * 0.24 + math.min(d, 260) * OPEN + math.min(1, d / 10) * W * 0.24
		local churn = math.min(W * (0.36 + age * 0.05), open * 0.62)
		local arm = 1.6 + d * 0.018 -- grossura do braço
		local far = math.sqrt((mark.x - eye.X) ^ 2 + (mark.z - eye.Z) ^ 2)
		local lift = 0.22 + far * 0.004
		local stern = math.clamp((d - L * 0.72) / 10, 0, 1) -- a água só se revira depois da popa
		local armFoam = fade * math.exp(-d / 210) * 1.5
		local boil = fade * stern * (0.45 + 0.95 * math.exp(-(d - L) / 110))
		for c = 1, COLS do
			local side = if c < 7 then -1 else 1
			local k = math.abs(c - 7)
			local off, alpha, raise
			if k == 0 then
				off, alpha, raise = 0, boil, -0.05
			elseif k == 1 then
				off, alpha, raise = churn * 0.6, boil, 0.1
			elseif k == 2 then
				off, alpha, raise = churn, boil * 0.45, 0.05
			elseif k == 3 then
				off, alpha, raise = math.max(churn * 1.15, open - arm * 2.6), fade * 0.06, 0
			elseif k == 4 then
				off, alpha, raise = open - arm * 0.9, armFoam * 0.75, 0.35
			elseif k == 5 then
				off, alpha, raise = open, armFoam, 0.7
			else
				off, alpha, raise = open + arm * 0.8, 0, 0
			end
			off = math.max(off, 0) * side
			local x, z = mark.x + mark.side.X * off, mark.z + mark.side.Z * off
			local crest = raise * fade * math.exp(-d / 90) * math.min(1.6, W / 8.4)
			local n = (r - 1) * COLS + c
			w.points[n] = Vector3.new(x - center.X, math.max(SeaWaves.height(x, z, now), 0.35) + lift + 0.4 + crest, z - center.Z)
			w.alphas[n] = math.clamp(alpha, 0, 1)
			w.uvs[n] = Vector2.new(off / TILE, mark.along / TILE)
		end
	end
	w.mesh:BatchSetValues(w.ids, w.points)
	w.mesh:BatchSetValues(w.alphaIds, w.alphas)
	w.mesh:BatchSetValues(w.uvIds, w.uvs)
	w.part.CFrame = CFrame.new(center)
	w.part.Parent = workspace
end

local function update(w: Wake, dt: number, now: number, eye: Vector3)
	local chassis = w.chassis
	local p = chassis.Position
	local flat = Vector3.new(1, 0, 1)
	local speed = ((p - w.last) * flat).Magnitude / math.max(dt, 1 / 240)
	w.last = p
	if speed > 700 then
		table.clear(w.marks) -- mudou de lugar de repente
		speed = 0
	end
	w.speed += (speed - w.speed) * math.min(1, dt * 5)
	local look = chassis.CFrame.LookVector * flat
	look = if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis
	local bow = p + look * w.cfg.Length * 0.44
	local power = if chassis.Anchored then 0 else math.clamp((w.speed - 6) / (w.cfg.MaxSpeed * 0.7), 0, 1)
	local marks = w.marks
	while marks[1] and now - marks[1].born > LIFE + 1 do
		table.remove(marks, 1)
	end
	local side = Vector3.new(-look.Z, 0, look.X)
	local top, before = marks[#marks], marks[#marks - 1]
	if top and before then -- a última lembrança anda junto com a proa até completar o passo
		local moved = math.sqrt((bow.X - before.x) ^ 2 + (bow.Z - before.z) ^ 2)
		top.x, top.z, top.side, top.power, top.born, top.along = bow.X, bow.Z, side, power, now, before.along + moved
		if moved >= STEP then
			table.insert(marks, { x = bow.X, z = bow.Z, side = side, power = power, born = now, along = top.along + 0.01 })
			if #marks > ROWS + 1 then
				table.remove(marks, 1)
			end
		end
	elseif power > 0 then
		local along = if top then top.along else 0
		for i = 0, 1 do
			table.insert(marks, { x = bow.X, z = bow.Z, side = side, power = power, born = now, along = along + i * 0.01 })
		end
	end
	if chassis.Anchored and #marks == 1 then
		table.clear(marks)
	end
	if #marks < 3 then
		w.part.Parent = nil
		return
	end
	shape(w, p, now, eye)
end

local turn = 0
local passed = 0
RunService.RenderStepped:Connect(function(dt: number)
	passed += dt
	turn += 1
	if turn % 2 == 1 or failed or not SeaWaves.On then
		return
	end
	local camera = workspace.CurrentCamera
	local folder = workspace:FindFirstChild("Boats")
	if not camera or not folder then
		return
	end
	local step, eye = passed, camera.CFrame.Position
	passed = 0
	local active = 0
	for boat, w in pairs(wakes) do
		if not boat.Parent or (w.chassis.Anchored and #w.marks == 0) then -- sumiu ou parou: libera a vaga para outro barco
			w.part:Destroy()
			w.mesh:Destroy()
			wakes[boat] = nil
		else
			active += 1
		end
	end
	local now = workspace:GetServerTimeNow()
	for _, boat in ipairs(folder:GetChildren()) do
		local chassis = boat:FindFirstChild("Chassis")
		if chassis and chassis:IsA("BasePart") then
			local close = (chassis.Position - eye).Magnitude < RANGE
			local w = wakes[boat]
			if not w and close and not chassis.Anchored and active < MAX_BOATS then
				local ok, result = pcall(build, boat, chassis)
				if not ok then
					failed = true
					warn("Rastro 3D desligado: " .. tostring(result))
					return
				end
				w = result
				wakes[boat] = w
				active += 1
			end
			if w then
				if close then
					update(w, step, now, eye)
				else
					w.part.Parent = nil
					w.last = chassis.Position
				end
			end
		end
	end
end)
