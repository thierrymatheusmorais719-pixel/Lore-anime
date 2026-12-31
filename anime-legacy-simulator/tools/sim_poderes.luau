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
local lair = boss.HumanoidRootPart.CFrame
local function near(d)
	boss.HumanoidRootPart.CFrame = lair -- longe de casa ele volta andando e sai do alcance no meio do golpe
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
	for _, slot in ipairs(if power.SemGolpes then {} else PowerConfig.Order) do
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
		SIM.run((a.Dura or 0) + a.CastTime + math.max(a.Hits * a.Interval, 0) + 1.6)
		local sent = count("PowerEffect", a.Id)
		check(sent >= 1 and spent >= a.Cost - 1 and spent <= a.Cost + 0.1, a.Slot .. " " .. a.Name .. ": sai e gasta o fôlego certo", sent .. " / " .. spent)
		if a.Shape == "Fly" then
			check(p:GetAttribute("FlyUntil") > workspace:GetServerTimeNow(), a.Slot .. " " .. a.Name .. ": voando")
		elseif a.Shape ~= "Shield" and a.Shape ~= "Counter" and not (a.Shape == "Coreo" and a.Damage == 0) then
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
local peak = 0
for id, kit in pairs(PowerConfig.Extra) do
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
		local most = 0
		for _ = 1, 12 do
			SIM.frames(4, 1 / 30)
			most = math.max(most, #folder:GetDescendants())
		end
		if a.Shape == "Orb" then
			Remotes.PowerEffect:FireClient(p, p, id, a.Id, at.Position, EAST, "tiro", 60)
			SIM.frames(30, 1 / 30)
			most = math.max(most, #folder:GetDescendants())
		elseif a.Shape == "Shield" or a.Shape == "Counter" then
			Remotes.PowerEffect:FireClient(p, p, id, a.Id, at.Position, EAST, "quebra", a.Size)
			SIM.frames(6, 1 / 30)
		end
		peak = math.max(peak, most)
		SIM.frames(if id == "Ruptura" or id == "Berserque" then 800 elseif id == "Umbral" then 1050 else 340, 1 / 30) -- as peças do Sukuna e do Guts (20 s) e do Ichigo (25 s) ficam guardadas para o próximo golpe
		local left = #folder:GetChildren()
		check(most > 6 and left == 0, id .. "/" .. a.Id .. ": efeito aparece e some", most .. " / " .. left)
	end
end
-- VÁLVULA: com a tela lotada os golpes novos levam menos enfeite; quando esvazia, volta ao normal
do
	local Graphics = require(RS.Modules.Graphics)
	local full = Graphics.Current.Effects
	check(Graphics.Busy == 0 and full > 0, "tela folgada: quantidade de efeitos cheia", full)
	local pile = {}
	for i = 1, 1300 do
		pile[i] = Instance.new("Part")
		pile[i].Parent = folder
	end
	check(Graphics.Busy == 1 and Graphics.Current.Effects >= math.min(full, 0.6) and Graphics.Current.Effects <= full, "tela lotada: menos enfeite, nunca abaixo do mínimo", Graphics.Current.Effects)
	for _, one in ipairs(pile) do
		one:Destroy()
	end
	check(Graphics.Busy == 0 and Graphics.Current.Effects == full, "a tela esvaziou: volta tudo", Graphics.Current.Effects)
	local Faisca, Varia, kit = require(RS.Modules.VfxFaisca), require(RS.Modules.VfxVaria), require(RS.Modules.Vfx).kit
	local before = #folder:GetChildren()
	for _ = 1, 300 do
		kit.bolt(V(0, 3, 0), V(12, 3, 0), Color3.fromRGB(80, 160, 255), 0.5, 0.2, 2)
	end
	check(#folder:GetChildren() - before <= Faisca.Most, "raios: limite ao mesmo tempo", #folder:GetChildren() - before)
	SIM.frames(40, 1 / 30)
	check(#folder:GetChildren() == before, "raios: nada fica acumulado", #folder:GetChildren())
	local same, old = 0, nil
	for _ = 1, 60 do
		local now = Varia.turn("teste", 3)
		same += if now == old then 1 else 0
		old = now
	end
	check(same == 0, "a forma do acerto nunca repete duas vezes seguidas", same)
	local wrong = 0
	for _, list in pairs(Varia.Looks) do
		for _, name in ipairs(list) do
			wrong += if Varia.Forms[name] then 0 else 1
		end
	end
	check(wrong == 0, "toda forma sorteada existe", wrong)
end
-- PACOTE DE EFEITOS (VfxPacote): os cinco efeitos do arquivo enviado pelo dono do jogo
do
	local Pacote = require(RS.Modules.VfxPacote)
	local kit = require(RS.Modules.Vfx).kit
	local WANT = { Explosao = 5, Tornado = 7, Bola = 4, Raio = 5, Rachadura = 4 }
	for name, parts in pairs(WANT) do
		local before = #folder:GetChildren()
		local done = kit.pack(name, V(0, 3, 0), { Scale = 1, Color = Color3.fromRGB(60, 130, 255) })
		local n = 0
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("ParticleEmitter") and string.match(d.Texture, "^rbxassetid://%d+$") then
				n += 1
			end
		end
		check(done and n == parts, "pacote " .. name .. ": todas as partículas do arquivo", n)
		SIM.frames(260, 1 / 30)
		check(#folder:GetChildren() == before and Pacote.active() == 0, "pacote " .. name .. ": some sozinho", #folder:GetChildren())
	end
	local made = 0
	for _ = 1, 30 do
		made += if kit.pack("Raio", V(0, 3, 0), { Scale = 1 }) then 1 else 0
	end
	check(made == Pacote.Max, "pacote: limite de efeitos ao mesmo tempo", made)
	SIM.frames(260, 1 / 30)
	check(#folder:GetChildren() == 0 and Pacote.active() == 0, "pacote: nada fica acumulado")
	-- cada elemento usa o efeito certo
	for id, need in pairs({ PunhoIncandescente = "Fire1", DancaLaminas = "Windspin1", ChuvaRaios = "Lightning", InvestidaBesta = "Impact1", ImpactoAmaldicoado = "Impact1" }) do
		local owner = nil
		for _, w in ipairs(PowerConfig.Powers) do
			for _, a in ipairs(w.Abilities) do
				owner = if a.Id == id then w else owner
			end
		end
		workspace.CurrentCamera.CFrame = CFrame.lookAt(V(-20, 12, 0), V(0, 3, 0))
		local seen = false
		Remotes.PowerEffect:FireClient(p, p, owner.Id, id, V(0, 3, 0), V(1, 0, 0), if id == "ChuvaRaios" then "golpe" else nil)
		for _ = 1, 30 do
			SIM.frames(2, 1 / 30)
			seen = seen or folder:FindFirstChild(need, true) ~= nil
		end
		check(seen, id .. ": usa o efeito do pacote")
		SIM.frames(340, 1 / 30)
	end
end
-- O FOGO DO JOGO (Fogo): as chamas do arquivo do dono em todo golpe de fogo e em toda explosão
do
	local Fogo = require(RS.Modules.Fogo)
	local kit = require(RS.Modules.Vfx).kit
	local HOT, RED, BLUE = Color3.fromRGB(255, 214, 90), Color3.fromRGB(255, 104, 28), Color3.fromRGB(50, 120, 255)
	local Artes, Ceifa, Guerra, Explosao = require(RS.Modules.VfxArtes), require(RS.Modules.VfxCeifa), require(RS.Modules.VfxGuerra), require(RS.Modules.VfxExplosao)
	SIM.frames(400, 1 / 30)
	for name, play in pairs({
		["explosão"] = function() kit.puffs(V(0, 4, -8), 6, 4, HOT, RED, 12, 0.8) end,
		["explosão azul"] = function() kit.puffs(V(0, 4, -8), 6, 4, Color3.new(0.7, 0.85, 1), BLUE, 12, 0.8) end,
		["roda de chamas"] = function() kit.fireRing(V(0, 0, -8), 6, 6, 8, RED, HOT, 0.6) end,
		["fogaréu"] = function() kit.blaze(V(0, 0, -8), 6, 10, RED, HOT, 0.6) end,
		["mar de chamas"] = function() Guerra.skill(V(0, 3, -12), 16) end,
		["flecha de fogo"] = function() Ceifa.repel(V(0, 3, 0), V(0, 0, -30), 18, 0.2, 90) end,
		["muralha"] = function() Artes.wall(V(0, 3, 0), V(0, 0, -1), 20, 40, 40, 0.1) end,
		["sopro"] = function() Artes.breath(function() return CFrame.new(0, 4, 0) end, 30, 0.8) end,
		["explosão gigante"] = function() Explosao.play(V(0, 0, -20), 20, 1) end,
	} :: { [string]: () -> () }) do
		local flames, old, glare = {}, 0, 0
		task.spawn(play)
		for _ = 1, 45 do
			SIM.frames(1, 1 / 30)
			for _, d in ipairs(folder:GetDescendants()) do
				if d:IsA("ParticleEmitter") then
					if Fogo.is(d.Texture) then
						flames[d] = true
						glare = math.max(glare, d.LightEmission)
						if d.FlipbookLayout ~= Enum.ParticleFlipbookLayout.Grid4x4 then
							old += 1
						end
					elseif string.find(d.Texture, "explosion01_core") or (string.find(d.Texture, "fire_main") and Fogo.warm(d.Color.Keypoints[1].Value)) then
						old += 1
					end
				end
			end
		end
		local n = 0
		for _ in pairs(flames) do
			n += 1
		end
		check(n > 0, "fogo: " .. name .. " usa as chamas do arquivo", n)
		check(old == 0, "fogo: " .. name .. " sem o fogo antigo", old)
		check(glare <= Fogo.MaxGlow, "fogo: " .. name .. " sem virar clarão", glare)
		SIM.frames(500, 1 / 30)
	end
	check(#folder:GetChildren() == 0, "fogo: nada acumulado", #folder:GetChildren())
	local dyed, power = Fogo.dye(ColorSequence.new(BLUE))
	local c = dyed.Keypoints[1].Value
	check(c.B > c.R and c.B > c.G and power <= 11, "fogo: chama azul sai azul", power)
end
-- SEGUNDO PACOTE (VfxCombate): 13 efeitos do "100+ Combat VFX Pack"
do
	local Combate = require(RS.Modules.VfxCombate)
	local kit = require(RS.Modules.Vfx).kit
	local ORANGE = Color3.fromRGB(255, 120, 40)
	SIM.frames(400, 1 / 30)
	local kinds = 0
	for name, effect in pairs(Combate.Effects) do
		kinds += 1
		local before = #folder:GetChildren()
		local done = kit.combat(name, CFrame.new(0, 3, 0), { Size = 8, Color = ORANGE })
		SIM.frames(1, 1 / 30)
		local n, bright, dyed = 0, 0, 0
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("ParticleEmitter") and string.match(d.Texture, "^rbxassetid://%d+$") then
				n += 1
				bright = math.max(bright, d.Brightness)
				dyed += if d.Name == "cor" and d.Color.Keypoints[1].Value == ORANGE then 1 else 0
			end
		end
		check(done and n == #effect.Parts and n >= 5, "combate " .. name .. ": todas as partículas saem", n)
		check(bright <= 6 and dyed > 0, "combate " .. name .. ": leva a cor do golpe, sem brilho demais", bright .. "/" .. dyed)
		SIM.frames(200, 1 / 30)
		check(#folder:GetChildren() == before and Combate.active() == 0, "combate " .. name .. ": some sozinho", #folder:GetChildren())
	end
	check(kinds == 13, "combate: 13 efeitos", kinds)
	local function flood(): number
		local made = 0
		for _ = 1, 60 do
			made += if kit.combat("Impacto", CFrame.new(0, 3, 0), { Size = 8 }) then 1 else 0
		end
		return made
	end
	local many = flood()
	check(many > 3 and Combate.active() <= Combate.Max, "combate: teto de partículas", Combate.active())
	SIM.frames(200, 1 / 30)
	p:SetAttribute("FxLow", true)
	many = flood()
	check(many >= 3 and Combate.active() <= Combate.MaxLow, "combate: aparelho fraco usa bem menos", Combate.active())
	SIM.frames(200, 1 / 30)
	p:SetAttribute("FxLow", nil)
	check(Combate.active() == 0 and #folder:GetChildren() == 0, "combate: nada acumulado")
	-- os golpes de verdade usam o pacote
	local Socos, Move, Espada = require(RS.Modules.VfxSocos), require(RS.Modules.VfxMovimento), require(RS.Modules.Espada)
	local here = function() return V(0, 3, 0) end
	local none = function() end
	for name, play in pairs({
		soco = function() Socos.golpe(here, V(0, 3, -4), 1, ORANGE, true, none) end,
		["punho no chão"] = function() Socos.golpe(here, V(0, 3, -4), 6, ORANGE, true, none) end,
		queda = function() Socos.queda(here, V(0, 0, -4), 0.2, ORANGE, none) end,
		["finalização"] = function() Socos.finalizar(here, V(0, 3, -4), ORANGE, none) end,
		["espada forte"] = function() Espada.efeito(here, V(0, 3, -4), 3, ORANGE, true, none) end,
		["rajada da espada"] = function() Espada.efeito(here, V(0, 3, -4), 4, ORANGE, true, none) end,
		["defesa perfeita"] = function() Move.parry(V(0, 3, 0)) end,
		["guarda quebrada"] = function() Move.guardBreak(V(0, 3, 0)) end,
		["golpe do chefe"] = function() require(RS.Modules.Vfx).bossSlam(V(0, 0, 0), 20) end,
	}) do
		local top = 0
		play()
		for _ = 1, 40 do
			SIM.frames(1, 1 / 30)
			top = math.max(top, Combate.active())
		end
		check(top > 0, "combate: " .. name .. " usa o pacote", top)
		SIM.frames(260, 1 / 30)
	end
	check(Combate.active() == 0, "combate: tudo devolvido no fim", Combate.active())
end
print("  pico de peças de um golpe: " .. peak)
print(string.format("RESULTADO PODERES: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO " .. tostring(e))
end
