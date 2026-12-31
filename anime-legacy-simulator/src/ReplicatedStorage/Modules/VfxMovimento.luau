--!strict
-- VfxMovimento (ModuleScript) — ReplicatedStorage > Modules > VfxMovimento
-- Efeitos de movimento e defesa: dash, anel de ar do pulo, poeira do pouso, faísca dourada da defesa perfeita,
-- choque no bloqueio e estilhaços da guarda quebrada. Só desenho, no CLIENTE.

local TweenService = game:GetService("TweenService")
local Audio = require(script.Parent:WaitForChild("Audio"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local DashVento = require(script.Parent:WaitForChild("DashVento"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rand = Vector3.new, Formas.rand
local VfxMovimento = {}

local WHITE = Color3.new(1, 1, 1)
local AIR = Color3.fromRGB(214, 236, 255)
local GOLD = Color3.fromRGB(255, 204, 84)
local STEEL = Color3.fromRGB(150, 200, 255)

local function fxFolder(): Instance
	return workspace:FindFirstChild("LocalFx") or workspace
end

-- IMAGEM: cópia lisa do corpo, parada no ar, que some
function VfxMovimento.afterimage(model: Model, color: Color3, life: number)
	local ghost = Instance.new("Folder")
	ghost.Name = "Afterimage"
	for _, limb in ipairs(model:GetChildren()) do
		if limb:IsA("BasePart") and limb.Transparency < 1 then
			local copy = limb:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.CanCollide, copy.CanTouch, copy.CanQuery = false, false, false
			copy.CastShadow = false
			copy.Material = Enum.Material.Neon
			copy.Color = color
			copy.Transparency = 0.45
			copy.Parent = ghost
			TweenService:Create(copy, TweenInfo.new(life, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
		end
	end
	ghost.Parent = fxFolder()
	task.delay(life + 0.05, ghost.Destroy, ghost)
end

-- DASH (do sistema enviado pelo dono do jogo): vento preso no corpo, sombras brancas do corpo inteiro e um rastro fino em cada braço e perna
local MOST = 40 -- peças por sombra
local function ghost(model: Model, life: number)
	local group = Instance.new("Folder")
	group.Name = "Afterimage"
	local count = 0
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 1 and part.Size.Magnitude < 14 and count < MOST then
			count += 1
			local copy = part:Clone()
			for _, child in ipairs(copy:GetChildren()) do
				if not child:IsA("DataModelMesh") then
					child:Destroy()
				end
			end
			copy.Anchored = true
			copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.CastShadow = false, false, false, false
			copy.Color = WHITE
			copy.Transparency = 1 - (1 - part.Transparency) * 0.55
			copy.Parent = group
			TweenService:Create(copy, TweenInfo.new(life, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
		end
	end
	group.Parent = fxFolder()
	task.delay(life + 0.05, group.Destroy, group)
end

type Trails = { list: { Trail }, turn: number }
local trailsOf: { [Model]: Trails } = setmetatable({}, { __mode = "k" }) :: any
local function trails(model: Model): Trails
	local old = trailsOf[model]
	if old then
		return old
	end
	local new: Trails = { list = {}, turn = 0 }
	for _, name in ipairs({ "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local ends = {}
			for i = 1, 2 do
				local a = Instance.new("Attachment")
				a.Name = "DashPonta"
				a.Position = V(0, limb.Size.Y * (if i == 1 then 0.4 else -0.4), 0)
				a.Parent = limb
				ends[i] = a
			end
			local t = Instance.new("Trail")
			t.Name = "DashRastro"
			t.Attachment0, t.Attachment1 = ends[1], ends[2]
			t.Lifetime, t.FaceCamera, t.Enabled = 0.16, true, false
			t.Color = ColorSequence.new(WHITE)
			t.WidthScale = kit.seq(0, 0.12, 1, 0.02)
			t.Transparency = kit.seq(0, 0.55, 0.5, 0.75, 1, 1)
			t.Parent = limb
			table.insert(new.list, t)
		end
	end
	trailsOf[model] = new
	return new
end
local function enable(set: Trails, on: boolean)
	for _, t in ipairs(set.list) do
		t.Enabled = on
	end
end

-- `yaw` = para onde vai, em graus a partir da frente do corpo
function VfxMovimento.dash(model: Model?, pos: Vector3, yaw: number, time: number, every: number)
	Audio.play("Esquiva", 1, 1, pos)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not model or not root or not root:IsA("BasePart") or not kit.visible(pos) then
		return
	end
	DashVento.play(root, yaw, fxFolder())
	local set = trails(model)
	set.turn += 1
	local mine = set.turn
	enable(set, true)
	task.spawn(function()
		local till = os.clock() + time
		while model.Parent and set.turn == mine and os.clock() < till do
			ghost(model, 0.25)
			task.wait(every * (1 + 2 * Graphics.Busy)) -- tela lotada: sombras mais espaçadas
		end
		if set.turn == mine then
			enable(set, false)
		end
	end)
end
task.spawn(DashVento.preload)

-- pulo no ar: anel de ar embaixo dos pés, maior a cada pulo
function VfxMovimento.airJump(pos: Vector3, count: number)
	Audio.play("Jump", 0.5, 1 + count * 0.12, pos)
	local feet = pos + V(0, -2.8, 0)
	if not kit.visible(feet) then
		return
	end
	kit.ring(CFrame.new(feet), WHITE, 1, 7 + count * 1.5, 0.34, 0.5)
	kit.ring(CFrame.new(feet - V(0, 0.6, 0)), AIR, 0.6, 4.5 + count, 0.45, 0.8)
	Formas.swirl(CFrame.new(feet), 3 + count * 0.5, 6, 0.24, AIR, 0.4)
	local a = kit.at(kit.anchor(CFrame.new(feet), 1.4))
	kit.emitter(a, TEX.smoke, WHITE, { Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(9, 16), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(70, 70), Drag = 5,
		Size = kit.seq(0, 0.8, 1, 2.6), Transparency = kit.seq(0, 0.55, 1, 1), LightEmission = 0.4, LightInfluence = 1 }):Emit(12)
end

-- pouso: power de 0 a 1
function VfxMovimento.land(ground: Vector3, power: number)
	if not kit.visible(ground) then
		return
	end
	local soil = kit.soil(ground)
	kit.dust(ground, 4 + 7 * power, soil.color)
	kit.groundRing(ground, WHITE, 6 + 9 * power, 0.35, 0.45)
	if power > 0.5 then
		kit.cracks(ground, 4 + 5 * power, soil.color:Lerp(Color3.new(0, 0, 0), 0.6), 7, 1.8)
		kit.debris(ground, 3, 8, 26 * power, 0.7)
		kit.rocks(ground, 3.5 + 2 * power, 8, 1.1)
	end
end

-- deslizando no chão (ou saindo de um pulo longo e de um rolamento): terra do próprio lugar, solta atrás do pé
function VfxMovimento.slide(root: BasePart, size: number)
	local ground = Formas.floor(root.Position, root.Position.Y - 3)
	if kit.visible(ground) and root.Position.Y - ground.Y < 5 then
		kit.dust(ground - root.CFrame.LookVector * 1.2, size, kit.soil(ground).color)
	end
end

-- defesa perfeita: cruz de luz dourada e chuva de faíscas
function VfxMovimento.parry(pos: Vector3)
	Audio.play("Parry", 0.8, 1, pos)
	if not kit.visible(pos) then
		return
	end
	if not kit.combat("Critico", CFrame.new(pos), { Size = 8, Color = GOLD }) then
		Formas.starburst(pos, 3.6, GOLD, 0.22)
		kit.flash(pos, GOLD, 2.2)
		kit.light(kit.anchor(CFrame.new(pos), 0.5), GOLD, 22, 0.4)
	end
	Formas.spikes(pos, WHITE, 6, 0.4, 7, 0.32, 0.24)
	Formas.spikes(pos, GOLD, 10, 0.8, 5, 0.24, 0.3)
	kit.ring(CFrame.new(pos) * CFrame.Angles(math.rad(90), 0, rand(0, 3)), GOLD, 0.6, 9, 0.32, 0.5)
	kit.sparks(pos, GOLD, 26, 46)
	kit.sparks(pos, WHITE, 10, 30)
end

function VfxMovimento.blockHit(pos: Vector3)
	Audio.play("Block", 0.6, 1, pos)
	if not kit.visible(pos) then
		return
	end
	if not kit.combat("Golpe", CFrame.new(pos), { Size = 4, Color = STEEL }) then
		Formas.starburst(pos, 1.7, STEEL, 0.14)
	end
	kit.ring(CFrame.new(pos) * CFrame.Angles(math.rad(90), 0, 0), STEEL, 0.5, 4, 0.22, 0.3)
	kit.sparks(pos, STEEL, 9, 24)
end

-- guarda quebrada: lascas de vidro
function VfxMovimento.guardBreak(pos: Vector3)
	Audio.play("Break", 0.9, 1, pos)
	if not kit.visible(pos) then
		return
	end
	Formas.spikes(pos, Color3.fromRGB(255, 70, 60), 12, 0.6, 6, 0.3, 0.32)
	kit.ring(CFrame.new(pos) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(255, 90, 80), 1, 10, 0.4, 0.5)
	if not kit.combat("Forte", CFrame.new(pos), { Size = 9, Color = Color3.fromRGB(255, 70, 60) }) then
		kit.flash(pos, Color3.fromRGB(255, 120, 100), 2)
	end
	for _ = 1, 16 do
		local s = rand(0.3, 1.1)
		local out = V(rand(-1, 1), rand(-0.4, 1), rand(-1, 1))
		local chip = kit.solid(Enum.PartType.Wedge, Enum.Material.Metal, STEEL, V(0.08, s, s * 0.7), CFrame.new(pos) * CFrame.Angles(rand(0, 6), rand(0, 6), 0), 0.9)
		chip.Transparency = 0.25
		kit.tween(chip, 0.8, { CFrame = CFrame.new(pos + out * rand(3, 7) - V(0, 2, 0)) * CFrame.Angles(rand(-6, 6), rand(-6, 6), 0), Transparency = 1 }, Enum.EasingStyle.Quart)
	end
end

-- aviso do golpe de inimigo: brilho curto na altura do punho
function VfxMovimento.warn(pos: Vector3, scale: number)
	if kit.visible(pos) then
		Formas.starburst(pos, 1.5 * scale, Color3.fromRGB(255, 90, 60), 0.3)
		kit.ring(CFrame.new(pos) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(255, 120, 80), 3.4 * scale, 0.4, 0.4, 0.22)
	end
end

return VfxMovimento
