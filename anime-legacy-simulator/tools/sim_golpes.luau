-- Testes dos EFEITOS DO PACOTE nos ataques dos lutadores de anime (VfxGolpes): cada golpe do plano mostra o seu efeito, no tamanho certo, e não deixa sobra.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS = game:GetService("ReplicatedStorage")
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local p = SIM.addPlayer("Golpes", 811)
SIM.run(1)
local Vfx = require(RS.Modules.Vfx)
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
SIM.run(3)
local folder = Vfx.kit.folder()
local Golpes, PowerConfig, Elementos, Lutas = require(RS.Modules.VfxGolpes), require(RS.Modules.PowerConfig), require(RS.Modules.VfxElementos), require(RS.Modules.Lutas)
SIM.run(1)
local home = p.Character.HumanoidRootPart.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(home + V(0, 14, 40), home)

print("PLANO")
local shelf = RS.Modelos:FindFirstChild("Golpes")
check(shelf ~= nil and Golpes.ready(), "os efeitos do arquivo chegaram")
local wrong, on = {}, 0
for name in pairs(Golpes.Wide) do if not shelf:FindFirstChild(name) then table.insert(wrong, name) end end
for _, d in ipairs(shelf:GetDescendants()) do
	if d:IsA("ParticleEmitter") and d.Enabled then on += 1 end
	if d:IsA("ParticleEmitter") and (d.Texture or "") == "" then table.insert(wrong, d.Parent.Name .. " sem imagem") end
end
check(#wrong == 0 and on == 0, "todos têm imagem e vêm desligados", table.concat(wrong, ", ") .. " " .. on)
local byId = {}
local function add(list) for _, a in ipairs(list or {}) do byId[a.Id] = a end end
for _, id in ipairs(PowerConfig.Fighters) do local kit = PowerConfig.kit(id) add(kit.Abilities) add(kit.Awake) for _, k in ipairs({ PowerConfig.SageKits, PowerConfig.ToadKits, PowerConfig.SunKits }) do add(k[id]) end end
local lost = {}
for id, plan in pairs(Golpes.Plano) do
	if not byId[id] then table.insert(lost, id) end
	for _, look in pairs(plan) do if not Golpes.Wide[look[1]] then table.insert(lost, id .. ":" .. tostring(look[1])) end end
end
check(#lost == 0, "todo golpe do plano existe", table.concat(lost, ", "))
local banned = {}
for id in pairs(Golpes.Plano) do if id:match("^MolaRubraAlta") then table.insert(banned, id) end end
for _, id in ipairs(PowerConfig.Fighters) do if not PowerConfig.Expansao[id] and not ({ Trovoada = 1, Miragem = 1, Corvos = 1, Vendaval = 1 })[id] then for k in pairs(Golpes.Plano) do if k:sub(1, #id) == id then table.insert(banned, k) end end end end
check(#banned == 0, "Gear 5 e os lutadores de nome próprio ficam de fora", table.concat(banned, ", "))
local free = {}
for _, n in ipairs({ "ArcoVoltaicoBaseZ", "ArcoVoltaicoAltaV", "ArcoVoltaicoAltaC", "VendavalRikudouC", "ZeniteBaseV" }) do if Golpes.Plano[n] then table.insert(free, n) end end
check(#free == 0, "Chidori, Kirin, Susanoo, Bijudama e Kamehameha continuam como estavam", table.concat(free, ", "))

local function pieces()
	local list = {}
	for _, d in ipairs(folder:GetChildren()) do if d.Name:match("^Golpe") then table.insert(list, d) end end
	return list
end
local function scene(a, more, time)
	return { element = "Fogo", ability = a, c = Color3.new(1, 0.4, 0), hot = Color3.new(1, 1, 0.8), model = p.Character, pos = home, dir = V(0, 0, -1), more = more, time = time, mine = nil }
end

print("BOLA DE FOGO")
do
	local a = byId.ArcoVoltaicoBaseX
	Elementos.play(scene(a, a.Size, a.CastTime))
	SIM.frames(20)
	check(#pieces() == 0, "nos sinais de mão ainda não sai nada")
	SIM.run(1.5)
	Elementos.play(scene(a, "tiro", 60))
	SIM.frames(6)
	local ball = folder:FindFirstChild("GolpeBolaDeFogo")
	local z0 = ball and ball.Position.Z
	SIM.frames(12)
	check(ball ~= nil and ball.Parent ~= nil and ball.Position.Z < z0 - 8, "a bola em chamas voa para a frente", ball and ball.Position.Z)
	local lit = 0
	for _, d in ipairs(ball and ball:GetDescendants() or {}) do if d:IsA("ParticleEmitter") and d.Enabled then lit += 1 end end
	check(lit == 4, "com as chamas do arquivo acesas", lit)
	local boomed, at = false, nil
	for _ = 1, 70 do
		SIM.frames(1)
		local big = folder:FindFirstChild("GolpeFogoGrande")
		if big then boomed, at = true, big.Position end
	end
	check(boomed and math.abs(at.Z - (home.Z - 60)) < 2, "e estoura em fogo onde ela chega", tostring(at))
	SIM.run(3)
	check(#pieces() == 0 and Golpes.count() == 0, "sem sobra", #pieces() .. ", " .. Golpes.count())
end

print("TODOS OS GOLPES DO PLANO")
do
	local missing, late, most = {}, {}, 0
	local ids = {}
	for id in pairs(Golpes.Plano) do table.insert(ids, id) end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local a, plan = byId[id], Golpes.Plano[id]
		local s = scene(a, a.Size, a.CastTime)
		if a.Shape == "Orb" then s.more, s.time = "tiro", 40
		elseif a.Shape == "Strikes" then s.more = "golpe"
		elseif a.Shape == "Shield" or a.Shape == "Counter" then s.more, s.time = "quebra", a.Size
		elseif a.Corre then s.more = "bate"
		elseif a.Shape == "Dash" then s.more, s.time = a.Range, a.Range / a.Speed
		elseif a.Shape == "Blink" then s.more = a.Range
		elseif a.Shape == "Bolt" then s.more, s.time = 30, 2 end
		task.spawn(Golpes.play, s)
		local seen = {}
		local n = math.ceil(((a.Shape == "Burst" and a.CastTime + a.Hits * a.Interval or a.CastTime + (a.Shape == "Lane" and a.Range / a.Speed or 0.6)) + 0.4) * 15)
		for _ = 1, n do
			SIM.frames(4)
			for _, d in ipairs(pieces()) do seen[d.Name] = true end
			most = math.max(most, Golpes.count())
		end
		for slot, look in pairs(plan) do
			if slot ~= "outro" and not (a.Shape == "Strikes" and plan.outro) and not seen["Golpe" .. look[1]] then table.insert(missing, id .. ":" .. slot) end
		end
	end
	check(#missing == 0, #ids .. " golpes: cada um mostra os efeitos do seu plano", table.concat(missing, ", "))
	check(most <= Golpes.Most, "nunca passa do limite de efeitos ao mesmo tempo", most)
	SIM.run(4)
	check(#pieces() == 0 and Golpes.count() == 0, "e nada fica para trás", #pieces() .. ", " .. Golpes.count())
end

print("GOJO")
do
	local function run(id, more, time, names, label)
		local a = byId[id]
		Elementos.play(scene(a, more, time))
		local seen, missing = {}, {}
		for _ = 1, math.ceil((time + 2.6) * 15) do
			SIM.frames(4)
			for _, d in ipairs(pieces()) do seen[d.Name] = true end
		end
		for _, n in ipairs(names) do if not seen["Golpe" .. n] then table.insert(missing, n) end end
		SIM.run(5)
		check(#missing == 0 and #pieces() == 0, label, table.concat(missing, ", ") .. " sobra " .. #pieces())
	end
	run("ParalaxeBaseZ", 19, 0.21, { "Redemoinho", "Azul", "Bolha" }, "Azul: o redemoinho gira na esfera e implode")
	run("ParalaxeBaseX", 16, 0.3, { "Puxao", "Estilhaco", "Bolha" }, "Vermelho: a esfera carrega e estoura em cacos vermelhos")
	run("ParalaxeAltaC", 13, 2, { "Raios", "EstilhacoRoxo", "Tempestade" }, "Vazio Roxo: raios na esfera e tempestade roxa no fim")
end

print("CLIQUE")
do
	p:SetAttribute("EquippedPower", "RastroSolar")
	Lutas.bate(p, home, home + V(0, 0, -5), 1, 0.1)
	SIM.frames(10)
	check(folder:FindFirstChild("GolpeGiroFogo") ~= nil, "o chute do Shinra que acerta gira em fogo")
	SIM.run(2)
	p:SetAttribute("EquippedPower", "MolaRubra") p:SetAttribute("Awakened", true)
	Lutas.bate(p, home, home + V(0, 0, -5), 1, 0.1)
	SIM.frames(10)
	check(#pieces() == 0, "o do Gear 5 não usa o pacote")
	local e = 0
	for _ = 1, 40 do if Golpes.hit("Soco", CFrame.new(home), 5) then e += 1 end end
	check(e == Golpes.Most, "muitos golpes juntos: o limite segura", e)
	SIM.run(2)
	check(Golpes.count() == 0, "e depois zera", Golpes.count())
end
print(string.format("RESULTADO GOLPES: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
