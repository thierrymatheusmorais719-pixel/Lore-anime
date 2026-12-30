-- Mede quantos objetos cada golpe põe na tela ao mesmo tempo (pico e média). Uso: python3 tools/run_sim.py <luau> tools/medir_golpes.luau | grep GOLPE
-- COM PODERES APOSENTADOS
-- Testes das habilidades por tecla (PowerConfig + Elementos + VfxElementos): servidor REAL e cliente REAL no simulador.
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
local GameConfig, PowerConfig, MoveConfig = require(RS.Modules.GameConfig), require(RS.Modules.PowerConfig), require(RS.Modules.MoveConfig)
check(#GameConfig.validate() == 0, "configuração válida (chances somam 100)", GameConfig.validate()[1])
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM, Guarda = require(SSS.Core.DataManager), require(SSS.Combat.Guarda)
local Remotes = RS.Remotes
local function fire(name, who, ...)
	Remotes[name].OnServerEvent:Fire(who, ...)
end
local p = SIM.addPlayer("Elemental", 701)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do
	DM.unlockIsland(p, island.Id)
end
local function count(name, kind)
	local n, last = 0, nil
	for _, m in ipairs(SIM.messages(p, name)) do
		if not kind or m[3] == kind then
			n += 1
			last = m
		end
	end
	return n, last
end
local boss
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then
		boss = m
	end
end
check(boss ~= nil, "alvo de teste encontrado")
local got = {}
for kind in pairs(MoveConfig.Status) do
	boss:GetAttributeChangedSignal("FX_" .. kind):Connect(function()
		got[kind] = true
	end)
end
local EAST = V(1, 0, 0)
local function near(d)
	SIM.teleport(p, boss.HumanoidRootPart.Position - EAST * d)
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position, p.Character.HumanoidRootPart.Position + EAST)
end
for _, power in ipairs(PowerConfig.Powers) do
	PowerConfig.Extra[power.Id] = power
end
local all = 0
for id, kit in pairs(PowerConfig.Extra) do
	local slots = {}
	for _, a in ipairs(kit.Abilities) do
		slots[a.Slot] = (slots[a.Slot] or 0) + 1
		check(slots[a.Slot] == 1 and a.Cooldown > 0 and a.Cost > 0 and (a.Status == nil or MoveConfig.Status[a.Status] ~= nil), id .. "/" .. a.Id .. ": ficha certa")
	end
	local power = GameConfig.getPower(id)
	for _, slot in ipairs(PowerConfig.Order) do
		local has = slots[slot] or slot == "Z" or slot == "V" or (power.Techniques and power.Techniques[slot == "X" and 1 or 2] ~= nil and slot ~= "F")
		if not has then
			check(false, id .. ": falta a tecla " .. slot)
		end
	end
	all += 1
end
check(all == #GameConfig.Powers, "todos os poderes têm as cinco teclas", all)

-- cada habilidade: sai, gasta fôlego, acerta, recarrega
for _, power in ipairs(PowerConfig.Powers) do
	print("== " .. power.Name)
	DM.givePower(p, power.Id)
	DM.equipPower(p, power.Id)
	for _, a in ipairs(power.Abilities) do
		SIM.run(4)
		near(if a.Range > 0 and a.Shape == "Burst" or a.Shape == "Strikes" then a.Range else 14)
		SIM.run(5)
		near(if a.Corre then 5 elseif a.Range > 0 and a.Shape == "Burst" or a.Shape == "Strikes" then a.Range else 14)
		SIM.clearMessages(p)
		table.clear(got)
		local breath = p:GetAttribute("Stamina")
		fire("TechniqueRequest", p, a.Id, EAST)
		local spent = breath - p:GetAttribute("Stamina")
		fire("TechniqueRequest", p, a.Id, EAST)
		SIM.run(a.CastTime + math.max(a.Hits * a.Interval, 0) + 1.6)
		local sent = count("PowerEffect", a.Id)
		check(sent >= 1 and spent >= a.Cost - 1 and spent <= a.Cost + 0.1, a.Slot .. " " .. a.Name .. ": sai e gasta o fôlego certo", sent .. " / " .. spent)
		if a.Shape == "Fly" then
			check(p:GetAttribute("FlyUntil") > workspace:GetServerTimeNow(), a.Slot .. " " .. a.Name .. ": voando")
		elseif a.Shape ~= "Shield" and a.Shape ~= "Counter" then
			local hits = count("DamageIndicator")
			check(hits >= 1, a.Slot .. " " .. a.Name .. ": acerta", hits)
			if a.Shape == "Burst" or a.Shape == "Bolt" then
				check(hits >= a.Hits, a.Slot .. " " .. a.Name .. ": todos os golpes contam", hits)
			end
			if a.Status and a.Status ~= "Repulsao" and MoveConfig.Status[a.Status].Tick > 0 then
				check(got[a.Status] == true, a.Slot .. " " .. a.Name .. ": deixa " .. a.Status)
			end
		end
		check((p:GetAttribute(a.Id .. "ReadyAt") or 0) > workspace:GetServerTimeNow(), a.Slot .. " " .. a.Name .. ": em recarga")
	end
end

print("== Escudo e contra-golpe")
SIM.run(30)
DM.equipPower(p, "ZeroAbsoluto")
SIM.run(1)
near(14)
local hum = p.Character:FindFirstChildOfClass("Humanoid")
local root = p.Character.HumanoidRootPart
SIM.run(6)
near(60)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "ArmaduraGelo", EAST)
hum.Health = hum.MaxHealth
for _ = 1, 5 do
	Guarda.hurt(root, 50, { heavy = true })
end
check(hum.Health == hum.MaxHealth, "Armadura de Gelo segura cinco golpes")
SIM.run(0.2)
local _, last = count("PowerEffect", "ArmaduraGelo")
check(last and last[6] == "quebra", "e estoura no quinto", last and last[6])
Guarda.hurt(root, 50)
check(hum.Health == hum.MaxHealth - 50, "depois disso volta a apanhar", hum.MaxHealth - hum.Health)
DM.equipPower(p, "SenhorTrovao")
SIM.run(20)
near(12)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "ContraChoque", EAST)
Guarda.hurt(root, 30)
SIM.run(0.2)
check(count("DamageIndicator") >= 1, "Contra-Choque devolve o golpe em área")

print("== Segurança")
SIM.run(20)
near(14)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Supernova", EAST)
fire("TechniqueRequest", p, "EsferaBesta", EAST)
fire("TechniqueRequest", p, 42, "x")
SIM.run(3)
check(count("PowerEffect", "Supernova") == 0 and count("PowerEffect", "EsferaBesta") == 0, "não dá para usar habilidade de poder que não está equipado")
for _ = 1, 30 do
	fire("TechniqueRequest", p, "FaiscaCadeia", EAST)
	SIM.run(0.1)
end
check(count("PowerEffect", "FaiscaCadeia") == 1, "autoclicker: a recarga é do servidor", count("PowerEffect", "FaiscaCadeia"))
SIM.run(5)
Guarda.stun(p, 2)
fire("TechniqueRequest", p, "FaiscaCadeia", EAST)
check(count("PowerEffect", "FaiscaCadeia") == 1, "atordoado não usa habilidade")
SIM.run(3)
fire("SkillRequest", p)
SIM.run(0.5)
check(count("PowerEffect", "FaiscaCadeia") == 2 and (p:GetAttribute("SkillReadyAt") or 0) > 0, "o pedido antigo da Skill usa o golpe da tecla Z")

print("== Tela")
local pg = SIM.setupClient(p)
p.Character:Destroy()
local avatar = SIM.makeR15(1)
avatar.Name = p.Name
avatar.Parent = workspace
avatar:PivotTo(CFrame.new(0, 60, 9000))
p.Character = avatar
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "MoveClient" then
		SIM.runScript(s)
	end
end
SIM.frames(120)
local bar = pg.MainHUD:FindFirstChild("BarraDePoder", true)
check(bar and bar.SlotZ.Nome.Text == "Cadeia" and bar.SlotV.Nome.Text == "Julgamento", "a barra mostra as cinco teclas", bar and bar.SlotZ.Nome.Text)
check(pg.MainHUD:FindFirstChild("SkillButton", true) == nil and pg.MainHUD:FindFirstChild("TechniqueButton1", true) == nil, "os botões antigos saíram da tela")
local folder = workspace.LocalFx
local at = avatar.HumanoidRootPart
SIM.frames(300, 1 / 30)
local SO_LOTADA = false
local peak = 0
for id, kit in pairs(if SO_LOTADA then {} else PowerConfig.Extra) do
	for _, a in ipairs(kit.Abilities) do
		local more, time: any = a.Size, a.CastTime
		if a.Shape == "Bolt" then
			more, time = a.Range, a.Hits
		elseif a.Corre then
			more = 1.5 -- a corrida, encurtada
		elseif a.Shape == "Dash" then
			more, time = a.Range, a.Range / a.Speed
		elseif a.Shape == "Blink" then
			more, time = a.Range, nil
		elseif a.Shape == "Chain" then
			more, time = { at.Position + V(10, 0, 0), at.Position + V(20, 0, 8) }, nil
		elseif a.Shape == "Fly" or a.Shape == "Shield" or a.Shape == "Counter" then
			more, time = a.Duration, nil
		end
		workspace.CurrentCamera.CFrame = CFrame.lookAt(at.Position + V(-20, 10, 0), at.Position)
		Remotes.PowerEffect:FireClient(p, p, id, a.Id, at.Position, EAST, more, time)
		if a.Shape == "Strikes" then
			Remotes.PowerEffect:FireClient(p, p, id, a.Id, at.Position, EAST, "golpe")
		end
		local most, sum, n, kinds = 0, 0, 0, {}
		local function look()
			local all = folder:GetDescendants()
			sum += #all; n += 1
			if #all > most then
				most = #all; kinds = {}
				for _, d in ipairs(all) do kinds[d.ClassName] = (kinds[d.ClassName] or 0) + 1 end
			end
		end
		for _ = 1, 24 do SIM.frames(2, 1 / 30); look() end
		if a.Shape == "Orb" then
			Remotes.PowerEffect:FireClient(p, p, id, a.Id, at.Position, EAST, "tiro", 60)
			for _ = 1, 12 do SIM.frames(2, 1 / 30); look() end
		elseif a.Shape == "Shield" or a.Shape == "Counter" then
			Remotes.PowerEffect:FireClient(p, p, id, a.Id, at.Position, EAST, "quebra", a.Size)
			for _ = 1, 6 do SIM.frames(2, 1 / 30); look() end
		end
		local t = {}
		for k, v in pairs(kinds) do table.insert(t, { k, v }) end
		table.sort(t, function(x, y) return x[2] > y[2] end)
		local txt = ""
		for k = 1, math.min(4, #t) do txt ..= " " .. t[k][1] .. "=" .. t[k][2] end
		print(string.format("GOLPE %-26s pico %4d  media %4d %s", a.Id, most, sum // n, txt))
		SIM.frames(200, 1 / 30)
	end
end

-- LUTA LOTADA: oito pessoas soltando golpes pesados ao mesmo tempo, três rodadas
do
	local crowd = { { "Vendaval", "C" }, { "ArcoVoltaico", "C" }, { "Fornalha", "V" }, { "Zenite", "Z" }, { "Corvos", "V" }, { "Ruptura", "V" }, { "Trovoada", "Z" }, { "Estuario", "V" } }
	local most, sum, n = 0, 0, 0
	for round = 1, 3 do
		for k, who in ipairs(crowd) do
			local kit = PowerConfig.Extra[who[1]]
			for _, a in ipairs(kit and kit.Abilities or {}) do
				if a.Slot == who[2] then
					Remotes.PowerEffect:FireClient(p, p, who[1], a.Id, at.Position + V(k * 6, 0, k % 3 * 8), EAST, if a.Shape == "Bolt" or a.Shape == "Dash" or a.Shape == "Blink" then a.Range else a.Size, if a.Shape == "Bolt" then a.Hits elseif a.Shape == "Dash" then a.Range / a.Speed else a.CastTime)
					if a.Shape == "Strikes" then
						Remotes.PowerEffect:FireClient(p, p, who[1], a.Id, at.Position + V(k * 6, 0, k % 3 * 8), EAST, "golpe")
					end
				end
			end
			SIM.frames(2, 1 / 30)
		end
		for _ = 1, 14 do SIM.frames(2, 1 / 30); local c = #folder:GetDescendants(); sum += c; n += 1; most = math.max(most, c) end
	end
	print(string.format("GOLPE %-26s pico %4d  media %4d", "LUTA_LOTADA", most, sum // n))
end
