-- Fotos dos dois olhos que abrem a chegada do Vigia da Tempestade: o módulo REAL OlharTempestade no simulador. Uso: tools/preview/olhar.py
local RS = game:GetService("ReplicatedStorage")
local Olhar = require(RS.Modules.OlharTempestade)
local p = SIM.addPlayer("Dono", 1)
SIM.run(1)
local pg = SIM.setupClient(p, 1600, 900)
local VW, VH = 1600, 900
local function flat(root) for _, d in ipairs(root:GetDescendants()) do if d:IsA("ImageLabel") then d.ScaleType = Enum.ScaleType.Stretch end end end -- o padrão do Roblox
local function frames() end
--#LAYOUT
task.spawn(Olhar.preload)
for _ = 1, 4000 do
	if Olhar.ready() or SIM.errors[1] then break end
	SIM.frames(1)
end
do -- as duas folhas do rosto, para a prévia 3D
	local head = Instance.new("Part")
	head.Name, head.Size = "Head", Vector3.new(1.2, 1.2, 1.2)
	head.Parent = p.Character
	Olhar.mask(p.Character, 1)
	local sheet = p.Character:FindFirstChild("OlharRosto", true)
	for _, name in ipairs({ "Fechados", "Acesos" }) do
		local g = Instance.new("ScreenGui")
		g.Name = "Folha"
		g.Parent = pg
		for _, n in ipairs({ "Pele", name }) do
			local l = sheet:FindFirstChild(n, true)
			local c = Instance.new("ImageLabel")
			c.Size, c.BackgroundTransparency, c.ImageContent, c.ImageColor3, c.ZIndex = UDim2.fromScale(1, 1), 1, l.ImageContent, if n == "Pele" then Color3.fromRGB(240, 200, 190) else l.ImageColor3, if n == "Pele" then 1 else 2
			c.Parent = g
		end
		flat(g)
		snapshot("rosto_" .. name)
		g:Destroy()
	end
	head:Destroy()
end
print("PRONTO " .. tostring(Olhar.ready()) .. " " .. tostring(SIM.errors[1]))
task.spawn(Olhar.scene)
local gone = 0
for i, t in ipairs({ 0.42, 1.5, 2.5, 2.84, 3.0, 3.9, 4.09, 4.7, 5.8 }) do
	SIM.frames(math.round(t * 60) - gone)
	gone = math.round(t * 60)
	flat(pg.OlharTempestade)
	snapshot("olhar_" .. i)
end
for _, e in ipairs(SIM.errors) do print("ERRO " .. tostring(e)) end
