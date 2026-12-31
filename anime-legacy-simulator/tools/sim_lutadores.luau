-- Testes dos lutadores (Lutadores + LutadoresArte + LutaKit + Lutas): servidor REAL e cliente REAL no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then
		ok += 1
		print("  OK    " .. name)
	else
		bad += 1
		print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or ""))
	end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig, PowerConfig = require(RS.Modules.GameConfig), require(RS.Modules.PowerConfig)
check(#GameConfig.validate() == 0, "configuração válida com os lutadores livres", GameConfig.validate()[1])
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local a = SIM.addPlayer("Lutador", 901)
SIM.run(2)
SIM.setupClient(a, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(400)
local d = DM.get(a)
check(#PowerConfig.Fighters >= 8, "oito lutadores ou mais", #PowerConfig.Fighters)
for _, id in ipairs(PowerConfig.Fighters) do
	check(d.OwnedPowers[id] == true, id .. ": quem entra já tem")
end
-- quem salvou antes desta versão também recebe
local old = { OwnedPowers = { AuraIniciante = true, ChamaAzul = true }, EquippedPower = "ChamaAzul", Ki = 50 }
if DM.reconcile then
	local new = DM.reconcile(old)
	check(new.OwnedPowers.MolaRubra and new.OwnedPowers.ChamaAzul and new.EquippedPower == "ChamaAzul", "quem já tinha salvo recebe os lutadores e não perde nada")
end
-- o sorteio nunca entrega um lutador livre
local total = 0
for _, p in ipairs(GameConfig.Powers) do total += p.Chance end
check(math.abs(total - 100) < 0.001, "as chances do gacha continuam somando 100", total)

local Lutas, Vfx, Poses, Espada = require(RS.Modules.Lutas), require(RS.Modules.VfxElementos), require(RS.Modules.PosePoderes), require(RS.Modules.Espada)
local fire, fx = RS.Remotes.PowerEffect, workspace:FindFirstChild("LocalFx")
local ORIGIN, AHEAD = V(0, 3, 0), V(0, 0, -1)
local ids, names = {}, {}
for _, p in ipairs(GameConfig.Powers) do
	check(not names[p.Name], p.Id .. ": nome sem repetir", p.Name)
	names[p.Name] = true
end
for _, id in ipairs(PowerConfig.Fighters) do
	if PowerConfig.kit(id).SemGolpes then continue end -- tools/sim_novos.luau
	local kit, art = PowerConfig.kit(id), Lutas.Arts[id]
	local power = GameConfig.getPower(id)
	check(power.Free and power.Style and #power.Style == 2 and kit.Symbol ~= nil, id .. ": ficha completa (livre, estilo, frase e símbolo)")
	local missing, twice, noText = {}, {}, {}
	for _, list in ipairs({ kit.Abilities, kit.Awake }) do
		for _, x in ipairs(list) do
			if ids[x.Id] then table.insert(twice, x.Id) end
			ids[x.Id] = true
			-- Sasuke e Gojo usam o desenho original da ficha do dono (VfxElementos), sem cor de outro personagem
			local original = (id == "ArcoVoltaico" or id == "Paralaxe") and art.Elemento == nil
			if type(art.Vfx[x.Id]) ~= "function" and not original then table.insert(missing, x.Id .. " efeito") end
			if not art.Poses[x.Id] then table.insert(missing, x.Id .. " pose") end
			if not kit.Texts[x.Id] then table.insert(noText, x.Id) end
		end
	end
	check(#kit.Abilities >= 4 and #kit.Awake >= 3, id .. ": golpes comuns e do Despertar", #kit.Abilities .. " + " .. #kit.Awake)
	check(#missing == 0, id .. ": todo golpe tem efeito e pose próprios", table.concat(missing, ", "))
	check(#twice == 0 and #noText == 0, id .. ": Ids únicos e explicação em todos", table.concat(twice, ",") .. table.concat(noText, ","))
	local broken = 0 -- as poses dos cliques não podem dar números inválidos
	for step, move in ipairs(GameConfig.Chain) do
		local sample = Espada.golpe(move, step, art.Luta)
		for k = 0, 20 do
			local pose = sample(k * 0.04)
			if type(pose) ~= "table" or next(pose) == nil then broken += 1 end
		end
	end
	check(broken == 0, id .. ": os seis cliques têm pose do começo ao fim", broken)
end

-- escolher, vestir e usar cada golpe na tela (o dano no servidor é testado em sim_poderes)
local body = SIM.makeR6(1) -- corpo R6 completo para a roupa
body.Parent = workspace
local errors = #SIM.errors
for _, id in ipairs(PowerConfig.Fighters) do
	if PowerConfig.kit(id).SemGolpes then continue end
	check(DM.equipPower(a, id), id .. ": dá para escolher")
	SIM.frames(30)
	check(a:GetAttribute("EquippedPower") == id, id .. ": fica escolhido", a:GetAttribute("EquippedPower"))
	Lutas.dress(body, id) -- duas vezes seguidas: não pode ficar roupa sobre roupa
	Lutas.dress(body, id)
	local suits = 0
	for _, c in ipairs(body:GetChildren()) do suits += if c.Name == "Traje" then 1 else 0 end
	if GameConfig.getPower(id).Bare or PowerConfig.kit(id).Bare then
		check(suits == 0 or #body.Traje:GetChildren() == 0, id .. ": sem roupa, como o dono pediu", suits)
	else
		if PowerConfig.kit(id).Loja then -- a roupa vem da loja do Roblox (tools/sim_kimono.luau)
			check(suits <= 1, id .. ": no máximo uma roupa", suits)
		else check(suits == 1 and #body.Traje:GetChildren() >= 12, id .. ": uma roupa só, completa", suits .. " / " .. (body:FindFirstChild("Traje") and #body.Traje:GetChildren() or 0)) end
	end
	local rest = #fx:GetDescendants()
	local peak, heavy, silent = 0, "", {}
	local kit = PowerConfig.kit(id)
	for _, list in ipairs({ kit.Abilities, kit.Awake }) do
		for _, x in ipairs(list) do
			if x.Dominio then SIM.frames(1000) end -- o rastro do golpe anterior fica até 15 s: espera sumir para contar certo
			local before = #fx:GetDescendants()
			local more, time = x.Size, x.CastTime
			if x.Shape == "Bolt" then more, time = 40, x.Hits
			elseif x.Corre then more = 1.5 -- a corrida, encurtada
			elseif x.Shape == "Dash" then more, time = x.Range, x.Range / x.Speed
			elseif x.Shape == "Blink" then more, time = x.Range, nil
			elseif x.Shape == "Chain" then more, time = { V(-6, 3, -22), V(9, 3, -34) }, nil
			elseif x.Shape == "Shield" or x.Shape == "Counter" then more, time = x.Duration, nil end
			fire:FireClient(a, a, id, x.Id, ORIGIN, AHEAD, more, time)
			local top = before
			for _ = 1, 10 do
				SIM.frames(6)
				top = math.max(top, #fx:GetDescendants())
			end
			if x.Shape == "Strikes" then fire:FireClient(a, a, id, x.Id, ORIGIN, AHEAD, "golpe") end
			if x.Corre then
				SIM.frames(60)
				fire:FireClient(a, a, id, x.Id, ORIGIN, AHEAD, "bate", x.Size)
			end
			if x.Cena then -- a cena inteira, até depois da batida
				for _ = 1, math.ceil((x.CastTime + 0.6) * 60 / 12) do
					SIM.frames(12)
					top = math.max(top, #fx:GetDescendants())
				end
			end
			if x.Shape == "Orb" then fire:FireClient(a, a, id, x.Id, ORIGIN, AHEAD, "tiro", 60) end
			if x.Shape == "Shield" or x.Shape == "Counter" then fire:FireClient(a, a, id, x.Id, ORIGIN, AHEAD, "quebra", x.Size) end
			SIM.frames(if x.Dominio then 60 else 20) -- a cúpula só nasce depois do sinal de mão
			top = math.max(top, #fx:GetDescendants())
			if top - before > peak then
				peak, heavy = top - before, x.Id
			end
			if top - before < 8 then table.insert(silent, x.Id) end
			SIM.frames(if id == "Umbral" or id == "Berserque" then 2100 elseif id == "Ruptura" then 1500 else 300) -- as peças do Sukuna (20 s) e do Ichigo e do Guts (25 s) ficam guardadas para o próximo golpe
		end
	end
	check(#silent == 0, id .. ": todo golpe aparece na tela", table.concat(silent, " "))
	for step in ipairs(GameConfig.Chain) do
		fire:FireClient(a, a, "", "Hit", V(0, 3, -6), step, true)
		SIM.frames(50)
	end
	SIM.frames(if id == "Umbral" or id == "Berserque" then 2100 elseif id == "Ruptura" or id == "Moncao" then 1500 else 420)
	local claw = fx:FindFirstChild("GarraFogo") -- uma garra de fogo fica pronta de propósito (VfxGarra.preload), para a primeira patada não atrasar
	local left = #fx:GetDescendants() - rest - (if claw then #claw:GetDescendants() + 1 else 0)
	check(left <= 4, id .. ": nada sobra depois dos golpes", left .. " peças")
	check(peak < 1500, id .. ": no máximo " .. peak .. " objetos por golpe (" .. heavy .. ")")
	check(#SIM.errors == errors, id .. ": nenhum erro de script", SIM.errors[#SIM.errors])
	errors = #SIM.errors
end
-- cena do golpe final: toma a câmera por pouco tempo e devolve sozinha; no modo Simples nem começa
local Cine = require(RS.Modules.CameraCine)
local fov = workspace.CurrentCamera.FieldOfView
SIM.frames(120)
fire:FireClient(a, a, "RastroSolar", "RastroSolarBaseV", a.Character.PrimaryPart.Position, AHEAD, 22, 0.9)
SIM.frames(10)
check(Cine.Active, "o golpe final tem cena de câmera")
SIM.frames(180)
check(not Cine.Active and math.abs(workspace.CurrentCamera.FieldOfView - fov) < 0.6, "e a câmera volta sozinha", workspace.CurrentCamera.FieldOfView)
a:SetAttribute("Scenes", "Simples")
fire:FireClient(a, a, "RastroSolar", "RastroSolarBaseV", a.Character.PrimaryPart.Position, AHEAD, 22, 0.9)
SIM.frames(10)
check(not Cine.Active, "com a câmera Simples não há cena")
a:SetAttribute("Scenes", "Completa")
SIM.frames(300)
-- a placa em cima dos golpes diz quem é e como está
local plate = a.PlayerGui.MainHUD:FindFirstChild("PlacaLutador", true)
local lastOne = GameConfig.getPower(a:GetAttribute("EquippedPower"))
SIM.frames(20)
check(plate and string.find(plate.Text, lastOne.Name, 1, true) ~= nil, "a placa mostra o nome do lutador", plate and plate.Text)
a:SetAttribute("Blocking", true) SIM.frames(20)
check(string.find(plate.Text, "guarda", 1, true) ~= nil, "e avisa a guarda", plate.Text)
a:SetAttribute("StunUntil", workspace:GetServerTimeNow() + 1) SIM.frames(20)
check(string.find(plate.Text, "Atordoado", 1, true) ~= nil, "o atordoamento vem primeiro", plate.Text)
a:SetAttribute("Blocking", false) SIM.run(1.5) SIM.frames(20)
check(not string.find(plate.Text, "·", 1, true), "e some quando acaba", plate.Text)
-- voltar para um poder comum tira a roupa e o jeito de lutar
DM.equipPower(a, "AuraIniciante")
SIM.frames(60)
check(a.Character:FindFirstChild("Traje") == nil, "trocar para outro poder tira a roupa")
check(Lutas.of(a) == nil, "e volta a luta comum")
print(string.format("RESULTADO LUTADORES: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do print("ERRO: " .. e) end
