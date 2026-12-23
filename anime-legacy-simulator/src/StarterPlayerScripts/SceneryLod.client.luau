--!strict
-- SceneryLod (LocalScript) — StarterPlayer > StarterPlayerScripts > SceneryLod
-- Deixa o jogo leve: nas ilhas LONGE da câmera, tira (só na sua tela) os enfeites pequenos — capim, flores, pedras,
-- lanternas. Casas, árvores e o castelo continuam aparecendo no horizonte. Muito longe, no meio do mar, sai o enfeite
-- inteiro (fica só o relevo). Ao chegar perto, tudo volta.

local FAR = 380 -- distância até o centro da ilha
local GONE, BACK = 2000, 1800 -- some por inteiro / volta a aparecer
local SMALL = 8 -- maior lado de uma peça solta "pequena"
local SMALL_IN_MODEL = 5 -- o mesmo para peças dentro de casas, árvores, castelo...
local PER_STEP = 250 -- peças movidas por quadro, para não travar
local RESCAN = 5 -- segundos entre duas buscas numa ilha longe

local islands = workspace:WaitForChild("Islands", 60)
if not islands then
	return
end

-- o SceneryLife precisa ver o mapa inteiro antes de algo ser escondido (sem ele, segue depois de 15 s)
local limit = os.clock() + 15
while not islands:GetAttribute("SceneryReady") and os.clock() < limit do
	task.wait(0.2)
end

type Entry = { inst: Instance, home: Instance }

local function isSmall(inst: Instance, limit: number): boolean
	-- as janelas acesas ficam: são elas que dão vida às casas no horizonte
	return inst:IsA("BasePart") and inst.Name ~= "WindowPaper" and math.max(inst.Size.X, inst.Size.Y, inst.Size.Z) < limit
end

local function details(deco: Instance): { Entry }
	local list: { Entry } = {}
	for _, inst in ipairs(deco:GetChildren()) do
		if inst.Name == "Lantern" or isSmall(inst, SMALL) then
			table.insert(list, { inst = inst, home = deco })
		elseif inst:IsA("Model") then
			for _, child in ipairs(inst:GetChildren()) do
				if isSmall(child, SMALL_IN_MODEL) then
					table.insert(list, { inst = child, home = inst })
				end
			end
		end
	end
	return list
end

local stored: { [Instance]: { Entry } } = {}
local scannedAt: { [Instance]: number } = {}
local gone: { [Instance]: Instance } = {} -- ilha -> pasta Decoration guardada

local function move(list: { Entry }, back: boolean)
	for i, entry in ipairs(list) do
		entry.inst.Parent = if back then entry.home else nil
		if i % PER_STEP == 0 then
			task.wait()
		end
	end
end

while true do
	local camera = workspace.CurrentCamera
	local places = islands:GetChildren()
	local sea = workspace:FindFirstChild("Sea") -- ilhas do mar: mesma regra, com o alcance de cada uma
	if sea then
		table.move(sea:GetChildren(), 1, #sea:GetChildren(), #places + 1, places)
	end
	for _, island in ipairs(places) do
		local deco = island:FindFirstChild("Decoration")
		local ground = island:FindFirstChild("Ground")
		local distance = if camera and ground and ground:IsA("BasePart") then (camera.CFrame.Position - ground.Position).Magnitude else 0
		if gone[island] and distance < BACK then
			gone[island].Parent = island
			deco = gone[island]
			gone[island] = nil
			task.wait() -- uma ilha por quadro
		end
		if deco and distance > GONE then
			gone[island] = deco
			deco.Parent = nil
			task.wait()
		elseif deco and ground then
			local far = distance > (island:GetAttribute("LodRange") or FAR)
			local kept = stored[island]
			if far then
				if os.clock() - (scannedAt[island] or -RESCAN) >= RESCAN then
					scannedAt[island] = os.clock()
					local list = details(deco)
					local all = kept or {}
					table.move(list, 1, #list, #all + 1, all)
					stored[island] = all
					move(list, false)
				end
			elseif kept then
				stored[island] = nil
				scannedAt[island] = nil
				move(kept, true)
			end
		end
	end
	task.wait(0.5)
end
