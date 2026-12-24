--!strict
-- DayClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > DayClient
-- Move o sol e a lua, repinta o céu conforme a hora (Scenery) e acende as lanternas, janelas e postes ao anoitecer, um a um.
-- Nenhuma peça é criada: só muda o material e liga a luz que já existe no mapa. De dia as lanternas ficam apagadas, o que pesa menos.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local DayCycle = require(Modules:WaitForChild("DayCycle"))
local Scenery = require(Modules:WaitForChild("Scenery"))

if not DayCycle.Enabled then
	return
end

local PAPER, GLASS = Color3.fromRGB(226, 214, 192), Color3.fromRGB(104, 134, 160)
-- peças que acendem à noite e a cor que têm apagadas (misturada com a cor delas)
local LAMPS: { [string]: { off: Color3, mix: number } } = {
	PaperLantern = { off = PAPER, mix = 0.35 },
	Lamp = { off = PAPER, mix = 0.45 },
	FloatLamp = { off = PAPER, mix = 0.4 },
	WindowPaper = { off = PAPER, mix = 0.7 },
	ShrineInside = { off = PAPER, mix = 0.5 },
	LightLamp = { off = PAPER, mix = 0.4 },
	LampGlow = { off = PAPER, mix = 0.6 },
	CabinWindow = { off = GLASS, mix = 0.75 },
	WindowLit = { off = GLASS, mix = 0.75 },
	ShopWindow = { off = GLASS, mix = 0.55 },
	SignGlow = { off = PAPER, mix = 0.2 },
}
local PER_FRAME = 60 -- peças trocadas por quadro
local CLOCK_STEP, PAINT_STEP, LAMP_STEP = 0.1, 2, 0.5

type Lamp = { part: BasePart, light: Light?, on: Color3, off: Color3, luck: number, lit: boolean }
local lamps: { Lamp } = {}
local known: { [Instance]: boolean } = {}
local random = Random.new(7)

local function add(inst: Instance)
	local style = LAMPS[inst.Name]
	if not style or known[inst] or not inst:IsA("BasePart") then
		return
	end
	known[inst] = true
	table.insert(lamps, { part = inst, light = inst:FindFirstChildWhichIsA("Light"), on = inst.Color, off = inst.Color:Lerp(style.off, style.mix), luck = random:NextNumber(), lit = true })
end
-- a peça que o SceneryLod ou o CityLod escondeu volta com DescendantAdded; as já conhecidas são ignoradas
local function watch(root: Instance)
	root.DescendantAdded:Connect(add)
	for _, d in ipairs(root:GetDescendants()) do
		add(d)
	end
end
local ROOTS = { Islands = true, Maps = true, Sea = true }
for _, c in ipairs(workspace:GetChildren()) do
	if ROOTS[c.Name] then
		watch(c)
	end
end
workspace.ChildAdded:Connect(function(c: Instance)
	if ROOTS[c.Name] then
		watch(c)
	end
end)

local function switch(lamp: Lamp, lit: boolean)
	lamp.lit = lit
	lamp.part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	lamp.part.Color = if lit then lamp.on else lamp.off
	if not lamp.light then -- a luz pode ter chegado depois da peça
		lamp.light = lamp.part:FindFirstChildWhichIsA("Light")
	end
	if lamp.light then
		lamp.light.Enabled = lit
	end
end

local hour = DayCycle.clock()
if not Scenery.held() then
	Lighting.ClockTime = hour
end
Scenery.setHour(hour, 0.5)
local sinceClock, sincePaint, sinceLamps, cursor = 0, 0, 0, 0
RunService.Heartbeat:Connect(function(dt: number)
	sinceClock += dt
	sincePaint += dt
	sinceLamps += dt
	if sinceClock >= CLOCK_STEP then
		sinceClock = 0
		local now = DayCycle.clock()
		local jump = math.abs((now - hour + 12) % 24 - 12)
		hour = now
		if not Scenery.held() then
			Lighting.ClockTime = now
		end
		if jump > 0.5 then -- o ADM mudou a hora
			sincePaint = 0
			Scenery.setHour(now, 1.5)
		elseif sincePaint >= PAINT_STEP then
			sincePaint = 0
			Scenery.setHour(now, PAINT_STEP)
		end
	end
	if cursor > 0 or sinceLamps >= LAMP_STEP then
		sinceLamps = 0
		local dark = Scenery.stormy() -- tempestade fechada: acendem também de dia
		local changed, looked = 0, 0
		while cursor < #lamps and changed < PER_FRAME and looked < 800 do
			cursor += 1
			looked += 1
			local lamp = lamps[cursor]
			local lit = dark or DayCycle.lampOn(hour, lamp.luck)
			if lit ~= lamp.lit then
				switch(lamp, lit)
				changed += 1
			end
		end
		if cursor >= #lamps then
			cursor = 0
		end
	end
end)
