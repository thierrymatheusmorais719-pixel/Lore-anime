--!strict
-- Fogo (ModuleScript) — ReplicatedStorage > Modules > Fogo
-- O fogo do jogo inteiro: as chamas animadas do arquivo "5 vfxs" enviado pelo dono do jogo. Golpes, explosões, fogueiras e chefes usam daqui.
-- As imagens já são laranja; para outro poder (fogo azul, roxo...) a cor é compensada, e a chama sai na cor pedida.
-- Serve para o cliente e para o servidor.

local Fogo = {}

local ORANGE = Color3.new(1, 0.62, 0.16) -- cor média das imagens
Fogo.Big = { "rbxassetid://11395089850", "rbxassetid://11395090403", "rbxassetid://11395118687" } -- rolo de fogo das explosões, uma vez só
Fogo.Lick = "rbxassetid://13818306392" -- labareda pequena: rastros, brasas e fogueiras
Fogo.MaxGlow = 0.2 -- mais que isso a chama soma com o fundo, vira um clarão branco e perde o desenho

local OWN: { [string]: boolean } = { [Fogo.Lick] = true }
for _, id in ipairs(Fogo.Big) do
	OWN[id] = true
end
function Fogo.is(texture: string?): boolean
	return texture ~= nil and OWN[texture] == true
end

-- cor de fogo de verdade (do vermelho alaranjado ao âmbar)
function Fogo.warm(color: Color3): boolean
	local h, s, v = color:ToHSV()
	return h > 0.02 and h < 0.115 and s > 0.5 and v > 0.5
end

-- divide a cor pedida pela da imagem; o brilho completa o que faltar
function Fogo.dye(color: ColorSequence): (ColorSequence, number)
	local top = 0.01
	for _, key in ipairs(color.Keypoints) do
		local c = key.Value
		top = math.max(top, c.R / ORANGE.R, c.G / ORANGE.G, c.B / ORANGE.B)
	end
	local keys = {}
	for _, key in ipairs(color.Keypoints) do
		local c = key.Value
		table.insert(keys, ColorSequenceKeypoint.new(key.Time, Color3.new(c.R / ORANGE.R / top, c.G / ORANGE.G / top, c.B / ORANGE.B / top)))
	end
	return ColorSequence.new(keys), math.clamp(top * 2.4, 2.4, 11)
end

-- prepara uma partícula para usar a chama: quadros da animação, cor e brilho. Chamar depois de definir Texture e Color
function Fogo.dress(e: ParticleEmitter, weak: boolean?)
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.FlipbookStartRandom = e.Texture == Fogo.Lick
	local first = e.Color.Keypoints[1].Value
	if math.min(first.R, first.G, first.B) > 0.9 then
		e.Color, e.Brightness = ColorSequence.new(Color3.new(1, 0.49, 0.36)), 3 -- branco = a cor do arquivo
	else
		e.Color, e.Brightness = Fogo.dye(e.Color)
	end
	if weak then
		e.Brightness = math.min(e.Brightness, 6)
	end
	e.LightEmission = math.min(e.LightEmission, Fogo.MaxGlow)
end

-- fogo que fica aceso no cenário (fogueira, braseiro, chefe enfurecido). `size` = altura aproximada em studs
function Fogo.burn(parent: Instance, size: number, color: Color3): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Chama"
	e.Texture = Fogo.Lick
	e.Color = ColorSequence.new(color)
	e.LightInfluence = 0
	e.LightEmission = 0.15
	e.Rate = 26
	e.Lifetime = NumberRange.new(0.45, 0.8)
	e.Speed = NumberRange.new(size * 0.7, size * 1.3)
	e.SpreadAngle = Vector2.new(10, 10)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(-30, 30)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.35), NumberSequenceKeypoint.new(0.3, size * 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) })
	Fogo.dress(e)
	e.Parent = parent
	return e
end

return Fogo
