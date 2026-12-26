--!strict
-- GrassClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > GrassClient
-- Gramado 3D da ilha INTEIRA: quando você entra no jogo ou chega perto de uma ilha, ela é toda plantada de uma vez e fica assim
-- até você ir embora; andando nada nasce nem some. Em volta de você crescem lâminas finas a mais por dentro da relva, e as moitas
-- de perto balançam com o vento e deitam quando alguém pisa. Existe só na sua tela.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grama = require(Modules:WaitForChild("Grama"))
local Graphics = require(Modules:WaitForChild("Graphics"))

local ARRIVE, LEAVE = 650, 1000 -- distância da beira da ilha em que o gramado é plantado / retirado
local FINE = 58 -- até aqui há lâminas finas; elas saem de dentro da relva nos últimos FADE studs
local FADE = 16
local RUSH, CALM = 0.007, 0.0025 -- segundos por quadro gastos plantando: em volta de você / no resto da ilha
local Olhar = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Olhar"))
local Visao = require(Modules:WaitForChild("Visao"))
local STEP = 1 / 30
local RETRY = 6 -- segundos até conferir de novo os pontos em que o chão ainda não tinha chegado

type Blade = { part: BasePart, tile: Grama.Tile, offset: CFrame, phase: number, fine: BasePart?, fineOffset: CFrame?, tall: number }
type Lawn = { field: Grama.Field, folder: Folder, step: number, rows: { [number]: { [number]: Blade } }, missing: { { number } }, done: boolean, alive: boolean }
local lawns: { [Grama.Field]: Lawn } = {}

local folder = Instance.new("Folder")
folder.Name = "Gramado"
folder.Parent = workspace

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
local function ignore()
	local list: { Instance } = { folder }
	for _, name in ipairs({ "Enemies", "Boats", "Rides", "LocalFx", "TameAnimals", "SeaLife", "Mounts" }) do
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

-- gráficos mais baixos: menos moitas, cada uma maior. O chão continua todo coberto
local function spacing(): number
	local range = Graphics.Current.Range
	return if range >= 1 then 1 elseif range > 0.6 then 1.25 else 1.6
end

local function put(lawn: Lawn, ix: number, iz: number): boolean
	local tile, missed = Grama.tile(ix, iz, lawn.field, params, lawn.step)
	if tile then
		local part, offset = Grama.make(tile, lawn.folder)
		local row = lawn.rows[ix]
		if not row then
			row = {}
			lawn.rows[ix] = row
		end
		row[iz] = { part = part, tile = tile, offset = offset, phase = ix * 0.9 + iz * 0.7, tall = part.Size.Y }
	end
	return missed
end

local spare: { [string]: { BasePart } } = {}
local function store(blade: Blade)
	local fine = blade.fine
	if fine then
		fine.Parent = nil
		local stock = spare[blade.tile.fine] or {}
		spare[blade.tile.fine] = stock
		table.insert(stock, fine)
		blade.fine = nil
	end
end

local function plant(lawn: Lawn)
	local cell = Grama.Cell * lawn.step
	local field = lawn.field
	local camera = workspace.CurrentCamera
	local eye = if camera then Olhar.of(camera) else field.center
	-- começa pelo ponto da ilha mais perto de você e vai abrindo em volta
	local rel = (eye - field.center) * Vector3.new(1, 0, 1)
	if rel.Magnitude > field.radius then
		rel = rel.Unit * field.radius
	end
	local x0, z0 = math.floor((field.center.X + rel.X) / cell), math.floor((field.center.Z + rel.Z) / cell)
	local clock = os.clock()
	local n = math.ceil((field.radius + rel.Magnitude) / cell)
	for ring = 0, n do
		local budget = if ring * cell < 180 then RUSH else CALM
		for i = -ring, ring do
			for k = -ring, ring, if math.abs(i) == ring then 1 else math.max(1, ring * 2) do
				local ix, iz = x0 + i, z0 + k
				local dx, dz = (ix + 0.5) * cell - field.center.X, (iz + 0.5) * cell - field.center.Z
				if dx * dx + dz * dz <= field.radius * field.radius then
					if put(lawn, ix, iz) then
						table.insert(lawn.missing, { ix, iz })
					end
					if os.clock() - clock > budget then
						task.wait()
						if not lawn.alive then
							return
						end
						clock = os.clock()
					end
				end
			end
		end
	end
	lawn.done = true
	-- pontos em que o chão ainda não tinha chegado (StreamingEnabled): tenta de novo algumas vezes
	for _ = 1, 10 do
		if #lawn.missing == 0 then
			return
		end
		task.wait(RETRY)
		if not lawn.alive then
			return
		end
		local again = lawn.missing
		lawn.missing = {}
		clock = os.clock()
		for _, spot in ipairs(again) do
			if put(lawn, spot[1], spot[2]) then
				table.insert(lawn.missing, spot)
			end
			if os.clock() - clock > CALM then
				task.wait()
				if not lawn.alive then
					return
				end
				clock = os.clock()
			end
		end
	end
end

local function clear(field: Grama.Field)
	local lawn = lawns[field]
	lawns[field] = nil
	lawn.alive = false
	for _, row in pairs(lawn.rows) do
		for _, blade in pairs(row) do
			store(blade)
		end
	end
	lawn.folder:Destroy()
end

local ready = false
task.spawn(function()
	if not Grama.load() then
		folder:Destroy()
		return
	end
	ready = true
	local wanted, since = spacing(), os.clock()
	while true do
		local camera = workspace.CurrentCamera
		if camera then
			ignore()
			local eye = Olhar.of(camera)
			local now = spacing()
			if now ~= wanted then
				wanted, since = now, os.clock()
			end
			for _, field in ipairs(Grama.Fields) do
				local gap = ((eye - field.center) * Vector3.new(1, 0, 1)).Magnitude - field.radius
				local lawn = lawns[field]
				if lawn and (gap > LEAVE or (lawn.step ~= wanted and os.clock() - since > 6)) then -- os gráficos mudaram e ficaram assim
					clear(field)
					lawn = nil :: any
				end
				if not lawn and gap < ARRIVE then
					local home = Instance.new("Folder")
					home.Name = "Relva"
					home.Parent = folder
					local new: Lawn = { field = field, folder = home, step = wanted, rows = {}, missing = {}, done = false, alive = true }
					lawns[field] = new
					task.spawn(plant, new)
				end
			end
		end
		task.wait(0.5)
	end
end)

local clock, waited = 0, 0
RunService.Heartbeat:Connect(function(dt: number)
	clock += dt
	waited += dt
	local camera = workspace.CurrentCamera
	if waited < STEP or not camera or not ready then
		return
	end
	waited %= STEP
	local eye = Olhar.of(camera)
	local feet: { Vector3 } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - eye).Magnitude < 90 then
			table.insert(feet, root.Position)
		end
	end
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	Visao.look(camera, Visao.Slow)
	local reach = FINE * math.min(1, Graphics.Current.Range)
	for field, lawn in pairs(lawns) do
		if ((eye - field.center) * Vector3.new(1, 0, 1)).Magnitude > field.radius + reach + 20 or eye.Y < field.bottom - 40 then
			continue
		end
		local cell = Grama.Cell * lawn.step
		local x0, z0, n = math.floor(eye.X / cell), math.floor(eye.Z / cell), math.ceil(reach / cell) + 2
		for i = -n, n do
			local row = lawn.rows[x0 + i]
			for k = -n, if row then n else -n - 1 do
				local blade = row[z0 + k]
				if not blade then
					continue
				end
				local rest = blade.tile.frame
				local away = (rest.Position - eye).Magnitude
				if away > reach then
					store(blade)
					if away > reach + cell * 2 then
						continue
					end
				elseif not blade.fine then
					local stock = spare[blade.tile.fine]
					blade.fine, blade.fineOffset = Grama.fine(blade.tile, lawn.folder, stock and table.remove(stock))
				end
				if not Visao.sees(rest.Position, cell + 6) then
					continue -- atrás da câmera o capim espera
				end
				local gust = math.sin(clock * 1.6 - blade.phase) * 0.7 + math.sin(clock * 3.7 + blade.phase * 1.9) * 0.3
				gust *= math.clamp((reach + 6 - away) / 14, 0, 1) -- o vento vai parando na divisa, sem tranco
				local press = 0
				for _, foot in ipairs(feet) do
					local d = foot - rest.Position
					if math.abs(d.Y) < 5 then
						press = math.max(press, 1 - math.sqrt(d.X * d.X + d.Z * d.Z) / 5)
					end
				end
				local bent = rest * CFrame.new(gust * 0.07, -0.45 * math.max(press, 0), gust * 0.05) * CFrame.Angles(gust * 0.012, 0, gust * 0.016)
				table.insert(parts, blade.part)
				table.insert(frames, bent * blade.offset)
				local fine = blade.fine
				if fine then
					local buried = math.clamp((away - (reach - FADE)) / FADE, 0, 1) -- longe fica enterrada; sobe conforme você chega
					table.insert(parts, fine)
					table.insert(frames, bent * CFrame.new(0, -fine.Size.Y * buried, 0) * (blade.fineOffset :: CFrame))
				end
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
