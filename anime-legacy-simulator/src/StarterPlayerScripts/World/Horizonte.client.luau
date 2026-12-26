--!strict
-- Horizonte (LocalScript) — StarterPlayer > StarterPlayerScripts > World > Horizonte
-- A cidade, os cais, as pousadas e as pessoas de missão existem no mapa inteiro. Aqui, só na sua tela, a peça tão longe que ocuparia uns
-- 3 pontinhos deixa de ser desenhada: frisos e postes somem cedo, paredes e telhados ficam até o horizonte. Nada é removido do jogo.
-- As ilhas têm o seu próprio controle (SceneryLod).

local Modules = game:GetService("ReplicatedStorage"):WaitForChild("Modules")
local Graphics = require(Modules:WaitForChild("Graphics"))
local Olhar = require(Modules:WaitForChild("Olhar"))

local CELL = 128
local PER_SIZE = 240 -- studs de distância para cada stud de tamanho
local RANGES = { 300, 450, 700, 1050, 1500, 2100 } -- distâncias em que as quadras são conferidas; peça maior que isso aparece sempre
local PER_STEP = 250 -- peças trocadas por quadro

type Cell = { x: number, z: number, range: number, parts: { [Instance]: boolean }, hidden: boolean }
local cells: { [string]: Cell } = {}
local where: { [Instance]: Cell } = {}

-- até onde esta peça se vê (nil = sempre). Vareta comprida conta pela grossura, e não só pelo comprimento
local function rangeOf(p: BasePart): number?
	local s = p.Size
	local long, short = math.max(s.X, s.Y, s.Z), math.min(s.X, s.Y, s.Z)
	local reach = math.max(s.X + s.Y + s.Z - long - short, long / 4) * PER_SIZE
	for _, range in ipairs(RANGES) do
		if reach <= range then
			return range
		end
	end
	return nil
end

local function add(d: Instance)
	if where[d] or not d:IsA("BasePart") or d.Transparency >= 1 or d:FindFirstAncestor("Props") then -- Props é do CityLod
		return
	end
	local range = rangeOf(d)
	if not range then
		return
	end
	local x, z = d.Position.X // CELL, d.Position.Z // CELL
	local key = x .. "," .. z .. "," .. range
	local cell = cells[key]
	if not cell then
		cell = { x = (x + 0.5) * CELL, z = (z + 0.5) * CELL, range = range, parts = {}, hidden = false }
		cells[key] = cell
	end
	cell.parts[d] = true
	where[d] = cell
	if cell.hidden then
		d.LocalTransparencyModifier = 1
	end
end
local function forget(d: Instance)
	local cell = where[d]
	if cell then
		cell.parts[d], where[d] = nil, nil
	end
end

local function watch(root: Instance)
	root.DescendantAdded:Connect(add)
	root.DescendantRemoving:Connect(forget)
	for i, d in ipairs(root:GetDescendants()) do
		add(d)
		if i % 1500 == 0 then
			task.wait()
		end
	end
end
for _, name in ipairs({ "Maps", "Pousadas", "Quebraveis", "QuestNpcs" }) do
	task.spawn(function()
		local root = workspace:WaitForChild(name, 120)
		if root then
			watch(root)
		end
	end)
end
task.spawn(function()
	local sea = workspace:WaitForChild("Sea", 120)
	local docks = sea and sea:WaitForChild("Docks", 60)
	if docks then
		watch(docks)
	end
end)

while true do
	local camera = workspace.CurrentCamera
	if camera then
		local eye, scale, moved = Olhar.of(camera), math.min(1, Graphics.Current.Range), 0
		for _, cell in pairs(table.clone(cells)) do
			local d = math.sqrt((eye.X - cell.x) ^ 2 + (eye.Z - cell.z) ^ 2)
			local limit = cell.range * scale + CELL * 0.7 -- a ponta mais próxima da quadra
			if (cell.hidden and d < limit) or (not cell.hidden and d > limit + 40) then
				cell.hidden = not cell.hidden
				for p in pairs(table.clone(cell.parts)) do
					if where[p] == cell then
						(p :: BasePart).LocalTransparencyModifier = if cell.hidden then 1 else 0
					end
					moved += 1
					if moved % PER_STEP == 0 then
						task.wait()
					end
				end
			end
		end
	end
	task.wait(0.3)
end
