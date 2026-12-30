--!strict
-- DashVento (ModuleScript) — ReplicatedStorage > Modules > DashVento
-- O vento do dash: as partículas do sistema de dash enviado pelo dono do jogo, com as imagens, tamanhos, tempos e velocidades do arquivo.
-- GERADO por tools/vfx/converter_dash.py. Quem usa: VfxMovimento.dash. Roda só no CLIENTE.

local ContentProvider = game:GetService("ContentProvider")
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local DashVento = {}
local N = NumberRange.new
local function S(...: number): NumberSequence -- tempo, valor, variação...
	local v, keys = { ... }, {}
	for i = 1, #v, 3 do
		table.insert(keys, NumberSequenceKeypoint.new(v[i], v[i + 1], v[i + 2]))
	end
	return NumberSequence.new(keys)
end

local SIZE = Vector3.new(5, 5.7, 4.05)
local SPOTS: { [string]: CFrame } = {
	origin = CFrame.new(0, 0, 2.075, 1, 0, 0, 0, 1, 0, 0, 0, 1),
	leftGust = CFrame.new(-2.45, -2.825, 2.025, 0.9397, 0.0885, -0.3304, 0, 0.9659, 0.2588, 0.342, -0.2432, 0.9077),
	rightGust = CFrame.new(2.5, -2.825, 2.025, 0.9397, -0.0885, 0.3304, -0, 0.9659, 0.2588, -0.342, -0.2432, 0.9077),
	core = CFrame.new(0, 0, 2.075, 1, 0, 0, 0, 1, 0, 0, 0, 1),
	boltAnchorA = CFrame.new(0, 0, -6.975, 1, 0, 0, 0, 1, 0, 0, 0, 1),
	boltAnchorB = CFrame.new(0, 0, -6.975, 0, 1, 0, -1, 0, 0, 0, 0, 1),
}
local WHITE = ColorSequence.new(Color3.new(1, 1, 1)) -- no arquivo, todas são brancas
local PARTS: { { Name: string, At: string, Count: number, Props: { [string]: any } } } = {
	{ Name = "gustA", At = "origin", Count = 4, Props = { Texture = "rbxassetid://14691312694", Lifetime = N(0.265, 0.975), Speed = N(16.5, 165), SpreadAngle = Vector2.new(0, 0), Rotation = N(-360, 360), RotSpeed = N(-385, 385), Size = S(0, 4.35, 0, 1, 8, 2), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.35, LightEmission = 1, LightInfluence = 0, Drag = 15, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "gustB", At = "origin", Count = 4, Props = { Texture = "rbxassetid://14002915397", Lifetime = N(0.2385, 0.8775), Speed = N(5, 150), SpreadAngle = Vector2.new(-6, 6), Rotation = N(-360, 360), RotSpeed = N(-185, 185), Size = S(0, 4.35, 0, 1, 8, 4.55), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.35, LightEmission = 1, LightInfluence = 0, Drag = 15, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "gustC", At = "origin", Count = 4, Props = { Texture = "rbxassetid://77192677920488", Lifetime = N(0.265, 0.975), Speed = N(5, 150), SpreadAngle = Vector2.new(-7.2, 7.2), Rotation = N(-360, 360), RotSpeed = N(-185, 185), Size = S(0, 4.35, 0, 1, 8, 4.55), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.15, LightEmission = 1, LightInfluence = 0, Drag = 15, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "hazeA", At = "leftGust", Count = 4, Props = { Texture = "rbxassetid://11799607237", Lifetime = N(0.1925, 0.5115), Speed = N(3, 65), SpreadAngle = Vector2.new(-16, 16), Rotation = N(-360, 360), RotSpeed = N(0, 0), Size = S(0, 0, 0, 1, 5.65, 1.65), Transparency = S(0, 1, 0, 0.1004, 0.75, 0, 0.1464, 0.675, 0, 0.2045, 0.5938, 0, 0.2669, 0.5688, 0, 0.3002, 0.55, 0, 0.3568, 0.5625, 0, 0.4434, 0.6437, 0, 0.4841, 0.6938, 0, 0.5, 0.75, 0, 1, 1, 0), Brightness = 0.01, LightEmission = 1, LightInfluence = 0, Drag = 4, ZOffset = 1, EmissionDirection = Enum.NormalId.Back, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = false, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8, FlipbookMode = Enum.ParticleFlipbookMode.OneShot, FlipbookFramerate = N(1, 1), FlipbookStartRandom = false } },
	{ Name = "hazeB", At = "leftGust", Count = 4, Props = { Texture = "rbxassetid://9151514922", Lifetime = N(0.175, 0.465), Speed = N(2.55, 55.25), SpreadAngle = Vector2.new(-16, 16), Rotation = N(-360, 360), RotSpeed = N(0, 0), Size = S(0, 0, 0, 1, 5.65, 1.65), Transparency = S(0, 1, 0, 0.1004, 0.75, 0, 0.1464, 0.675, 0, 0.2045, 0.5938, 0, 0.2669, 0.5688, 0, 0.3002, 0.55, 0, 0.3568, 0.5625, 0, 0.4434, 0.6437, 0, 0.4841, 0.6938, 0, 0.5, 0.75, 0, 1, 1, 0), Brightness = 0.01, LightEmission = 1, LightInfluence = 0, Drag = 4, ZOffset = 1, EmissionDirection = Enum.NormalId.Back, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = false, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot, FlipbookFramerate = N(1, 1), FlipbookStartRandom = false } },
	{ Name = "hazeA", At = "rightGust", Count = 4, Props = { Texture = "rbxassetid://11799607237", Lifetime = N(0.175, 0.465), Speed = N(3, 65), SpreadAngle = Vector2.new(-17.6, 17.6), Rotation = N(-360, 360), RotSpeed = N(0, 0), Size = S(0, 0, 0, 1, 5.65, 1.65), Transparency = S(0, 1, 0, 0.1004, 0.75, 0, 0.1464, 0.675, 0, 0.2045, 0.5938, 0, 0.2669, 0.5688, 0, 0.3002, 0.55, 0, 0.3568, 0.5625, 0, 0.4434, 0.6437, 0, 0.4841, 0.6938, 0, 0.5, 0.75, 0, 1, 1, 0), Brightness = 0.01, LightEmission = 1, LightInfluence = 0, Drag = 4, ZOffset = 1, EmissionDirection = Enum.NormalId.Back, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = false, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8, FlipbookMode = Enum.ParticleFlipbookMode.OneShot, FlipbookFramerate = N(1, 1), FlipbookStartRandom = false } },
	{ Name = "hazeB", At = "rightGust", Count = 4, Props = { Texture = "rbxassetid://9151514922", Lifetime = N(0.175, 0.465), Speed = N(3, 65), SpreadAngle = Vector2.new(-16, 16), Rotation = N(-360, 360), RotSpeed = N(0, 0), Size = S(0, 0, 0, 1, 5.65, 1.65), Transparency = S(0, 1, 0, 0.1004, 0.75, 0, 0.1464, 0.675, 0, 0.2045, 0.5938, 0, 0.2669, 0.5688, 0, 0.3002, 0.55, 0, 0.3568, 0.5625, 0, 0.4434, 0.6437, 0, 0.4841, 0.6938, 0, 0.5, 0.75, 0, 1, 1, 0), Brightness = 0.01, LightEmission = 1, LightInfluence = 0, Drag = 4, ZOffset = 1, EmissionDirection = Enum.NormalId.Back, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = false, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot, FlipbookFramerate = N(1, 1), FlipbookStartRandom = false } },
	{ Name = "sparkA", At = "", Count = 4, Props = { Texture = "rbxassetid://10953167939", Lifetime = N(0.465, 1.25), Speed = N(1, 55), SpreadAngle = Vector2.new(-16, 16), Rotation = N(-360, 360), RotSpeed = N(-285, 285), Size = S(0, 0, 0, 0.025, 1, 0.455, 0.0502, 0.1093, 0, 0.0634, 1.2, 0.455, 0.0735, 0.4918, 0, 0.0957, 1.09, 0.455, 0.1121, 0.8197, 0, 0.1263, 0.0546, 0, 0.146, 0.765, 0.455, 0.1628, 0.5464, 0, 0.174, 0.109, 0.109, 0.189, 1.09, 0.455, 0.192, 0, 0, 0.199, 1, 0.4, 1, 0, 0), Transparency = S(0, 0, 0, 1, 0, 0), Brightness = 8, LightEmission = 0.45, LightInfluence = 0, Drag = 1, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.FacingCamera, LockedToPart = false, Acceleration = Vector3.new(0, 6, 0) } },
	{ Name = "sparkB", At = "", Count = 4, Props = { Texture = "rbxassetid://10953167939", Lifetime = N(0.465, 1.25), Speed = N(1.1, 60.5), SpreadAngle = Vector2.new(-16, 16), Rotation = N(-360, 360), RotSpeed = N(-285, 285), Size = S(0, 0, 0, 0.025, 1, 0.455, 0.0502, 0.1093, 0, 0.0634, 1.2, 0.455, 0.0735, 0.4918, 0, 0.0957, 1.09, 0.455, 0.1121, 0.8197, 0, 0.1263, 0.0546, 0, 0.146, 0.765, 0.455, 0.1628, 0.5464, 0, 0.174, 0.109, 0.109, 0.189, 1.09, 0.455, 0.192, 0, 0, 0.199, 1, 0.4, 1, 0, 0), Transparency = S(0, 0, 0, 1, 0, 0), Brightness = 15, LightEmission = 0.45, LightInfluence = 0, Drag = 1, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.FacingCamera, LockedToPart = false, Acceleration = Vector3.new(0, 6, 0) } },
	{ Name = "draftA", At = "core", Count = 4, Props = { Texture = "rbxassetid://14691312694", Lifetime = N(0.265, 0.975), Speed = N(15, 150), SpreadAngle = Vector2.new(0, 0), Rotation = N(-360, 360), RotSpeed = N(-385, 385), Size = S(0, 4.35, 0, 1, 8, 2), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.35, LightEmission = 1, LightInfluence = 0, Drag = 15, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "draftB", At = "core", Count = 4, Props = { Texture = "rbxassetid://14002915397", Lifetime = N(0.265, 0.975), Speed = N(5.75, 172.5), SpreadAngle = Vector2.new(-6, 6), Rotation = N(-360, 360), RotSpeed = N(-185, 185), Size = S(0, 4.35, 0, 1, 8, 4.55), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.35, LightEmission = 1, LightInfluence = 0, Drag = 15, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "pulseA", At = "core", Count = 4, Props = { Texture = "rbxassetid://13450910969", Lifetime = N(0.115, 0.375), Speed = N(15, 150), SpreadAngle = Vector2.new(0, 0), Rotation = N(-360, 360), RotSpeed = N(-1000, 1000), Size = S(0, 4.35, 0, 1, 12, 5), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 25, LightEmission = 1, LightInfluence = 0, Drag = 15, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.OneShot, FlipbookFramerate = N(1, 1), FlipbookStartRandom = false } },
	{ Name = "draftC", At = "core", Count = 4, Props = { Texture = "rbxassetid://77192677920488", Lifetime = N(0.2915, 1.0725), Speed = N(5, 150), SpreadAngle = Vector2.new(-6, 6), Rotation = N(-360, 360), RotSpeed = N(-185, 185), Size = S(0, 4.35, 0, 1, 8, 4.55), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.15, LightEmission = 1, LightInfluence = 0, Drag = 15, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "arcA", At = "boltAnchorA", Count = 4, Props = { Texture = "rbxassetid://15239501945", Lifetime = N(0.2252, 0.2252), Speed = N(0.001, 0.001), SpreadAngle = Vector2.new(0, 0), Rotation = N(-90, -90), RotSpeed = N(0, 0), Size = S(0, 6, 0, 1, 6, 0), Transparency = S(0, 0, 0, 1, 0, 0), Brightness = 3, LightEmission = 0.45, LightInfluence = 0, Drag = 0, ZOffset = 1, EmissionDirection = Enum.NormalId.Right, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false, Squash = S(0, 1, 0, 1, 1, 0), FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot, FlipbookFramerate = N(1, 1), FlipbookStartRandom = false } },
	{ Name = "arcB", At = "boltAnchorB", Count = 4, Props = { Texture = "rbxassetid://15239501945", Lifetime = N(0.265, 0.265), Speed = N(0.001, 0.001), SpreadAngle = Vector2.new(0, 0), Rotation = N(0, 0), RotSpeed = N(0, 0), Size = S(0, 6, 0, 1, 6, 0), Transparency = S(0, 0, 0, 1, 0, 0), Brightness = 3, LightEmission = 0.45, LightInfluence = 0, Drag = 0, ZOffset = 1, EmissionDirection = Enum.NormalId.Right, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false, Squash = S(0, 1, 0, 1, 1, 0), FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot, FlipbookFramerate = N(1, 1), FlipbookStartRandom = false } },
	{ Name = "glintA", At = "", Count = 4, Props = { Texture = "rbxassetid://7922645282", Lifetime = N(0.6, 2), Speed = N(4.1048, 32.8385), SpreadAngle = Vector2.new(0, 360), Rotation = N(-360, 360), RotSpeed = N(-200, 200), Size = S(0, 0, 0, 0.0561, 0.2967, 0.1044, 0.3952, 0.2967, 0.067, 1, 0, 0), Transparency = S(0, 0, 0, 1, 0, 0), Brightness = 4, LightEmission = 0, LightInfluence = 0, Drag = 3, ZOffset = 1, EmissionDirection = Enum.NormalId.Left, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = true } },
	{ Name = "circles", At = "", Count = 4, Props = { Texture = "rbxassetid://2866648598", Lifetime = N(0.55, 0.55), Speed = N(25, 80), SpreadAngle = Vector2.new(0, 0), Rotation = N(0, 0), RotSpeed = N(0, 0), Size = S(0, 3, 0, 1, 3, 0), Transparency = S(0, 1, 0, 0.5005, 0.4875, 0, 1, 1, 0), Brightness = 5, LightEmission = -1, LightInfluence = 0, Drag = 5, ZOffset = 0, EmissionDirection = Enum.NormalId.Back, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "smoke", At = "", Count = 4, Props = { Texture = "rbxassetid://12930785601", Lifetime = N(0.15, 0.55), Speed = N(10, 75), SpreadAngle = Vector2.new(0, 0), Rotation = N(0, 0), RotSpeed = N(0, 0), Size = S(0, 3, 0, 1, 3, 0), Transparency = S(0, 1, 0, 0.5005, 0.4875, 0, 1, 1, 0), Brightness = 2, LightEmission = 1, LightInfluence = 0, Drag = 5, ZOffset = 0, EmissionDirection = Enum.NormalId.Back, Orientation = Enum.ParticleOrientation.FacingCamera, LockedToPart = false, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Loop, FlipbookFramerate = N(1, 1), FlipbookStartRandom = false } },
	{ Name = "mist", At = "", Count = 10, Props = { Texture = "rbxassetid://7216851605", Lifetime = N(0.6, 0.8), Speed = N(35.694, 107.082), SpreadAngle = Vector2.new(0, 360), Rotation = N(-360, 360), RotSpeed = N(30, 30), Size = S(0, 0, 0, 0.2739, 2.097, 0.8477, 0.6487, 2.9001, 1.1173, 1, 3.4802, 1.1173), Transparency = S(0, 1, 0, 0.1983, 0.847, 0, 0.5697, 0.7432, 0, 1, 1, 0), Brightness = 2, LightEmission = 0, LightInfluence = 0.5, Drag = 35, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.FacingCamera, LockedToPart = false } },
	{ Name = "cycloneC", At = "", Count = 4, Props = { Texture = "rbxassetid://14002915397", Lifetime = N(0.265, 0.975), Speed = N(3.5694, 10.7082), SpreadAngle = Vector2.new(-7.2, 7.2), Rotation = N(-360, 360), RotSpeed = N(-185, 185), Size = S(0, 3.1054, 0, 1, 5.711, 3.2482), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0, LightEmission = 0, LightInfluence = 0, Drag = 20, ZOffset = 1, EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "cycloneB", At = "", Count = 4, Props = { Texture = "rbxassetid://14691312694", Lifetime = N(0.2385, 0.8775), Speed = N(3.5694, 7.1388), SpreadAngle = Vector2.new(0, 0), Rotation = N(-360, 360), RotSpeed = N(-385, 385), Size = S(0, 3.1054, 0, 1, 5.711, 1.4278), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.35, LightEmission = 1, LightInfluence = 0, Drag = 5, ZOffset = 1, EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "cycloneA", At = "", Count = 4, Props = { Texture = "rbxassetid://14691312694", Lifetime = N(0.265, 0.975), Speed = N(3.9263, 11.779), SpreadAngle = Vector2.new(0, 0), Rotation = N(-360, 360), RotSpeed = N(-385, 385), Size = S(0, 3.1054, 0, 1, 5.711, 1.4278), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.35, LightEmission = 1, LightInfluence = 0, Drag = 5, ZOffset = 1, EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "breeze", At = "", Count = 4, Props = { Texture = "rbxassetid://14214139606", Lifetime = N(0.3623, 0.6039), Speed = N(0.0005, 0.0005), SpreadAngle = Vector2.new(0, 0), Rotation = N(-360, 360), RotSpeed = N(0, 0), Size = S(0, 1.136, 0.6196, 0.0955, 4.9283, 1.7307, 0.3275, 8.1195, 1.8955, 1, 11.8314, 3.3169), Transparency = S(0, 1, 0, 0.0975, 0.2678, 0, 0.3193, 0, 0, 0.5652, 0.8188, 0, 1, 1, 0), Brightness = 0.1, LightEmission = 1, LightInfluence = 0, Drag = 0, ZOffset = 0, EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = true, TimeScale = 0.55 } },
	{ Name = "updraftB", At = "", Count = 4, Props = { Texture = "rbxassetid://77192677920488", Lifetime = N(0.2252, 0.8288), Speed = N(8.4483, 42.2414), SpreadAngle = Vector2.new(-6, 6), Rotation = N(-360, 360), RotSpeed = N(450, 450), Size = S(0, 0, 0, 1, 7.3922, 1.4784), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.15, LightEmission = 1, LightInfluence = 0, Drag = 15, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "updraftA", At = "", Count = 4, Props = { Texture = "rbxassetid://14002915397", Lifetime = N(0.265, 0.975), Speed = N(8.4483, 42.2414), SpreadAngle = Vector2.new(-6, 6), Rotation = N(-360, 360), RotSpeed = N(450, 450), Size = S(0, 2.5345, 0, 1, 7.3922, 1.4784), Transparency = S(0, 1, 0, 0.0999, 0.7437, 0, 0.1242, 0.675, 0, 0.1654, 0.6313, 0, 0.2067, 0.6062, 0, 0.2685, 0.575, 0, 0.3018, 0.5562, 0, 0.3858, 0.5875, 0, 0.4487, 0.6375, 0, 0.49, 0.7188, 0, 0.5, 0.7563, 0, 1, 1, 0), Brightness = 0.35, LightEmission = 1, LightInfluence = 0, Drag = 15, ZOffset = 1, EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = false } },
	{ Name = "streakB", At = "", Count = 4, Props = { Texture = "rbxassetid://7337572681", Lifetime = N(0.66, 1.65), Speed = N(7.1388, 35.694), SpreadAngle = Vector2.new(0, 360), Rotation = N(0, 0), RotSpeed = N(0, 0), Size = S(0, 0.1269, 0, 0.1015, 1.3643, 0, 0.2, 1.5614, 0, 0.3, 1.1712, 0, 0.4, 0.868, 0, 0.5, 0.6276, 0, 0.6, 0.4356, 0, 0.7, 0.2825, 0, 0.8, 0.1619, 0, 0.9, 0.0689, 0, 1, 0, 0), Transparency = S(0, 0, 0, 1, 0, 0), Brightness = 2, LightEmission = 1, LightInfluence = 0, Drag = 4, ZOffset = 1, EmissionDirection = Enum.NormalId.Left, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = true, Squash = S(0, 0, 0.3, 0.1, -0.162, 0.3, 0.2, -0.2719, 0.3, 0.3, -0.3539, 0.3, 0.4, -0.4176, 0.3, 0.5, -0.4681, 0.3, 0.6, -0.5085, 0.3, 0.7, -0.5406, 0.3, 0.8, -0.566, 0.3, 0.9, -0.5855, 0.3, 1, -0.6, 0.3) } },
	{ Name = "streakA", At = "", Count = 4, Props = { Texture = "rbxassetid://7337572681", Lifetime = N(0.6, 1.5), Speed = N(7.1388, 35.694), SpreadAngle = Vector2.new(0, 360), Rotation = N(0, 0), RotSpeed = N(0, 0), Size = S(0, 0.1269, 0, 0.1015, 1.3643, 0, 0.2, 1.5614, 0, 0.3, 1.1712, 0, 0.4, 0.868, 0, 0.5, 0.6276, 0, 0.6, 0.4356, 0, 0.7, 0.2825, 0, 0.8, 0.1619, 0, 0.9, 0.0689, 0, 1, 0, 0), Transparency = S(0, 0, 0, 1, 0, 0), Brightness = 2, LightEmission = 0, LightInfluence = 0, Drag = 4, ZOffset = 1, EmissionDirection = Enum.NormalId.Left, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = true, Squash = S(0, 0, 0.3, 0.1, -0.162, 0.3, 0.2, -0.2719, 0.3, 0.3, -0.3539, 0.3, 0.4, -0.4176, 0.3, 0.5, -0.4681, 0.3, 0.6, -0.5085, 0.3, 0.7, -0.5406, 0.3, 0.8, -0.566, 0.3, 0.9, -0.5855, 0.3, 1, -0.6, 0.3) } },
	{ Name = "glintB", At = "", Count = 4, Props = { Texture = "rbxassetid://7922645282", Lifetime = N(0.6, 2), Speed = N(3.5694, 28.5552), SpreadAngle = Vector2.new(0, 432), Rotation = N(-360, 360), RotSpeed = N(-200, 200), Size = S(0, 0, 0, 0.0561, 0.2967, 0.1044, 0.3952, 0.2967, 0.067, 1, 0, 0), Transparency = S(0, 0, 0, 1, 0, 0), Brightness = 1, LightEmission = 1, LightInfluence = 0, Drag = 3, ZOffset = 1, EmissionDirection = Enum.NormalId.Left, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = true } },
}
DashVento.Parts = PARTS

local model: Part? = nil
local function template(): Part
	if model then
		return model
	end
	local part = Instance.new("Part")
	part.Name = "DashVento"
	part.Size, part.Transparency = SIZE, 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless, part.CastShadow = false, false, false, true, false
	local at: { [string]: Instance } = { [""] = part }
	for name, spot in pairs(SPOTS) do
		local a = Instance.new("Attachment")
		a.Name, a.CFrame = name, spot
		a.Parent = part
		at[name] = a
	end
	for _, spec in ipairs(PARTS) do
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Enabled, e.Color = spec.Name, false, WHITE
		for key, value in pairs(spec.Props) do
			(e :: any)[key] = value
		end
		e:SetAttribute("Count", spec.Count)
		e.Parent = at[spec.At]
	end
	model = part
	return part
end

-- solta o vento preso no corpo. `yaw` = para onde vai o dash, em graus a partir da frente do corpo
function DashVento.play(root: BasePart, yaw: number, folder: Instance)
	local part = template():Clone()
	part.CFrame = root.CFrame * CFrame.Angles(0, math.rad(yaw), 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, part
	weld.Parent = part
	part.Parent = folder
	local share = 1 - 0.5 * Graphics.Busy -- tela lotada: metade das partículas
	for _, e in ipairs(part:GetDescendants()) do
		if e:IsA("ParticleEmitter") then
			e:Emit(math.max(1, math.floor((e:GetAttribute("Count") :: number) * share + 0.5)))
		end
	end
	task.delay(2, part.Destroy, part)
end

-- baixa as imagens antes do primeiro dash
function DashVento.preload()
	local list = {}
	for _, spec in ipairs(PARTS) do
		table.insert(list, spec.Props.Texture)
	end
	pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
end

return DashVento
