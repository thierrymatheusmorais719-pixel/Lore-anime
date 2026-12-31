--!strict
-- RemoteGuard (ModuleScript) — ServerScriptService > Core > RemoteGuard
-- Porteiro de todos os pedidos que vêm do cliente. Cada jogador tem, por Remote, um balde de pedidos que enche com o tempo:
-- quem manda mais do que o balde aguenta é ignorado, antes de qualquer conta do jogo. Também recusa textos enormes e números
-- quebrados (NaN e infinito). As recargas, a distância, a energia e o dinheiro continuam conferidos em cada sistema.

local Players = game:GetService("Players")

local RemoteGuard = {}

-- pedidos por segundo e quantos cabem de uma vez. Um jogador normal nunca chega perto disso.
RemoteGuard.Limits = {
	Default = { Rate = 6, Burst = 12 },
	TrainRequest = { Rate = 25, Burst = 40 },
	AttackRequest = { Rate = 20, Burst = 30 },
	TechniqueRequest = { Rate = 12, Burst = 20 },
	SprintRequest = { Rate = 10, Burst = 20 },
	AdminRequest = { Rate = 8, Burst = 16 },
	SpinGacha = { Rate = 3, Burst = 6 },
	RequestRebirth = { Rate = 2, Burst = 4 },
	UnlockIsland = { Rate = 3, Burst = 6 },
	TeleportRequest = { Rate = 3, Burst = 6 },
	AssignStat = { Rate = 10, Burst = 20 },
	SetOption = { Rate = 4, Burst = 10 },
	SetPvP = { Rate = 2, Burst = 6 },
	MountRequest = { Rate = 3, Burst = 6 },
	CrewRequest = { Rate = 6, Burst = 12 },
	EquipPower = { Rate = 2, Burst = 4 },
	JourneyRequest = { Rate = 3, Burst = 8 },
	PartyRequest = { Rate = 3, Burst = 8 },
	ClanRequest = { Rate = 2, Burst = 6 },
	DashRequest = { Rate = 4, Burst = 8 },
	ManobraRequest = { Rate = 6, Burst = 14 },
	AirJumpRequest = { Rate = 8, Burst = 12 },
	ChargeRequest = { Rate = 6, Burst = 12 },
	BlockRequest = { Rate = 12, Burst = 24 },
} :: { [string]: { Rate: number, Burst: number } }
RemoteGuard.MaxText = 400 -- letras num argumento
local WARN_EVERY = 30 -- segundos entre avisos no Output sobre o mesmo jogador

type Bucket = { left: number, at: number }
local buckets: { [Player]: { [string]: Bucket } } = {}
local warned: { [Player]: number } = {}

local function sane(value: any): boolean
	local kind = typeof(value)
	if kind == "number" then
		return value == value and math.abs(value) < 1e15
	elseif kind == "string" then
		return #value <= RemoteGuard.MaxText
	elseif kind == "Vector3" then
		return value.Magnitude < 1e7 -- falso também para NaN
	elseif kind == "table" then
		return false -- nenhum pedido do jogo usa tabela
	end
	return true
end

-- true = pode atender. Primeira linha de todo OnServerEvent e OnServerInvoke
function RemoteGuard.allow(player: Player, name: string, ...: any): boolean
	if player.Parent ~= Players then
		return false -- já saiu
	end
	local limit = RemoteGuard.Limits[name] or RemoteGuard.Limits.Default
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local now = os.clock()
	local bucket = mine[name]
	if not bucket then
		bucket = { left = limit.Burst, at = now }
		mine[name] = bucket
	end
	bucket.left = math.min(limit.Burst, bucket.left + (now - bucket.at) * limit.Rate)
	bucket.at = now
	local reason: string? = nil
	if bucket.left < 1 then
		reason = "pedidos demais"
	else
		bucket.left -= 1
		for i = 1, select("#", ...) do
			if not sane((select(i, ...))) then
				reason = "valor inválido"
			end
		end
	end
	if reason then
		if now - (warned[player] or -WARN_EVERY) >= WARN_EVERY then
			warned[player] = now
			warn(string.format("[RemoteGuard] %s (%d) em %s: %s", player.Name, player.UserId, name, reason))
		end
		return false
	end
	return true
end

Players.PlayerRemoving:Connect(function(player: Player)
	buckets[player] = nil
	warned[player] = nil
end)

return RemoteGuard
