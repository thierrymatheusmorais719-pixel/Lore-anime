--!strict
-- DamageNumbers (ModuleScript) — ReplicatedStorage > Modules > DamageNumbers
-- Números de dano flutuantes REAPROVEITADOS (object pooling): as placas ficam guardadas e são usadas de novo, em vez de criar e
-- destruir uma por golpe. Com o Colosso acertando vinte inimigos de uma vez, isso evita engasgos. Roda só no CLIENTE.

local TweenService = game:GetService("TweenService")
local NumberFormat = require(script.Parent:WaitForChild("NumberFormat"))
local Ui = require(script.Parent:WaitForChild("FantasyUi"))

local DamageNumbers = {}
DamageNumbers.Max = 60 -- na tela ao mesmo tempo; passou disso, a mais antiga dá lugar

local STYLE = {
	hit = { prefix = "", color = Color3.fromRGB(255, 255, 255), w = 110, h = 40 },
	skill = { prefix = "✦ ", color = Color3.fromRGB(255, 220, 80), w = 170, h = 60 },
	ult = { prefix = "☄ ", color = Color3.fromRGB(120, 240, 255), w = 230, h = 78 },
}
type Plate = { anchor: Part, board: BillboardGui, text: TextLabel, tag: TextLabel, scale: UIScale, serial: number }
local free: { Plate } = {}
local used: { Plate } = {}
local folder: Instance

local function newPlate(): Plate
	local anchor = Instance.new("Part")
	anchor.Name = "DamageNumber"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = false, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	local board = Instance.new("BillboardGui")
	board.AlwaysOnTop = true
	board.Adornee = anchor
	board.Parent = anchor
	local function line(name: string): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Font = Ui.FONT
		t.TextScaled = true
		t.TextStrokeColor3 = Color3.fromRGB(20, 12, 30)
		t.Parent = board
		return t
	end
	local text, tag = line("Text"), line("Tag")
	tag.Size = UDim2.fromScale(1, 0.32)
	tag.Text = "CRÍTICO"
	tag.TextColor3 = Color3.fromRGB(255, 220, 80)
	local scale = Instance.new("UIScale")
	scale.Parent = text
	return { anchor = anchor, board = board, text = text, tag = tag, scale = scale, serial = 0 }
end

local function tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad), goal):Play()
end
local function store(p: Plate)
	p.serial += 1
	p.anchor.Parent = nil
	local i = table.find(used, p)
	if i then
		table.remove(used, i)
	end
	table.insert(free, p)
end

function DamageNumbers.start(parent: Instance)
	folder = parent
end

function DamageNumbers.show(pos: Vector3, amount: number, kind: string, crit: boolean, tint: Color3?)
	local style = (STYLE :: any)[kind] or STYLE.hit
	if #used >= DamageNumbers.Max then
		store(used[1])
	end
	local p = table.remove(free) or newPlate()
	table.insert(used, p)
	p.serial += 1
	local serial = p.serial
	p.anchor.CFrame = CFrame.new(pos + Vector3.new((math.random() - 0.5) * 3, math.random() * 1.5, (math.random() - 0.5) * 3))
	p.board.Size = UDim2.fromOffset(style.w * (if crit then 1.25 else 1), style.h * (if crit then 1.35 else 1))
	p.board.StudsOffset = Vector3.zero
	p.text.Text = style.prefix .. NumberFormat.short(amount) .. (if crit then "!" else "")
	p.text.TextColor3 = if crit then Color3.fromRGB(255, 70, 50) else tint or style.color
	p.text.Size, p.text.Position = UDim2.fromScale(1, if crit then 0.72 else 1), UDim2.fromScale(0, if crit then 0.28 else 0)
	for _, t in ipairs({ p.text, p.tag }) do
		t.TextTransparency, t.TextStrokeTransparency = 0, 0.1
	end
	p.tag.Visible = crit
	p.scale.Scale = if crit or style ~= STYLE.hit then 1.9 else 1.4
	p.anchor.Parent = folder
	tween(p.scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(p.board, 0.9, { StudsOffset = Vector3.new(0, 3, 0) })
	task.delay(0.55, function()
		if p.serial == serial then
			tween(p.text, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
			tween(p.tag, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
	task.delay(1.05, function()
		if p.serial == serial then
			store(p)
		end
	end)
end

return DamageNumbers
