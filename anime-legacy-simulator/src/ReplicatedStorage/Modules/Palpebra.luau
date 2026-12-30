--!strict
-- Palpebra (ModuleScript) — ReplicatedStorage > Modules > Palpebra
-- A PISCADA dos rostos da página APARÊNCIA, toda lisa, como num desenho animado. O servidor põe as peças (Aparencia), e cada tela anima as que vê
-- (PiscaClient). Com o olho aberto elas não aparecem.
-- Olho desenhado (tools/fauna/rosto.py): ele achata até o traço dos cílios e troca pelo desenho do olho fechado. Olho de imagem não achata: usa `flat`,
-- uma folha da cor da pele por lado, colada na cabeça, que desce por cima dele. `create` é a reserva para quando o Roblox não libera malhas: bolas quase chatas.
-- A imagem do rosto dobra em volta da cabeça clássica; as medidas abaixo saíram da comparação entre rostos e fotos oficiais de avatares do Roblox.

local Palpebra = {}
Palpebra.Tag = "Palpebras" -- etiqueta (CollectionService) da pasta com as peças
local SHEET = 240 -- lado da folha em que AparenciaConfig mede os olhos
local WRAP = 2.4 -- radianos de cabeça que a imagem cobre
local RADIUS, TALL = 0.6, 1.3 -- raio da cabeça e altura da imagem, em studs
local SPARE = 1.14 -- a pálpebra é um pouco maior que o olho
local SWAP = 0.7 -- daqui em diante o olho desenhado é só o traço
local DRAWN = { "AparenciaOlhos", "AparenciaOlhosIris" }
local LASH = Color3.fromRGB(22, 18, 22)

-- o ponto da frente da cabeça onde cai um ponto da folha, já virado para fora
function Palpebra.at(x: number, y: number): CFrame
	local turn = (x / SHEET - 0.5) * WRAP
	return CFrame.new(-math.sin(turn) * RADIUS, (0.5 - y / SHEET) * TALL, -math.cos(turn) * RADIUS) * CFrame.Angles(0, turn, 0) -- quem olha de frente vê a esquerda da folha no lado direito do corpo
end

-- achata um olho desenhado até a linha `line`; fechado, ele fica guardado dentro da cabeça
local function squash(host: Instance, line: number, shut: number)
	local tall = math.max(1 - shut, 1 - SWAP)
	for _, name in ipairs(DRAWN) do
		local part = host:FindFirstChild(name)
		local full, middle = part and part:GetAttribute("Cheia"), part and part:GetAttribute("Meio")
		local weld = part and part:FindFirstChildOfClass("Weld")
		if part and full and middle and weld and part:IsA("BasePart") then
			part.Size = Vector3.new(full.X, full.Y * tall, full.Z)
			weld.C0 = CFrame.new(middle.X, line + (middle.Y - line) * tall, middle.Z + (if shut >= SWAP then full.X * 0.2 else 0))
		end
	end
end
-- `shut` vai de 0 (aberto) a 1 (fechado). A folha cresce de cima para baixo
function Palpebra.set(folder: Instance, shut: number)
	for _, part in ipairs(folder:GetChildren()) do
		if part:GetAttribute("Traco") and part:IsA("BasePart") then
			part.Transparency = if shut >= SWAP then 0 else 1
			if folder.Parent then
				squash(folder.Parent, part:GetAttribute("Traco"), shut)
			end
			continue
		end
		local full, middle = part:GetAttribute("Cheia"), part:GetAttribute("Meio")
		local weld = part:FindFirstChildOfClass("Weld")
		if full and middle and weld and part:IsA("BasePart") then
			local tall = math.max(shut, 0.05)
			part.Transparency = if shut > 0.02 then 0 else 1
			part.Size = Vector3.new(full.X, full.Y * tall, full.Z)
			weld.C0 = CFrame.new(middle + Vector3.new(0, (1 - tall) * full.Y / 2, 0)) * weld.C0.Rotation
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

-- guarda o tamanho e o lugar de uma peça, para a piscada saber voltar
function Palpebra.mark(part: BasePart, at: CFrame)
	part:SetAttribute("Cheia", part.Size)
	part:SetAttribute("Meio", at.Position)
end
local function hang(folder: Folder, head: BasePart, part: BasePart, at: CFrame)
	Palpebra.mark(part, at)
	part.CFrame = head.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = head, part, at
	weld.Parent = part
	part.Parent = folder
end
-- a piscada de um olho desenhado: `part` é o traço do olho fechado, no tamanho certo, e `at` é o lugar dele na cabeça
function Palpebra.carved(head: BasePart, part: BasePart, at: CFrame): Folder
	local folder = Instance.new("Folder")
	folder.Name = Palpebra.Tag
	part.Name = "Traco"
	part:SetAttribute("Traco", at.Position.Y)
	hang(folder, head, part, at)
	Palpebra.set(folder, 0)
	return folder
end
-- a piscada de um olho de imagem: `sheets` são duas cópias da folha "PalpebraLisa", já na escala da cabeça, e `at` é o lugar dela no meio do rosto
function Palpebra.flat(head: BasePart, sheets: { BasePart }, at: CFrame, eyes: { number }): Folder
	local folder = Instance.new("Folder")
	folder.Name = Palpebra.Tag
	local k = head.Size.X / 2
	for side, part in ipairs(sheets) do
		local size = part.Size
		local wide = eyes[4] / SHEET * WRAP * RADIUS * SPARE * k
		local deep = size.Z * (wide / size.X) ^ 2 -- a folha é um pedaço de arco: mais larga, ela entra mais fundo em volta da cabeça
		local front = -at.Position.Z + size.Z / 2 -- do eixo da cabeça até a folha
		part.Name, part.Color, part.Material = "Palpebra", head.Color, head.Material
		part.Size = Vector3.new(wide, eyes[5] / SHEET * TALL * SPARE * k, deep)
		local spot = Palpebra.at(eyes[side], eyes[3])
		hang(folder, head, part, CFrame.new(0, spot.Position.Y * k, 0) * spot.Rotation * CFrame.new(0, 0, deep / 2 - front))
	end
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
