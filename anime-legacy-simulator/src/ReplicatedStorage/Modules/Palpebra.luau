--!strict
-- Palpebra (ModuleScript) — ReplicatedStorage > Modules > Palpebra
-- AS PÁLPEBRAS dos rostos da página APARÊNCIA: peças 3D da cor da pele que descem por cima do olho, com um traço escuro na borda. O servidor põe
-- (Aparencia), e cada tela anima as que vê (PiscaClient). Abertas, elas têm tamanho zero: não aparecem nem atrapalham.
-- Olho em relevo (tools/fauna/rosto.py) traz a sua própria pálpebra, uma malha só para os dois lados, que cresce de cima para baixo.
-- A imagem do rosto dobra em volta da cabeça clássica; as medidas abaixo saíram da comparação entre rostos e fotos oficiais de avatares do Roblox.

local Palpebra = {}
Palpebra.Tag = "Palpebras" -- etiqueta (CollectionService) da pasta com as peças
local SHEET = 240 -- lado da folha em que AparenciaConfig mede os olhos
local WRAP = 2.4 -- radianos de cabeça que a imagem cobre
local RADIUS, TALL = 0.6, 1.3 -- raio da cabeça e altura da imagem, em studs
local SPARE = 1.14 -- a pálpebra é um pouco maior que o olho
local LASH = Color3.fromRGB(22, 18, 22)

-- o ponto da frente da cabeça onde cai um ponto da folha, já virado para fora
function Palpebra.at(x: number, y: number): CFrame
	local turn = (x / SHEET - 0.5) * WRAP
	return CFrame.new(-math.sin(turn) * RADIUS, (0.5 - y / SHEET) * TALL, -math.cos(turn) * RADIUS) * CFrame.Angles(0, turn, 0) -- quem olha de frente vê a esquerda da folha no lado direito do corpo
end

-- `shut` vai de 0 (aberto) a 1 (fechado). A peça cresce de cima para baixo
function Palpebra.set(folder: Instance, shut: number)
	for _, part in ipairs(folder:GetChildren()) do
		local full, middle = part:GetAttribute("Cheia"), part:GetAttribute("Meio")
		local weld = part:FindFirstChildOfClass("Weld")
		if full and middle and weld and part:IsA("BasePart") then
			local tall = math.max(shut, 0.05)
			part.Transparency = if shut > 0.02 then 0 else 1
			part.Size = Vector3.new(full.X, full.Y * tall, full.Z)
			weld.C0 = CFrame.new(middle + Vector3.new(0, (1 - tall) * full.Y / 2, 0))
			continue
		end
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		if mesh and part:IsA("BasePart") then
			local drop = if part.Name == "Cilio" then 0.022 * shut else 0
			mesh.Scale = if shut > 0.02 then Vector3.new(1, shut, 1) else Vector3.zero
			mesh.Offset = Vector3.new(0, (1 - shut) * part.Size.Y / 2 - drop, 0)
		end
	end
end

-- a pálpebra de um olho em relevo: `part` já vem no tamanho certo e `at` é o lugar dela na cabeça
function Palpebra.carved(head: BasePart, part: BasePart, at: CFrame): Folder
	local folder = Instance.new("Folder")
	folder.Name = Palpebra.Tag
	part.Name, part.Color, part.Material = "Palpebra", head.Color, head.Material
	part:SetAttribute("Cheia", part.Size)
	part:SetAttribute("Meio", at.Position)
	part.CFrame = head.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = head, part, at
	weld.Parent = part
	part.Parent = folder
	Palpebra.set(folder, 0)
	return folder
end

function Palpebra.create(head: BasePart, eyes: { number }): Folder
	local folder = Instance.new("Folder")
	folder.Name = Palpebra.Tag
	local k = head.Size.X / 2 -- cabeça de outro tamanho
	local wide, tall = eyes[4] / SHEET * WRAP * RADIUS * SPARE, eyes[5] / SHEET * TALL * SPARE
	for side = 1, 2 do
		local spot = Palpebra.at(eyes[side], eyes[3])
		for _, name in ipairs({ "Palpebra", "Cilio" }) do
			local lash = name == "Cilio"
			local part = Instance.new("Part")
			part.Name = name
			part.Size = Vector3.new(wide, tall, if lash then 0.04 else 0.055) * k
			part.Color, part.Material = if lash then LASH else head.Color, if lash then Enum.Material.SmoothPlastic else head.Material
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless, part.CastShadow = false, false, false, false, true, false
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
			local at = CFrame.new(spot.Position * k) * spot.Rotation
			part.CFrame = head.CFrame * at
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = head, part, at
			weld.Parent = part
			part.Parent = folder
		end
	end
	Palpebra.set(folder, 0)
	return folder
end

return Palpebra
