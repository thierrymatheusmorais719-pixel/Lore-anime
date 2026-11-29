-- Sequência de abates ("Frenesi"): cada inimigo derrotado até `window` s depois do anterior soma 1. Os patamares dão
-- bônus de moedas e XP nos abates seguintes (calculado no SERVIDOR) e disparam a chamada grande na tela.
local Streak = {}

Streak.window = 7 -- s para o próximo abate antes da sequência acabar
Streak.windowMin = 4 -- nos patamares altos a janela encurta (mais tenso), até este mínimo
Streak.minShow = 2 -- o contador aparece a partir deste número de abates

Streak.Tiers = {
	{ at = 5, label = "EMBALADO", coins = 1.10, xp = 1.05, window = 7, color = Color3.fromRGB(120, 230, 255) },
	{ at = 10, label = "FRENESI", coins = 1.20, xp = 1.10, window = 6.5, color = Color3.fromRGB(120, 255, 140) },
	{ at = 20, label = "IMPARÁVEL", coins = 1.35, xp = 1.15, window = 6, color = Color3.fromRGB(255, 205, 60) },
	{ at = 35, label = "LENDÁRIO", coins = 1.50, xp = 1.20, window = 5, color = Color3.fromRGB(255, 120, 60) },
	{ at = 50, label = "MÍTICO", coins = 1.75, xp = 1.25, window = 4, color = Color3.fromRGB(255, 80, 200) },
}

return Streak
