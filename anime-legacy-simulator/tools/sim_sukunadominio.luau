-- Testes da EXPANSÃO DE DOMÍNIO do SUKUNA refeito com os arquivos do dono do jogo: servidor REAL e cliente REAL no simulador (clique até o chute, cada habilidade, os quadros do domínio e a limpeza).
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
local p = SIM.addPlayer("Dono", 975)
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
DM.givePower(p, "Ruptura") DM.equipPower(p, "Ruptura")
SIM.frames(1500)
local BOSS
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local EAST = V(1, 0, 0)
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function stand(d)
	SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * d)
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position, BOSS.HumanoidRootPart.Position)
	SIM.frames(2)
end
local function care() BOSS.Humanoid.Health = BOSS.Humanoid.MaxHealth p.Character.Humanoid.Health = p.Character.Humanoid.MaxHealth end
local function hits() return #SIM.messages(p, "DamageIndicator") end
local kit = PowerConfig.kit("Ruptura")
local char = p.Character
local root = char.HumanoidRootPart
for _, name in ipairs({ "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do -- o boneco do teste é R15: ganha os membros do R6
	if not char:FindFirstChild(name) then
		local limb = Instance.new("Part")
		limb.Name, limb.Size = name, if name == "Torso" then V(2, 2, 1) else V(1, 2, 1)
		limb.CFrame, limb.Parent = root.CFrame, char
	end
end
local function eye(from) workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + from, root.Position) end
local function frames(n, from) for _ = 1, n do eye(from or V(-9, 5, -12)) SIM.frames(1) end end
local Sukuna, Quadros, Lutas, Library = require(RS.Modules.VfxSukuna), require(RS.Modules.QuadrosDominio), require(RS.Modules.Lutas), require(RS.Modules.AnimationSystem.ProceduralPoseLibrary)
local folder = require(RS.Modules.Vfx).kit.folder()
local Hero = require(RS.Modules.HeroMoves)
local played = {}
local clip = Hero.clip
Hero.clip = function(model, names, ...) table.insert(played, if type(names) == "table" then names[1] else names) return clip(model, names, ...) end

print("ARQUIVOS")
local missing, on = {}, 0
for _, n in ipairs({ "SukunaChute", "SukunaCleave", "SukunaFuga", "SukunaPilar" }) do
	local m = RS.Modelos:FindFirstChild(n)
	if not m then table.insert(missing, n) else
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("ParticleEmitter") and (d.Texture or "") == "" then table.insert(missing, n .. " sem imagem") end
			if d:IsA("ParticleEmitter") and d.Enabled and n ~= "SukunaFuga" and n ~= "SukunaPilar" then on += 1 end
		end
	end
end
check(#missing == 0 and on == 0, "os quatro modelos chegaram com imagem; os de golpe, desligados", table.concat(missing, ", ") .. on)
local gone = {}
for _, n in ipairs(Sukuna.Clips) do if not Library.Clips[n] then table.insert(gone, n) end end
for id, n in pairs(Sukuna.Poses) do if not Library.Clips[n] then table.insert(gone, id) end end
check(#gone == 0, "toda animação existe", table.concat(gone, ", "))
check(#Quadros.Images == 18, "são os 18 quadros do arquivo")
check(not GameConfig.getPower("Ruptura").Weapon and Lutas.arts == nil and Lutas.Arts.Ruptura.Luta.Livre == true, "luta de mãos vazias")
check(math.abs(Library.Clips.SukunaChute.Time - 1.1) < 0.01, "o chute cabe no tempo do sexto golpe")

local rows = (require(SSS.Combat.ArtesGuerra) :: any).Targets
local function near(d)
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and not string.find(m:GetAttribute("EnemyId") or "Boss", "Boss") and h.MaxHealth > 50 then
			SIM.teleport(p, r.Position - EAST * d)
			root.CFrame = CFrame.lookAt(root.Position, V(r.Position.X, root.Position.Y, r.Position.Z))
			SIM.frames(2)
			local list = rows.around(p, r.Position, 3)
			if #list > 0 and list[1].model == m then
				for _, other in ipairs(rows.around(p, r.Position, 110)) do if other.model ~= m then other.root.CFrame += V(0, 0, 260) end end
				list[1].health = 1e9
				return m, r
			end
		end
	end
	return nil
end
local function pieces() -- peças dos arquivos à vista
	local seen = {}
	for _, d in ipairs(folder:GetChildren()) do if d.Name:match("^Sukuna") or d.Name == "GolpeFogoGrande" then seen[d.Name] = (seen[d.Name] or 0) + 1 end end
	return seen
end

print("HABILIDADES")
local awake = false
PULSES = 0
local function use(a, d, time, each)
	SIM.run(1) care()
	p:SetAttribute("Stamina", 100)
	a.Cooldown = 1
	local m, r = near(d)
	played = {}
	p:SetAttribute("Awakened", awake)
	local n, first, list, seen = #SIM.messages(p, "DamageIndicator"), nil, 0, {}
	fire("TechniqueRequest", a.Id, EAST)
	for i = 1, math.round(time * 60) do
		p:SetAttribute("Awakened", awake)
		if i > 300 then -- depois da abertura, um quadro a cada três: o domínio é longo
			if i % 3 ~= 0 then continue end
			eye(V(-20, 9, -14)) SIM.frames(1, 3 / 60)
		else frames(1, V(-20, 9, -14)) end
		if i % 3 == 0 then for k in pairs(pieces()) do seen[k] = true end end
		if each then each(i, r) end
		local now = #SIM.messages(p, "DamageIndicator") - n
		if now > list then PULSES += 1 end
		list = now
		if list > 0 and not first then first = i / 60 end
	end
	return list, first or -1, seen, m
end
local A, B = kit.Abilities, kit.Awake
local function test(a, d, want, at, clipName, piece)
	local n, first, seen = use(a, d, 3)
	check(n >= want, a.Name .. ": acerta " .. want .. " vez(es)", n)
	check(first >= at - 0.05 and first <= at + 0.45, a.Name .. ": o dano sai junto com a animação", first)
	if clipName then check(table.find(played, clipName) ~= nil, a.Name .. ": toca " .. clipName, table.concat(played, ", ")) end
	check(seen[piece], a.Name .. ": mostra a peça " .. piece)
	if a.Shape == "Orb" then -- a explosão é o pilar de fogo do arquivo, e ele apaga
		check(seen.SukunaColuna and seen.SukunaRaios and not seen.GolpeFogoGrande, a.Name .. ": explode no pilar de fogo")
		SIM.run(4)
		local burning = 0
		for _, d in ipairs(folder:GetDescendants()) do
			if (d:IsA("Beam") or d:IsA("ParticleEmitter")) and d.Enabled and d:FindFirstAncestorWhichIsA("BasePart").Name:match("^Sukuna") then burning += 1 end
		end
		check(burning == 0, a.Name .. ": o pilar apaga no fim", burning)
	end
end
awake = true
do
	print("DOMÍNIO")
	local shown, order, dome, moved, held = {}, true, false, 0, nil
	local last = 0
	local pool, bands, song, ids, cutsSeen, cutAt = false, 0, 0, {}, 0, -1
	local n = use(B[4], 10, B[4].CastTime + 48.5, function(i, r)
		if i % 6 == 0 then
			if folder:FindFirstChild("AguaDominio") then pool = true end
			local count = 0
			for _, d in ipairs(folder:GetChildren()) do
				if d.Name:match("^ReflexoReflexo") then count += 1 end
				if d.Name:match("Tufo") or d.Name:match("Espiga") or d.Name:match("Crescente") or d.Name:match("SantuarioFio") then PLANTS = true end
			end
			bands = math.max(bands, count)
			local s = game:GetService("SoundService"):FindFirstChild("MusicaDominio", true)
			if s and s.Volume > 0.3 and s.IsPlaying ~= false then song += 6 / 60 ids[s.SoundId] = true end
			if pieces().SukunaPreparo then cutsSeen += 1 cutAt = i / 60 end
		end
		local gui = p.PlayerGui:FindFirstChild("QuadrosDominio")
		if gui and gui.Enabled then
			local count = 0
			for k, id in ipairs(Quadros.Images) do
				local l = gui.Fundo:FindFirstChild("Quadro" .. k)
				if l and l.Visible then count += 1 shown[k] = true if k < last then order = false end last = math.max(last, k) end
			end
			if count > 1 then order = false end
		end
		if i % 30 == 0 and not dome and workspace:FindFirstChild("CascaDominio", true) then dome = true end
		local t = i / 60
		if t > B[4].CastTime + 0.9 and t < B[4].CastTime + 4.5 then held = held or r.Position moved = math.max(moved, (r.Position - held).Magnitude) end
	end)
	local total = 0 for _ in pairs(shown) do total += 1 end
	check(total == 18 and order, "os 18 quadros passam em ordem, um por vez", total)
	check(dome, "a cúpula do santuário abre")
	check(PULSES >= 45 and PULSES <= 47, "corta uma vez por segundo, do começo ao fim", PULSES)
	check(B[4].Duration == 47 and B[4].Hits * B[4].Interval < 47 and B[4].Cooldown ~= nil, "o domínio dura 47 segundos")
	check(not PLANTS, "sem folhas e sem lua no domínio")
	check(pool and bands == 34, "o piso é de água e o templo aparece refletido nela", bands)
	check(song > 45.5 and song < 48.5 and ids[require(RS.Modules.AudioConfig).Dominio.Reserva], "a música toca o domínio inteiro", song)
	SIM.run(2)
	check(not game:GetService("SoundService"):FindFirstChild("MusicaDominio", true) and require(RS.Modules.Audio).Buses.Musica.Volume > 0, "a música para no fim e a do lugar volta")
	check(cutsSeen > 200 and cutAt > 44, "os cortes do arquivo não param até o fim", cutsSeen .. " / " .. cutAt)
	check(not folder:FindFirstChild("AguaDominio") and not folder:FindFirstChild("ReflexoReflexo1"), "a água e o reflexo somem no fim")
	check(moved < 2, "quem está dentro fica preso", moved)
	check(not p.PlayerGui.QuadrosDominio.Enabled and not workspace:FindFirstChild("CascaDominio", true), "a tela e a cúpula somem no fim")
	p:SetAttribute("Flash", "Zero")
	local many = 0
	B[4].Duration, B[4].Hits = 5, 4 -- o segundo é curto, só para olhar a tela
	use(B[4], 10, B[4].CastTime + 7, function()
		for k = 1, 18 do if p.PlayerGui.QuadrosDominio.Fundo["Quadro" .. k].Visible then many += 1 end end
	end)
	check(many == 0, "com os clarões desligados nenhum quadro pisca", many)
	p:SetAttribute("Flash", nil)
end

print("LIMPEZA")
SIM.run(3)
check(Sukuna.count() <= 40, "as peças são reaproveitadas", Sukuna.count())
SIM.run(26)
check(Sukuna.count() == 0, "sem uso, tudo vai embora", Sukuna.count())
print(string.format("RESULTADO SUKUNA DOMÍNIO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
