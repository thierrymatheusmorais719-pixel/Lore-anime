--!strict
-- Tripulacao (ModuleScript) — ServerScriptService > Combat > Tripulacao
-- Personagem escolhido na tela inicial e as duas artes dele (CrewConfig). O cliente só diz "quero usar, naquela direção": recarga,
-- posição, área e dano são contas do servidor. Também guarda quem ainda está na tela inicial (atributo NoMenu): essa pessoa não é
-- atacada e também não ataca. A proteção só existe uma vez por entrada no jogo, então reabrir o menu no meio da luta não protege.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CrewConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CrewConfig"))
local GameConfig = require(ReplicatedStorage.Modules:WaitForChild("GameConfig"))
local Core = ServerScriptService:WaitForChild("Core")
local DataManager = require(Core:WaitForChild("DataManager"))
local RemoteGuard = require(Core:WaitForChild("RemoteGuard"))
local Duelo = require(script.Parent:WaitForChild("Duelo"))
local Quebraveis = require(ServerScriptService:WaitForChild("World"):WaitForChild("Quebraveis"))
local CrewRequest = DataManager.remote("CrewRequest", "RemoteEvent") :: RemoteEvent
local CrewEffect = DataManager.remote("CrewEffect", "RemoteEvent") :: RemoteEvent

local Tripulacao = {}
local FLAT = Vector3.new(1, 0, 1)

local readyAt: { [Player]: { [string]: number } } = {}
local welcomed: { [Player]: boolean } = {}

-- `blocked` diz se o jogador está atordoado, de guarda, voando, preso noutro golpe ou com o Colosso
function Tripulacao.start(tools: any, blocked: (player: Player) -> boolean)
	local function use(player: Player, art: CrewConfig.Art, aim: any)
		local root = tools.root(player) :: BasePart?
		local hum = root and root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
		if not root or not hum or hum.SeatPart or not DataManager.get(player) or player:GetAttribute("NoMenu") or blocked(player) then
			return
		end
		local mine = readyAt[player] or {}
		readyAt[player] = mine
		local now = os.clock()
		if now < (mine[art.Id] or 0) then
			return
		end
		mine[art.Id] = now + art.Cooldown
		player:SetAttribute(art.Id .. "ReadyAt", workspace:GetServerTimeNow() + art.Cooldown)
		tools.busy(player, art.Delay)

		local flat = if typeof(aim) == "Vector3" then aim * FLAT else root.CFrame.LookVector * FLAT
		local dir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
		local hero, index = CrewConfig.hero(player:GetAttribute("Hero"))
		local from = root.Position
		local to, center, radius = CrewConfig.area(index, art, from, dir)
		local length = (to - from).Magnitude
		CrewEffect:FireAllClients(art.Id, player, from, to, index)
		task.delay(art.Delay, function()
			if tools.root(player) ~= root then
				return
			end
			-- distância do alvo até o meio do golpe (na faixa, até o ponto mais perto da linha)
			local function reach(pos: Vector3): number
				local near = if hero.Shape == "Lane" then from + dir * math.clamp((pos - from):Dot(dir), 0, length) else center
				return (pos - near).Magnitude
			end
			local hits = 0
			for _, state in pairs(tools.enemies) do
				if state.alive and state.root.Parent and reach(state.root.Position) <= radius + GameConfig.reachOf(state.config) then
					if tools.damage(player, state, tools.amount(player, art.Multiplier), art.Kind, hero.Tag) > 0 then
						hits += 1
						if hero.Tag == "Ice" and not state.config.IsBoss then
							state.heldUntil = math.max(state.heldUntil, os.clock() + CrewConfig.FreezeTime)
						else
							tools.push(state, from, art.Push)
						end
					end
				end
			end
			hits += Duelo.strike(player, from, art.Multiplier, art.Push, art.Kind, function(rel: Vector3, pad: number): boolean
				return reach(from + rel) <= radius + pad
			end)
			if hits > 0 then
				tools.registerHit(player, GameConfig.Awakening.EnergyPerSkillHit)
			end
			if hero.Shape == "Lane" then
				for step = 0, 1, 0.25 do
					Quebraveis.shatter(from + dir * length * step, radius + 3)
				end
			else
				Quebraveis.shatter(center, radius)
			end
		end)
	end

	CrewRequest.OnServerEvent:Connect(function(player: Player, action: any, value: any)
		if not RemoteGuard.allow(player, "CrewRequest", action, value) then
			return
		end
		local art = CrewConfig.art(action)
		if art then
			use(player, art, value)
		elseif action == "Hero" and type(value) == "number" and CrewConfig.Heroes[value] then
			player:SetAttribute("Hero", value)
		elseif action == "Cor" and type(value) == "number" and CrewConfig.Colors[value] then
			player:SetAttribute("Cor", value)
		elseif action == "Menu" and not welcomed[player] then
			welcomed[player] = true
			player:SetAttribute("NoMenu", true)
		elseif action == "Play" then
			welcomed[player] = true
			player:SetAttribute("NoMenu", nil)
		end
	end)
	local function setup(player: Player)
		player:SetAttribute("Hero", player:GetAttribute("Hero") or 1)
		player:SetAttribute("Cor", player:GetAttribute("Cor") or 1)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in ipairs(Players:GetPlayers()) do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		readyAt[player], welcomed[player] = nil, nil
	end)
end

return Tripulacao
