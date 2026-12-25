--!strict
-- Queda (ModuleScript) — ReplicatedStorage > Modules > Queda
-- A animação de derrota dos personagens (jogadores, inimigos e chefes): cinco quedas feitas à mão, escolhidas pelo lado e pela força
-- do último golpe. O servidor escolhe a queda e prende o corpo no chão (settle); o QuedaClient de cada jogador desenha.
-- Chaves: { segundo, pose, corte }. O corpo deita girando pela cintura (Root) enquanto o HumanoidRootPart continua em pé.

local Players = game:GetService("Players")
local BanditPose = require(script.Parent:WaitForChild("BanditPose"))
local LegiaoPoses = require(script.Parent:WaitForChild("LegiaoPoses"))
local PoseChao = require(script.Parent:WaitForChild("PoseChao"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))

local Queda = {}
type Fall = { Keys: { { any } }, Thuds: { number } } -- Thuds: segundos em que o corpo bate no chão (poeira e som)

local V = Vector3.new
local P, D = PosePoderes.P, PosePoderes.D
local REST = P(5, 4, V(0, 0, 0), V(0, 0, 0), V(0, 0, 6), 10, V(0, 0, -6), 10)

Queda.Stay = { Enemy = 2.7, Boss = 4.4 } -- segundos até o corpo do inimigo sumir
Queda.Fade = 0.8 -- os últimos segundos: o corpo se desfaz em luz

local LYING = -1.42 -- quanto a cintura desce para o corpo encostar deitado
Queda.Falls = {
	-- DE COSTAS: o golpe entra no peito, um passo para trás, os joelhos cedem e o corpo cai de costas
	Costas = { Thuds = { 0.86 }, Keys = {
		{ 0.1, D(14, -12, V(-26, 0, 0), V(-18, 0, 0), V(50, 0, 24), 26), true },
		{ 0.38, D(22, 22, V(18, 8, 0), V(20, 0, 0), V(64, 0, 50), 34, 0, { ahead = -0.7, root = V(8, 0, 0) }) },
		{ 0.62, D(40, 6, V(14, 0, 0), V(6, 0, 0), V(86, 0, 44), 24, 0, { ahead = -1.3, root = V(34, 0, 0), up = -0.3 }) },
		{ 0.86, D(16, 6, V(0, 0, 0), V(-20, 0, 0), V(70, 0, 60), 20, 0, { ahead = -1.8, root = V(88, 0, 0), up = LYING }), true },
		{ 1, P(30, 8, V(-8, 0, 0), V(12, 10, 0), V(30, 0, 70), 30, V(24, 0, -66), 24, { ahead = -1.8, root = V(84, 0, 0), up = LYING + 0.2 }) },
		{ 1.22, P(14, 14, V(0, 0, 0), V(2, 30, 0), V(2, 0, 74), 14, V(4, 0, -52), 30, { ahead = -1.8, root = V(89, 0, 0), up = LYING }) } } },
	-- DE JOELHOS: cambaleia, cai de joelhos, tenta se segurar e tomba de rosto no chão
	Joelhos = { Thuds = { 0.5, 1.42 }, Keys = {
		{ 0.14, P(20, 14, V(-20, 20, 0), V(-10, -14, 0), V(30, 40, 0), 90, V(-10, 0, -24), 30), true },
		{ 0.5, P(0, 0, V(-18, 0, 0), V(-20, 0, 0), V(20, 20, 0), 80, V(6, 0, -16), 16, { up = -0.62, lh = V(8, 0, -8), lk = 92, rh = V(2, 0, 8), rk = 92 }), true },
		{ 1.02, P(0, 0, V(4, 6, 0), V(24, -8, 0), V(6, 0, 12), 18, V(4, 0, -14), 16, { up = -0.66, lh = V(4, 0, -8), lk = 92, rh = V(0, 0, 8), rk = 92 }) },
		{ 1.42, P(0, 0, V(0, 0, 0), V(0, 40, 0), V(10, 0, 60), 10, V(0, 0, -30), 6, { up = LYING, ahead = 1, root = V(-88, 0, 0), lh = V(0, 0, -8), lk = 10, rh = V(0, 0, 10), rk = 14 }), true },
		{ 1.56, P(0, 0, V(4, 0, 0), V(6, 50, 0), V(2, 0, 80), 4, V(0, 0, -34), 4, { up = LYING + 0.08, ahead = 1, root = V(-86, 0, 0), lh = V(0, 0, -8), lk = 16, rh = V(0, 0, 12), rk = 18 }) },
		{ 1.75, P(0, 0, V(0, 0, 0), V(0, 62, 0), V(0, 0, 92), 0, V(0, 0, -30), 2, { up = LYING, ahead = 1, root = V(-89, 0, 0), lh = V(0, 0, -8), lk = 4, rh = V(0, 0, 14), rk = 8 }) } } },
	-- GIRO: o golpe roda o corpo inteiro e ele cai de costas, atravessado
	Giro = { Thuds = { 0.88 }, Keys = {
		{ 0.12, P(16, 14, V(6, 50, 0), V(10, 46, 0), V(70, 0, 40), 30, V(-20, 0, -40), 30), true },
		{ 0.4, P(24, -18, V(4, 30, 6), V(0, 40, 0), V(60, 0, 84), 20, V(50, 0, -80), 26, { root = V(4, 130, 0), ahead = -0.5 }) },
		{ 0.64, P(34, 8, V(8, 20, 0), V(6, 20, 0), V(90, 0, 60), 20, V(80, 0, -56), 30, { root = V(34, 205, 0), ahead = -0.9, up = -0.35 }) },
		{ 0.88, P(20, 0, V(0, 10, 0), V(-16, 0, 0), V(60, 0, 80), 14, V(50, 0, -90), 20, { root = V(88, 236, 0), ahead = -1, up = LYING }), true },
		{ 1.02, P(26, 0, V(-6, 0, 0), V(8, -20, 0), V(30, 0, 96), 20, V(20, 0, -110), 26, { root = V(85, 240, 0), ahead = -1, up = LYING + 0.16 }) },
		{ 1.24, P(20, -16, V(0, 0, 0), V(0, -36, 0), V(0, 0, 40), 20, V(4, 0, -122), 24, { root = V(89, 242, 0), ahead = -1, up = LYING }) } } },
	-- ARREMESSADO: golpe pesado. Sai do chão, voa de costas, quica e desliza até parar
	Arremesso = { Thuds = { 0.62, 0.98 }, Keys = {
		{ 0.08, D(20, 0, V(-40, 0, 0), V(-20, 0, 0), V(84, 0, 10), 10, 0, { ahead = -0.4 }), true },
		{ 0.34, D(30, 10, V(-30, 0, 0), V(-14, 0, 0), V(104, 0, 20), 8, 0, { ahead = -3.4, up = 1.1, root = V(46, 0, 0) }) },
		{ 0.62, D(26, 14, V(-6, 0, 0), V(-24, 0, 0), V(110, 0, 50), 12, 0, { ahead = -6, up = LYING, root = V(94, 0, 0) }), true },
		{ 0.8, D(40, -10, V(-14, 0, 0), V(14, 0, 0), V(70, 0, 70), 40, 0, { ahead = -7.4, up = LYING + 0.65, root = V(82, 0, 0) }) },
		{ 0.98, P(20, 10, V(0, 0, 0), V(-10, 20, 0), V(50, 0, 90), 16, V(40, 0, -100), 16, { ahead = -8.4, up = LYING, root = V(90, 0, 0) }), true },
		{ 1.5, P(10, -16, V(0, 0, 0), V(0, 34, 0), V(0, 0, 112), 10, V(2, 0, -64), 26, { ahead = -9.4, up = LYING, root = V(89, 0, 0) }) } } },
	-- CHEFE: não aceita cair. Dobra um joelho, tenta levantar, ergue a mão, e só então desaba
	Chefe = { Thuds = { 0.55, 3 }, Keys = {
		{ 0.16, D(20, -14, V(-34, 0, 0), V(-20, 0, 0), V(40, 30, 0), 80), true },
		{ 0.55, P(0, 0, V(-34, 10, 0), V(-10, 0, 0), V(40, 0, 10), 10, V(60, 40, 0), 70, { up = -0.66, lh = V(88, 0, -8), lk = 88, rh = V(0, 0, 8), rk = 92 }), true },
		{ 1.15, P(0, 0, V(-20, 8, 0), V(26, 0, 0), V(34, 0, 14), 16, V(50, 0, -10), 60, { up = -0.66, lh = V(88, 0, -8), lk = 88, rh = V(0, 0, 8), rk = 92 }) },
		{ 1.6, P(26, 24, V(-12, 6, 0), V(16, 0, 0), V(20, 0, 24), 40, V(30, 0, -24), 50) },
		{ 2.05, P(22, 20, V(2, 24, 0), V(4, -16, 0), V(104, 0, 4), 12, V(-10, 0, -24), 34, { rw = V(-40, 0, 0) }) },
		{ 2.4, P(0, 0, V(8, 0, 0), V(26, 0, 0), V(40, 0, 16), 20, V(4, 0, -16), 16, { up = -0.62, lh = V(4, 0, -8), lk = 92, rh = V(0, 0, 8), rk = 92 }), true },
		{ 2.62, P(0, 0, V(10, 0, 0), V(30, 0, 0), V(8, 0, 16), 16, V(4, 0, -16), 14, { up = -0.66, lh = V(2, 0, -8), lk = 92, rh = V(0, 0, 8), rk = 92 }) },
		{ 3, P(0, 0, V(0, 0, 0), V(0, -40, 0), V(4, 0, 40), 4, V(4, 0, -60), 4, { up = LYING, ahead = 1, root = V(-88, 0, 0), lh = V(0, 0, -8), lk = 12, rh = V(0, 0, 10), rk = 16 }), true },
		{ 3.3, P(0, 0, V(0, 0, 0), V(0, -60, 0), V(0, 0, 34), 0, V(0, 0, -96), 0, { up = LYING, ahead = 1, root = V(-89, 0, 0), lh = V(0, 0, -8), lk = 4, rh = V(0, 0, 12), rk = 6 }) } } },
} :: { [string]: Fall }

-- cabe um corpo voando para trás? Sem parede no caminho e com chão onde ele vai parar
local function room(at: CFrame): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { workspace:FindFirstChild("Enemies") :: Instance }
	for _, who in ipairs(Players:GetPlayers()) do
		if who.Character then
			table.insert(ignore, who.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local back = at.LookVector * Vector3.new(-1, 0, -1) * 11
	if back.Magnitude < 1 or workspace:Raycast(at.Position, back, params) then
		return false
	end
	local floor = workspace:Raycast(at.Position + back * 0.85, Vector3.new(0, -9, 0), params)
	local here = workspace:Raycast(at.Position, Vector3.new(0, -9, 0), params)
	return floor ~= nil and here ~= nil and math.abs(floor.Position.Y - here.Position.Y) < 0.8
end

-- qual queda combina com o golpe. `from` = onde estava quem bateu
function Queda.choose(at: CFrame, from: Vector3?, heavy: boolean, seed: number): string
	if from then
		local side = at:PointToObjectSpace(from)
		if side.Z > math.abs(side.X) * 0.4 then
			return "Joelhos" -- veio por trás: tomba para a frente
		elseif heavy and room(at) then
			return "Arremesso"
		end
	end
	local list = { "Costas", "Giro", "Joelhos" }
	return list[seed % #list + 1]
end

-- pose da queda no segundo t; depois do fim o corpo fica deitado
function Queda.pose(name: string): (t: number) -> BanditPose.Pose
	local keys = {}
	for i, key in ipairs((Queda.Falls[name] or Queda.Falls.Costas).Keys) do
		PoseChao.seat(key[2], math.abs((key[2].Root :: Vector3).X) > 87) -- deitado: encosta certinho
		keys[i] = { At = key[1] :: number, Pose = key[2], Cut = key[3] == true }
	end
	local pose: BanditPose.Pose = {}
	local stop = keys[#keys].At - 0.0001
	return function(t: number): BanditPose.Pose
		LegiaoPoses.sample(keys, math.min(t, stop), REST, 0.3, pose)
		return pose
	end
end

-- distância do centro do corpo ao chão; nil se não há chão perto (caindo no vazio ou na água funda)
function Queda.gap(char: Model, root: BasePart): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { char }
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		table.insert(ignore, enemies)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -14, 0), params)
	return if hit then root.Position.Y - hit.Position.Y else nil
end

-- espera o corpo tocar o chão e o prende em pé: quem deita é a animação, então ele não rola nem atravessa o mapa.
-- false = sem chão, sentado num barco ou corpo diferente (a física do Roblox cuida da queda)
function Queda.settle(char: Model): boolean
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum or hum.SeatPart then
		return false
	end
	local height = hum.HipHeight + root.Size.Y / 2 * (if hum.RigType == Enum.HumanoidRigType.R6 then 3 else 1) -- no R6 a altura das pernas não entra no HipHeight
	for _ = 1, 12 do
		if not root.Parent then
			return false
		end
		local gap = Queda.gap(char, root)
		if gap and gap < height + 0.8 then
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			local at = root.Position + Vector3.new(0, height - gap, 0)
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			root.Anchored = true
			root.CFrame = if look.Magnitude > 0.05 then CFrame.lookAt(at, at + look) else CFrame.new(at)
			return true
		end
		task.wait(0.1)
	end
	return false
end

return Queda
