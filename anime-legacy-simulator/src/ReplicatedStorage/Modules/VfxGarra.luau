--!strict
-- VfxGarra (ModuleScript) — ReplicatedStorage > Modules > VfxGarra
-- A PATADA DE FOGO do clique da forma de Quatro Caudas: o corte de fogo do arquivo do dono do jogo (ReplicatedStorage > Modelos > GarraFogo, feito por tools/modelos), adaptado
-- para garra. As três imagens de corte dele, uma por cima da outra, formam UMA garra; quatro delas lado a lado varrem o ar juntas. As chamas, os riscos e o círculo de faíscas são as
-- partículas do arquivo. O clique é rápido: as peças são reaproveitadas, nada é criado de novo a cada golpe. Só desenho, só no CLIENTE.

local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local kit = require(script.Parent:WaitForChild("Vfx")).kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local clamp, rad = math.clamp, math.rad

local VfxGarra = {}
VfxGarra.Name = "GarraFogo"
local MOST = 8 -- patadas ao mesmo tempo, somando todos os jogadores
local IDLE = 20 -- segundos sem uso até apagar as peças guardadas
-- de baixo para cima: imagem do arquivo, quanto ela gira para as três pontas caírem no mesmo lugar, tamanho e quanto aparece
local LAYERS = { { "New42", 0, 1, 0.35 }, { "New90", 55, 1.04, 1 }, { "New132", 110, 0.98, 1 } }
local HEAD = 160 -- graus entre a ponta grossa da garra e o ângulo zero das imagens
local FINGERS = { { -1.5, 0.86, 0.07 }, { -0.5, 1, 0 }, { 0.5, 1.05, 0.03 }, { 1.5, 0.92, 0.1 } } -- cada garra: lugar, tamanho e atraso
local GLOW = 2.3 -- brilho das garras (no arquivo é 20: num golpe atrás do outro tampava a luta)

type Rig = { home: Model, claws: { BasePart }, labels: { { ImageLabel } }, embers: { { e: ParticleEmitter, count: number, big: boolean } }, spots: { BasePart }, free: number, used: number }
local rigs: { Rig } = {}

-- `from` e `to` = por onde a ponta das garras passa, em graus, para quem olha de trás (0 = direita, 90 = cima); sempre no sentido do relógio. `tilt` = quanto o corte deita (0 = em pé)
export type Swipe = { from: number, to: number, tilt: number }
VfxGarra.Down = { from = 165, to = -62, tilt = 30 } :: Swipe -- de cima, à esquerda, até embaixo, à direita
VfxGarra.Back = { from = 5, to = -215, tilt = 34 } :: Swipe -- a volta: por baixo, da direita para a esquerda, e sobe
VfxGarra.Wide = { from = 200, to = -40, tilt = 58 } :: Swipe -- quase deitada
VfxGarra.Up = { from = -55, to = -285, tilt = 12 } :: Swipe -- em pé, do chão para o alto

local function build(): Rig?
	local model = Modelos.copy(VfxGarra.Name, 2)
	if not model or not model:IsA("Model") then
		return nil
	end
	local pictures: { [string]: ParticleEmitter } = {}
	local rig: Rig = { home = model, claws = {}, labels = {}, embers = {}, spots = {}, free = 0, used = 0 }
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			if d.Rate > 0 then
				table.insert(rig.embers, { e = d, count = d.Rate, big = d.Name == "Circle10" })
			else
				pictures[d.Name] = d
			end
		elseif d:IsA("BasePart") then
			d.CastShadow = false
			table.insert(rig.spots, d)
		end
	end
	for i = 1, #FINGERS do
		local part = Instance.new("Part")
		part.Name, part.Transparency = "GarraFolha", 1
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.CanvasSize, gui.LightInfluence, gui.Brightness, gui.Enabled = Enum.NormalId.Front, Vector2.new(512, 512), 0, GLOW, false
		gui.Parent = part
		local list: { ImageLabel } = {}
		for n, layer in ipairs(LAYERS) do
			local e = pictures[layer[1] :: string]
			if e then
				local l = Instance.new("ImageLabel")
				l.Name, l.Image, l.ImageColor3 = e.Name, e.Texture, e.Color.Keypoints[1].Value
				l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(layer[3] :: number, layer[3] :: number)
				l.Rotation = -(layer[2] :: number) -- na tela o sentido é o do relógio
				l.BackgroundTransparency, l.ZIndex = 1, n
				l:SetAttribute("Cheia", layer[4])
				l.Parent = gui
				list[n] = l
			end
		end
		part.Parent = model
		rig.claws[i], rig.labels[i] = part, list
	end
	return rig
end

local function take(): Rig?
	local now = os.clock()
	for i = #rigs, 1, -1 do
		if not rigs[i].home.Parent then
			table.remove(rigs, i)
		end
	end
	for _, rig in ipairs(rigs) do
		if now >= rig.free then
			return rig
		end
	end
	if #rigs >= MOST then
		return nil
	end
	local rig = build()
	if rig then
		rig.home.Parent = kit.folder()
		table.insert(rigs, rig)
	end
	return rig
end

-- deixa uma patada pronta antes da luta, para a primeira não atrasar
function VfxGarra.preload()
	if #rigs == 0 then
		take()
	end
end

-- UMA PATADA com o meio em `at`, para a frente `dir`. `size` = largura do corte em studs; `heat` = quanto fogo sai junto; `boom` = com o círculo de faíscas grande
function VfxGarra.swipe(at: Vector3, dir: Vector3, size: number, swipe: Swipe, life: number, heat: number?, boom: boolean?): boolean
	if not kit.visible(at) then
		return false
	end
	local rig = take()
	if not rig then
		return false
	end
	local now = os.clock()
	rig.free, rig.used = now + life + 0.3, now
	local flat = V(dir.X, 0, dir.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else V(0, 0, -1)
	-- a frente das imagens fica sempre do lado de quem olha: atrás do dono, na frente de quem está apanhando
	local eye = workspace.CurrentCamera
	local side = if eye and (eye.CFrame.Position - at):Dot(flat) > 0 then 1 else -1
	local t = rad(swipe.tilt)
	local normal = flat * side * math.cos(t) + V(0, math.sin(t), 0)
	local up = flat * -side * math.sin(t) + V(0, math.cos(t), 0)
	local plane = CFrame.fromMatrix(at, up:Cross(-normal), up, -normal)
	local middle = rad((swipe.from + swipe.to) / 2 + 40)
	local comb = V(-math.cos(middle), math.sin(middle), 0) -- para que lado as quatro garras se separam: atravessado ao caminho delas
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for i, finger in ipairs(FINGERS) do
		local wide = size * finger[2]
		rig.claws[i].Size = V(wide, wide, 0.05)
		local gui = rig.claws[i]:FindFirstChildOfClass("SurfaceGui")
		if gui then
			gui.Enabled = true
		end
		parts[i] = rig.claws[i]
	end
	local shown = -1
	local function draw(q: number)
		for i, finger in ipairs(FINGERS) do
			local go = clamp((q - finger[3]) / 0.72, 0, 1)
			go = 1 - (1 - go) ^ 2.4
			local head = swipe.from + (swipe.to - swipe.from) * go
			frames[i] = plane * CF(comb * finger[1] * size * 0.15 + V(0, 0, (i - 2.5) * -0.12)) * ANG(0, 0, -rad(head + HEAD))
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		local see = math.floor(clamp(math.min(q / 0.1 + 0.3, (1 - q) / 0.3), 0, 1) * 8) / 8 -- em oito degraus: mexer na transparência refaz a imagem
		if see ~= shown then
			shown = see
			for _, list in ipairs(rig.labels) do
				for _, l in ipairs(list) do
					l.ImageTransparency = 1 - see * (l:GetAttribute("Cheia") :: number)
				end
			end
		end
	end
	draw(0)
	for _, spot in ipairs(rig.spots) do
		spot.CFrame = CF(at + flat * size * 0.3) * plane.Rotation
	end
	local share = (heat or 1) * math.min(1, Graphics.Current.Effects)
	for _, ember in ipairs(rig.embers) do
		local n = if ember.big then (if boom then 1 else 0) else ember.count * share
		n = math.floor(n + math.random())
		if n > 0 then
			ember.e:Emit(n)
		end
	end
	task.spawn(function()
		while rig.home.Parent do
			local q = (os.clock() - now) / life
			if q >= 1 then
				break
			end
			draw(q)
			task.wait()
		end
		for _, part in ipairs(rig.claws) do
			local gui = part:FindFirstChildOfClass("SurfaceGui")
			if gui then
				gui.Enabled = false
			end
		end
		task.wait(IDLE)
		if os.clock() - rig.used >= IDLE - 0.5 then
			rig.home:Destroy()
		end
	end)
	return true
end

return VfxGarra
