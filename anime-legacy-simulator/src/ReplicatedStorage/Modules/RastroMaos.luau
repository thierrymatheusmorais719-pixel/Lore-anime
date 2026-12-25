--!strict
-- RastroMaos (ModuleScript) — ReplicatedStorage > Modules > RastroMaos
-- Rastro de luz que as mãos (e os pés, no chute) deixam no ar durante os golpes, na cor do poder. Segue a mão de verdade, então
-- acompanha qualquer animação. Cada corpo guarda os seus rastros e reaproveita. Roda só no CLIENTE.

local RastroMaos = {}
export type Limb = "LeftHand" | "RightHand" | "LeftFoot" | "RightFoot"
type Set = { trails: { [string]: { Trail } }, till: { [string]: number } }
local sets: { [Model]: Set } = setmetatable({}, { __mode = "k" }) :: any
local WHITE = Color3.new(1, 1, 1)
local HANDS: { Limb } = { "LeftHand", "RightHand" }

local function build(part: BasePart): { Trail }
	local made = {}
	-- a faixa larga é a cor; a fina, por cima, é o miolo claro
	for order, half in ipairs({ 0.62, 0.2 }) do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name, b.Name = "RastroA", "RastroB"
		a.Position, b.Position = Vector3.new(0, -half, 0), Vector3.new(0, half, 0)
		a.Parent, b.Parent = part, part
		local t = Instance.new("Trail")
		t.Name = "RastroMao"
		t.Attachment0, t.Attachment1 = a, b
		t.FaceCamera = true
		t.Lifetime = if order == 1 then 0.2 else 0.13
		t.MinLength = 0.05
		t.LightEmission = if order == 1 then 0.6 else 1
		t.LightInfluence = 0
		t.Transparency = NumberSequence.new(if order == 1 then 0.35 else 0.05, 1)
		t.WidthScale = NumberSequence.new(1, 0)
		t.Enabled = false
		t.Parent = part
		made[order] = t
	end
	return made
end

function RastroMaos.play(model: Model?, color: Color3, time: number, limbs: { Limb }?)
	if not model or not model.Parent then
		return
	end
	local camera = workspace.CurrentCamera
	local root = model.PrimaryPart
	if not camera or not root or (camera.CFrame.Position - root.Position).Magnitude > 160 then
		return
	end
	local set = sets[model]
	if not set then
		set = { trails = {}, till = {} }
		sets[model] = set
	end
	local till = os.clock() + time
	for _, name in ipairs(limbs or HANDS) do
		local part = model:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then
			continue
		end
		local trails = set.trails[name]
		if not trails or trails[1].Parent ~= part then
			trails = build(part)
			set.trails[name] = trails
		end
		trails[1].Color = ColorSequence.new(color)
		trails[2].Color = ColorSequence.new(color:Lerp(WHITE, 0.75), color)
		for _, t in ipairs(trails) do
			t.Enabled = true
		end
		set.till[name] = math.max(set.till[name] or 0, till)
		task.delay(time + 0.02, function()
			if os.clock() >= (set.till[name] or 0) then
				for _, t in ipairs(trails) do
					t.Enabled = false
				end
			end
		end)
	end
end

return RastroMaos
