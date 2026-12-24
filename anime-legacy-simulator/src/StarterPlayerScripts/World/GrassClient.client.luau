--!strict
-- GrassClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > GrassClient
-- Gramado 3D em volta da câmera: as moitas nascem à frente e somem atrás, balançam com o vento e deitam quando alguém pisa.
-- Só existe na sua tela e só perto de você. A distância acompanha a opção Gráficos (no Baixo o gramado fica bem curto).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grama = require(Modules:WaitForChild("Grama"))
local Graphics = require(Modules:WaitForChild("Graphics"))

local REACH = 66 -- raio do gramado, em studs
local PER_FRAME = 10 -- quadras novas por quadro
local SWAY_REACH = 42 -- só as moitas de perto balançam
local STEP = 1 / 30
local EMPTY_LIFE = 20 -- segundos até conferir de novo uma quadra sem grama (o chão pode ter chegado depois)

type Blade = { part: BasePart?, rest: CFrame, offset: CFrame, phase: number, born: number }
local tiles: { [number]: { [number]: Blade } } = {}

local folder = Instance.new("Folder")
folder.Name = "Gramado"
folder.Parent = workspace

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
local function ignore()
	local list: { Instance } = { folder }
	for _, name in ipairs({ "Enemies", "Boats", "Rides", "LocalFx", "TameAnimals", "SeaLife" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			table.insert(list, plr.Character)
		end
	end
	params.FilterDescendantsInstances = list
end

local function reachNow(): number
	return REACH * math.min(1, Graphics.Current.Range) ^ 1.5
end

local function sweep(eye: Vector3, reach: number)
	local far = (reach + Grama.Cell * 2) ^ 2
	for ix, row in pairs(tiles) do
		for iz, blade in pairs(row) do
			local dx, dz = (ix + 0.5) * Grama.Cell - eye.X, (iz + 0.5) * Grama.Cell - eye.Z
			if dx * dx + dz * dz > far or (not blade.part and os.clock() - blade.born > EMPTY_LIFE) then
				if blade.part then
					blade.part:Destroy()
				end
				row[iz] = nil
			end
		end
		if next(row) == nil then
			tiles[ix] = nil
		end
	end
end

local function grow(eye: Vector3, reach: number)
	local cell = Grama.Cell
	local x0, z0, n = math.floor(eye.X / cell), math.floor(eye.Z / cell), math.ceil(reach / cell)
	local left = PER_FRAME
	for ring = 0, n do -- de dentro para fora
		for i = -ring, ring do
			for k = -ring, ring do
				if math.max(math.abs(i), math.abs(k)) == ring and (i * i + k * k) * cell * cell <= reach * reach then
					local ix, iz = x0 + i, z0 + k
					local row = tiles[ix]
					if not row then
						row = {}
						tiles[ix] = row
					end
					if not row[iz] then
						local tile = Grama.tile(ix, iz, eye.Y, params)
						local blade: Blade = { part = nil, rest = CFrame.identity, offset = CFrame.identity, phase = ix * 0.9 + iz * 0.7, born = os.clock() }
						if tile then
							blade.part, blade.offset = Grama.make(tile, folder)
							blade.rest = tile.frame
						end
						row[iz] = blade
						left -= 1
						if left <= 0 then
							return
						end
					end
				end
			end
		end
	end
end

task.spawn(function()
	if not Grama.load() then
		folder:Destroy()
		return
	end
	local count = 0
	while true do
		local camera = workspace.CurrentCamera
		if camera then
			local eye = camera.CFrame.Position
			if count % 30 == 0 then
				ignore()
				sweep(eye, reachNow())
			end
			count += 1
			grow(eye, reachNow())
		end
		task.wait()
	end
end)

local clock, waited = 0, 0
RunService.Heartbeat:Connect(function(dt: number)
	clock += dt
	waited += dt
	local camera = workspace.CurrentCamera
	if waited < STEP or not camera then
		return
	end
	waited %= STEP
	local eye = camera.CFrame.Position
	local feet: { Vector3 } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - eye).Magnitude < 90 then
			table.insert(feet, root.Position)
		end
	end
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local cell = Grama.Cell
	local x0, z0, n = math.floor(eye.X / cell), math.floor(eye.Z / cell), math.ceil(math.min(SWAY_REACH, reachNow()) / cell)
	for i = -n, n do
		local row = tiles[x0 + i]
		for k = -n, if row then n else -n - 1 do
			local blade = row[z0 + k]
			local part = blade and blade.part
			if blade and part then
				local gust = math.sin(clock * 1.6 - blade.phase) * 0.7 + math.sin(clock * 3.7 + blade.phase * 1.9) * 0.3
				local press = 0
				for _, foot in ipairs(feet) do
					local d = foot - blade.rest.Position
					if math.abs(d.Y) < 5 then
						press = math.max(press, 1 - math.sqrt(d.X * d.X + d.Z * d.Z) / 5)
					end
				end
				table.insert(parts, part)
				table.insert(frames, blade.rest * CFrame.new(gust * 0.07, -0.45 * math.max(press, 0), gust * 0.05) * CFrame.Angles(gust * 0.012, 0, gust * 0.016) * blade.offset)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
