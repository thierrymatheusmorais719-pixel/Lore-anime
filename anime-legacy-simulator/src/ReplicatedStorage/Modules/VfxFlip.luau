--!strict
--!native
-- VfxFlip (ModuleScript) — ReplicatedStorage > Modules > VfxFlip
-- Efeitos desenhados quadro a quadro, como nos animes: fumaça, fogo, estouro e faísca elétrica, em tons chapados com borda de tinta.
-- As folhas (VfxFolhas) são originais, feitas por tools/vfx/flipbook.py, e viram imagem na hora: não há nada para subir no Roblox.
-- Cada desenho tem duas camadas, o corpo na cor do golpe e o miolo claro, então as mesmas folhas servem para qualquer poder.
-- Se o Roblox não liberar a criação de imagens, `ready` fica falso e os efeitos antigos de partícula continuam valendo.
-- Roda só no CLIENTE.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))

local VfxFlip = {}
export type Options = {
	Size: number, -- largura final, em studs
	Color: Color3, Hot: Color3?, -- corpo e miolo
	Life: number,
	From: number?, -- parte do tamanho em que nasce (padrão 0.6)
	Move: Vector3?, -- para onde corre, em studs, perdendo força
	Turn: number?, Spin: number?, -- graus: inclinação e giro durante a vida
	Alpha: number?, -- transparência (0 = cheio)
	Lit: boolean?, -- fumaça e poeira recebem a luz do lugar
	Front: number?, -- quanto chega perto da câmera, para não afundar no chão
	Delay: number?,
}
local NAMES = { "Estouro", "Fumaca", "Fogo", "Faisca" }
local FRAMES = 16
VfxFlip.Max, VfxFlip.MaxLow = 44, 16

export type Sheet = { body: Content, core: Content, cell: number }
type Slot = { gui: BillboardGui, spot: Attachment, body: ImageLabel, core: ImageLabel, busy: boolean, name: string, from: Vector3, o: Options, age: number, frame: number }
local sheets: { [string]: Sheet } = {}
local slots: { Slot } = {}
local host: Part?
local ready, started = false, false
local paused = 0

local function image(side: number, high: number, pixels: buffer): Content?
	local size = Vector2.new(side, high)
	local ok, made = pcall(function()
		return AssetService:CreateEditableImage({ Size = size })
	end)
	if not ok or not made then
		return nil
	end
	made:WritePixelsBuffer(Vector2.zero, size, pixels)
	return Content.fromObject(made)
end

local function load(name: string): boolean
	local raw = (require :: any)(script.Parent:WaitForChild("VfxFolhas"):WaitForChild(name))
	local data = CarMesh.decode(raw.Data)
	local side: number = raw.Side
	local high: number = raw.High or side
	local body, core = buffer.create(side * high * 4), buffer.create(side * high * 4)
	local at = 0
	for i = 0, raw.Size - 2, 2 do
		local v, count = buffer.readu8(data, i), buffer.readu8(data, i + 1) + 1
		local alpha = v % 16 * 17
		if alpha > 0 then
			local tone = (v // 16) / 15
			local gray = math.floor(math.min(1, tone / 0.62) * 255)
			local light = math.floor(math.clamp((tone - 0.66) / 0.28, 0, 1) * alpha)
			local a, b = gray * 0x010101 + alpha * 0x1000000, 0x00FFFFFF + light * 0x1000000
			for k = at, at + count - 1 do
				buffer.writeu32(body, k * 4, a)
				buffer.writeu32(core, k * 4, b)
			end
		end
		at += count
	end
	local one = image(side, high, body)
	local two = one and image(side, high, core)
	if not one or not two then
		return false
	end
	sheets[name] = { body = one, core = two, cell = side // 4 }
	return true
end

local function layer(parent: Instance, z: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.Size = UDim2.fromScale(1, 1)
	l.ZIndex = z
	l.Parent = parent
	return l
end

local function newSlot(): Slot
	local spot = Instance.new("Attachment")
	spot.Parent = host
	local gui = Instance.new("BillboardGui")
	gui.Name = "Quadro"
	gui.Adornee = spot
	gui.ClipsDescendants = false
	gui.MaxDistance = 420
	gui.Enabled = false
	local s: Slot = { gui = gui, spot = spot, body = layer(gui, 1), core = layer(gui, 2), busy = false, name = "", from = Vector3.zero, o = { Size = 1, Color = Color3.new(1, 1, 1), Life = 1 }, age = 0, frame = -1 }
	gui.Parent = spot
	table.insert(slots, s)
	return s
end

local function step(s: Slot)
	local o = s.o
	if s.age < 0 then
		return
	end
	local t = s.age / o.Life
	if t >= 1 then
		s.busy = false
		s.gui.Enabled = false
		return
	end
	local frame = math.floor(t * FRAMES)
	if frame ~= s.frame then
		s.frame = frame
		local cell = sheets[s.name].cell
		local corner = Vector2.new(frame % 4 * cell, frame // 4 * cell)
		s.body.ImageRectOffset, s.core.ImageRectOffset = corner, corner
		s.gui.Enabled = true
	end
	local ease = 1 - (1 - t) ^ 3
	local from = o.From or 0.6
	local size = o.Size * (from + (1 - from) * ease)
	s.gui.Size = UDim2.fromScale(size, size)
	if o.Move then
		s.spot.Position = s.from + o.Move * ease
	end
	if o.Spin then
		local turn = (o.Turn or 0) + o.Spin * ease
		s.body.Rotation, s.core.Rotation = turn, turn
	end
end

-- monta as imagens aos poucos, sem travar a entrada no jogo
function VfxFlip.start(parent: Instance)
	if started then
		return
	end
	started = true
	local part = Instance.new("Part")
	part.Name = "Quadros"
	part.Size = Vector3.one * 0.1
	part.CFrame = CFrame.identity -- no zero do mapa: a posição do ponto é a posição no mundo
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Parent = parent
	host = part
	task.spawn(function()
		for _, name in ipairs(NAMES) do
			local ok, done = pcall(load, name)
			if not ok or not done then
				return
			end
			task.wait()
		end
		ready = true
		pcall(load, "Aura") -- a aura do Despertar (VfxAura) usa a própria folha
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		if os.clock() < paused then
			return
		end
		for _, s in ipairs(slots) do
			if s.busy then
				s.age += dt
				step(s)
			end
		end
	end)
end

-- uma folha pronta, para quem anima por conta própria; nil enquanto não carregou
function VfxFlip.sheet(name: string): Sheet?
	return sheets[name]
end

function VfxFlip.ready(): boolean
	return ready
end

-- pausa de impacto: os desenhos param junto com quem bateu
function VfxFlip.hold(time: number)
	paused = math.max(paused, os.clock() + time)
end

function VfxFlip.active(): number
	local n = 0
	for _, s in ipairs(slots) do
		if s.busy then
			n += 1
		end
	end
	return n
end

-- devolve falso quando não desenhou (imagem não liberada ou limite cheio)
function VfxFlip.play(name: string, pos: Vector3, o: Options): boolean
	local sheet = sheets[name]
	if not ready or not sheet or o.Life <= 0 then
		return false
	end
	local limit = if Players.LocalPlayer:GetAttribute("FxLow") == true then VfxFlip.MaxLow else VfxFlip.Max
	local free: Slot? = nil
	local used = 0
	for _, s in ipairs(slots) do
		if s.busy then
			used += 1
		elseif not free then
			free = s
		end
	end
	if used >= limit then
		return false
	end
	local s = free or newSlot()
	s.busy, s.name, s.o, s.from, s.age, s.frame = true, name, o, pos, -(o.Delay or 0), -1
	s.spot.Position = pos
	s.gui.LightInfluence = if o.Lit then 1 else 0
	s.gui.StudsOffset = Vector3.new(0, 0, o.Front or 0)
	local cell = Vector2.new(sheet.cell, sheet.cell)
	local turn = o.Turn or math.random(0, 359)
	o.Turn = turn
	for i, l in ipairs({ s.body, s.core }) do
		local content = if i == 1 then sheet.body else sheet.core;
		(l :: any).ImageContent = content
		l.ImageRectSize = cell
		l.ImageColor3 = if i == 1 then o.Color else o.Hot or o.Color:Lerp(Color3.new(1, 1, 1), 0.75)
		l.ImageTransparency = o.Alpha or 0
		l.Rotation = turn
	end
	s.gui:SetAttribute("Folha", name) -- usado pela prévia e pelos testes
	step(s)
	return true
end

return VfxFlip
