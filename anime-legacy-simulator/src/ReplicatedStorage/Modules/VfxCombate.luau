--!strict
-- VfxCombate (ModuleScript) — ReplicatedStorage > Modules > VfxCombate
-- Toca os efeitos de combate do arquivo "100+ Combat VFX Pack" (dados em VfxCombateDados): golpe, corte, crítico, impacto no chão...
-- Todos são de uma vez só: soltam as partículas e somem. Há um teto de partículas ao mesmo tempo; passou dele, o efeito não sai.
-- Uso: kit.combat("Golpe", CFrame.new(pos), { Size = 6, Color = cor, Hot = corClara }). Roda só no CLIENTE.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local Dados = require(script.Parent:WaitForChild("VfxCombateDados"))

local VfxCombate = {}
export type Options = {
	Size: number, -- largura do efeito em studs
	Color: Color3?, Hot: Color3?, -- sem cor, vale a do arquivo
	Soil: Color3?, -- cor da poeira
	Max: number?, -- quantas partículas diferentes usar (as primeiras são as mais importantes)
}

VfxCombate.Effects = Dados
VfxCombate.Max, VfxCombate.MaxLow = 110, 26 -- emissores ligados ao mesmo tempo
VfxCombate.PartsLow = 5 -- por efeito, em aparelho fraco

local WHITE, DUST = Color3.new(1, 1, 1), Color3.fromRGB(176, 166, 154)
local FACE = { [0] = Enum.NormalId.Right, Enum.NormalId.Top, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Bottom, Enum.NormalId.Front }
local LIE = { Enum.ParticleOrientation.FacingCameraWorldUp, Enum.ParticleOrientation.VelocityParallel, Enum.ParticleOrientation.VelocityPerpendicular }
local BOOK = { Enum.ParticleFlipbookLayout.Grid2x2, Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookLayout.Grid8x8 }
local MODE = { [0] = Enum.ParticleFlipbookMode.Loop, Enum.ParticleFlipbookMode.OneShot, Enum.ParticleFlipbookMode.PingPong, Enum.ParticleFlipbookMode.Random }

local function sequence(list: { number }, k: number): NumberSequence
	local keys = {}
	for i = 1, #list, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(list[i], list[i + 1] * k))
	end
	return NumberSequence.new(keys)
end
local function range(list: { number }?, k: number): NumberRange
	return if list then NumberRange.new(list[1] * k, list[2] * k) else NumberRange.new(0)
end
local function vector(list: { number }?, k: number): Vector3
	return if list then Vector3.new(list[1], list[2], list[3]) * k else Vector3.zero
end

local function tint(part: Dados.Part, o: Options): Color3
	local own = Color3.new(part.Color[1], part.Color[2], part.Color[3])
	if part.Kind == "poeira" then
		return o.Soil or DUST
	elseif not o.Color or part.Kind == "fixo" then
		return own
	elseif part.Kind == "claro" then
		return o.Hot or o.Color:Lerp(WHITE, 0.6)
	end
	return o.Color
end

local function make(part: Dados.Part, host: BasePart, o: Options, k: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = part.Kind
	e.Enabled = false
	e.Rate = 0
	e.Texture = "rbxassetid://" .. string.format("%.0f", part.Image)
	e.Color = ColorSequence.new(tint(part, o))
	e.LightInfluence = 0
	e.LightEmission, e.Brightness = part.Glow, part.Bright
	e.Size, e.Transparency = sequence(part.Size, k), sequence(part.Alpha, 1)
	e.Lifetime = range(part.Life, 1)
	e.Speed = if part.Speed then range(part.Speed, k) else NumberRange.new(0.001) -- com velocidade zero a partícula deitada não sabe para onde virar
	e.SpreadAngle = if part.Spread then Vector2.new(part.Spread[1], part.Spread[2]) else Vector2.zero
	e.Drag = part.Drag or 0
	e.Acceleration = vector(part.Pull, k)
	e.RotSpeed, e.Rotation = range(part.Spin, 1), range(part.Turn, 1)
	e.ZOffset = (part.Front or 0) * k
	e.LockedToPart = part.Locked == true
	e.EmissionDirection = FACE[part.Face or 1]
	if part.Lie then
		e.Orientation = LIE[part.Lie]
	end
	if part.Squash then
		e.Squash = sequence(part.Squash, 1)
	end
	if part.Book then
		e.FlipbookLayout, e.FlipbookMode = BOOK[part.Book], MODE[part.Mode or 0]
		if part.Rate then
			e.FlipbookFramerate = range(part.Rate, 1)
		end
		e.FlipbookStartRandom = part.Shuffle == true
	end
	local spot = Instance.new("Attachment")
	local t, at = part.Tilt, vector(part.At, k)
	spot.CFrame = if t then CFrame.new(at.X, at.Y, at.Z, t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9]) else CFrame.new(at)
	spot.Parent = host
	e.Parent = spot
	return e
end

local active = 0
function VfxCombate.active(): number
	return active
end

-- enche `host` (peça invisível de quem chama, que cuida de apagar). Devolve quanto tempo leva para sumir; 0 = não saiu
function VfxCombate.fill(host: BasePart, name: string, o: Options): number
	local effect = Dados[name]
	if not effect then
		return 0
	end
	local me = Players.LocalPlayer
	local low = me ~= nil and me:GetAttribute("FxLow") == true
	local count = math.min(#effect.Parts, o.Max or 99, if low then VfxCombate.PartsLow else 99)
	if active + count > (if low then VfxCombate.MaxLow else VfxCombate.Max) then
		return 0
	end
	active += count
	local k, last = o.Size / effect.Span, 0
	for i = 1, count do
		local part = effect.Parts[i]
		local e = make(part, host, o, k)
		local n = if low then math.ceil(part.Count / 2) else part.Count
		if part.Delay then
			task.delay(part.Delay, function()
				if e.Parent then
					e:Emit(n)
				end
			end)
		else
			e:Emit(n)
		end
		last = math.max(last, (part.Delay or 0) + part.Life[2])
	end
	task.delay(last, function()
		active -= count
	end)
	return last
end

-- baixa as imagens antes da primeira luta, em segundo plano
function VfxCombate.preload()
	task.spawn(function()
		local images: { any }, seen = {}, {}
		for _, effect in pairs(Dados) do
			for _, part in ipairs(effect.Parts) do
				if not seen[part.Image] then
					seen[part.Image] = true
					table.insert(images, "rbxassetid://" .. string.format("%.0f", part.Image))
				end
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(images)
		end)
	end)
end

return VfxCombate
