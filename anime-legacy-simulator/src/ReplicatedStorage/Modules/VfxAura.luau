--!strict
-- VfxAura (ModuleScript) — ReplicatedStorage > Modules > VfxAura
-- A aura do DESPERTAR em 2.5D, no estilo de anime: labaredas desenhadas quadro a quadro (tons chapados, borda de tinta), em três
-- camadas com profundidade: uma maior e escura lá atrás, a principal logo atrás do corpo e pontas soltas na frente. O desenho é oco
-- no meio, então o personagem nunca fica escondido. Quando ele corre, as labaredas deitam para trás.
-- Só existe enquanto o personagem está desperto. Roda só no CLIENTE.

local Modules = script.Parent
local Graphics = require(Modules:WaitForChild("Graphics"))
local VfxFlip = require(Modules:WaitForChild("VfxFlip"))

local VfxAura = {}
VfxAura.Fps = 12 -- desenho animado: 12 quadros por segundo, não 60
VfxAura.Size = Vector2.new(8, 10.4) -- largura e altura em studs, para um personagem comum
VfxAura.Grow, VfxAura.Fade = 0.28, 0.35 -- segundos para nascer e para sumir
local FRAMES = 8
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

-- fundo > 0 = atrás do corpo. `skip` = quadros de atraso, para as camadas nunca coincidirem
type Style = { deep: number, size: number, alpha: number, skip: number, dark: number, flip: boolean, lean: number }
local STYLES: { Style } = {
	{ deep = 1.3, size = 1, alpha = 0, skip = 0, dark = 0, flip = false, lean = 1 },
	{ deep = 2.6, size = 1.24, alpha = 0.45, skip = 3, dark = 0.35, flip = true, lean = 1.5 },
	{ deep = -1.6, size = 0.92, alpha = 0.62, skip = 5, dark = -0.25, flip = true, lean = 0.6 },
}
type Layer = { gui: BillboardGui, body: ImageLabel, core: ImageLabel, style: Style }
export type Aura = { model: Model, root: BasePart, layers: { Layer }, rim: Highlight, light: PointLight, color: Color3, hot: Color3, age: number, leaving: number?, frame: number, lean: number, scale: number, drawn: boolean }

local function paint(a: Aura)
	for _, l in ipairs(a.layers) do
		local dark = l.style.dark
		l.body.ImageColor3 = if dark >= 0 then a.color:Lerp(BLACK, dark) else a.color:Lerp(WHITE, -dark)
		l.core.ImageColor3 = if dark > 0 then a.color else a.hot
	end
	a.rim.OutlineColor = a.color:Lerp(WHITE, 0.35)
	a.light.Color = a.color
end

-- põe os desenhos quando as folhas ficam prontas; até lá (ou se o Roblox não liberar imagens) ficam o contorno e a luz
local function draw(a: Aura, host: Instance)
	local sheet = VfxFlip.sheet("Aura")
	if not sheet then
		return
	end
	a.drawn = true
	local count = if Graphics.Current.Effects >= 0.6 then 3 elseif Graphics.Current.Effects >= 0.4 then 2 else 1
	for i = 1, count do
		local style = STYLES[i]
		local gui = Instance.new("BillboardGui")
		gui.Name = "Quadro"
		gui:SetAttribute("Folha", "Aura") -- usado pela prévia e pelos testes
		gui.Adornee = a.root
		gui.LightInfluence = 0
		gui.MaxDistance = 360
		gui.ClipsDescendants = false
		gui.Size = UDim2.fromScale(0, 0)
		local made = {}
		for k, content in ipairs({ sheet.body, sheet.core }) do
			local l = Instance.new("ImageLabel")
			l.BackgroundTransparency = 1
			l.BorderSizePixel = 0
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.fromScale(0.5, 0.5)
			l.Size = UDim2.fromScale(1, 1)
			l.ZIndex = k;
			(l :: any).ImageContent = content
			l.ImageTransparency = 1
			l.Parent = gui
			made[k] = l
		end
		gui.Parent = host
		a.layers[i] = { gui = gui, body = made[1], core = made[2], style = style }
	end
	paint(a)
end

function VfxAura.new(model: Model, root: BasePart, color: Color3, hot: Color3, host: Instance): Aura
	local rim = Instance.new("Highlight")
	rim.Name = "ContornoDesperto"
	rim.FillTransparency = 1
	rim.OutlineTransparency = 1
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.Adornee = model
	rim.Parent = host
	local light = Instance.new("PointLight")
	light.Name = "LuzDesperto"
	light.Brightness, light.Range, light.Shadows = 0, 14, false
	light.Parent = root
	local a: Aura = { model = model, root = root, layers = {}, rim = rim, light = light, color = color, hot = hot, age = 0, leaving = nil, frame = -1, lean = 0, scale = root.Size.Y / 2, drawn = false }
	draw(a, host)
	paint(a)
	return a
end

function VfxAura.recolor(a: Aura, color: Color3, hot: Color3)
	if a.color ~= color or a.hot ~= hot then
		a.color, a.hot = color, hot
		paint(a)
	end
end

function VfxAura.leave(a: Aura)
	a.leaving = a.leaving or a.age
end

function VfxAura.destroy(a: Aura)
	for _, l in ipairs(a.layers) do
		l.gui:Destroy()
	end
	a.rim:Destroy()
	a.light:Destroy()
end

-- devolve falso quando já sumiu. `hidden`: primeira pessoa, invisível ou com roupa que já tem aura própria
function VfxAura.step(a: Aura, dt: number, camera: Camera, hidden: boolean, host: Instance): boolean
	a.age += dt
	if not a.drawn then
		draw(a, host)
	end
	local out = if a.leaving then (a.age - a.leaving) / VfxAura.Fade else 0
	if out >= 1 then
		return false
	end
	local k = math.min(1, a.age / VfxAura.Grow)
	local grow = 1 - (1 - k) ^ 3 + 0.22 * math.sin(k * math.pi) -- nasce num estalo e assenta
	local alpha = 1 - out
	a.rim.Enabled = not hidden
	a.rim.OutlineTransparency = 1 - 0.8 * alpha * k
	a.light.Enabled = not hidden
	a.light.Brightness = 1.5 * alpha * k
	-- velocidade vista na tela: as labaredas deitam para o lado contrário
	local v = a.root.AssemblyLinearVelocity
	local side = math.clamp(v:Dot(camera.CFrame.RightVector) / 40, -1, 1)
	a.lean += (side - a.lean) * (1 - math.exp(-dt * 7))
	local frame = math.floor(a.age * VfxAura.Fps)
	local fresh = frame ~= a.frame
	a.frame = frame
	for _, l in ipairs(a.layers) do
		local s = l.style
		local wide, tall = VfxAura.Size.X * a.scale * s.size * grow, VfxAura.Size.Y * a.scale * s.size * grow
		tall *= 1 + 0.5 * out -- ao acabar, estica para cima e se desfaz
		wide *= 1 - 0.45 * out
		l.gui.Enabled = not hidden
		l.gui.Size = UDim2.fromScale(wide, tall)
		-- o pé do desenho fica no pé do personagem, e tudo gira em volta dele
		local angle = -a.lean * 24 * s.lean
		local rad = math.rad(angle)
		l.gui.StudsOffset = Vector3.new(math.sin(rad) * tall * 0.42, math.cos(rad) * tall * 0.46 - 3.1 * a.scale, -s.deep * a.scale)
		for i, label in ipairs({ l.body, l.core }) do
			label.Rotation = angle
			label.ImageTransparency = 1 - (1 - s.alpha) * alpha * (if i == 1 then 1 else 0.95)
			if fresh then
				local at = (frame + s.skip) % FRAMES
				local cell = VfxFlip.sheet("Aura") :: any
				local c = cell.cell
				label.ImageRectSize = Vector2.new(if s.flip then -c else c, c) -- largura negativa espelha o desenho
				label.ImageRectOffset = Vector2.new((at % 4 + (if s.flip then 1 else 0)) * c, at // 4 * c)
			end
		end
	end
	return true
end

return VfxAura
