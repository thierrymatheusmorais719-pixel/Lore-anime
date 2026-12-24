--!strict
-- CityLod (LocalScript) — StarterPlayer > StarterPlayerScripts > World > CityLod
-- Desempenho e clima dos mapas de Workspace.Maps. As quadras longe da câmera perdem (só na sua tela) postes, bancos,
-- árvores e as luzes deles; prédios e ruas continuam. Ao chegar na cidade, o céu muda para o entardecer dela.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Scenery = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Scenery"))
local Olhar = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Olhar"))

local SHOW, HIDE = 230, 270 -- a folga entre os dois evita ficar piscando na divisa

local maps = workspace:WaitForChild("Maps", 60)
if not maps then
	return
end

type Cell = { folder: Instance, home: Instance, center: Vector3 }
local cells: { Cell } = {}
local known: { [Instance]: boolean } = {}
local function scan()
	for _, map in ipairs(maps:GetChildren()) do
		local props = map:FindFirstChild("Props")
		for _, f in ipairs(props and props:GetChildren() or {}) do
			local center = f:GetAttribute("Center")
			if not known[f] and typeof(center) == "Vector3" then
				known[f] = true
				table.insert(cells, { folder = f, home = props :: Instance, center = center })
			end
		end
	end
end

local current = ""
while true do
	scan()
	local camera = workspace.CurrentCamera
	local eye = if camera then Olhar.of(camera) else Vector3.zero
	for _, cell in ipairs(cells) do
		local distance = (eye - cell.center).Magnitude
		local shown = cell.folder.Parent ~= nil
		if shown and distance > HIDE then
			cell.folder.Parent = nil
			task.wait()
		elseif not shown and distance < SHOW then
			cell.folder.Parent = cell.home
			task.wait() -- uma quadra por quadro, para não travar
		end
	end
	local inside = ""
	for _, map in ipairs(maps:GetChildren()) do
		local center, half = map:GetAttribute("Center"), map:GetAttribute("Half")
		if typeof(center) == "Vector3" and type(half) == "number" and (eye - center).Magnitude < half * 1.6 then
			inside = map.Name
		end
	end
	if inside ~= current then
		current = inside
		if inside ~= "" then
			Scenery.applyMood(inside)
		end
	end
	task.wait(0.4)
end
