--!strict
-- HandSign (ModuleScript) — ReplicatedStorage > Modules > HandSign
-- O sinal de mão das expansões de domínio, com DEDOS. A mão do avatar R15 é um bloco só, então durante o sinal ela some (só
-- nesta tela) e entra uma mão esculpida na cor da pele do jogador, presa no punho: "Cruzados" (indicador e médio cruzados)
-- ou "Selo" (as duas mãos entrelaçadas). A pose dos braços é o HeroPose.sign.

local RunService = game:GetService("RunService")
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local kit = Vfx.kit

local HandSign = {}
export type Kind = "Cruzados" | "Selo" | "Cobra" | "Carneiro" | "Palmas" | "Cavalo" | "Passaro"

-- na malha: dedos para +Y, palma da mão direita para -Z (Cruzados) ou para -X (Selo). No avatar os dedos apontam para -Y
local TURN = {
	Cruzados = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, 1), Vector3.new(0, -1, 0), Vector3.new(1, 0, 0)),
	Selo = CFrame.Angles(math.pi, 0, 0),
}
local BIG = 1.12 -- um pouco maior que a mão original: os dedos precisam aparecer
local GAP = 0.19 -- no Selo, distância da mão direita até o meio das duas

-- monta as malhas antes da primeira vez (demora alguns quadros)
function HandSign.preload()
	SeaMesh.pieces("Maos")
end

-- Mostra o sinal por `time` segundos. Devolve a peça da mão (ou nil se o avatar não for R15)
function HandSign.show(model: Model?, kind: Kind, time: number, color: Color3): BasePart?
	local right, left = model and model:FindFirstChild("RightHand"), model and model:FindFirstChild("LeftHand")
	if not model or not right or not right:IsA("BasePart") then
		return nil
	end
	local piece = SeaMesh.pieces("Maos")[kind]
	if not piece then
		return nil
	end
	local scale = math.clamp(right.Size.X, 0.6, 3) * BIG
	local hand, offset = SeaMesh.clone(piece, scale, model)
	hand.Name = "SignHand"
	hand.Color = right.Color
	hand.Anchored, hand.Massless = false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = right, hand
	weld.C0 = CFrame.new(if kind == "Selo" then -GAP * scale else 0, right.Size.Y * 0.5, 0) * TURN[kind] * offset
	weld.Parent = hand
	local hidden: { BasePart } = { right }
	if kind == "Selo" and left and left:IsA("BasePart") then
		table.insert(hidden, left)
	end
	-- a energia do poder ilumina os dedos por trás
	local lamp = kit.light(hand :: any, color, 7, time, true)
	lamp.Brightness = 0
	kit.tween(lamp, time * 0.6, { Brightness = 2.6 })
	local t0 = os.clock()
	local link: RBXScriptConnection
	link = RunService.RenderStepped:Connect(function()
		local over = os.clock() - t0 > time or not hand.Parent or not right.Parent
		for _, p in ipairs(hidden) do -- a câmera do Roblox pode mexer nisto: repete a cada quadro
			p.LocalTransparencyModifier = if over then 0 else 1
		end
		if over then
			link:Disconnect()
			hand:Destroy()
		end
	end)
	return hand
end

-- Sequência rápida de sinais com as duas mãos (invocação do meteoro). `steps` = { segundo, sinal }; cada troca chama onSign(número)
function HandSign.sequence(model: Model?, steps: { { any } }, time: number, color: Color3, onSign: (n: number) -> ())
	local right, left = model and model:FindFirstChild("RightHand"), model and model:FindFirstChild("LeftHand")
	local pieces = SeaMesh.pieces("Maos")
	local hands: { [string]: BasePart } = {}
	if model and right and right:IsA("BasePart") then
		local scale = math.clamp(right.Size.X, 0.6, 3) * BIG
		for _, step in ipairs(steps) do
			local kind = step[2] :: string
			if pieces[kind] and not hands[kind] then
				local hand, offset = SeaMesh.clone(pieces[kind], scale, nil)
				hand.Name = "SignHand"
				hand:SetAttribute("Sinal", kind)
				hand.Color = right.Color
				hand.Anchored, hand.Massless = false, true
				local weld = Instance.new("Weld")
				weld.Part0, weld.Part1 = right, hand
				weld.C0 = CFrame.new(-GAP * scale, right.Size.Y * 0.5, 0) * TURN.Selo * offset
				weld.Parent = hand
				hands[kind] = hand
			end
		end
	end
	local t0, n = os.clock(), 0
	local link: RBXScriptConnection
	link = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local over = t > time or not model or not model.Parent
		while not over and steps[n + 1] and t >= steps[n + 1][1] do
			n += 1
			local now = hands[steps[n][2]]
			for _, hand in pairs(hands) do
				hand.Parent = if hand == now then model else nil
			end
			if right and right:IsA("BasePart") and right.Parent then
				-- estalo de luz e ar entre as palmas a cada troca
				local spot = right.CFrame * Vector3.new(0, -right.Size.Y * 2.2, 0)
				kit.flash(spot, color, if n == #steps then 1.3 else 0.5)
				kit.sparks(spot, color, if n == #steps then 14 else 4, 9)
			end
			onSign(n)
		end
		for _, p in ipairs({ right, left }) do
			if p and p:IsA("BasePart") then
				p.LocalTransparencyModifier = if over or n == 0 or not next(hands) then 0 else 1
			end
		end
		if over then
			link:Disconnect()
			for _, hand in pairs(hands) do
				hand:Destroy()
			end
		end
	end)
end

return HandSign
