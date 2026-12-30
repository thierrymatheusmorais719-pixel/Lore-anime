-- Simulador de servidor Roblox (para tools/run_tests.py --sim).
-- Roda o código REAL de src/server sobre:
--   * relógio virtual + agendador de task.spawn/wait/delay/defer
--   * serviços em memória: Players, RunService, DataStoreService (serializa como JSON),
--     MessagingService, HttpService, PathfindingService (sempre sem caminho => usa a alternativa)
--   * física mínima: AlignPosition e Humanoid:MoveTo movem o modelo; Raycast acerta o chão das ilhas
-- NÃO simula: colisão entre peças, renderização, cliente, rede real.

local V3, C3, Inst, CFm = __MOCK_V3, __MOCK_C3, __MOCK_INST, __MOCK_CF
SIM = { now = 0, base = 1800000000, queue = {}, heartbeat = {}, errors = {}, warnings = {}, align = {}, humanoids = {}, outbox = {}, kicked = {} }

-------------------------------------------------------------------------------
-- Agendador
-------------------------------------------------------------------------------
local function pushQueue(item)
	table.insert(SIM.queue, item)
end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		local msg = debug.traceback(co, tostring(err))
		table.insert(SIM.errors, msg)
		print("[ERRO NO SERVIDOR] " .. msg)
	end
end
local simTask = {}
function simTask.spawn(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	resume(co, ...)
	return co
end
function simTask.defer(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	pushQueue({ t = SIM.now, co = co, args = table.pack(...) })
	return co
end
function simTask.delay(t, f, ...)
	local co = coroutine.create(f)
	pushQueue({ t = SIM.now + (t or 0), co = co, args = table.pack(...) })
	return co
end
function simTask.wait(t)
	local co = coroutine.running()
	assert(co and coroutine.isyieldable(), "task.wait fora de corrotina")
	local start = SIM.now
	pushQueue({ t = SIM.now + (t or 1 / 60), co = co, args = table.pack() })
	coroutine.yield()
	return SIM.now - start
end
function simTask.cancel() end
SIM.task = simTask
SIM.os = {
	clock = function()
		return SIM.now
	end,
	time = function()
		return SIM.base + math.floor(SIM.now)
	end,
	date = os.date,
	difftime = os.difftime,
}

-------------------------------------------------------------------------------
-- Sinais
-------------------------------------------------------------------------------
local function Signal()
	local s = { _conns = {} }
	function s:Connect(fn)
		local c = { fn = fn, connected = true }
		function c:Disconnect()
			c.connected = false
		end
		table.insert(s._conns, c)
		return c
	end
	s.Once = s.Connect
	function s:Fire(...)
		for _, c in ipairs(table.clone(s._conns)) do
			if c.connected then
				simTask.spawn(c.fn, ...)
			end
		end
	end
	function s:Wait()
		return nil
	end
	return s
end
SIM.Signal = Signal

local SIGNALS = {
	Event = true, Running = true, ChildAdded = true, ChildRemoved = true, DescendantAdded = true, DescendantRemoving = true, Destroying = true, AncestryChanged = true, Triggered = true, PromptButtonHoldBegan = true, PromptButtonHoldEnded = true, OnServerEvent = true,
	CharacterAdded = true, CharacterRemoving = true, CharacterAppearanceLoaded = true, HealthChanged = true, Changed = true, Touched = true, Died = true,
	OnClientEvent = true, TouchTapInWorld = true, Activated = true, MouseButton1Click = true, InputBegan = true, InputEnded = true, JumpRequest = true, PromptShown = true, PromptHidden = true, MouseEnter = true, SelectionGained = true, SelectionLost = true, MouseLeave = true, MouseButton1Down = true, MouseButton1Up = true,
}
local CLASS_METHODS = {}
__MOCK_INDEX_HOOK = function(t, k)
	if SIGNALS[k] then
		local s = Signal()
		t._props[k] = s
		return s
	end
	local cm = CLASS_METHODS[t._props.ClassName]
	if cm and cm[k] then
		return cm[k]
	end
	return nil
end
function Inst.GetAttributeChangedSignal(self, name)
	self._attrSignals = self._attrSignals or {}
	local s = self._attrSignals[name]
	if not s then
		s = Signal()
		self._attrSignals[name] = s
	end
	return s
end
function Inst.GetPropertyChangedSignal(self, name)
	self._propSignals = self._propSignals or {}
	self._propSignals[name] = self._propSignals[name] or Signal()
	return self._propSignals[name]
end
local origSetAttr = Inst.SetAttribute
function Inst.SetAttribute(self, k, v)
	origSetAttr(self, k, v)
	local s = self._attrSignals and self._attrSignals[k]
	if s then
		s:Fire()
	end
end

-------------------------------------------------------------------------------
-- Classes com comportamento
-------------------------------------------------------------------------------
__MOCK_ON_NEW = function(t, cls)
	if cls == "Humanoid" then
		t._props.Health = 100
		t._props.MaxHealth = 100
		t._props.WalkSpeed = 16
		t._props.MoveDirection = Vector3.zero
		t._props.HipHeight = 2
		table.insert(SIM.humanoids, t)
	elseif cls == "VehicleSeat" then
		t._props.ThrottleFloat, t._props.SteerFloat, t._props.Anchored = 0, 0, false
	elseif cls == "AlignPosition" then
		t._props.MaxVelocity = 1e9
		table.insert(SIM.align, t)
	elseif cls == "Part" or cls == "WedgePart" or cls == "SpawnLocation" then
		t._props.Anchored = false
	end
end
SIM.classMethods = CLASS_METHODS
CLASS_METHODS.Part = { GetMass = function(self)
	local physical = self.CustomPhysicalProperties
	return self.Size.X * self.Size.Y * self.Size.Z * (physical and physical[1] or 0.7)
end }
-- assentos: Sit prende o Humanoid; SIM.stand solta (como Humanoid.Sit = false no Roblox)
local function occupy(seat, humanoid)
	seat._props.Occupant = humanoid
	if seat._propSignals and seat._propSignals.Occupant then
		seat._propSignals.Occupant:Fire()
	end
end
local SEAT = { Sit = function(self, humanoid)
	if not self._props.Occupant and not humanoid._props.SeatPart then
		humanoid._props.SeatPart = self
		occupy(self, humanoid)
	end
end }
CLASS_METHODS.Seat, CLASS_METHODS.VehicleSeat = SEAT, SEAT
function SIM.stand(humanoid)
	local seat = humanoid._props.SeatPart
	if seat then
		humanoid._props.SeatPart = nil
		occupy(seat, nil)
	end
end
CLASS_METHODS.Humanoid = {
	MoveTo = function(self, pos)
		if pos.X ~= pos.X or pos.Y ~= pos.Y or pos.Z ~= pos.Z then
			error("Humanoid:MoveTo com NaN: " .. tostring(pos.X) .. "," .. tostring(pos.Y) .. "," .. tostring(pos.Z), 2)
		end
		self._props._moveTarget = pos
	end,
	TakeDamage = function(self, n)
		self._props.Health = math.max(0, self._props.Health - n)
		local s = rawget(self._props, "HealthChanged")
		if s then
			s:Fire(self._props.Health)
		end
	end,
	SetStateEnabled = function() end,
	GetState = function()
		return Enum.HumanoidStateType.Running
	end,
}
CLASS_METHODS.RemoteEvent = {
	-- registra cada envio em SIM.outbox[player] = { remote, args, t }; o cliente simulado recebe ao vivo
	FireClient = function(self, player, ...)
		local args = table.pack(...)
		for i = 1, args.n do
			SIM.checkRemote(args[i], "FireClient " .. self.Name)
		end
		local box = SIM.outbox[player]
		if not box then
			box = {}
			SIM.outbox[player] = box
		end
		table.insert(box, { remote = self.Name, args = args, t = SIM.now })
		if SIM.localPlayer == player then
			self.OnClientEvent:Fire(...)
		end
	end,
	FireAllClients = function(self, ...)
		for _, p in ipairs(SIM.players) do
			CLASS_METHODS.RemoteEvent.FireClient(self, p, ...)
		end
	end,
	FireServer = function(self, ...)
		self.OnServerEvent:Fire(SIM.localPlayer, ...)
	end,
}
CLASS_METHODS.ParticleEmitter = { Emit = function() end, Clear = function() end }
CLASS_METHODS.RemoteFunction = {
	InvokeServer = function(self, ...)
		return self.OnServerInvoke(SIM.localPlayer, ...)
	end,
}
CLASS_METHODS.Camera = {
	ScreenPointToRay = function(self, x, y)
		return { Origin = self.CFrame.p, Direction = Vector3.new(0, -1, 0) }
	end,
	ScreenPointToRay = function(self, x, y)
		return { Origin = self.CFrame.p, Direction = Vector3.new(0, -1, 0) }
	end,
}
SIM.terrainFills = {}
SIM.voxels = {}
Region3 = { new = function(a, b)
	return { min = a, max = b }
end }
SIM.terrainColors = {}
CLASS_METHODS.Terrain = {
	FillCylinder = function(_, cf, height, radius, mat)
		table.insert(SIM.terrainFills, { kind = "cyl", cf = cf, h = height, r = radius, m = mat.Name })
	end,
	FillBall = function(_, center, radius, mat)
		table.insert(SIM.terrainFills, { kind = "ball", cf = CFrame.new(center), r = radius, m = mat.Name })
	end,
	FillBlock = function(_, cf, size, mat)
		table.insert(SIM.terrainFills, { kind = "block", cf = cf, size = size, m = mat.Name })
	end,
	-- confere as regras do Roblox e guarda o resultado (SIM.voxels) para os testes
	WriteVoxelChannels = function(_, region, res, channels)
		local size = region.max - region.min
		local lx, ly, lz = size.X / 4, size.Y / 4, size.Z / 4
		assert(res == 4 and region.min.X % 4 == 0 and region.min.Y % 4 == 0 and region.min.Z % 4 == 0, "WriteVoxelChannels: região fora da grade de 4 studs")
		assert(lx * ly * lz <= 4194304, "WriteVoxelChannels: região grande demais")
		for name, grid in pairs(channels) do
			assert(name == "SolidMaterial" or name == "SolidOccupancy" or name == "LiquidOccupancy", "canal desconhecido: " .. name)
			assert(#grid == lx and #grid[1] == ly and #grid[lx][ly] == lz, "WriteVoxelChannels: tabela com tamanho errado")
		end
		table.insert(SIM.voxels, { min = region.min, max = region.max, layers = ly, channels = channels })
	end,
	-- devolve o que SIM.ground (função x, z -> altura) diz, ou o último pedaço escrito com a mesma região
	ReadVoxelChannels = function(_, region, res, ids)
		local size = region.max - region.min
		assert(res == 4 and region.min.X % 4 == 0 and region.min.Y % 4 == 0 and region.min.Z % 4 == 0, "ReadVoxelChannels: região fora da grade")
		local out = { Size = size / 4 }
		for _, id in ipairs(ids) do
			out[id] = {}
			for i = 1, size.X / 4 do
				out[id][i] = {}
				for j = 1, size.Y / 4 do
					local row = {}
					for k = 1, size.Z / 4 do
						local h = SIM.ground and SIM.ground(region.min.X + i * 4 - 2, region.min.Z + k * 4 - 2) or 0
						local fill = math.clamp((h - region.min.Y - (j - 1) * 4) / 4, 0, 1)
						row[k] = if id == "SolidOccupancy" then fill elseif id == "SolidMaterial" then (if fill > 0 then Enum.Material.Grass else Enum.Material.Air) else 0
					end
					out[id][i][j] = row
				end
			end
		end
		return out
	end,
	SetMaterialColor = function(_, mat, color)
		SIM.terrainColors[mat.Name] = color
	end,
	Clear = function() end,
}
local function makeCharacter(p)
	local char = Instance.new("Model")
	char.Name = p.Name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.CFrame = CFrame.new(0, 3, 14)
	root.Parent = char
	char.PrimaryPart = root
	local hum = Instance.new("Humanoid")
	hum.Name = "Humanoid"
	hum.Parent = char
	char.Parent = workspace
	return char
end
SIM.makeCharacter = makeCharacter
CLASS_METHODS.Player = {
	Kick = function(self, msg)
		SIM.kicked[self] = msg
	end,
	LoadCharacter = function(self)
		if self.Character then
			self.Character:Destroy()
		end
		local char = makeCharacter(self)
		self.Character = char
		local hum = char:FindFirstChildOfClass("Humanoid")
		if SIM.tough ~= false and hum then
			hum.MaxHealth, hum.Health = 1e6, 1e6 -- os inimigos batem: nos testes que não medem isso o jogador aguenta
		end
		SIM.loads = (SIM.loads or 0) + 1
		self.CharacterAdded:Fire(char)
	end,
}

-- Checa se um valor pode atravessar um RemoteEvent (sem tabelas mistas, sem funções).
function SIM.checkRemote(v, where, depth)
	depth = depth or 0
	local tv = type(v)
	if tv == "function" or tv == "thread" then
		error("valor não enviável por remote em " .. where)
	end
	if tv ~= "table" or getmetatable(v) ~= nil then
		return
	end
	assert(depth < 40, "tabela profunda demais em " .. where)
	local hasNum, hasStr = false, false
	for k, x in pairs(v) do
		if type(k) == "number" then
			hasNum = true
		elseif type(k) == "string" then
			hasStr = true
		else
			error("chave inválida em " .. where)
		end
		SIM.checkRemote(x, where, depth + 1)
	end
	if hasNum and hasStr then
		error("tabela mista (array + dicionário) não atravessa remotes: " .. where)
	end
end

-------------------------------------------------------------------------------
-- Serviços
-------------------------------------------------------------------------------
local function service(cls)
	local s = Instance.new(cls)
	s.Name = cls
	return s
end
workspace = Instance.new("Workspace")
workspace.Name = "Workspace"
-- caixa alinhada, só nos cais e nos barcos (é o que os scripts perguntam)
function workspace.GetPartBoundsInRadius()
	return {}
end
function workspace.GetPartBoundsInBox(_, cf, size, params)
	local found = {}
	local filter = params and params.FilterDescendantsInstances
	if SIM.boxAll and filter then -- sim_cratera: caixas alinhadas contra todas as peças das pastas pedidas
		for _, root in ipairs(filter) do
			for _, p in ipairs(root:GetDescendants()) do
				if p:IsA("BasePart") and (p.CanQuery ~= false or params.BruteForceAllSlow) then
					local d, h = p.Position - cf.Position, p.Size / 2
					local wide = if p.Shape == Enum.PartType.Cylinder then Vector3.new(h.Y, h.X, h.Z) else h
					if math.abs(d.X) < size.X / 2 + wide.X and math.abs(d.Y) < size.Y / 2 + wide.Y and math.abs(d.Z) < size.Z / 2 + wide.Z then
						table.insert(found, p)
					end
				end
			end
		end
		return found
	end
	if filter and filter[1] and filter[1] == workspace:FindFirstChild("Enemies") then -- Hitbox: caixa girada contra as peças dos inimigos
		for _, p in ipairs(filter[1]:GetDescendants()) do
			if p:IsA("BasePart") and p.CanQuery ~= false then
				local d, r = cf:PointToObjectSpace(p.Position), math.min(p.Size.X, p.Size.Y, p.Size.Z) / 2
				if math.abs(d.X) < size.X / 2 + r and math.abs(d.Y) < size.Y / 2 + r and math.abs(d.Z) < size.Z / 2 + r then
					table.insert(found, p)
				end
			end
		end
		return found
	end
	local docks = workspace:FindFirstChild("Sea") and workspace.Sea:FindFirstChild("Docks")
	for _, root in ipairs({ docks or false, workspace:FindFirstChild("Boats") or false }) do
		for _, p in ipairs(root and root:GetDescendants() or {}) do
			if p:IsA("BasePart") then
				local d, r = p.Position - cf.Position, p.Size.Magnitude / 2
				if math.abs(d.X) < size.X / 2 + r and math.abs(d.Y) < size.Y / 2 + r and math.abs(d.Z) < size.Z / 2 + r then
					table.insert(found, p)
				end
			end
		end
	end
	return found
end
function workspace.BulkMoveTo(_, parts, cframes)
	assert(#parts == #cframes, "BulkMoveTo: listas de tamanhos diferentes")
	for i, p in ipairs(parts) do
		p.CFrame = cframes[i]
	end
end
local terrain = Instance.new("Terrain")
terrain.Name = "Terrain"
terrain.Parent = workspace
SIM.groundPlanes = {}
workspace.Gravity = 196.2
workspace:SetAttribute("SeaTerrainBuilt", true) -- só o sim_sea.luau desenha o terreno (o resto fica mais rápido)
function workspace.GetServerTimeNow()
	return SIM.base + SIM.now
end
function workspace.Raycast(_, origin, dir, _params)
	if dir.Y >= 0 then
		return nil
	end
	for _, g in ipairs(SIM.groundPlanes) do
		local t = (g.y - origin.Y) / dir.Y
		if t >= 0 and t <= 1 then
			local hit = origin + dir * t
			local d = ((hit - g.center) * Vector3.new(1, 0, 1)).Magnitude
			if d <= g.radius then
				return { Position = hit, Instance = terrain, Normal = Vector3.new(0, 1, 0), Material = Enum.Material.Grass, Distance = t * dir.Magnitude }
			end
		end
	end
	return nil
end
function workspace.Blockcast() -- o simulador não tem paredes; o teste que precisa de uma põe a dele
	return nil
end

local Players = service("Players")
Players.PlayerAdded = Signal()
Players.PlayerRemoving = Signal()
SIM.players = {}
function Players.GetPlayers()
	return table.clone(SIM.players)
end
function Players.GetPlayerByUserId(_, userId)
	for _, p in ipairs(SIM.players) do
		if p.UserId == userId then
			return p
		end
	end
	return nil
end

local RunService = service("RunService")
RunService.Heartbeat = { Connect = function(_, fn)
	table.insert(SIM.heartbeat, fn)
	return { Disconnect = function() end }
end }
RunService.Stepped = { Connect = function(_, fn)
	local alive = true
	table.insert(SIM.heartbeat, function(dt)
		if alive then
			fn(SIM.now, dt)
		end
	end)
	return { Disconnect = function()
		alive = false
	end }
end }
function RunService.IsStudio()
	return false
end
function RunService.IsServer()
	return true
end
function RunService.IsClient()
	return false
end

local DataStoreService = service("DataStoreService")
SIM.stores = {}
local function encode(v, path)
	local tv = type(v)
	if tv == "table" then
		assert(getmetatable(v) == nil, "DataStore não salva " .. path .. " (tipo do Roblox)")
		local out = {}
		local hasNum, hasStr = false, false
		for k, x in pairs(v) do
			if type(k) == "number" then
				hasNum = true
			else
				assert(type(k) == "string", "chave inválida em " .. path)
				hasStr = true
			end
			out[k] = encode(x, path .. "." .. tostring(k))
		end
		assert(not (hasNum and hasStr), "tabela mista não é salva corretamente pelo DataStore: " .. path)
		return out
	end
	assert(tv == "string" or tv == "number" or tv == "boolean" or v == nil, "DataStore não salva " .. tv .. " em " .. path)
	if tv == "number" then
		assert(v == v and v ~= math.huge and v ~= -math.huge, "número inválido em " .. path)
	end
	return v
end
SIM.encode = encode
function DataStoreService.GetDataStore(_, name)
	local store = SIM.stores[name]
	if store then
		return store
	end
	store = { data = {}, writes = 0 }
	function store.GetAsync(self, key)
		return self.data[key] and encode(self.data[key], key)
	end
	function store.UpdateAsync(self, key, fn)
		local current = self.data[key] and encode(self.data[key], key)
		local new = fn(current)
		if new ~= nil then
			self.data[key] = encode(new, key)
			self.writes += 1
		end
		return new
	end
	SIM.stores[name] = store
	return store
end

local MessagingService = service("MessagingService")
SIM.subs = {}
function MessagingService.PublishAsync(_, topic, data)
	SIM.checkRemote(data, "MessagingService")
	for _, cb in ipairs(SIM.subs[topic] or {}) do
		simTask.defer(cb, { Data = data, Sent = SIM.now })
	end
	SIM.published = (SIM.published or 0) + 1
end
function MessagingService.SubscribeAsync(_, topic, cb)
	SIM.subs[topic] = SIM.subs[topic] or {}
	table.insert(SIM.subs[topic], cb)
end

local HttpService = service("HttpService")
local guid = 0
function HttpService.GenerateGUID()
	guid += 1
	return string.format("guid-%06d", guid)
end
function HttpService.JSONEncode(_, v)
	return tostring(v)
end

local PathfindingService = service("PathfindingService")
function PathfindingService.CreatePath()
	return {
		Status = Enum.PathStatus.NoPath,
		ComputeAsync = function(self)
			self.Status = Enum.PathStatus.NoPath
		end,
		GetWaypoints = function()
			return {}
		end,
	}
end

local ReplicatedStorage = service("ReplicatedStorage")
__MOCK_WAIT_HOOK = nil
-- AssetService/EditableMesh (malhas dos pets): guarda a geometria e confere índices e faces
local services_AssetService
SIM.meshStats = { meshes = 0, tris = 0, verts = 0, badFaces = 0 }
do
	local asset = service("AssetService")
	asset.CreateEditableMesh = function()
		local em = { verts = 0, normals = 0, colors = 0, tris = 0, batch = {}, keep = if SIM.keepFaces then {} else nil } -- ids: vértice n, normal 1e6+n, cor 2e6+n
		function em.AddVertex(self, p)
			assert(typeof(p) == "Vector3" or (type(p) == "table" and p.X ~= nil), "AddVertex: posição inválida")
			self.verts += 1
			return self.verts
		end
		function em.AddNormal(self, n)
			self.normals += 1
			return 1e6 + self.normals
		end
		function em.AddColor(self, c, a)
			assert(c ~= nil and a ~= nil, "AddColor: cor/alfa")
			self.colors += 1
			return 2e6 + self.colors
		end
		function em.AddTriangle(self, a, b, c)
			if not (a and b and c) or a > self.verts or b > self.verts or c > self.verts or a == b or b == c or a == c then
				SIM.meshStats.badFaces += 1
			end
			self.tris += 1
			if self.keep then
				table.insert(self.keep, { a, b, c })
			end
			return self.tris
		end
		function em.Destroy() end
		function em.AddUV(self, uv)
			self.uvs = (self.uvs or 0) + 1
			return 3e6 + self.uvs
		end
		function em.SetFaceUVs(self, f, ids)
			assert(#ids == 3 and ids[1] // 1e6 == 3, "SetFaceUVs: 3 UVs")
		end
		function em.BatchSetValues(self, ids, values)
			assert(#ids == #values and #ids > 0, "BatchSetValues: tamanhos diferentes")
			local kind = ids[1] // 1e6
			if self.verts > 3000 then
				SIM.lastMesh = self -- a malha animada (o mar)
			else
				SIM.wakeMesh = self -- o rastro do barco
			end
			local limit = kind * 1e6 + ({ [0] = self.verts, self.normals, self.colors, self.uvs })[kind]
			for i = 1, #ids, 97 do
				assert(ids[i] // 1e6 == kind and ids[i] <= limit and values[i] ~= nil, "BatchSetValues: id ou valor inválido")
			end
			self.batch[({ [0] = "points", "normals", if type(values[1]) == "number" then "alphas" else "colors", "uvs" })[kind]] = table.clone(values) -- o Roblox copia os valores nesta hora
		end
		function em.SetFaceNormals(self, f, ids)
			assert(#ids == 3 and ids[1] // 1e6 == 1, "SetFaceNormals: 3 normais")
		end
		function em.SetFaceColors(self, f, ids)
			assert(#ids == 3 and ids[1] // 1e6 == 2, "SetFaceColors: 3 cores")
		end
		SIM.meshStats.meshes += 1
		return em
	end
	asset.CreateMeshPartAsync = function(_, content, _opts)
		local em = content and content.Object
		assert(em and em.tris and em.tris > 0, "CreateMeshPartAsync: malha vazia")
		SIM.meshStats.tris += em.tris
		SIM.meshStats.verts += em.verts
		local mp = Instance.new("MeshPart")
		mp:SetAttribute("__tris", em.tris)
		em.part = mp
		SIM.meshOf = SIM.meshOf or {}
		SIM.meshOf[mp] = em
		return mp
	end
	asset.CreateEditableImage = function(_, options)
		return { Size = options.Size, Destroy = function(self)
			self.gone = true
		end, WritePixelsBuffer = function(self, at, size, pixels)
			assert(not self.gone, "WritePixelsBuffer: imagem destruida")
			assert(buffer.len(pixels) == size.X * size.Y * 4, "WritePixelsBuffer: tamanho errado")
			assert(at.X >= 0 and at.Y >= 0 and at.X + size.X <= self.Size.X and at.Y + size.Y <= self.Size.Y, "WritePixelsBuffer: fora da imagem")
			self.writes = (self.writes or 0) + 1
			if size.X == self.Size.X and size.Y == self.Size.Y then
				self.pixels = pixels
				return
			end
			local whole = buffer.create(self.Size.X * self.Size.Y * 4)
			if self.pixels then
				buffer.copy(whole, 0, self.pixels)
			end
			for j = 0, size.Y - 1 do
				buffer.copy(whole, ((at.Y + j) * self.Size.X + at.X) * 4, pixels, j * size.X * 4, size.X * 4)
			end
			self.pixels = whole
		end }
	end
	asset.CreateSurfaceAppearanceAsync = function(_, maps)
		local look = Instance.new("SurfaceAppearance")
		SIM.lastMaps = maps
		return look
	end
	asset.CreateDataModelContentAsync = function(_, content)
		SIM.meshStats.frozen = (SIM.meshStats.frozen or 0) + 1
		return Enum.CreateContentResult.Success, content
	end
	Font = { new = function(family, weight, style)
		return { Family = family, Weight = weight, Style = style }
	end }
	Content = { none = {}, fromObject = function(o)
		return { Object = o }
	end }
	services_AssetService = asset
end
local services = {
	Players = Players, RunService = RunService, DataStoreService = DataStoreService, MessagingService = MessagingService,
	HttpService = HttpService, PathfindingService = PathfindingService, ReplicatedStorage = ReplicatedStorage, Workspace = workspace,
	TweenService = service("TweenService"), Stats = service("Stats"), Debris = service("Debris"), Lighting = service("Lighting"), SoundService = service("SoundService"), ContentProvider = service("ContentProvider"),
	ServerStorage = service("ServerStorage"), ServerScriptService = service("ServerScriptService"), UserInputService = service("UserInputService"),
	StarterGui = service("StarterGui"), StarterPlayer = service("StarterPlayer"),
	AssetService = services_AssetService,
}
services.GuiService = service("GuiService")
SIM.actions = {} -- ContextActionService: SIM.actions[nome] = { fn, teclas... }
services.ContextActionService = service("ContextActionService")
function services.ContextActionService.BindActionAtPriority(_, name, fn, _touch, _priority, ...)
	SIM.actions[name] = { fn, ... }
end
function services.ContextActionService.UnbindAction(_, name)
	SIM.actions[name] = nil
end
function services.ContextActionService.SetTitle(_, name)
	assert(SIM.actions[name], "SetTitle antes do Bind")
end
services.ContextActionService.SetPosition = services.ContextActionService.SetTitle
services.GuiService.ReducedMotionEnabled = false
services.GuiService.TopbarInset = { Min = Vector2.new(104, 0), Max = Vector2.new(0, 36), Width = 0, Height = 36 } -- Max.X é posto pelo setupClient
function services.StarterGui.SetCoreGuiEnabled(_, kind, on)
	SIM.coreGui = SIM.coreGui or {}
	SIM.coreGui[kind.Name] = on
end
function services.StarterGui.GetCoreGuiEnabled(_, kind)
	return not SIM.coreGui or SIM.coreGui[kind.Name] ~= false
end
services.UserInputService.WindowFocusReleased = Signal()
services.UserInputService.TouchTap = Signal()
function services.UserInputService.GetMouseLocation()
	return Vector2.new(800, 486)
end
function services.GuiService.GetGuiInset()
	return Vector2.new(0, 36), Vector2.new(0, 0)
end
Enum.RenderPriority.Camera.Value = 200
-- a câmera de cinema roda junto com o RenderStepped
SIM.renderSteps = {}
function RunService.BindToRenderStep(_, name, _priority, fn)
	SIM.renderSteps[name] = fn
end
function RunService.UnbindFromRenderStep(_, name)
	SIM.renderSteps[name] = nil
end
table.insert(SIM.heartbeat, function(dt)
	for _, fn in pairs(table.clone(SIM.renderSteps)) do
		fn(dt)
	end
end)
function SIM.registerService(name, inst)
	services[name] = inst
end
-- grupos de colisão (só o registro: a física daqui não usa)
SIM.collision = { groups = {}, off = {} }
services.PhysicsService = {
	IsCollisionGroupRegistered = function(_, name)
		return SIM.collision.groups[name] == true
	end,
	RegisterCollisionGroup = function(_, name)
		SIM.collision.groups[name] = true
	end,
	CollisionGroupSetCollidable = function(_, a, b, on)
		assert(SIM.collision.groups[a] and SIM.collision.groups[b], "grupo de colisão não registrado")
		SIM.collision.off[a .. "/" .. b] = not on
	end,
}
TweenInfo = { new = function(...)
	return { ... }
end }
services.TweenService.Create = function(_, inst, _info, goal)
	return { Play = function()
		for k, v in pairs(goal) do
			inst[k] = v
		end
	end, Cancel = function() end, Completed = Signal() }
end
game = Instance.new("DataModel")
game.CreatorType, game.CreatorId = Enum.CreatorType.User, 0
SIM.keys = {} -- teclas seguradas: SIM.keys[Enum.KeyCode.X] = true
function services.UserInputService.GetFocusedTextBox()
	return nil
end
function services.UserInputService.IsGamepadButtonDown()
	return false
end
function services.UserInputService.IsKeyDown(_, key)
	return SIM.keys[key] == true
end
services.TextService = service("TextService")
services.ProximityPromptService = service("ProximityPromptService")
services.TextChatService = service("TextChatService")
function services.TextService.FilterStringAsync(_, text, _userId)
	return { GetNonChatStringForBroadcastAsync = function()
		return (text:gsub("palavrao", "####"))
	end }
end
services.GroupService = service("GroupService")
services.MarketplaceService = service("MarketplaceService")
services.MarketplaceService.PromptGamePassPurchaseFinished = Signal()
function services.MarketplaceService.UserOwnsGamePassAsync(_, _userId, id)
	return SIM.passes ~= nil and SIM.passes[id] == true
end
function services.MarketplaceService.PromptGamePassPurchase() end
function services.GroupService.GetGroupsAsync()
	return SIM.groups or {}
end
CLASS_METHODS.BindableEvent = { Fire = function(self, ...)
	self.Event:Fire(...)
end }
game.JobId = "sim-job-1"
-- etiquetas (CollectionService)
do
	local tags, signals, gone = {}, {}, {}
	__MOCK_TAGS = function(inst, copy) -- cópia: mesmas etiquetas, avisadas quando ela já está no lugar. Sem cópia: a peça foi destruída
		for tag, set in pairs(tags) do
			if set[inst] and copy then
				set[copy] = true
				SIM.task.defer(function()
					if signals[tag] and set[copy] and copy:IsDescendantOf(game) then
						signals[tag]:Fire(copy)
					end
				end)
			elseif set[inst] then
				set[inst] = nil
				if gone[tag] then
					gone[tag]:Fire(inst)
				end
			end
		end
	end
	services.CollectionService = {
		AddTag = function(_, inst, tag)
			tags[tag] = tags[tag] or {}
			if not tags[tag][inst] then
				tags[tag][inst] = true
				if signals[tag] then
					signals[tag]:Fire(inst)
				end
			end
		end,
		HasTag = function(_, inst, tag)
			return tags[tag] ~= nil and tags[tag][inst] == true
		end,
		GetTagged = function(_, tag)
			local list = {}
			for inst in pairs(tags[tag] or {}) do
				table.insert(list, inst)
			end
			return list
		end,
		GetInstanceAddedSignal = function(_, tag)
			signals[tag] = signals[tag] or Signal()
			return signals[tag]
		end,
		GetInstanceRemovedSignal = function(_, tag)
			gone[tag] = gone[tag] or Signal()
			return gone[tag]
		end,
	}
end
-- a loja: SIM.loja[id] = função que devolve o modelo; sem isso a compra falha, como no Roblox sem permissão
services.AssetService = services.AssetService or service("AssetService")
function services.AssetService.LoadAssetAsync(_, id)
	local make = SIM.loja and SIM.loja[id]
	assert(make, "sem permissão para carregar o modelo " .. id)
	return make()
end
function game.GetService(_, name)
	local s = services[name]
	assert(s, "serviço não simulado: " .. name)
	return s
end
function game.BindToClose(_, fn)
	SIM.onClose = fn
end

-------------------------------------------------------------------------------
-- Tipos utilitários
-------------------------------------------------------------------------------
PhysicalProperties = { new = function(...)
	return { ... }
end }
RaycastParams = { new = function()
	return {}
end }
OverlapParams = { new = function()
	return {}
end }
Random = { new = function(seed)
	local state = (seed or 12345) % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	local r = {}
	function r.NextNumber(_, a, b)
		state = (state * 48271) % 2147483647
		local x = (state - 1) / 2147483646
		if a then
			return a + (b - a) * x
		end
		return x
	end
	function r.NextUnitVector(self)
		local y, t = self:NextNumber(-1, 1), self:NextNumber(0, 2 * math.pi)
		local k = math.sqrt(1 - y * y)
		return Vector3.new(k * math.cos(t), y, k * math.sin(t))
	end
	function r.NextInteger(self, a, b)
		return math.floor(self:NextNumber(a, b + 1 - 1e-9))
	end
	return r
end }
SIM.typeof = function(v)
	if type(v) == "table" then
		local mt = getmetatable(v)
		if mt == Inst then
			return "Instance"
		elseif mt == V3 then
			return "Vector3"
		elseif mt == C3 then
			return "Color3"
		elseif mt == CFm then
			return "CFrame"
		end
	end
	return typeof(v)
end
SIM.warn = function(...)
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, tostring((select(i, ...))))
	end
	table.insert(SIM.warnings, table.concat(parts, " "))
end

-------------------------------------------------------------------------------
-- Física mínima + passo de simulação
-------------------------------------------------------------------------------
local function modelOf(part)
	local p = part
	while p and p._props.ClassName ~= "Model" do
		p = p._props.Parent
	end
	return p
end
local function moveModel(model, root, newPos)
	local cfr = root.CFrame
	local target = cfr.Rotation + newPos
	if model then
		model:PivotTo(target)
	else
		root.CFrame = target
	end
end
local function nanCheck(where)
	for _, h in ipairs(SIM.humanoids) do
		local m = h.Parent
		local r = m and m:FindFirstChild("HumanoidRootPart")
		if r and not rawget(SIM, "nanReported") then
			local p = r.Position
			local rr = r.CFrame.r
			local bad = p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z
			for i = 1, 9 do
				if rr[i] ~= rr[i] then
					bad = true
				end
			end
			if bad then
				SIM.nanReported = true
				table.insert(SIM.errors, "NaN em " .. tostring(m.Name))
				print("[NaN] detectado " .. where .. " em " .. tostring(m.Name) .. " estado=" .. tostring(m:GetAttribute("State")) .. " acao=" .. tostring(m:GetAttribute("Action")))
			end
		end
	end
end
SIM.nanCheck = nanCheck
local function physics(dt)
	nanCheck("antes da física")
	for i = #SIM.align, 1, -1 do
		local a = SIM.align[i]
		local att = a.Attachment0
		local part = att and att.Parent
		if a._destroyed or not part or part._destroyed then
			table.remove(SIM.align, i)
		elseif a.Position then
			local model = modelOf(part)
			if model and model.Parent then
				local delta = a.Position - part.Position
				local step = math.min(delta.Magnitude, (a.MaxVelocity or 1e9) * dt)
				if step > 1e-4 then
					moveModel(model, model.PrimaryPart or part, (model.PrimaryPart or part).Position + delta.Unit * step)
				end
			end
		end
	end
	for i = #SIM.humanoids, 1, -1 do
		local h = SIM.humanoids[i]
		local model = h.Parent
		if h._destroyed or not model then
			table.remove(SIM.humanoids, i)
		else
			local root = model:FindFirstChild("HumanoidRootPart")
			local target = h._props._moveTarget
			if root and target and model.Parent then
				local flat = (target - root.Position) * Vector3.new(1, 0, 1)
				local step = math.min(flat.Magnitude, h.WalkSpeed * dt)
				if step > 1e-4 then
					moveModel(model, root, root.Position + flat.Unit * step)
				end
			end
		end
	end
end

-- Avança a simulação em passos de `dt` até completar `seconds`.
function SIM.run(seconds, dt)
	dt = dt or 1 / 30
	local stop = SIM.now + seconds
	while SIM.now < stop - 1e-9 do
		SIM.now += dt
		for _, fn in ipairs(SIM.heartbeat) do
			local ok, err = pcall(fn, dt)
			if not ok then
				table.insert(SIM.errors, "Heartbeat: " .. tostring(err))
				print("[ERRO HEARTBEAT] " .. tostring(err))
			end
		end
		physics(dt)
		nanCheck("depois da física")
		-- acorda o que venceu (em ordem de tempo)
		local guard = 0
		while true do
			guard += 1
			local best, bi = nil, nil
			for i, it in ipairs(SIM.queue) do
				if it.t <= SIM.now and (not best or it.t < best.t) then
					best, bi = it, i
				end
			end
			if not best or guard > 5000 then
				break
			end
			table.remove(SIM.queue, bi)
			resume(best.co, table.unpack(best.args, 1, best.args.n))
		end
	end
end

-- Jogador simulado com personagem (HumanoidRootPart + Humanoid).
function SIM.addPlayer(name, userId)
	local p = Instance.new("Player")
	p.Name = name
	p.DisplayName = name
	p.UserId = userId
	p.HasAppearanceLoaded = function() -- no simulador o corpo já nasce vestido
		return true
	end
	p.CameraMinZoomDistance, p.CameraMaxZoomDistance = 0.5, 128 -- padrão do Roblox
	p.Parent = Players
	table.insert(SIM.players, p)
	Players.PlayerAdded:Fire(p) -- o servidor chama LoadCharacter (CharacterAutoLoads = false)
	return p
end
function SIM.removePlayer(p)
	Players.PlayerRemoving:Fire(p)
	local i = table.find(SIM.players, p)
	if i then
		table.remove(SIM.players, i)
	end
	if p.Character then
		p.Character:Destroy()
	end
	p.Parent = nil
end
function SIM.teleport(p, pos)
	p.Character:PivotTo(CFrame.new(pos))
end
-- mensagens enviadas a um jogador por um remote (lista de argumentos empacotados)
function SIM.messages(p, remote)
	local out = {}
	for _, m in ipairs(SIM.outbox[p] or {}) do
		if remote == nil or m.remote == remote then
			table.insert(out, m.args)
		end
	end
	return out
end
function SIM.clearMessages(p)
	SIM.outbox[p] = {}
end
