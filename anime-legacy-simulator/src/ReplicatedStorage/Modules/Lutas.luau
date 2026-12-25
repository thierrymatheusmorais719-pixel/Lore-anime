--!strict
-- Lutas (ModuleScript) — ReplicatedStorage > Modules > Lutas
-- Junta o desenho de cada lutador (LutadoresArte) ao jogo: registra poses e efeitos das habilidades, entrega o jeito de lutar (sequência de
-- cliques) e veste cada personagem com a roupa do lutador equipado. Trocar de lutador tira a roupa antiga. Roda no CLIENTE.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local VfxElementos = require(script.Parent:WaitForChild("VfxElementos"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Espada = require(script.Parent:WaitForChild("Espada"))

local Lutas = {}
export type Style = Espada.Luta & { Sound: string, Limbs: { any }, Draw: (where: () -> Vector3?, target: Vector3, step: number, color: Color3, landed: boolean, onBoom: (center: Vector3) -> ()) -> () }
type Art = { Element: any, Vfx: { [string]: any }, Poses: { [string]: any }, Luta: Style, Traje: (add: any) -> () }
local arts: { [string]: Art } = {}
Lutas.Arts = arts
for _, id in ipairs(PowerConfig.Fighters) do
	local art: Art = (require :: any)(script.Parent:WaitForChild("LutadoresArte"):WaitForChild(id))
	arts[id] = art
	PosePoderes.Moves[id] = art.Poses
	art.Poses.Entrada = { Keys = { { 0.6, art.Luta.Cuts[3][1][2] }, { 1, art.Luta.Cuts[4][2][2], true }, { 1.5, art.Luta.Guard } } } -- quando o jogador escolhe este lutador
	local kit: any = PowerConfig.kit(id)
	for _, list in ipairs({ kit.Abilities, kit.Awake }) do
		for _, a in ipairs(list) do
			VfxElementos.Arts[a.Id] = { draw = art.Vfx[a.Id], element = art.Element }
		end
	end
end

-- jeito de lutar de um jogador; nil = a luta comum
function Lutas.of(who: any): Style?
	local id = if typeof(who) == "Instance" then who:GetAttribute("EquippedPower") else nil
	local art = if type(id) == "string" then arts[id] else nil
	return if art then art.Luta else nil
end

--------------------------------------------------------------------------------
-- ROUPA: peças presas no corpo (R6; no R15 vai na peça mais parecida)
--------------------------------------------------------------------------------
local LIMB: { [string]: { string } } = {
	Torso = { "Torso", "UpperTorso" }, Head = { "Head" }, RightArm = { "Right Arm", "RightLowerArm" }, LeftArm = { "Left Arm", "LeftLowerArm" },
	RightLeg = { "Right Leg", "RightLowerLeg" }, LeftLeg = { "Left Leg", "LeftLowerLeg" }, RightHand = { "RightHand" }, LeftHand = { "LeftHand" },
}
local SHAPES: { [string]: Enum.PartType } = { Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder, Wedge = Enum.PartType.Wedge }
type Float = { weld: Weld, home: CFrame, move: (clock: number) -> CFrame }
local floating: { [Model]: { Float } } = setmetatable({}, { __mode = "k" }) :: any

function Lutas.strip(char: Model)
	floating[char] = nil
	local old = char:FindFirstChild("Traje")
	if old then
		old:Destroy()
	end
end
-- `still` = cópia parada de uma janela (sem peças balançando)
function Lutas.dress(char: Model, id: string, still: boolean?): Model?
	Lutas.strip(char)
	local art = arts[id]
	if not art then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Traje"
	local list: { Float } = {}
	-- add(peça do corpo, forma ou malha, tamanho, lugar, cor, material, balanço)
	art.Traje(function(limb: string, shape: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, move: ((clock: number) -> CFrame)?)
		local host: BasePart? = nil
		for _, name in ipairs(LIMB[limb]) do
			local found = char:FindFirstChild(name)
			if not host and found and found:IsA("BasePart") then
				host = found
			end
		end
		if not host then
			return
		end
		local part: BasePart
		local offset = cf
		if SHAPES[shape] then
			local p = Instance.new("Part")
			p.Shape, p.Size = SHAPES[shape], size
			part = p
		else
			local copy, full, center = VfxMalha.copy(shape)
			if not copy then
				return -- a malha ainda não chegou: a roupa é refeita quando chegar
			end
			part = copy
			part.Size = full * size
			offset = cf * CFrame.new(center * size)
		end
		part.Name = "Lutas" .. shape
		part.Color, part.Material = color, material or Enum.Material.SmoothPlastic
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
		part.CFrame = host.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = host, part, offset
		weld.Parent = part
		part.Parent = model
		if move and not still then
			table.insert(list, { weld = weld, home = offset, move = move })
		end
	end)
	model.Parent = char
	if #list > 0 then
		floating[char] = list
	end
	return model
end

function Lutas.start()
	local function dress(who: Player)
		local char = who.Character
		if not char then
			return
		end
		local power = GameConfig.getPower(who:GetAttribute("EquippedPower") :: any)
		if not power or not arts[power.Id] then
			Lutas.strip(char)
			return
		end
		local function same(): boolean
			return who.Character == char and who:GetAttribute("EquippedPower") == power.Id
		end
		for _ = 1, 20 do -- espera as mãos do R6
			if char:FindFirstChild("RightHand") then
				break
			end
			task.wait(0.25)
		end
		if not same() then
			return
		end
		Lutas.dress(char, power.Id)
		if VfxMalha.has("Bobina") then
			return
		end
		for _ = 1, 240 do -- as malhas ainda não chegaram: já vestiu as peças simples e completa quando chegarem
			task.wait(0.5)
			if not same() then
				return
			end
			if VfxMalha.has("Bobina") then
				Lutas.dress(char, power.Id)
				return
			end
		end
	end
	local function watch(who: Player)
		who:GetAttributeChangedSignal("EquippedPower"):Connect(function()
			local char, id = who.Character, who:GetAttribute("EquippedPower")
			local art, power = arts[id :: any], GameConfig.getPower(id :: any)
			local root = char and char.PrimaryPart
			if char and art and power and root then -- entrada: um golpe no ar e o material dele em volta
				PosePoderes.play(char, power.Id, "Entrada", 0.45)
				task.spawn(art.Element.charge, root.Position, 6, 0.45, power.AuraColor, power.SecondaryColor or power.AuraColor)
			end
			dress(who)
		end)
		who.CharacterAdded:Connect(function()
			dress(who)
		end)
		task.spawn(dress, who)
	end
	Players.PlayerAdded:Connect(watch)
	for _, who in ipairs(Players:GetPlayers()) do
		watch(who)
	end
	local due = 0
	RunService.Heartbeat:Connect(function() -- peças que flutuam em volta do corpo, 30 vezes por segundo e só de perto
		local clock = os.clock()
		if clock < due then
			return
		end
		due = clock + 1 / 30
		local camera = workspace.CurrentCamera
		for char, list in pairs(floating) do
			local root = char.PrimaryPart
			if not char.Parent then
				floating[char] = nil
			elseif root and camera and (camera.CFrame.Position - root.Position).Magnitude < 140 then
				for _, f in ipairs(list) do
					f.weld.C0 = f.home * f.move(clock)
				end
			end
		end
	end)
end

return Lutas
