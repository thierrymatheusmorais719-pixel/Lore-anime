--!strict
-- CombateLab (Script) — ServerScriptService. O servidor decide; o cliente só desenha.
-- Remote único (ReplicatedStorage > VfxRemote). Do cliente: ("toca", id, alvo?, cor?, velocidade?) · ("veste", id ou "", cor?)
-- Para o cliente: ("toca", personagem, id, alvo?, cor) · ("nao", id) · ("dano", alvo, quanto)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Vfx"):WaitForChild("Config"))

local remoto = Instance.new("RemoteEvent")
remoto.Name = "VfxRemote"
remoto.Parent = ReplicatedStorage

type Conta = { ate: { [string]: number }, balde: number, quando: number }
local contas: { [Player]: Conta } = {}

local function numero(v: unknown, min: number, max: number, padrao: number): number
	if type(v) ~= "number" or v ~= v then -- v ~= v: NaN
		return padrao
	end
	return math.clamp(v, min, max)
end

-- no máximo 8 pedidos por segundo, de qualquer tipo
local function podePedir(player: Player): Conta?
	local c = contas[player]
	local agora = os.clock()
	if not c then
		c = { ate = {}, balde = 8, quando = agora }
		contas[player] = c
	end
	local k = c :: Conta
	k.balde = math.min(8, k.balde + (agora - k.quando) * 8)
	k.quando = agora
	if k.balde < 1 then
		return nil
	end
	k.balde -= 1
	return k
end

local filtro = OverlapParams.new()
filtro.FilterType = Enum.RaycastFilterType.Include

local function bate(personagem: Model, golpe: Config.Golpe, alvo: Vector3?)
	local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	local bonecos = workspace:FindFirstChild("Bonecos")
	if not raiz or not bonecos then
		return
	end
	local frente = raiz.CFrame.LookVector * Vector3.new(1, 0, 1)
	if frente.Magnitude < 0.05 then
		return
	end
	local caixa = if alvo then CFrame.new(alvo + Vector3.yAxis * 4) else CFrame.lookAt(raiz.Position, raiz.Position + frente) * CFrame.new(0, 1, -golpe.frente)
	filtro.FilterDescendantsInstances = { bonecos }
	local ja: { [Humanoid]: boolean } = {}
	for _, parte in workspace:GetPartBoundsInBox(caixa, Vector3.new(golpe.largo, 10, golpe.comprido), filtro) do
		local modelo = parte:FindFirstAncestorOfClass("Model")
		local hum = modelo and modelo:FindFirstChildOfClass("Humanoid")
		if modelo and hum and not ja[hum] and hum.Health > 0 and string.sub(modelo.Name, 1, 4) == "Alvo" then
			ja[hum] = true
			hum.Health = math.max(1, hum.Health - golpe.dano) -- alvo de treino nunca morre
			remoto:FireAllClients("dano", modelo, golpe.dano)
		end
	end
end

local function toca(player: Player, conta: Conta, id: unknown, alvo: unknown, cor: unknown, velocidade: unknown)
	local ficha = if type(id) == "string" then Config.Efeitos[id] else nil
	local personagem = player.Character
	local hum = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not ficha or ficha.Tipo == "Aura" or not personagem or not hum or not raiz or hum.Health <= 0 then
		return
	end
	local agora, nome = os.clock(), id :: string
	if agora < (conta.ate[nome] or 0) then
		remoto:FireClient(player, "nao", nome)
		return
	end
	local v = numero(velocidade, 0.1, 1.5, 1) -- o painel tem câmera lenta: o dano acompanha o desenho
	conta.ate[nome] = agora + (ficha.Recarga or 1) / math.min(1, v) - 0.15 -- 0.15: folga da internet
	-- a mira só vale até o alcance do golpe; passou disso, o servidor puxa para perto
	local mira: Vector3? = nil
	if ficha.Alcance then
		local pedido = if typeof(alvo) == "Vector3" and (alvo :: any).Magnitude < 1e6 then alvo :: any else raiz.Position + raiz.CFrame.LookVector * 20
		local reto = (pedido - raiz.Position) * Vector3.new(1, 0, 1)
		if reto.Magnitude < 1 then
			reto = raiz.CFrame.LookVector * Vector3.new(20, 0, 20)
		end
		mira = raiz.Position + (if reto.Magnitude > ficha.Alcance then reto.Unit * ficha.Alcance else reto) - Vector3.yAxis * 3
	end
	local c = math.floor(numero(cor, 1, #ficha.Cores, 1))
	for _, outro in Players:GetPlayers() do
		if outro ~= player then
			remoto:FireClient(outro, "toca", personagem, nome, mira, c)
		end
	end
	for _, golpe in ficha.Golpes or {} do
		task.delay(golpe.t / v, function()
			if personagem.Parent and hum.Health > 0 then
				bate(personagem, golpe, mira)
			end
		end)
	end
end

local function veste(player: Player, id: unknown, cor: unknown)
	local personagem = player.Character
	if not personagem or type(id) ~= "string" then
		return
	end
	local ficha = Config.Efeitos[id]
	if id ~= "" and (not ficha or ficha.Tipo ~= "Aura") then
		return
	end
	-- fica em atributo do personagem: quem entrar depois também vê, e some sozinho quando o personagem renasce
	personagem:SetAttribute("AuraCor", if ficha then math.floor(numero(cor, 1, #ficha.Cores, 1)) else nil)
	personagem:SetAttribute("Aura", if ficha then id else nil)
end

remoto.OnServerEvent:Connect(function(player: Player, tipo: unknown, ...: unknown)
	local conta = podePedir(player)
	if not conta then
		return
	end
	if tipo == "toca" then
		toca(player, conta, ...)
	elseif tipo == "veste" then
		veste(player, ...)
	end
end)
Players.PlayerRemoving:Connect(function(player: Player)
	contas[player] = nil
end)
