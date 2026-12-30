--!strict
-- Corpo (ModuleScript) — ReplicatedStorage > Vfx > Corpo. Só no CLIENTE.
-- Encontra as partes de um personagem R6 OU R15 pelo mesmo nome e dobra as juntas por script (sem animação enviada).
--
-- Pose: { BracoD = CFrame, BracoE, PernaD, PernaE, Cabeca, Tronco } = giro de cada junta no sentido do CORPO:
--   Angles(x) positivo levanta o braço/perna para a frente · Angles(0,0,z) positivo abre o braço DIREITO para fora

local RunService = game:GetService("RunService")

local Corpo = {}

local PARTES = {
	Tronco = { "UpperTorso", "Torso" }, Cabeca = { "Head", "Head" }, MaoD = { "RightHand", "Right Arm" }, MaoE = { "LeftHand", "Left Arm" },
	PeD = { "RightFoot", "Right Leg" }, PeE = { "LeftFoot", "Left Leg" },
} :: { [string]: { string } }
local JUNTAS = { -- { parte R15, junta R15, parte R6, junta R6 }
	BracoD = { "RightUpperArm", "RightShoulder", "Torso", "Right Shoulder" }, BracoE = { "LeftUpperArm", "LeftShoulder", "Torso", "Left Shoulder" },
	PernaD = { "RightUpperLeg", "RightHip", "Torso", "Right Hip" }, PernaE = { "LeftUpperLeg", "LeftHip", "Torso", "Left Hip" },
	Cabeca = { "Head", "Neck", "Torso", "Neck" }, Tronco = { "LowerTorso", "Root", "HumanoidRootPart", "RootJoint" },
} :: { [string]: { string } }

export type Pose = { [string]: CFrame }
export type Corpo = {
	modelo: Model, raiz: BasePart, humanoide: Humanoid?, r15: boolean, altura: number, escala: number,
	parte: (nome: string) -> BasePart, mao: (nome: string) -> CFrame,
}

function Corpo.de(modelo: Model): Corpo?
	local raiz = modelo:FindFirstChild("HumanoidRootPart")
	if not raiz or not raiz:IsA("BasePart") then
		return nil
	end
	local h = modelo:FindFirstChildOfClass("Humanoid")
	local r15 = modelo:FindFirstChild("UpperTorso") ~= nil
	-- distância do meio da raiz até o chão: no R6 é 3; no R15 depende do tamanho do avatar
	local altura = if r15 and h then h.HipHeight + raiz.Size.Y / 2 else raiz.Size.Y * 1.5
	if altura < 1 then
		altura = 3
	end
	local function parte(nome: string): BasePart
		local op = PARTES[nome]
		local p = modelo:FindFirstChild(if r15 then op[1] else op[2])
		return if p and p:IsA("BasePart") then p else raiz
	end
	return {
		modelo = modelo, raiz = raiz, humanoide = h, r15 = r15, altura = altura, escala = math.clamp(altura / 3, 0.6, 2), parte = parte,
		-- ponta da mão: o R6 tem o braço inteiro numa peça só, então desce até a palma. -Z = para onde a mão aponta (para baixo com o braço solto)
		mao = function(nome: string): CFrame
			local p = parte(nome)
			local desce = if r15 then 0 else p.Size.Y / 2 - 0.15
			return p.CFrame * CFrame.new(0, -desce, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
		end,
	}
end

local function junta(c: Corpo, nome: string): Motor6D?
	local j = JUNTAS[nome]
	local pai = c.modelo:FindFirstChild(if c.r15 then j[1] else j[3])
	local m = pai and pai:FindFirstChild(if c.r15 then j[2] else j[4])
	return if m and m:IsA("Motor6D") then m else nil
end

-- Liga um posador: `atual(nome)` devolve o giro e o peso (0 = animação normal, 1 = só a pose). Devolve a função que solta tudo.
-- Roda em PreSimulation porque o Animator escreve Motor6D.Transform antes disso: escrevendo depois, a pose vence.
function Corpo.posa(c: Corpo, atual: () -> (Pose?, number)): () -> ()
	local motores = {} :: { [string]: Motor6D }
	for nome in JUNTAS do
		motores[nome] = junta(c, nome)
	end
	local usadas = {} :: { [Motor6D]: boolean }
	local con = RunService.PreSimulation:Connect(function()
		local pose, peso = atual()
		if not pose or peso <= 0 then
			return
		end
		for nome, giro in pose do
			local m = motores[nome]
			if m and m.Parent then
				local eixo = m.C0.Rotation -- cada boneco guarda as juntas viradas de um jeito; isto traduz para "no sentido do corpo"
				local alvo = eixo:Inverse() * giro * eixo
				m.Transform = if peso >= 1 then alvo else m.Transform:Lerp(alvo, peso)
				usadas[m] = true
			end
		end
	end)
	return function()
		con:Disconnect()
		for m in usadas do
			m.Transform = CFrame.new() -- quem está sem animação voltaria torto
		end
	end
end

-- mistura duas poses (juntas que faltam contam como paradas)
function Corpo.entre(a: Pose, b: Pose, x: number): Pose
	local saida = {} :: Pose
	for nome, v in a do
		saida[nome] = v:Lerp(b[nome] or CFrame.new(), x)
	end
	for nome, v in b do
		if not a[nome] then
			saida[nome] = CFrame.new():Lerp(v, x)
		end
	end
	return saida
end

-- Trilha de poses: { { tempo, pose }, ... } em ordem. Devolve a pose do instante t.
function Corpo.trilha(chaves: { { any } }, t: number): Pose
	if t <= chaves[1][1] then
		return chaves[1][2]
	end
	for i = 2, #chaves do
		if t < chaves[i][1] then
			local a, b = chaves[i - 1], chaves[i]
			local x = (t - a[1]) / (b[1] - a[1])
			return Corpo.entre(a[2], b[2], if b[3] == "seco" then 1 - (1 - x) ^ 3 else x * x * (3 - 2 * x)) -- "seco": chega rápido (golpe)
		end
	end
	return chaves[#chaves][2]
end

return Corpo
