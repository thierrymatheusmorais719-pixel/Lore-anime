--!strict
-- Arvore (ModuleScript) — ReplicatedStorage > Modules > Janelas > Arvore
-- Árvore de Habilidades (tecla K): quatro galhos, um por atributo. Tocar numa habilidade gasta os pontos que faltam para ela acender.
-- Os números vêm do LevelConfig.Tree; quem confere os pontos e aplica o bônus é o servidor (AssignStat).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = script.Parent.Parent
local BarraDeArtes = require(Modules:WaitForChild("BarraDeArtes"))
local HudArte = require(Modules:WaitForChild("HudArte"))
local LevelConfig = require(Modules:WaitForChild("LevelConfig"))
local Ui = require(Modules:WaitForChild("FantasyUi"))

local Arvore = {}
Arvore.Name, Arvore.Width, Arvore.Height = "Habilidades", 748, 470
local STEP, TOP = 63, 86

function Arvore.create(gui: Instance): (Frame, () -> ())
	local C = Ui.C
	local player = Players.LocalPlayer
	local AssignStat = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AssignStat") :: RemoteEvent
	local frame = Ui.window(gui, "ArvoreFrame", "Árvore de Habilidades", Arvore.Width, Arvore.Height, C.accent)
	local points = Ui.label(frame, "Points", "", UDim2.new(1, -300, 0, -38), UDim2.fromOffset(244, 28), 21, Enum.TextXAlignment.Right)
	points.TextColor3 = C.gold
	points.ZIndex = 7
	local hint = Ui.label(frame, "Hint", "", UDim2.new(0, 24, 1, -32), UDim2.new(1, -48, 0, 20), 15, Enum.TextXAlignment.Center)
	hint.Font = Ui.BODY
	hint.TextColor3 = C.muted

	local function number(name: string): number
		local v = player:GetAttribute(name)
		return if type(v) == "number" then v else 0
	end
	local function spend(id: string, amount: number)
		local left = math.min(amount, number("StatPoints"))
		while left > 0 do -- o servidor aceita até 100 por pedido
			AssignStat:FireServer(id, math.min(left, 100))
			left -= 100
		end
	end

	type Leaf = { stat: LevelConfig.Stat, node: LevelConfig.Node, button: TextButton, icon: ImageLabel, ring: GuiObject, name: TextLabel, need: TextLabel, lit: boolean? }
	local leaves: { Leaf } = {}
	local branches: { { stat: LevelConfig.Stat, amount: TextLabel, bonus: TextLabel, sap: Frame, plus: TextButton } } = {}
	local WIDE = (Arvore.Width - 40 - 30) / 4
	for i, stat in ipairs(LevelConfig.Stats) do
		local tree = LevelConfig.Tree[stat.Id]
		local card = Ui.card(frame, stat.Id, UDim2.fromOffset(20 + (i - 1) * (WIDE + 10), 20), UDim2.fromOffset(WIDE, Arvore.Height - 62))
		Ui.medal(card, "Badge", stat.Icon, 42, stat.Color).Position = UDim2.fromOffset(12, 12)
		Ui.label(card, "Title", stat.Name, UDim2.fromOffset(62, 10), UDim2.new(1, -70, 0, 24), 20)
		local amount = Ui.label(card, "Amount", "0", UDim2.fromOffset(62, 33), UDim2.new(1, -110, 0, 20), 15)
		local bonus = Ui.label(card, "Bonus", "", UDim2.fromOffset(12, 58), UDim2.new(1, -20, 0, 17), 13)
		bonus.TextColor3 = C.muted
		amount.TextColor3 = stat.Color:Lerp(Color3.new(1, 1, 1), 0.35)
		local plus = Ui.make(card, "Plus", "+1", C.green, UDim2.new(1, -42, 0, 34), UDim2.fromOffset(34, 22), 15)
		plus.Activated:Connect(function()
			spend(stat.Id, 1)
		end)
		-- tronco: enche de cor até a última habilidade acesa
		local trunk = Instance.new("Frame")
		trunk.Name = "Trunk"
		trunk.Position, trunk.Size = UDim2.fromOffset(33, TOP + 22), UDim2.fromOffset(5, STEP * (#tree - 1))
		trunk.BackgroundColor3 = C.deep
		trunk.BorderSizePixel = 0
		trunk.Parent = card
		local sap = Instance.new("Frame")
		sap.Name = "Sap"
		sap.Size = UDim2.fromScale(1, 0)
		sap.BackgroundColor3 = stat.Color
		sap.BorderSizePixel = 0
		sap.Parent = trunk
		for k, node in ipairs(tree) do
			local y = TOP + (k - 1) * STEP
			local b = Instance.new("TextButton")
			b.Name = "Node" .. k
			b.Text = ""
			b.AutoButtonColor = false
			b.BackgroundTransparency = 1
			b.Position, b.Size = UDim2.fromOffset(12, y), UDim2.fromOffset(46, 46)
			Ui.corner(b, UDim.new(0.5, 0))
			local ring = BarraDeArtes.ring(b, C.gray)
			ring.ZIndex = 2
			local icon = HudArte.put(b, stat.Icon, 0.6)
			Ui.alive(b, nil, 1.1)
			b.Parent = card
			local name = Ui.label(card, "Name" .. k, node.Name, UDim2.fromOffset(66, y + 3), UDim2.new(1, -72, 0, 21), 16)
			local need = Ui.label(card, "Need" .. k, "", UDim2.fromOffset(66, y + 24), UDim2.new(1, -72, 0, 18), 13)
			local leaf: Leaf = { stat = stat, node = node, button = b, icon = icon, ring = ring, name = name, need = need, lit = nil }
			b.MouseEnter:Connect(function()
				hint.Text = string.format("%s: %s quando %s chegar a %d pontos", node.Name, LevelConfig.nodeText(stat, node), stat.Name, node.At)
			end)
			b.Activated:Connect(function()
				local missing = node.At - number("Stat" .. stat.Id)
				if missing > 0 then
					spend(stat.Id, missing)
				end
			end)
			table.insert(leaves, leaf)
		end
		branches[i] = { stat = stat, amount = amount, bonus = bonus, sap = sap, plus = plus }
	end

	local function refresh()
		local left = number("StatPoints")
		points.Text = if left == 1 then "1 ponto para gastar" else left .. " pontos para gastar"
		hint.Text = "Cada nível dá 3 pontos. Toque numa habilidade para gastar os pontos que faltam nela."
		for _, b in ipairs(branches) do
			local have = number("Stat" .. b.stat.Id)
			b.amount.Text = have .. " pts"
			b.bonus.Text = LevelConfig.bonus(b.stat, have)
			b.plus.BackgroundColor3 = if left > 0 then C.green else C.gray
			local tree = LevelConfig.Tree[b.stat.Id]
			local reach = 0
			for k = 1, #tree - 1 do
				reach += math.clamp((have - tree[k].At) / (tree[k + 1].At - tree[k].At), 0, 1)
			end
			Ui.tween(b.sap, 0.4, { Size = UDim2.fromScale(1, reach / (#tree - 1)) })
		end
		for _, leaf in ipairs(leaves) do
			local have = number("Stat" .. leaf.stat.Id)
			local lit = have >= leaf.node.At
			leaf.need.Text = if lit then LevelConfig.nodeText(leaf.stat, leaf.node) else string.format("faltam %d", leaf.node.At - have)
			if lit ~= leaf.lit then
				if lit and leaf.lit == false then
					Ui.pop(leaf.button, 0.5)
				end
				leaf.lit = lit
				if leaf.ring:IsA("ImageLabel") then
					(leaf.ring :: ImageLabel).ImageColor3 = if lit then leaf.stat.Color:Lerp(Color3.new(1, 1, 1), 0.3) else Color3.fromRGB(104, 108, 124)
				end
				leaf.icon.ImageColor3 = if lit then Color3.new(1, 1, 1) else Color3.fromRGB(110, 114, 130)
				leaf.name.TextColor3 = if lit then C.text else C.muted
				leaf.need.TextColor3 = if lit then leaf.stat.Color:Lerp(Color3.new(1, 1, 1), 0.35) else C.muted
			end
		end
	end
	for _, name in ipairs({ "StatPoints", "StatForca", "StatEspirito", "StatVitalidade", "StatFolego" }) do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	return frame, refresh
end

return Arvore
