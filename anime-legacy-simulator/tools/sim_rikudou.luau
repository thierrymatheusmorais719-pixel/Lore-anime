-- Testes do Modo Rikudou (tecla P do Vendaval) e da Kurama dourada (tecla G): servidor REAL e cliente REAL no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig, PowerConfig = require(RS.Modules.GameConfig), require(RS.Modules.PowerConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM, Guarda = require(SSS.Core.DataManager), require(SSS.Combat.Guarda)
local p = SIM.addPlayer("Dono", 974)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
if not p.Character:FindFirstChild("Head") then
	local head = Instance.new("Part")
	head.Name, head.Size = "Head", V(1.2, 1.2, 1.2)
	head.CFrame = p.Character.HumanoidRootPart.CFrame * CFrame.new(0, 1.5, 0)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Scale, mesh.Parent = Enum.MeshType.Head, V(1.25, 1.25, 1.25), head
	head.Parent = p.Character
end
DM.givePower(p, "Vendaval") DM.equipPower(p, "Vendaval")
SIM.frames(1500)
local Olhar, Temas = require(RS.Modules.OlharTempestade), require(RS.Modules.LutasTemas)
local BOSS
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local EAST = V(1, 0, 0)
local sun, fox, rule = GameConfig.ModoRikudou, GameConfig.Kurama, GameConfig.Guardioes.Kurama
local sage, toad = GameConfig.ModoSabio, GameConfig.Gamabunta
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function stand(d)
	SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * d)
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position, BOSS.HumanoidRootPart.Position)
	SIM.frames(2)
end
local function care() BOSS.Humanoid.Health = BOSS.Humanoid.MaxHealth p.Character.Humanoid.Health = p.Character.Humanoid.MaxHealth end
local function hits() return #SIM.messages(p, "DamageIndicator") end
local function attr(name) return p:GetAttribute(name) end
local function left(name) return (attr(name) or 0) - workspace:GetServerTimeNow() end
local function cast(a, d)
	stand(d) care() SIM.run(6) stand(d) care()
	local m, n = #SIM.messages(p, "PowerEffect"), hits()
	fire("TechniqueRequest", a.Id, EAST)
	SIM.run(a.CastTime + 1.8)
	local seen = false
	for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > m and x[3] == a.Id then seen = true end end
	return seen, hits() - n
end
local function hurt()
	local hum = p.Character.Humanoid
	hum.Health = hum.MaxHealth
	Guarda.hurt(p.Character.HumanoidRootPart, 10)
	return hum.MaxHealth - hum.Health
end
local function giant(name) return workspace:FindFirstChild(name or "Kurama", true) end
local function shows(text) -- um botão com esse nome aparece na tela?
	for _, d in ipairs(p.PlayerGui:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text == text then -- o nome só aparece com o mouse em cima; conta se o botão dele está à vista
			local up, on = d.Parent, true
			while up and up ~= p.PlayerGui do
				if up:IsA("GuiObject") and not up.Visible then on = false end
				up = up.Parent
			end
			if on then return true end
		end
	end
	return false
end

print("ANTES")
stand(300)
SIM.frames(30)
check(shows(toad.Label) and not shows(fox.Label), "na barra, a tecla G mostra o Gamabunta")
fire("TechniqueRequest", fox.Id, EAST)
SIM.frames(20)
check(left("GuardiaoUntil") <= 0 and left(fox.Id .. "ReadyAt") < 2, "sem o modo a Kurama não vem, e a recarga não é gasta")
local list = PowerConfig.SunKits.Vendaval
check((cast(list[1], 20)) == false, "sem o modo, os golpes dele não saem")

-- a loja simulada: devolve um boneco com o item pedido, como o Roblox
local shop = {}
game:GetService("Players").CreateHumanoidModelFromDescriptionAsync = function(_, d, rig)
	SIM.task.wait(0.3)
	local m = Instance.new("Model")
	local function put(class, id, name)
		if not id or id == 0 or id == "" then return end
		shop[tonumber(id)] = rig
		local x = Instance.new(class)
		x.Name = name .. id
		if class == "Accessory" then
			local h = Instance.new("Part") h.Name = "Handle" h.Parent = x
			local w = Instance.new("Weld") w.Name = "AccessoryWeld" w.Parent = h
		end
		x.Parent = m
	end
	put("Shirt", d.Shirt, "S") put("Pants", d.Pants, "P") put("Accessory", d.BackAccessory, "A") put("Accessory", d.ShouldersAccessory, "A") put("Accessory", d.FaceAccessory, "A") put("Accessory", d.HairAccessory, "A")
	return m
end
SIM.classMethods.Humanoid.AddAccessory = function(self, x) x.Parent = self.Parent end
local function dressed(char)
	local n = 0
	for _, x in ipairs(char:GetChildren()) do if x:GetAttribute("RoupaSabio") then n += 1 end end
	return n
end
local function own(kind) -- um acessório do próprio jogador
	local x, h = Instance.new("Accessory"), Instance.new("Part")
	x.AccessoryType, h.Name = kind, "Handle"
	h.Parent = x
	x.Parent = p.Character
	return x
end
local ownHair, ownHat = own(Enum.AccessoryType.Hair), own(Enum.AccessoryType.Hat)
for _, name in ipairs({ "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do -- o boneco do teste é R15: ganha os membros do R6, onde a calça e a pele acesa se prendem
	if not p.Character:FindFirstChild(name) then
		local limb = Instance.new("Part")
		limb.Name, limb.Size = name, if name == "Torso" then V(2, 2, 1) else V(1, 2, 1)
		limb.CFrame, limb.Parent = p.Character.HumanoidRootPart.CFrame, p.Character
	end
end
local skin0 = p.Character.Head.Color
print("LIGAR")
stand(300)
local before = hurt()
fire("TechniqueRequest", sun.Id, EAST)
SIM.frames(60)
check(attr("Rikudou") ~= true and left("RikudouCarga") > 1 and p.Character.HumanoidRootPart.Anchored, "P: fica parado juntando a luz", left("RikudouCarga"))
SIM.frames(130)
check(attr("Rikudou") == true and not p.Character.HumanoidRootPart.Anchored, "o modo começa e solta o corpo")
check(math.abs(left("RikudouUntil") - sun.Duration) < 1.5, "dura 100 segundos", left("RikudouUntil"))
SIM.frames(30)
check(Olhar.stage(p.Character) == Olhar.Sun, "os olhos do desenho aparecem no rosto", Olhar.stage(p.Character))
check(workspace:FindFirstChild("PlumasRikudou", true) == nil and workspace:FindFirstChild("LuzRikudou", true) ~= nil and workspace:FindFirstChild("HaloRikudou", true) ~= nil, "a luz do corpo aparece, sem as caudas nas costas")
SIM.frames(90)
do
	local asked = 0
	for _, id in pairs(GameConfig.RoupaModos.Rikudou) do asked += if shop[id] then 1 else 0 end
	check(asked == 7 and dressed(p.Character) == 7, "camisa, calça, manto, as duas mangas, as listras do rosto e o cabelo no corpo", asked .. " / " .. dressed(p.Character))
	check(p.Character.Head.Color == GameConfig.PeleModos.Rikudou, "a pele fica amarela")
	local seen = true
	for _, x in ipairs(p.Character:GetChildren()) do
		if x:IsA("Accessory") and x:GetAttribute("RoupaSabio") then seen = seen and x.Handle.Transparency == 0 end
	end
	check(seen, "e a pintura dos olhos não esconde as listras")
	local home, orbs, back = workspace:FindFirstChild("OrbesRikudou", true), 0, true
	local root = p.Character.HumanoidRootPart
	for _, x in ipairs(home and home:GetChildren() or {}) do
		if x.Name == "Orbe" then
			orbs += 1
			back = back and root.CFrame:PointToObjectSpace(x.Position).Z > 0.8
		end
	end
	check(orbs == 9 and #home:GetChildren() == 9 and back, "nove esferas negras lisas, sem anel, todas atrás do corpo", orbs)
	check(ownHair.Handle.Transparency == 1 and ownHat.Handle.Transparency == 1, "o cabelo e o chapéu do jogador saem para o do modo entrar")
	SIM.frames(40)
	local suit, hold, neon = p.Character:FindFirstChild("CorpoRikudou"), {}, true
	for _, x in ipairs(suit and suit:GetChildren() or {}) do
		local w = x:FindFirstChildOfClass("Weld")
		hold[x.Name .. (w and w.Part0.Name or "?")] = true
		neon = neon and x.Material == Enum.Material.Neon and not x.Anchored and not x.CanCollide
	end
	check(hold["CalcaELeft Leg"] and hold["CalcaDRight Leg"] and hold.CinturaTorso, "a calça 3D está presa nas duas pernas e na cintura")
	check(neon and hold["MaoLeft Arm"] and hold["MaoRight Arm"] and hold["PeELeft Leg"] and hold["PeDRight Leg"] and hold.CabecaHead, "a pele acesa cobre o rosto, as mãos e os pés")
end
check(shows(fox.Label) and not shows(toad.Label), "a tecla G agora mostra a Kurama, sem botão repetido")

local rest = list[3].Cooldown
list[3].Cooldown = 5 -- só até o teste da distância: vários tiros sem gastar o tempo do modo
print("GOLPES") -- os outros dois (V e F) ficam em sim_naruto
for i = 1, 3 do
	local a = list[i]
	local seen, n = cast(a, if a.Slot == "Z" then 30 else 27)
	check(seen and n > 0, a.Slot .. " " .. a.Name .. ": sai e acerta", n)
end
check((cast(PowerConfig.slot("Vendaval", "Z", false), 6)) == false and (cast(PowerConfig.SageKits.Vendaval[1], 20)) == false, "os Z normal e do Modo Sábio dão lugar ao dele")
fire("TechniqueRequest", toad.Id, EAST)
SIM.frames(20)
check(giant("Gamabunta") == nil, "o Gamabunta não vem neste modo")

print("KURAMA")
stand(40) care()
local n = hits()
fire("TechniqueRequest", fox.Id, EAST)
SIM.frames(150)
local g = giant()
check(g ~= nil and #g:GetChildren() >= 70, "G: o modelo do arquivo aparece", g and #g:GetChildren())
check(hits() > n, "a chegada acerta quem está perto", hits() - n)
SIM.frames(150)
local function span()
	local lo, hi = 1e9, -1e9
	for _, part in ipairs(g:GetChildren()) do
		if part:IsA("BasePart") and part.Transparency < 0.9 then
			local c, z = part.CFrame, part.Size / 2
			local h = math.abs(c.RightVector.Y) * z.X + math.abs(c.UpVector.Y) * z.Y + math.abs(c.LookVector.Y) * z.Z
			lo, hi = math.min(lo, part.Position.Y - h), math.max(hi, part.Position.Y + h)
		end
	end
	return lo - (p.Character.HumanoidRootPart.Position.Y - 3), hi - lo
end
local low, tall = span()
local ear = -1e9
for _, part in ipairs(g:GetChildren()) do if string.sub(part.Name, 1, 6) == "Orelha" then ear = math.max(ear, part.Position.Y + part.Size.Y / 2) end end
ear -= p.Character.HumanoidRootPart.Position.Y - 3
check(ear > 95 and ear < 175 and tall > 250, "tem o tamanho do arquivo: orelhas a uns 35 metros e as caudas bem acima", ear .. " / " .. tall)
check(math.abs(low) < 6, "e as patas no chão", low)
local clear = 0
for _, part in ipairs(g:GetChildren()) do if part:IsA("BasePart") and part.Transparency > 0.02 and part.Transparency < 0.98 then clear += 1 end end
check(clear == 0, "ela é sólida, sem parte meio transparente", clear)
check(math.abs(hurt() - before * rule.Guard) < 0.05, "com ela entra menos dano")
stand(40) care()
local m = #SIM.messages(p, "PowerEffect")
n = hits()
for _ = 1, 5 do fire("AttackRequest", BOSS) end
SIM.frames(math.ceil(rule.Hit * 60) + 6)
local steps = {}
for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > m and x[3] == "DonoSoco" then table.insert(steps, x[6]) end end
check(#steps == 1 and hits() - n == 1, "o clique vira uma garra dela, uma de cada vez", #steps .. " / " .. hits() - n)
local mouth = Temas.Mouths[p.Character]
check(mouth ~= nil and mouth().Y - p.Character.HumanoidRootPart.Position.Y > 20, "a Bijudama tem de onde sair: a boca dela", mouth and tostring(mouth()))
do
	stand(60) care() SIM.run(1) stand(60) care()
	fire("TechniqueRequest", list[3].Id, EAST)
	local near = 1e9
	for _ = 1, 80 do
		SIM.frames(1)
		local at = mouth()
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("BasePart") and d.Size.X > 4 and d.Size.X < 24 and not d:IsDescendantOf(g) then near = math.min(near, (d.Position - at).Magnitude) end
		end
	end
	check(near < 3, "a esfera se junta na boca dela", near)
	n = hits()
	local m2, dist = #SIM.messages(p, "PowerEffect"), nil
	SIM.run(3.6)
	check(hits() - n == 1, "e acerta uma vez quem está no caminho, sem parar nele", hits() - n)
	for _, x in ipairs(SIM.messages(p, "PowerEffect")) do if x[3] == list[3].Id and x[6] == "tiro" then dist = x[7] end end
	local lip = ((mouth() - p.Character.HumanoidRootPart.Position) * V(1, 0, 1)).Magnitude
	check(dist and dist >= list[3].Boca.From and dist - lip > 170, "ela cai bem longe da boca", string.format("%s de quem usa, boca a %.0f", tostring(dist), lip))
	p:SetAttribute("Stamina", 100)
	stand(400) care()
	SIM.frames(10)
	list[3].Cooldown = rest
	n = hits()
	fire("TechniqueRequest", list[3].Id, EAST)
	SIM.run(4.5)
	check(hits() - n == 1, "e estoura em quem está lá longe", hits() - n)
end

print("CORPO")
do -- quatro patas, pé firme, caudas acima do chão, emenda das juntas e movimento macio. Medidas do arquivo: 1 = 1 metro
	local Raposa, J = require(RS.Modules.GuardiaoRaposa), require(RS.Modules.KuramaJuntas).At
	local f = Raposa.new(CFrame.new(), 1, 0.5, 20)
	local dt, at, clock = 1 / 60, CFrame.new(), os.clock()
	local jerk, last, finite, live, sink, lands = 0, nil, true, false, 1e9, 0
	local function step(speed, turn)
		if live then SIM.frames(1) clock = os.clock() else clock += dt end
		at = at * CFrame.Angles(0, turn or 0, 0) * CFrame.new(0, 0, -speed * dt)
		local root = f.step(at, dt, clock)
		lands += #f.landed
		local head = (root * f.bones.Cabeca * J.Cabeca)
		if last then jerk = math.max(jerk, (head - last).Magnitude) end
		last = head
		for name, cf in pairs(f.bones) do finite = finite and cf.X == cf.X and cf.Position.Magnitude < 140 end
		for i = 1, 9 do
			local n = "Cauda" .. string.char(64 + i)
			sink = math.min(sink, (f.bones[n .. "e"] * J[n .. "z"]).Y)
		end
		return root
	end
	for _ = 1, 260 do step(0) end
	jerk, finite, sink = 0, true, 1e9
	for _ = 1, 300 do step(0) end
	local function paw(root, n) return root * f.bones[n] * J[n] end
	local home = step(0)
	local off = 0
	for _, n in ipairs({ "MaoD", "MaoE", "PeD", "PeE" }) do off = math.max(off, (f.bones[n] * J[n] - J[n]).Magnitude) end
	check(off < 1, "parada, as quatro patas estão onde o arquivo põe", off)
	local tail0, move = f.bones.CaudaEe * J.CaudaEz, 0
	for _ = 1, 120 do step(0) move = math.max(move, (f.bones.CaudaEe * J.CaudaEz - tail0).Magnitude) end
	check(move > 1.5, "parada, as caudas ondulam", move)
	lands = 0
	for _ = 1, 360 do step(6.7) end
	check(lands >= 8, "andando, ela pisa com as quatro patas, uma de cada vez", lands .. " passos em 6 s")
	local slide, high, still, near, flat, reach, lo, hi = 0, 0, {}, 0, 1, 0, 99, -99
	for _ = 1, 360 do
		local root = step(6.7)
		flat = math.min(flat, (root * f.bones.Torax).UpVector.Y)
		for _, n in ipairs({ "MaoD", "MaoE", "PeD", "PeE" }) do
			local w = paw(root, n)
			local up = w.Y - J[n].Y
			if up < 0.05 then
				near += 1
				if still[n] then slide = math.max(slide, ((w - still[n]) * V(1, 0, 1)).Magnitude) end
				still[n] = w
			else still[n] = nil end
			high = math.max(high, up)
		end
		for _, s in ipairs({ { "BracoD", "AntebracoD" }, { "BracoE", "AntebracoE" }, { "CoxaD", "PernaD" }, { "TarsoE", "PeE" } }) do -- a junta é o mesmo ponto nos dois ossos
			reach = math.max(reach, (f.bones[s[1]] * J[s[2]] - f.bones[s[2]] * J[s[2]]).Magnitude)
		end
		local y = f.bones.Quadril.LookVector.X
		lo, hi = math.min(lo, y), math.max(hi, y)
	end
	check(flat > 0.9, "andando, o corpo fica deitado, nas quatro patas", flat)
	check(near > 450 and high > 3, "as patas ficam no chão e se levantam a cada passo", near .. " / " .. high)
	check(slide < 0.12, "e a pata no chão não escorrega", slide)
	check(reach < 0.05, "as juntas das pernas não se soltam", reach)
	check(hi - lo > 0.08, "o quadril balança a cada passo", hi - lo)
	for _ = 1, 200 do step(6.7, math.rad(0.8)) end
	for _ = 1, 240 do step(17) end
	for _ = 1, 300 do step(0) end
	SIM.run(15)
	live = true
	local calm = jerk
	for _ = 1, 90 do step(0) end -- o relógio do jogo pulou: esta emenda não conta
	jerk = calm
	local blow, was = 0, last
	for _, name in ipairs({ "D", "E", "D", "E", "Dois", "Caudas", "Bijudama", "Carrega", "Solta" }) do
		f.gesture(name, 0.5)
		for q = 1, 110 do
			local before = jerk
			step(0)
			if name == "Solta" or q > 12 and q < 40 then jerk, blow = before, math.max(blow, (last - was).Magnitude) end -- o bote em si é rápido de propósito
			was = last
		end
	end
	check(finite, "nenhuma peça escapa do lugar")
	check(jerk < 2.4 and blow < 8, "nada de pulo seco: a cabeça se move macia, e no bote vai rápida", string.format("%.2f / %.2f", jerk, blow))
	check(sink > -0.6, "as caudas não entram no chão", sink)
end

print("TROCA E FIM")
SIM.run(math.max(0, left(sage.Id .. "ReadyAt")) + 0.5)
stand(300)
check(attr("Rikudou") == true, "o modo ainda está ligado", left("RikudouUntil"))
fire("TechniqueRequest", sage.Id, EAST)
SIM.frames(230)
check(attr("Sabio") == true and attr("Rikudou") ~= true and left("RikudouUntil") <= 0, "ligar o Modo Sábio desliga este")
SIM.frames(60)
check(giant() == nil and Temas.Mouths[p.Character] == nil, "e a Kurama vai embora com ele")
check(workspace:FindFirstChild("OrbesRikudou", true) == nil and p.Character.Head.Color == skin0, "as esferas somem e a pele volta à cor de antes")
check(p.Character:FindFirstChild("CorpoRikudou") == nil and workspace:FindFirstChild("LuzRikudou", true) == nil and workspace:FindFirstChild("HaloRikudou", true) == nil and ownHair.Handle.Transparency == 0 and ownHat.Handle.Transparency == 0, "a luz, a calça e a pele acesa somem sem sobra, e o cabelo do jogador volta")
check(Olhar.stage(p.Character) == Olhar.Sage, "o rosto passa para o do Modo Sábio", Olhar.stage(p.Character))
check(shows(toad.Label) and not shows(fox.Label), "a tecla G volta a mostrar o Gamabunta")
SIM.run(math.max(0, left(sun.Id .. "ReadyAt")) + 0.5)
stand(300)
fire("TechniqueRequest", sun.Id, EAST)
SIM.frames(260)
print("EXPLOSÃO")
do
	local Boom, Cine, K = require(RS.Modules.VfxBijudama), require(RS.Modules.CameraCine), require(RS.Modules.LutaKit)
	SIM.run(8)
	local ground = p.Character.HumanoidRootPart.Position + V(0, -3, -120)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(ground + V(0, 40, 260), ground)
	local scene = { element = "Sombra", ability = list[3], c = Color3.new(1, 0, 1), hot = Color3.new(1, 1, 1), model = p.Character, pos = ground, dir = V(0, 0, -1), more = "tiro", time = 60 }
	task.spawn(Boom.boom, scene, ground, ground, list[3].Size)
	local radius, until_, shaken, far, first = 0, 0, 0, 0, nil
	local fireFrom, fireTo, fireWide, flames = nil, 0, 0, 0 -- o fogo do arquivo (FogoBijudama)
	local domeAt, domeWide, domeTop, broke, mushroom = nil, 0, 0, nil, false
	for i = 1, 330 do
		SIM.frames(1)
		workspace.CurrentCamera.CFrame = CFrame.lookAt(ground + V(0, 40, 260), ground)
		local t = i / 60
		local power = Cine.rumble().Magnitude
		if power > 0.001 then shaken = t end
		local fireball = workspace:FindFirstChild("FogoBijudama", true)
		if fireball then
			local lit = 0
			for _, d in ipairs(fireball:GetDescendants()) do
				if d:IsA("ParticleEmitter") and d.Enabled then lit += 1 end
				if d:IsA("BasePart") and d.Transparency < 0.9 and d.Size.X > 4 then
					fireFrom, fireWide = fireFrom or t, math.max(fireWide, d.Size.X)
				end
				if d:IsA("Beam") and d.Enabled then fireTo = t end -- a bola se desfaz antes; as colunas de fogo ficam até o fim
			end
			flames = math.max(flames, lit)
		end
		local core = workspace:FindFirstChild("DomoMiolo", true)
		if core and core.Transparency < 0.5 then
			domeWide, domeTop = math.max(domeWide, core.Size.X), math.max(domeTop, core.Position.Y + core.Size.Y / 2 - ground.Y)
			if core.Size.X > list[3].Size * 1.8 then domeAt = domeAt or t end
			broke = t
		end
		if not mushroom and i % 10 == 0 then
			for _, d in ipairs(workspace:GetDescendants()) do -- o cogumelo de antes: nuvem no alto, acima da cúpula
				if d:IsA("BasePart") and d.Name:match("^NuvemNuvem") and d.Transparency < 0.95 and d.Position.Y - ground.Y > list[3].Size then mushroom = true break end
			end
		end
		if core then until_ = t end
		if i % 20 == 0 then
			for _, d in ipairs(workspace:GetDescendants()) do
				if d.Name == "OndaDePoeira" then far = math.max(far, ((d.Position - ground) * V(1, 0, 1)).Magnitude) end
			end
		end
	end
	check(until_ > 3.5 and until_ < 4.7, "a explosão dura 4 segundos", until_)
	check(shaken > 3.7 and shaken < 4.2, "e o chão treme do começo ao fim", shaken)
	check(domeAt ~= nil and domeAt < 0.6, "a cúpula de luz abre de uma vez", domeAt)
	check(domeWide > list[3].Size * 2.2 and domeTop > list[3].Size, "e engole a área inteira do golpe", domeWide .. ", " .. domeTop)
	check(broke ~= nil and broke > 1.9 and broke < 2.4, "ela segura aberta e rompe no meio da explosão", broke)
	check(not mushroom, "não tem mais cogumelo")
	check(fireFrom ~= nil and fireFrom > 1.4 and fireFrom < 2.3 and fireTo > 3 and fireTo < 4.2, "o fogo aparece quando a cúpula rompe e queima até o fim", tostring(fireFrom) .. " a " .. fireTo)
	check(fireWide > list[3].Size * 1.8 and flames == 9, "a bola de fogo é do tamanho da explosão, com as 9 chamas do arquivo", fireWide .. ", " .. flames)
	check(workspace:FindFirstChild("FogoBijudama", true) == nil, "o fogo some por completo")
	check(far > list[3].Size * 4, "a onda de poeira corre muito além da explosão", far)
	check(Cine.rumble().Magnitude == 0, "depois a câmera fica quieta")
	SIM.run(8)
	local left_ = 0
	for _, d in ipairs(workspace:GetDescendants()) do if d.Name == "OndaDePoeira" or d.Name:match("^NuvemNuvem") or d.Name:match("^NuvemMiolo") or d.Name:match("^Domo") or d.Name:match("^EstouroLuz") then left_ += 1 end end
	check(left_ == 0, "e a poeira não deixa sobra", left_)
end

print("SEGURAR A BIJUDAMA")
do
	local C, a = require(game:GetService("ReplicatedStorage").Modules.CargaConfig), list[3]
	local function shoot(hold) -- segura `hold` segundos e solta; devolve o tamanho, o preparo e a carga que o servidor mandou
		SIM.frames(16 * 60)
		p:SetAttribute("Stamina", 100)
		stand(40) care()
		local from = #SIM.messages(p, "PowerEffect")
		if hold > 0 then
			fire("ChargeRequest", a.Id)
			SIM.frames(math.round(hold * 60))
		end
		local held = p:GetAttribute("ChargeId")
		fire("TechniqueRequest", a.Id, EAST)
		SIM.frames(6)
		for k, x in ipairs(SIM.messages(p, "PowerEffect")) do
			if k > from and x[3] == a.Id then return x[6], x[7], x[8], held end
		end
		return 0, 0, 0, held
	end
	check(C.allows("Vendaval", a.Id, false, "Rikudou") and not C.allows("Vendaval", a.Id, false) and not C.allows("Vendaval", list[1].Id, false, "Rikudou"), "só a Bijudama cresce segurando, e só no Modo Rikudou")
	local size, wait0, k0 = shoot(0)
	local half, _, k1 = shoot(2.5)
	local big, wait2, k2, held = shoot(5.3)
	check(math.abs(size - a.Size) < 0.1 and k0 == 0, "um toque solta a esfera normal", size)
	check(half > size * 2.2 and half < size * 2.8, "segurando, ela vai crescendo", half .. " / " .. k1)
	check(held == a.Id and k2 == 1 and math.abs(big - size * 4) < 0.1, "cheia, o estouro pega quatro vezes mais longe", big)
	SIM.frames(7 * 60) -- a esfera do último tiro já sumiu
	local drawn, waste = {}, {}
	task.spawn(function()
		local step = require(game:GetService("ReplicatedStorage").Modules.VfxBijudama).hold(p.Character.HumanoidRootPart, 6, function(x) table.insert(waste, x) end)
		task.wait(0.5)
		for i, k in ipairs({ 0, 0.5, 1 }) do
			step(3, k)
			for _, d in ipairs(workspace:GetDescendants()) do if d.Name == "SphereHeart" then drawn[i] = d.Size.X end end
		end
		for _, x in ipairs(waste) do if type(x) == "function" then x() else x:Destroy() end end
	end)
	SIM.frames(60)
	check(drawn[3] and drawn[3] / drawn[1] > 9 and drawn[3] / drawn[1] < 11 and drawn[2] > drawn[1] * 4, "a esfera desenhada cresce dez vezes", drawn[3] and string.format("%.1f -> %.1f -> %.1f", drawn[1], drawn[2], drawn[3]))
	check(workspace:FindFirstChild("SphereHeart", true) == nil, "e some inteira ao soltar")
	check(wait2 < wait0 * 0.5, "e quem segurou não espera o preparo de novo", wait2)
	SIM.frames(120)
end

SIM.run(math.max(0, left(sun.Id .. "ReadyAt")) + 0.5)
stand(300)
fire("TechniqueRequest", sun.Id, EAST)
SIM.frames(40)
p.Character.Humanoid.Health = 0
SIM.run(6)
check(attr("Rikudou") ~= true and left("RikudouCarga") <= 0, "cair no meio cancela")
print(string.format("RESULTADO RIKUDOU: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
