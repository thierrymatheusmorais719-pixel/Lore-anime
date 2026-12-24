-- Testes do ciclo dia/noite (DayService, DayClient, Scenery) e do porteiro dos Remotes (RemoteGuard), com os scripts REAIS.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_dia.luau
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local Lighting = game:GetService("Lighting")
local Day, Scenery, Weather = require(RS.Modules.DayCycle), require(RS.Modules.Scenery), require(RS.Modules.WeatherConfig)
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
local function same(a, b)
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
end
local function apart(a, b)
	return math.abs((a - b + 12) % 24 - 12)
end

print("RELÓGIO")
for _, s in ipairs(GAME.server) do
	if s.Name == "DayService" or s.Name == "LightingSetup" then
		workspace:SetAttribute("OceanBuilt", true)
		SIM.runScript(s)
	end
end
SIM.run(1)
check(apart(Day.clock(), Day.Start) < 0.05, "o servidor abre na hora marcada", Day.clock())
local t0 = workspace:GetServerTimeNow()
local full = (Day.DayMinutes + Day.NightMinutes) * 60
check(apart(Day.clock(t0 + full), Day.clock(t0)) < 0.001, "depois de um dia inteiro volta à mesma hora")
local light, back = 0, false
for i = 0, full - 1 do
	local h, nextHour = Day.clock(t0 + i), Day.clock(t0 + i + 1)
	light += if h >= 6 and h < 18 then 1 else 0
	back = back or (nextHour - h) % 24 > 0.1
end
check(math.abs(light - Day.DayMinutes * 60) <= 2 and not back, "dia de 14 min e noite de 6, sem pulo", light .. " s de dia")

print("CORES")
local jump, dim, worst = 0, math.huge, 0
local last
for i = 0, 2400 do
	local p = Day.phase(i / 100)
	if last then
		jump = math.max(jump, math.abs(p.Brightness - last.Brightness), math.abs(p.Haze.R - last.Haze.R), math.abs(p.Shade.B - last.Shade.B), math.abs(p.Mix - last.Mix))
	end
	last = p
end
check(jump < 0.03, "as fases se misturam sem degrau", string.format("maior mudança em 36 s do jogo: %.3f", jump))
for id in pairs(Scenery.Moods) do
	for _, w in ipairs(Weather.List) do
		for h = 0, 23 do
			local look = Scenery.look(id, w, h)
			dim = math.min(dim, look.Lighting.OutdoorAmbient.G)
			worst = math.max(worst, look.Atmosphere.Density, look.Lighting.ShadowSoftness)
		end
	end
end
check(dim > 0.18, "nem na pior noite a sombra fica preta", string.format("ambiente mínimo %.2f", dim))
check(worst <= 1, "valores dentro do que o Roblox aceita", worst)
local sunny = Weather.get("Sol")
check(Scenery.look("Vila", sunny, 12).Lighting.Brightness > Scenery.look("Vila", sunny, 0).Lighting.Brightness * 1.8, "meio-dia bem mais claro que a noite")
check(Scenery.look("Vila", sunny, 0).Clouds.Color.R < 0.4, "nuvens escuras à noite")
local old = Scenery.look("Vila", sunny, nil)
check(old.Lighting.Brightness == 3 and same(old.Atmosphere.Color, Scenery.Moods.Vila.Haze), "sem o ciclo, a ilha fica como antes")

print("CLIENTE")
local islands = Instance.new("Folder")
islands.Name = "Islands"
local made = {}
for i = 1, 300 do
	local p = Instance.new("Part")
	p.Name = if i % 3 == 0 then "WindowPaper" else "PaperLantern"
	p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(255, 200, 120)
	if i % 3 ~= 0 then
		local l = Instance.new("PointLight")
		l.Enabled = true
		l.Parent = p
	end
	p.Parent = islands
	made[i] = p
end
local lava = Instance.new("Part")
lava.Name, lava.Material, lava.Parent = "Lava", Enum.Material.Neon, islands
islands.Parent = workspace
local viewer = SIM.addPlayer("Jogador", 1)
SIM.setupClient(viewer, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "DayClient" then
		SIM.runScript(s)
	end
end
local function lit()
	local n, wrong = 0, 0
	for _, p in ipairs(made) do
		local on = p.Material == Enum.Material.Neon
		n += if on then 1 else 0
		local l = p:FindFirstChildOfClass("PointLight")
		wrong += if l and l.Enabled ~= on then 1 else 0
	end
	return n, wrong
end
Day.set(12)
SIM.frames(180)
local on, wrong = lit()
check(on == 0 and wrong == 0, "meio-dia: lanternas e luzes apagadas", on)
check(lava.Material == Enum.Material.Neon, "a lava não é lanterna: continua acesa")
check(apart(Lighting.ClockTime, 12) < 0.1, "o sol está no lugar da hora", Lighting.ClockTime)
Day.set(Day.LampsOn + Day.LampsSpread / 2)
SIM.frames(60)
on = lit()
check(on > 90 and on < 210, "ao anoitecer acendem uma a uma", on .. " de 300 na metade")
Day.set(22)
SIM.frames(180)
on, wrong = lit()
check(on == 300 and wrong == 0, "noite: tudo aceso", on)
check(same(made[1].Color, Color3.fromRGB(255, 200, 120)), "a cor original volta")
SIM.frames(200)
check(Lighting.OutdoorAmbient.B > Lighting.OutdoorAmbient.R and Lighting.Brightness < 1.6, "noite azulada na tela", Lighting.Brightness)
made[1].Parent = nil
made[1].Parent = islands -- o SceneryLod escondeu e mostrou
Day.set(12)
SIM.frames(180)
on = lit()
check(on == 0, "peça escondida e mostrada de novo segue a hora", on)
Scenery.setWeather(Weather.get("Tempestade"), 1)
SIM.frames(120)
check(lit() == 300, "tempestade fechada: acendem de dia")
Scenery.setWeather(Weather.get("Sol"), 1)
SIM.frames(120)
check(lit() == 0, "o sol volta: apagam")

print("PORTEIRO")
local Guard = require(SSS.Core.RemoteGuard)
local passed = 0
for _ = 1, 500 do
	passed += if Guard.allow(viewer, "SkillRequest") then 1 else 0
end
check(passed == Guard.Limits.Default.Burst, "500 pedidos de uma vez: passam só os primeiros", passed)
SIM.run(1)
local again = 0
for _ = 1, 50 do
	again += if Guard.allow(viewer, "SkillRequest") then 1 else 0
end
check(again >= 5 and again <= 7, "um segundo depois o balde encheu um pouco", again)
check(Guard.allow(viewer, "TechniqueRequest", "Muralha", Vector3.new(1, 0, 0)), "um Remote não gasta o balde do outro, e pedido normal passa")
check(not Guard.allow(viewer, "TechniqueRequest", "x", Vector3.new(0 / 0, 0, 0)) and not Guard.allow(viewer, "AdminRequest", string.rep("a", 5000)) and not Guard.allow(viewer, "AdminRequest", 1 / 0) and not Guard.allow(viewer, "QuestRequest", {}), "NaN, infinito, texto gigante e tabela são recusados")
local fast = 0
for _ = 1, 100 do -- 10 s de combate rápido: 10 cliques por segundo
	SIM.run(0.1)
	fast += if Guard.allow(viewer, "AttackRequest", nil) then 1 else 0
end
check(fast == 100, "quem joga rápido nunca é barrado", fast)
check(#SIM.errors == 0, "nenhum erro nos scripts", SIM.errors[1])
print(string.format("RESULTADO DIA: %d OK, %d FALHAS", ok, bad))
