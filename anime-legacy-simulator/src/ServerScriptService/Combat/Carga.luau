--!strict
-- Carga (ModuleScript) — ServerScriptService > Combat > Carga
-- ATAQUE CARREGADO no servidor. O cliente só diz "comecei a segurar o golpe X". Quem mede quanto tempo passou é este módulo, com o relógio do
-- servidor, então ninguém consegue inventar uma carga cheia. Golpe na recarga, atordoamento, guarda, morte ou troca de poder cancelam.
-- Publica no Player: ChargeId (golpe sendo carregado, "" = nenhum) e ChargeAt (hora do servidor), para todos verem a energia crescer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CargaConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CargaConfig"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
local Speeds = require(script.Parent:WaitForChild("Speeds"))

local Carga = {}
export type Tools = {
	root: (player: Player) -> BasePart?, -- nil = morto ou sem personagem
	busy: (player: Player) -> boolean, -- atordoado, na guarda ou no meio de outro golpe
}
type Charge = { id: string, power: string, at: number, humanoid: Humanoid? }
local charges: { [Player]: Charge } = {}

local function clear(player: Player): Charge?
	local c = charges[player]
	if not c then
		return nil
	end
	charges[player] = nil
	if c.humanoid then
		Speeds.set(c.humanoid, "Carga", 1)
	end
	player:SetAttribute("ChargeId", "")
	return c
end
Carga.cancel = clear

function Carga.active(player: Player): boolean
	return charges[player] ~= nil
end

-- o golpe `id` vai sair agora: devolve a carga dele, de 0 (toque rápido) a 1 (cheia), e esquece qualquer carga
function Carga.take(player: Player, id: string, powerId: string): number
	local c = clear(player)
	if not c or c.id ~= id or c.power ~= powerId then
		return 0
	end
	return math.clamp((os.clock() - c.at) / CargaConfig.Full, 0, 1)
end

function Carga.start(tools: Tools)
	local ChargeRequest = DataManager.remote("ChargeRequest", "RemoteEvent") :: RemoteEvent
	ChargeRequest.OnServerEvent:Connect(function(player: Player, id: any)
		if not RemoteGuard.allow(player, "ChargeRequest", id) or type(id) ~= "string" then
			return
		end
		clear(player)
		local data = DataManager.get(player)
		local root = tools.root(player)
		if id == "" or not data or not root or tools.busy(player) then
			return -- "" = soltou sem atacar
		end
		if not CargaConfig.allows(data.EquippedPower, id, player:GetAttribute("Awakened") == true) then
			return
		end
		local clock = workspace:GetServerTimeNow()
		if clock < ((player:GetAttribute(id .. "ReadyAt") or 0) :: number) then
			return -- ainda na recarga (quem escreve este atributo é o servidor)
		end
		local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
		local mine: Charge = { id = id, power = data.EquippedPower, at = os.clock(), humanoid = humanoid }
		charges[player] = mine
		if humanoid then
			Speeds.set(humanoid, "Carga", CargaConfig.Slow)
		end
		player:SetAttribute("ChargeAt", clock)
		player:SetAttribute("ChargeId", id)
		task.spawn(function() -- apanhou, morreu, trocou de poder ou sumiu: perde a carga
			while charges[player] == mine do
				task.wait(0.1)
				if charges[player] ~= mine then
					return
				end
				local now = DataManager.get(player)
				if os.clock() - mine.at > CargaConfig.Limit or not now or now.EquippedPower ~= mine.power or not tools.root(player) or tools.busy(player) then
					clear(player)
				end
			end
		end)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		charges[player] = nil
	end)
end

return Carga
