-- Sequência de abates (Frenesi), autoridade do SERVIDOR: só abates reais (EnemyService.onDeath, jogador elegível)
-- contam; o multiplicador de moedas/XP é aplicado aqui, o cliente só mostra. Push "Streak" a cada abate da
-- sequência e "StreakEnd" quando a janela acaba (com o bônus de moedas ganho e o recorde).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared.Net)
local Streak = require(Shared.Config.Streak)
local StreakLogic = require(Shared.Logic.StreakLogic)

local StreakService = {}
local S
local Push
local states: { [Player]: any } = {}

local function finish(player: Player, summary)
	if not summary then
		return
	end
	local data = S.DataService and S.DataService.get(player)
	local record = false
	if data and summary.count > (data.stats.bestStreak or 0) and summary.count >= Streak.Tiers[1].at then
		data.stats.bestStreak = summary.count
		record = true
		S.DataService.markDirty(player)
	end
	if summary.count >= Streak.minShow then
		Push:FireClient(player, "StreakEnd", { count = summary.count, bonusCoins = summary.bonusCoins, record = record })
	end
end

function StreakService.init(registry)
	S = registry
	Push = Net.get("Push")
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
	end)
end

-- laço que encerra as sequências cuja janela passou
function StreakService.start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local now = os.clock()
		for p, st in pairs(states) do
			if StreakLogic.expired(st, now) then
				finish(p, StreakLogic.finish(st))
			end
		end
	end)
end

function StreakService.state(player: Player)
	local st = states[player]
	if not st then
		st = StreakLogic.new()
		states[player] = st
	end
	return st
end

-- Um abate do jogador: devolve os multiplicadores de moedas e XP deste abate.
function StreakService.onKill(player: Player): (number, number)
	local st = StreakService.state(player)
	local coins, xp, up, ended = StreakLogic.kill(st, os.clock())
	finish(player, ended)
	if st.count >= Streak.minShow then
		local idx, info = StreakLogic.tier(st.count)
		local nextTier = Streak.Tiers[idx + 1]
		Push:FireClient(player, "Streak", {
			count = st.count, tier = idx, label = info and info.label or nil, up = up, coins = coins, xp = xp,
			window = StreakLogic.window(st.count), nextAt = nextTier and nextTier.at or nil, best = st.best,
		})
	end
	return coins, xp
end

function StreakService.addBonus(player: Player, coins: number)
	if coins > 0 then
		local st = StreakService.state(player)
		st.bonusCoins += coins
	end
end

return StreakService
