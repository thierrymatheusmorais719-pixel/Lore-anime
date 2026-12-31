--!strict
-- PisoBorracha (ModuleScript) — ReplicatedStorage > Modules > PisoBorracha
-- CHÃO DE BORRACHA do Gear 5: ao pular e ao cair, dobras do próprio chão (mesma cor e material) correm para fora em círculos e se acalmam.
-- O piso de verdade nunca some, nunca afunda e nunca sai do lugar, e nada aqui empurra ou abaixa o personagem: é só desenho, só no CLIENTE.

local RunService = game:GetService("RunService")
local PisoBorracha = {}

local PIECES = 26 -- pedaços de cada dobra
local TIME = 0.85 -- segundos de uma dobra
local GAP = 0.13 -- entre uma dobra e a outra
local CLEAR = 3.2 -- em volta dos pés fica sempre livre
local MOST = 6 -- dobras ao mesmo tempo na tela
type Fold = { parts: { BasePart }, frames: { CFrame }, center: Vector3, up: Vector3, reach: number, height: number, born: number }
local folds: { Fold } = {}
local folder: Folder? = nil
local spare: { BasePart } = {}
local link: RBXScriptConnection? = nil

local function piece(): BasePart
	local old = table.remove(spare)
	if old then
		return old
	end
	local p = Instance.new("Part")
	p.Name, p.Shape = "Dobra", Enum.PartType.Cylinder
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	return p
end

function PisoBorracha.count(): number
	return #folds
end
function PisoBorracha.clear()
	for _, fold in ipairs(folds) do
		for _, p in ipairs(fold.parts) do
			p:Destroy()
		end
	end
	for _, p in ipairs(spare) do
		p:Destroy()
	end
	table.clear(folds)
	table.clear(spare)
	if link then
		link:Disconnect()
		link = nil
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function step()
	local now = os.clock()
	for i = #folds, 1, -1 do
		local fold = folds[i]
		local u = (now - fold.born) / TIME
		if u >= 1 then
			for _, p in ipairs(fold.parts) do
				p.Parent = nil
				table.insert(spare, p)
			end
			table.remove(folds, i)
		elseif u >= 0 then
			local out = 1 - (1 - u) ^ 1.7
			local radius = CLEAR + (fold.reach - CLEAR) * out
			local rise = fold.height * math.sin(math.min(1, u * 5) * math.pi / 2) * (1 - u) ^ 1.4 -- quanto da dobra aparece acima do chão
			local thick = fold.height * 2.6
			local long = 2 * radius * math.tan(math.pi / PIECES) + thick * 0.25
			local size = Vector3.new(long, thick, thick)
			local base = CFrame.fromMatrix(fold.center, fold.up:Cross(Vector3.zAxis).Unit, fold.up)
			for k, p in ipairs(fold.parts) do
				p.Size = size
				fold.frames[k] = base * CFrame.Angles(0, k / PIECES * math.pi * 2, 0) * CFrame.new(0, rise - thick / 2, -radius)
			end
			workspace:BulkMoveTo(fold.parts, fold.frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	if #folds == 0 then
		PisoBorracha.clear() -- acabou tudo: não fica peça nem conexão
	end
end

-- `strength` de 0 a 1: do pulinho à queda grande
function PisoBorracha.wave(hit: RaycastResult, strength: number)
	local floor = hit.Instance
	if hit.Normal.Y < 0.8 or hit.Material == Enum.Material.Water or not floor:IsA("BasePart") then
		return
	end
	local color = if floor:IsA("Terrain") then workspace.Terrain:GetMaterialColor(hit.Material) else floor.Color
	local home = folder
	if not home or not home.Parent then
		home = Instance.new("Folder")
		home.Name = "OndasGear5"
		home.Parent = workspace
		folder = home
	end
	for n = 1, if strength > 0.5 then 3 else 2 do
		if #folds >= MOST then
			break
		end
		local fold: Fold = { parts = {}, frames = {}, center = hit.Position, up = hit.Normal, reach = (9 + 15 * strength) * (1 - (n - 1) * 0.16), height = (0.35 + 0.75 * strength) * (1 - (n - 1) * 0.28), born = os.clock() + (n - 1) * GAP }
		for k = 1, PIECES do
			local p = piece()
			p.Color, p.Material = color, hit.Material
			p.CFrame = CFrame.new(hit.Position - hit.Normal * 6)
			p.Parent = home
			fold.parts[k], fold.frames[k] = p, p.CFrame
		end
		table.insert(folds, fold)
	end
	link = link or RunService.Heartbeat:Connect(step)
end

return PisoBorracha
