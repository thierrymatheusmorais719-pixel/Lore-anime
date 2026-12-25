--!strict
-- VfxPacote (ModuleScript) — ReplicatedStorage > Modules > VfxPacote
-- Os cinco efeitos de partícula do arquivo "5 vfxs" enviado pelo dono do jogo: explosão, tornado, bola de fogo, raio e chão rachado.
-- Imagens, tamanhos, tempos e velocidades são os do arquivo. Aqui eles ganham escala, a cor do poder e hora para acabar (no arquivo
-- original ficam ligados para sempre), e a fumaça e as faíscas foram suavizadas para ninguém sumir atrás delas.
-- Quem usa: VfxElementos (habilidades por tecla), Vfx (Skill e Golpe Final), VfxGuerra e VfxCeifa. Roda só no CLIENTE.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")

local VfxPacote = {}
export type Options = {
	Scale: number, -- 1 = tamanho do arquivo
	Color: Color3?, Hot: Color3?, -- sem cor, vale a do arquivo
	Life: number?, -- quanto tempo o efeito fica aceso (padrão de cada um)
	Only: { [string]: boolean }?, -- só algumas partes
}
type Spec = {
	Id: string, Image: number, Props: { [string]: any }, -- Id = nome da partícula no arquivo
	Size: { number }, Alpha: { number }, -- tempo, valor, tempo, valor...
	Speed: { number }?, Accel: number?, -- Accel: puxa para trás de quem voa
	Burst: number?, Rate: number?, -- de uma vez ou por segundo
	Color: Color3, Tint: string?, -- "claro" usa a segunda cor; "fixo" nunca muda (cinza e fuligem)
	Fire: boolean?, -- a imagem já é laranja: a cor é compensada para o fogo azul sair azul
	At: number?, Offset: Vector3?,
}

local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local FIRE, EMBER, SKY, GRAY = Color3.new(1, 0.49, 0.36), Color3.new(1, 0.2, 0.05), Color3.new(0.17, 0.53, 1), Color3.new(0.72, 0.76, 0.78)
local ORANGE = Color3.new(1, 0.62, 0.16) -- cor média das imagens de fogo
local FLAT = { Orientation = Enum.ParticleOrientation.VelocityPerpendicular, EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(1, 1), LockedToPart = true } -- deitado no chão
local FLIP = { FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot }
local BLINK = { 0, 1, 0.2, 0, 0.8, 0, 1, 1 } -- entra, fica e sai
local FADE = { 0, 0, 0.7, 0, 0.83, 0.71, 1, 1 }

local function with(...: { [string]: any }): { [string]: any }
	local all = {}
	for _, t in ipairs({ ... }) do
		for k, v in pairs(t) do
			all[k] = v
		end
	end
	return all
end
local function flame(id: string, image: number): Spec
	return { Id = id, Image = image, Burst = 4, Color = FIRE, Fire = true, Size = { 0, 10.7, 1, 12.7 }, Alpha = FADE, Speed = { 20, 20 }, At = 0,
		Props = with(FLIP, { Lifetime = NumberRange.new(0.5, 0.62), Drag = 5, RotSpeed = NumberRange.new(-30, 30), ZOffset = 1 }) }
end
local function wind(id: string, image: number, rate: number, color: Color3, alpha: { number }, rise: number, wide: number, turn: number, light: number): Spec
	return { Id = id, Image = image, Rate = rate, Color = color, Size = { 0, 0, 1, wide }, Alpha = alpha, Speed = { rise, rise },
		Props = with(FLAT, { EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(6, 6), Lifetime = NumberRange.new(1), RotSpeed = NumberRange.new(turn), LightEmission = light, ZOffset = 1 }) }
end
local function stamp(id: string, image: number, color: Color3, from: number, to: number, time: number, light: number, front: number): Spec -- marca no chão
	return { Id = id, Image = image, Burst = 1, Color = color, Size = { 0, from, 1, to }, Alpha = BLINK, Props = with(FLAT, { Lifetime = NumberRange.new(time), LightEmission = light, ZOffset = front }) }
end

local EFFECTS: { [string]: { Life: number, Parts: { Spec } } } = {
	Explosao = { Life = 0.12, Parts = {
		flame("Fire1", 11395089850), flame("Fire2", 11395090403), flame("Fire3", 11395118687),
		{ Id = "SmokeDark1", Image = 10180479311, Burst = 3, Color = Color3.new(0, 0, 0), Tint = "fixo", Size = { 0, 9, 0.25, 19, 1, 21 }, Alpha = { 0, 0.55, 1, 1 }, Speed = { 5, 5 },
			Props = { Lifetime = NumberRange.new(1.4, 2.4), Drag = 1, RotSpeed = NumberRange.new(-18, 18), LightEmission = 0.2, ZOffset = -1 } },
		{ Id = "Specks1", Image = 8068783649, Burst = 46, Color = Color3.new(1, 0.14, 0.02), Tint = "claro", Size = { 0, 0, 0.4, 0.69, 0.67, 0.06, 1, 0 }, Alpha = { 0, 0, 1, 0 }, Speed = { 30, 30 },
			Props = { Lifetime = NumberRange.new(0.8, 1.8), Drag = 2, RotSpeed = NumberRange.new(-700, 700), LightEmission = 1, Brightness = 12, Orientation = Enum.ParticleOrientation.VelocityParallel } },
	} },
	Tornado = { Life = 1.1, Parts = {
		wind("Windspin1", 16669803246, 80, GRAY, { 0, 0, 0.8, 0, 1, 1 }, 17.5, 14, 250, 0.3),
		wind("Windspin5", 16669903446, 60, WHITE, { 0, 0, 0.8, 0, 1, 1 }, 17.5, 14, 250, 0.4),
		wind("Windspin4", 16669782675, 60, GRAY, BLINK, 17.5, 9.15, 250, 0.4),
		wind("Windspin2", 16669505937, 22, WHITE, { 0, 1, 0.5, 0.8, 1, 1 }, 2, 15, 100, 0),
		{ Id = "Windspin3", Image = 12685367098, Rate = 7, Color = Color3.new(0.33, 0.33, 0.33), Size = { 0, 0, 0.49, 12.2, 1, 19.6 }, Alpha = { 0, 1, 0.5, 0, 1, 1 }, Speed = { 0.01, 9.6 },
			Props = with(FLAT, { EmissionDirection = Enum.NormalId.Top, Lifetime = NumberRange.new(1), Drag = 9, RotSpeed = NumberRange.new(100), LightEmission = 1, Brightness = 0.6 }) },
		{ Id = "Impact1", Image = 16957275379, Rate = 12, Color = GRAY, Tint = "claro", Size = { 0, 4.3, 1, 13 }, Alpha = BLINK, Props = with(FLAT, { Lifetime = NumberRange.new(0.3), LightEmission = 1, ZOffset = 1 }) },
		{ Id = "Impact2", Image = 16670162492, Rate = 12, Color = GRAY, Size = { 0, 2, 1, 10 }, Alpha = { 0, 1, 0.2, 0.35, 0.8, 0.35, 1, 1 }, Props = with(FLAT, { Lifetime = NumberRange.new(0.3), LightEmission = 1, ZOffset = 1 }) },
	} },
	Bola = { Life = 1, Parts = {
		{ Id = "Fire1", Image = 13818306392, Rate = 150, Color = EMBER, Fire = true, Size = { 0, 1.84, 0.28, 3.4, 1, 0 }, Alpha = { 0, 0, 1, 0 }, Speed = { 20, 20 }, Accel = 130, Offset = V(0, 0, -3.4),
			Props = with(FLIP, { FlipbookStartRandom = true, SpreadAngle = Vector2.new(0, 360), Drag = 1, Lifetime = NumberRange.new(0.65), LightEmission = 0.1, LockedToPart = true, ZOffset = 0.5 }) },
		{ Id = "Ash1", Image = 16955854038, Rate = 60, Color = Color3.new(0, 0, 0), Tint = "fixo", Size = { 0, 1.84, 0.28, 3.4, 1, 0 }, Alpha = { 0, 0.25, 1, 0.25 }, Speed = { 20, 20 }, Accel = 130, Offset = V(0, 0, -3.4),
			Props = with(FLIP, { FlipbookStartRandom = true, SpreadAngle = Vector2.new(0, 360), Drag = 1, Lifetime = NumberRange.new(0.65), LightEmission = 0.1, LockedToPart = true, ZOffset = 0.45 }) },
		{ Id = "Circle", Image = 17063107542, Rate = 2.5, Color = EMBER, Tint = "claro", Size = { 0, 0, 1, 10 }, Alpha = BLINK, Speed = { -3, -3 }, Offset = V(0, 0, -4.6),
			Props = with(FLAT, { EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(5, 5), Lifetime = NumberRange.new(0.6), LightEmission = 0.1, Brightness = 5, ZOffset = 1 }) },
		{ Id = "FireSpecs1", Image = 11187840108, Rate = 70, Color = Color3.new(0.81, 0.22, 0.06), Tint = "claro", Size = { 0, 0, 0.26, 2.2, 1, 0 }, Alpha = { 0, 1, 0.29, 0.1, 1, 0 }, Speed = { -40, -40 },
			Props = { EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(20, 20), Lifetime = NumberRange.new(0.5, 0.75), Drag = 1, LightEmission = 0.3, LockedToPart = true } },
	} },
	Raio = { Life = 0.25, Parts = {
		stamp("Impact1", 16954586568, SKY, 8.75, 13.4, 0.36, 1, 0.5), stamp("Impact2", 16670162492, SKY, 8, 8, 0.32, 1, 0.5), stamp("Impact3", 16954602535, SKY, 20, 20, 0.5, 1, 1),
		{ Id = "Lighting1", Image = 16664675233, Burst = 9, Color = SKY, Tint = "claro", Size = { 0, 0, 1, 6.36 }, Alpha = { 0, 1, 0.3, 0, 1, 1 }, Speed = { 15, 15 },
			Props = with(FLIP, { SpreadAngle = Vector2.new(60, 60), Drag = 2, Lifetime = NumberRange.new(0.5, 0.8), LightEmission = 1, Brightness = 6, LockedToPart = true, ZOffset = 2 }) },
		{ Id = "Lightning", Image = 13771290435, Burst = 2, Color = SKY, Size = { 0, 13, 1, 13 }, Alpha = { 0, 0, 1, 0 }, Speed = { 0.1, 0.1 }, Offset = V(0, 6.2, 0),
			Props = with(FLIP, { Orientation = Enum.ParticleOrientation.FacingCameraWorldUp, SpreadAngle = Vector2.zero, Rotation = NumberRange.new(0), Lifetime = NumberRange.new(0.5), LightEmission = 0.5, Brightness = 5, ZOffset = 1 }) },
	} },
	Rachadura = { Life = 0.3, Parts = {
		stamp("Impact1", 17067057050, Color3.new(1, 0.16, 0.01), 11, 12, 1.5, 1, 0.3), stamp("Impact2", 17067103637, Color3.new(0, 0, 0), 19, 20, 1.7, 0, 0.2),
		{ Id = "Ash1", Image = 16955854038, Rate = 60, Color = Color3.new(0, 0, 0), Tint = "fixo", Size = { 0, 0, 0.25, 0, 0.46, 3.4, 1, 0 }, Alpha = { 0, 0.3, 1, 0.3 }, Speed = { 30, 50 },
			Props = with(FLIP, { FlipbookStartRandom = true, EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(0, 360), Drag = 2, Lifetime = NumberRange.new(0.5), LightEmission = 0, LockedToPart = true, ZOffset = 0.6 }) },
		{ Id = "Fire1", Image = 13818306392, Rate = 110, Color = EMBER, Fire = true, Size = { 0, 0, 0.25, 0, 0.46, 3.4, 1, 0 }, Alpha = { 0, 0, 1, 0 }, Speed = { 30, 50 },
			Props = with(FLIP, { FlipbookStartRandom = true, EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(0, 360), Drag = 2, Lifetime = NumberRange.new(0.5), LightEmission = 0.1, LockedToPart = true, ZOffset = 0.7 }) },
	} },
}
EFFECTS.Rachadura.Parts[2].Tint = "fixo"
VfxPacote.Effects = EFFECTS
VfxPacote.Max, VfxPacote.MaxLow = 14, 5 -- efeitos ao mesmo tempo

local function sequence(list: { number }, k: number): NumberSequence
	local keys = {}
	for i = 1, #list, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(list[i], list[i + 1] * k))
	end
	return NumberSequence.new(keys)
end
-- a imagem de fogo já é laranja. Para sair na cor pedida, cada canal é dividido pelo da imagem e o brilho completa
local function dye(want: Color3): (Color3, number)
	local r, g, b = want.R / ORANGE.R, want.G / ORANGE.G, want.B / ORANGE.B
	local top = math.max(r, g, b, 0.01)
	return Color3.new(r / top, g / top, b / top), math.clamp(top * 3, 3, 14)
end

local function make(spec: Spec, host: BasePart, o: Options, low: boolean): ParticleEmitter
	local k = o.Scale
	local color = if spec.Tint == "fixo" then spec.Color elseif spec.Tint == "claro" then o.Hot or o.Color or spec.Color else o.Color or spec.Color
	local e = Instance.new("ParticleEmitter")
	e.Name = spec.Id
	e.Texture = "rbxassetid://" .. spec.Image
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(-360, 360)
	e.SpreadAngle = Vector2.new(360, 360)
	e.LightEmission = 0
	e.Brightness = 1.6
	if spec.Fire then
		if o.Color then
			color, e.Brightness = dye(o.Color:Lerp(o.Hot or WHITE, 0.22))
		else -- a cor do arquivo já é uma multiplicação
			e.Brightness = 3
		end
	end
	e.Color = ColorSequence.new(color)
	for name, value in pairs(spec.Props) do
		(e :: any)[name] = value
	end
	if low then
		e.Brightness = math.min(e.Brightness, 6)
	end
	local speed = spec.Speed or { 0.001, 0.001 }
	e.Speed = if spec.Speed then NumberRange.new(math.min(speed[1], speed[2]) * k, math.max(speed[1], speed[2]) * k) else NumberRange.new(0.001)
	e.Size = sequence(spec.Size, k)
	e.Transparency = sequence(spec.Alpha, 1)
	e.Rate = (spec.Rate or 0) * (if low then 0.4 else 1)
	local spot = Instance.new("Attachment")
	spot.Position = (spec.Offset or Vector3.zero) * k
	spot.Parent = host
	e.Parent = spot
	return e
end

local function weak(): boolean
	local me = Players.LocalPlayer
	return me ~= nil and me:GetAttribute("FxLow") == true
end

local active = 0
function VfxPacote.active(): number
	return active
end
-- enche `host` (peça invisível de quem chama, que cuida de apagar) com o efeito. Devolve quanto tempo ele leva para sumir;
-- 0 quando já há efeitos demais na tela
function VfxPacote.fill(host: BasePart, name: string, o: Options): number
	local effect, low = EFFECTS[name], weak()
	if not effect or active >= (if low then VfxPacote.MaxLow else VfxPacote.Max) then
		return 0
	end
	local life, last = o.Life or effect.Life, 0
	local made: { ParticleEmitter } = {}
	for _, spec in ipairs(effect.Parts) do
		if not o.Only or o.Only[spec.Id] then
			local e = make(spec, host, o, low)
			if spec.Accel then
				e.Acceleration = -host.CFrame.LookVector * spec.Accel * o.Scale
			end
			if spec.Burst then
				e:Emit(math.max(1, math.floor(spec.Burst * (if low then 0.5 else 1) + 0.5)))
			end
			last = math.max(last, e.Lifetime.Max)
			table.insert(made, e)
		end
	end
	active += 1
	task.delay(life, function()
		for _, e in ipairs(made) do
			e.Rate = 0
		end
		active -= 1
	end)
	return life + last
end

-- rastro de quem voa: as partículas ficam até quem chamou desligar (Enabled = false)
function VfxPacote.trail(host: BasePart, name: string, o: Options): { ParticleEmitter }
	local list: { ParticleEmitter } = {}
	local pulled: { [ParticleEmitter]: number } = {}
	for _, spec in ipairs(EFFECTS[name].Parts) do
		if spec.Rate and (not o.Only or o.Only[spec.Id]) then
			local e = make(spec, host, o, weak())
			if spec.Accel then
				pulled[e] = spec.Accel * o.Scale
			end
			table.insert(list, e)
		end
	end
	if next(pulled) then -- a chama é puxada para trás de quem voa, mesmo quando ele vira
		task.spawn(function()
			while host.Parent and list[1].Enabled ~= false do
				for e, pull in pairs(pulled) do
					e.Acceleration = -host.CFrame.LookVector * pull
				end
				task.wait(0.05)
			end
		end)
	end
	return list
end

-- baixa as imagens antes do primeiro golpe
function VfxPacote.preload()
	task.spawn(function()
		local images, seen = {}, {}
		for _, effect in pairs(EFFECTS) do
			for _, spec in ipairs(effect.Parts) do
				if not seen[spec.Image] then
					seen[spec.Image] = true
					table.insert(images, "rbxassetid://" .. spec.Image)
				end
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(images)
		end)
	end)
end

return VfxPacote
