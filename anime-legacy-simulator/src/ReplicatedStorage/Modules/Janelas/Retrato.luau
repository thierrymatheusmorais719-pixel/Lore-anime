--!strict
-- Retrato (ModuleScript) — ReplicatedStorage > Modules > Janelas > Retrato
-- Copia o boneco de quem joga para dentro de um ViewportFrame, sem scripts nem partículas. Usado pelas janelas Personagem e Poderes.

local Players = game:GetService("Players")
local Retrato = {}
local JUNK = { "BaseScript", "ParticleEmitter", "Highlight", "Sound", "BillboardGui", "PointLight", "Trail" }

function Retrato.view(parent: Instance, position: UDim2, size: UDim2, back: Color3): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.Position, view.Size = position, size
	view.BackgroundColor3, view.BackgroundTransparency = back, 0.4
	view.Ambient, view.LightColor = Color3.fromRGB(170, 176, 200), Color3.fromRGB(255, 246, 232)
	view.LightDirection = Vector3.new(-0.5, -0.8, -1)
	view:SetAttribute("Species", "jogador") -- só a prévia fora do Studio usa
	local eye = Instance.new("Camera")
	eye.FieldOfView = 30
	eye.CFrame = CFrame.lookAt(Vector3.new(2.6, 0.9, -11.6), Vector3.new(0, -0.1, 0))
	eye.Parent = view
	view.CurrentCamera = eye
	view.Parent = parent
	return view
end

function Retrato.clear(view: ViewportFrame)
	local old = view:FindFirstChild("Copy")
	if old then
		old:Destroy()
	end
end

-- troca a cópia pela de agora; nil se o personagem ainda não apareceu
function Retrato.fill(view: ViewportFrame): Model?
	Retrato.clear(view)
	local char = Players.LocalPlayer.Character
	if not char then
		return nil
	end
	local was = char.Archivable
	char.Archivable = true
	local copy = char:Clone()
	char.Archivable = was
	if not copy then
		return nil
	end
	copy.Name = "Copy"
	for _, d in ipairs(copy:GetDescendants()) do
		for _, class in ipairs(JUNK) do
			if d:IsA(class) then
				d:Destroy()
				break
			end
		end
	end
	copy:PivotTo(CFrame.new())
	copy.Parent = view
	return copy
end

return Retrato
