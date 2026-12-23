--!strict
-- SceneryLod (LocalScript) — StarterPlayer > StarterPlayerScripts > SceneryLod
-- Deixa o jogo leve: nas ilhas LONGE da câmera, tira (só na sua tela) os enfeites pequenos — capim, flores, pedras,
-- lanternas. Casas, árvores e o castelo continuam aparecendo no horizonte. Ao chegar perto, tudo volta.

local FAR = 380 -- distância até o centro da ilha
local SMALL = 8 -- maior lado de uma peça "pequena"
local PER_STEP = 250 -- peças movidas por quadro, para não travar

local islands = workspace:WaitForChild("Islands", 60)
if not islands then
	return
end

local function isDetail(inst: Instance): boolean
	if inst:IsA("BasePart") then
		return math.max(inst.Size.X, inst.Size.Y, inst.Size.Z) < SMALL
	end
	return inst.Name == "Lantern"
end

local stored: { [Instance]: { Instance } } = {}

local function move(list: { Instance }, parent: Instance?)
	for i, inst in ipairs(list) do
		inst.Parent = parent
		if i % PER_STEP == 0 then
			task.wait()
		end
	end
end

while true do
	local camera = workspace.CurrentCamera
	for _, island in ipairs(islands:GetChildren()) do
		local deco = island:FindFirstChild("Decoration")
		local ground = island:FindFirstChild("Ground")
		if camera and deco and ground and ground:IsA("BasePart") then
			local far = (camera.CFrame.Position - ground.Position).Magnitude > FAR
			local kept = stored[island]
			if far then
				local list: { Instance } = {}
				for _, inst in ipairs(deco:GetChildren()) do
					if isDetail(inst) then
						table.insert(list, inst)
					end
				end
				if #list > 0 then
					local all = kept or {}
					table.move(list, 1, #list, #all + 1, all)
					stored[island] = all
					move(list, nil)
				end
			elseif kept then
				stored[island] = nil
				move(kept, deco)
			end
		end
	end
	task.wait(0.5)
end
