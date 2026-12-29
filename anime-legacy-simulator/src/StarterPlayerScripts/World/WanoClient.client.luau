--!strict
-- WanoClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > WanoClient
-- Desenha o mapa de Wano (malhas do arquivo do dono do jogo) só para quem está perto o bastante para ver. As peças não colidem: quem segura o jogador
-- são os blocos invisíveis do servidor (SeaBuilder).

local Modules = game:GetService("ReplicatedStorage"):WaitForChild("Modules")
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))
local Planta = require(Modules:WaitForChild("WanoPlanta"))
local Olhar = require(Modules:WaitForChild("Olhar"))

local SHOW, HIDE = 2300, 2600 -- distância do centro da ilha
local PER_FRAME = 8 -- peças por quadro
local LITTLE, NEAR = 45, 900 -- peça menor que isto só aparece até NEAR
local isle = SeaConfig.get("Wano")
if not isle then
	return
end
local home = CFrame.new(isle.Center.X, SeaConfig.Water - Planta.Sea * Planta.Scale, isle.Center.Z)
local shown: Folder? = nil
local small: { BasePart } = {}

local function build(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "WanoMapa"
	folder.Parent = workspace
	local pieces = SeaMesh.pieces("Wano")
	for i, spot in ipairs(Planta.Pieces) do
		local piece = pieces[spot.Name]
		if piece then
			local part = piece.part:Clone()
			part.Name = spot.Name
			part.Size = piece.size * spot.Grow * Planta.Scale
			part.CFrame = home * CFrame.new(spot.At * Planta.Scale) * CFrame.Angles(0, math.rad(spot.Turn), 0)
			part.CastShadow = part.Size.Y > 12
			part.Parent = folder
			if math.max(part.Size.X, part.Size.Y, part.Size.Z) < LITTLE then
				table.insert(small, part)
			end
		end
		if i % PER_FRAME == 0 then
			task.wait()
		end
	end
	return folder
end

while true do
	local camera = workspace.CurrentCamera
	if camera then
		local eye = Olhar.of(camera)
		local d = ((eye - isle.Center) * Vector3.new(1, 0, 1)).Magnitude
		if not shown and d < SHOW then
			shown = build()
		elseif shown and d > HIDE then
			shown:Destroy()
			shown = nil
			table.clear(small)
		end
		if shown then
			for i, part in ipairs(small) do
				local far = (part.Position - eye).Magnitude > NEAR
				if (part.Parent == nil) ~= far then
					part.Parent = if far then nil else shown
				end
				if i % 60 == 0 then
					task.wait()
				end
			end
		end
	end
	task.wait(0.7)
end
