--!strict
-- SceneryLod (LocalScript) — StarterPlayer > StarterPlayerScripts > World > SceneryLod
-- Deixa o jogo leve, só na sua tela. O enfeite de cada ilha é dividido em quadras de 96 studs e cada quadra tem níveis:
--   miudeza (capim, flores, frisos de janela): aparece até TINY_AT da câmera;
--   peças pequenas (pedras, lanternas, degraus, vigas curtas): até SMALL_AT;
--   árvores e arbustos: até PLANTS_AT;
--   casas, castelos e montanhas: até a ilha inteira sumir no horizonte (GONE).
-- Assim uma ilha grande não custa mais que uma pequena: só o que está em volta de você tem todos os detalhes.

local CELL = 96
local TINY_AT, SMALL_AT, PLANTS_AT = 200, 330, 1500
local SLACK = 24 -- folga entre esconder e mostrar, para não piscar na divisa
local GONE, BACK = 2000, 1800 -- a ilha some por inteiro / volta a aparecer
local SMALL = 8 -- maior lado de uma peça solta "pequena"
local SMALL_IN_MODEL = 5 -- o mesmo para peças dentro de casas, árvores, castelo...
local PER_STEP = 300 -- peças movidas por quadro, para não travar
local RESCAN, QUIET = 5, 4 -- procura peças novas a cada 5 s, até 4 buscas seguidas sem novidade

local PLANTS: { [string]: boolean } = { Tree = true, CherryTree = true, PineTree = true, Palm = true, SnowPine = true, WildTree = true, Cactus = true, Lantern = true }
local SOFT: { [string]: boolean } = { Bush = true, Bamboo = true, BambooLeaf = true, BurntTree = true, BasaltColumn = true }

local TWIGS: { [string]: boolean } = { Root = true, Branch = true, Coconut = true, Petals = true, CactusFlower = true }

local Olhar = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Olhar"))
local islands = workspace:WaitForChild("Islands", 60)
if not islands then
	return
end

-- o SceneryLife precisa ver cada ilha inteira antes de algo ser escondido (sem ele, segue depois de 45 s)
local limit = os.clock() + 45
local Graphics = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Graphics"))

type Entry = { inst: Instance, home: Instance }
type Cell = { x: number, z: number, list: { Entry }, range: number, hidden: boolean }
type Place = { deco: Instance, cells: { [string]: Cell }, known: { [Instance]: boolean }, scannedAt: number, quiet: number, gone: boolean }
local places: { [Instance]: Place } = {}

local function put(place: Place, inst: Instance, home: Instance, at: Vector3, range: number)
	place.known[inst] = true
	local x, z = math.floor(at.X / CELL), math.floor(at.Z / CELL)
	local key = x .. "," .. z .. "," .. range
	local cell = place.cells[key]
	if not cell then
		cell = { x = (x + 0.5) * CELL, z = (z + 0.5) * CELL, list = {}, range = range, hidden = false }
		place.cells[key] = cell
	end
	table.insert(cell.list, { inst = inst, home = home })
	if cell.hidden then
		inst.Parent = nil
	end
end

local function rangeOf(part: BasePart): number
	return if math.max(part.Size.X, part.Size.Y, part.Size.Z) < 3.2 then TINY_AT else SMALL_AT
end

local function isSmall(inst: Instance, size: number): boolean
	-- as janelas acesas ficam: são elas que dão vida às casas no horizonte
	if not inst:IsA("BasePart") or inst.Name == "WindowPaper" then
		return false
	end
	local s = inst.Size
	-- varetas (fileiras de telha, colunas finas, corrimões): compridas, mas de longe ninguém vê
	local thin = s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z) < 1.1
	return thin or math.max(s.X, s.Y, s.Z) < size
end

local function scan(place: Place): boolean
	local found = false
	for _, inst in ipairs(place.deco:GetChildren()) do
		if inst:IsA("BasePart") then
			if not place.known[inst] and (SOFT[inst.Name] or isSmall(inst, SMALL)) then
				put(place, inst, place.deco, inst.Position, if SOFT[inst.Name] then PLANTS_AT else rangeOf(inst))
				found = true
			end
		elseif inst:IsA("Model") and not place.known[inst] then
			local first = inst:FindFirstChildWhichIsA("BasePart")
			if first and PLANTS[inst.Name] then
				put(place, inst, place.deco, first.Position, PLANTS_AT)
				for _, child in ipairs(inst:GetChildren()) do -- de longe a árvore fica só com tronco e copa
					if TWIGS[child.Name] then
						put(place, child, inst, first.Position, SMALL_AT)
					end
				end
				found = true
			elseif first then
				for _, child in ipairs(inst:GetChildren()) do
					if not place.known[child] and isSmall(child, SMALL_IN_MODEL) then
						put(place, child, inst, (child :: BasePart).Position, rangeOf(child :: BasePart))
						found = true
					end
				end
			end
		end
	end
	return found
end

local moved = 0
local function switch(cell: Cell, hide: boolean)
	cell.hidden = hide
	for _, entry in ipairs(cell.list) do
		entry.inst.Parent = if hide then nil else entry.home
		moved += 1
		if moved % PER_STEP == 0 then
			task.wait()
		end
	end
end

local function update(root: Instance, eye: Vector3)
	local ground = root:FindFirstChild("Ground")
	local place = places[root]
	if not place then
		local deco = root:FindFirstChild("Decoration")
		if not deco or not ground or (root.Parent == islands and not root:GetAttribute("SceneryReady") and os.clock() < limit) then
			return
		end
		place = { deco = deco, cells = {}, known = {}, scannedAt = -RESCAN, quiet = 0, gone = false }
		local mine = place :: Place
		deco.ChildAdded:Connect(function(child: Instance)
			if not mine.known[child] then
				mine.quiet = 0 -- chegou peça nova (streaming): procura de novo
			end
		end)
		places[root] = place
	end
	if not ground or not ground:IsA("BasePart") then
		return
	end
	local distance = (eye - ground.Position).Magnitude
	if place.gone then
		if distance < BACK then
			place.gone = false
			place.deco.Parent = root
			task.wait() -- uma ilha por quadro
		end
		return
	elseif distance > GONE then
		place.gone = true
		place.deco.Parent = nil
		task.wait()
		return
	end
	if place.quiet < QUIET and os.clock() - place.scannedAt >= RESCAN then
		place.scannedAt = os.clock()
		place.quiet = if scan(place) then 0 else place.quiet + 1
	end
	local scale = Graphics.Current.Range -- janela Gráficos: no Baixo os enfeites somem mais cedo
	for _, cell in pairs(place.cells) do
		local range = cell.range * scale
		local d = math.sqrt((eye.X - cell.x) ^ 2 + (eye.Z - cell.z) ^ 2)
		if cell.hidden and d < range then
			switch(cell, false)
		elseif not cell.hidden and d > range + SLACK then
			switch(cell, true)
		end
	end
end

while true do
	local camera = workspace.CurrentCamera
	if camera then
		local eye = Olhar.of(camera)
		for _, root in ipairs(islands:GetChildren()) do
			update(root, eye)
		end
		local sea = workspace:FindFirstChild("Sea")
		for _, root in ipairs(sea and sea:GetChildren() or {}) do
			update(root, eye)
		end
	end
	task.wait(0.3)
end
