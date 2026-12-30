-- Testes de TELA do poder Madaro Utchira: efeitos, barra de ícones, passos e golpes do Colosso no cliente REAL.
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
local RS = game:GetService("ReplicatedStorage")
local GameConfig = require(RS.Modules.GameConfig)
check(#GameConfig.validate() == 0, "configuração válida (chances somam 100)", GameConfig.validate()[1])
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then -- o mar tem os seus testes: sim_sea.luau e sim_waves.luau
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
local Remotes = RS.Remotes
local function fire(name, p, ...)
	Remotes[name].OnServerEvent:Fire(p, ...)
end
local function fx(p, kind)
	local n, last = 0, nil
	for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
		if m[3] == kind then
			n += 1
			last = m
		end
	end
	return n, last
end
local function enemies(id)
	local out = {}
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == id and m:GetAttribute("Alive") then
			table.insert(out, m)
		end
	end
	return out
end
local function flat(a, b)
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end
local function pos(m)
	return m.HumanoidRootPart.Position
end

local p = SIM.addPlayer("Tester", 502)
SIM.run(2)
for _, island in ipairs(require(game:GetService("ReplicatedStorage").Modules.GameConfig).Islands) do -- a luta do teste é no Templo
	require(game:GetService("ServerScriptService").Core.DataManager).unlockIsland(p, island.Id)
end
local d = DM.get(p)
DM.givePower(p, "GuerraIndigo")
DM.equipPower(p, "GuerraIndigo")
SIM.run(0.2)

-- cliente (com um corpo R15 inteiro, para ver a pose)
local pg = SIM.setupClient(p)
p.Character:Destroy()
local avatar = SIM.makeR15(1)
avatar.Name = p.Name
avatar.Parent = workspace
avatar:PivotTo(CFrame.new(0, 4, 60))
p.Character = avatar
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(400)
local b1, b2 = pg.MainHUD:FindFirstChild("SlotX", true), pg.MainHUD:FindFirstChild("SlotC", true)
check(b1.Visible and b2.Visible and string.find(b2.Nome.Text, "Sussanô") ~= nil, "botões aparecem: " .. b1.Nome.Text .. " | " .. b2.Nome.Text)
local root = p.Character.HumanoidRootPart
local folder = workspace.LocalFx
for _, kind in ipairs({ "Skill", "Estrela", "Merge" }) do
	Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", kind, root.Position, Vector3.new(kind == "Estrela" and 40 or 1, 0, 0))
	SIM.frames(kind == "Merge" and 100 or 60)
	check(#folder:GetChildren() > 5, kind .. ": efeito na tela")
	if kind == "Merge" then
		check(folder:FindFirstChild("Colosso") ~= nil, "Lâmina do Sussanô: o colosso aparece para o golpe")
	end
	SIM.frames(if kind == "Estrela" then 960 else 600)
	check(#folder:GetChildren() == 0, kind .. ": efeitos somem", (function() local o = {} for _, c in ipairs(folder:GetChildren()) do local k = c:GetChildren()[1] table.insert(o, c.Name .. ":" .. (k and k.ClassName .. "/" .. #c:GetDescendants() or "") .. tostring(c.Position)) end return table.concat(o, " ") end)())
end
local zoom = p.CameraMaxZoomDistance
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "Colosso", root.Position, Vector3.new(1, 0, 0))
SIM.frames(75 + 110)
local body = folder:FindFirstChild("Colosso")
local meshes = 0
for _, x in ipairs(body and body:GetChildren() or {}) do
	if x:IsA("BasePart") then
		meshes += 1
	end
end
check(meshes == 32, "Colosso: corpo inteiro na tela", meshes)
local function seen(name)
	local x = body:FindFirstChild(name)
	return x ~= nil and x.Transparency < 0.5
end
local function hands(armed)
	for _, s in ipairs({ "R", "L" }) do
		if seen(s .. "Sword") ~= armed or seen(s .. "Punho") ~= armed or seen(s .. "Mao") == armed or seen(s .. "Cabo") == armed or not seen(s .. "Bainha") then return false end
	end
	return true
end
check(hands(false), "parado: mãos abertas e as quatro espadas na cintura")
do -- na hora do golpe ele saca as duas; sem brigar, guarda de novo
	local Colosso = require(game:GetService("ReplicatedStorage").Modules.Colosso)
	local who = p
	Colosso.strike(who, 1, root.CFrame.LookVector, nil, 0.55)
	SIM.frames(12)
	check(hands(true), "no golpe: as duas espadas já estão na mão antes de bater")
	SIM.frames(60 * 5)
	check(hands(false), "sem brigar por uns segundos: guarda as espadas")
end
local core = require(RS.Modules.Colosso).core(p)
check(core and math.abs((core.Y - root.Position.Y) * 0.28 - 56) < 4, "Colosso: a testa fica lá no alto", core and core.Y - root.Position.Y)
local lift = p.Character.LowerTorso.Root.Transform.Position.Y
check(lift > 150, "o avatar fica na testa, sem sair do chão para o servidor", lift)
local blade = body.RSword.Position
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "TitanSlash", root.Position, Vector3.new(1, 0, 0), 1)
SIM.frames(21)
check((body.RSword.Position - blade).Magnitude > 8, "Colosso: a espada desce no corte", (body.RSword.Position - blade).Magnitude)
print("  objetos com o Colosso em campo: " .. #folder:GetDescendants())
SIM.frames(300)
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "TitanEnd", root.Position)
SIM.frames(600)
check(#folder:GetChildren() == 0, "Colosso: tudo some no fim", #folder:GetChildren())
check(p.CameraMaxZoomDistance == zoom and p.Character.LowerTorso.Root.Transform.Position.Y < 1, "a câmera e o avatar voltam ao normal", p.CameraMaxZoomDistance .. " / " .. zoom .. " / " .. p.Character.LowerTorso.Root.Transform.Position.Y)
-- só a peça de sobra dos efeitos é apagada: outro colosso pode ser chamado em seguida
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "Colosso", root.Position, Vector3.new(1, 0, 0))
SIM.frames(30)
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "TitanEnd", root.Position)
SIM.frames(500)
check(folder:FindFirstChild("Colosso") == nil, "interrompido no sinal de mão, ele não aparece")

do
-- ARTES no cliente: cada uma desenha e limpa tudo depois
local function show(kind, extra, more, time)
	Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", kind, root.Position, extra, more, time)
end
for _, k in ipairs({ { "Muralha", 60, 700 }, { "Mare", 80, 800 }, { "Queda", 200, 900 }, { "Espelho", 30, 500 }, { "Sombras", 100, 1000 }, { "Olhar", 100, 700 }, { "Dreno", 80, 600 }, { "QuedaEclipse", 100, 700 } }) do
	show(k[1], Vector3.new(40, 0, 0), nil, 3)
	SIM.frames(k[2])
	check(#folder:GetDescendants() > 5, k[1] .. ": efeito na tela", #folder:GetDescendants())
	if k[1] == "Espelho" then
		show("EspelhoOnda", Vector3.new(1, 0, 0), true)
	elseif k[1] == "Sombras" then
		show("SombraGolpe", Vector3.new(10, 0, 0), 2)
	end
	SIM.frames(k[3])
	check(#folder:GetChildren() == 0, k[1] .. ": efeitos somem", (function() local o = {} for _, c in ipairs(folder:GetChildren()) do local k = c:GetChildren()[1] table.insert(o, c.Name .. ":" .. (k and k.ClassName .. "/" .. #c:GetDescendants() or "") .. tostring(c.Position)) end return table.concat(o, " ") end)())
end

-- OLHOS: a mesma cena do Olhar da Tempestade, terminando com um desenho em cada olho
do
	local Olhar = require(game:GetService("ReplicatedStorage").Modules.OlharTempestade)
	task.spawn(Olhar.preload, true)
	for _ = 1, 6000 do
		if Olhar.ready() then break end
		SIM.frames(1)
	end
	check(Olhar.ready(), "olhos: os desenhos ficam prontos")
	p:SetAttribute("EquippedPower", "GuerraIndigo")
	p:SetAttribute("Olho", true)
	show("OlhoEterno", Vector3.new(1, 0, 0))
	SIM.frames(math.round((Olhar.Evolve + 0.4) * 60))
	local scene = pg:FindFirstChild("OlharTempestade")
	local kinds = scene and { scene.OlhoE.Iris.Iris3:GetAttribute("Fase"), scene.OlhoD.Iris.Iris3:GetAttribute("Fase") } or {}
	check(kinds[1] == 5 and kinds[2] == 6, "olhos: na tela, a roda de um lado e os anéis do outro", tostring(kinds[1]) .. "/" .. tostring(kinds[2]))
	local head = p.Character.Head
	local left, right = head:FindFirstChild("OlharIrisE", true), head:FindFirstChild("OlharIrisD", true)
	check(Olhar.stage(p.Character) == Olhar.War and left and right and left.Visible and right.Visible and left.ImageContent == Olhar.image("Olho5E") and right.ImageContent == Olhar.image("Olho6D"), "olhos: no rosto, um desenho em cada olho", Olhar.stage(p.Character))
	SIM.frames(240)
	local _, wet = Olhar.look(p.Character)
	check(pg:FindFirstChild("OlharTempestade") == nil and wet > 0.95, "olhos: a cena some sozinha e o sangue desce", wet)
	local bead = false
	for _ = 1, 150 do
		SIM.frames(1)
		local l = head:FindFirstChild("OlharConta1", true)
		bead = bead or (l ~= nil and l.Visible)
	end
	check(bead, "olhos: gotas escorrem pelo rosto")
	p:SetAttribute("Olho", false)
	SIM.frames(60)
	check(not Olhar.masked(p.Character) and head:FindFirstChild("OlharFolha") == nil, "olhos: desligou, somem do rosto")
	SIM.frames(20 * 60)
end
-- barra de ícones: 7 artes no chão, 6 golpes com o Colosso
local bar = pg.MainHUD:FindFirstChild("BarraDeArtes", true)
local function slots()
	local n = 0
	for _, x in ipairs(bar:GetChildren()) do
		if x:IsA("TextButton") and x.Visible then
			n += 1
		end
	end
	return n
end
SIM.frames(5)
check(bar.Visible and slots() == 9, "barra: 8 artes e os olhos", slots())

-- PÉS: andando e correndo, o pé apoiado não desliza
p:SetAttribute("TitanUntil", workspace:GetServerTimeNow() + 60)
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "Colosso", root.Position, Vector3.new(1, 0, 0))
SIM.frames(75 + 130)
check(slots() == 6, "barra: 6 golpes com o Colosso em campo", slots())
body = folder:FindFirstChild("Colosso")
local function sole(name)
	local f = body[name]
	return f.Position
end
do -- 60 metros, e as pernas são metade do corpo
	local low, high = math.huge, -math.huge
	for _, name in ipairs({ "RFoot", "LFoot", "Head" }) do
		local x = body[name]
		low, high = math.min(low, x.Position.Y - x.Size.Y / 2), math.max(high, x.Position.Y + x.Size.Y / 2)
	end
	check(math.abs((high - low) * 0.28 - 60) < 3, "Colosso: 60 metros de altura", (high - low) * 0.28)
end
for _, pace in ipairs({ { "andando", 16 }, { "correndo", 27 } }) do
	local slip, steps, lift2, down, floorY = 0, 0, 0, {}, math.huge
	for i = 1, 800 do
		avatar:PivotTo(avatar:GetPivot() + Vector3.new(pace[2] / 60, 0, 0))
		local a = { RFoot = sole("RFoot"), LFoot = sole("LFoot") }
		SIM.frames(1)
		if i > 60 then
			for name, was in pairs(a) do
				local now = sole(name)
				local low = now.Y - was.Y
				floorY = math.min(floorY, now.Y)
				if math.abs(low) < 0.001 and now.Y < floorY + 0.1 then -- encostado no chão (no ar, a altura também para por um instante)
					slip = math.max(slip, flat(now, was))
					if not down[name] then
						steps += 1
						down[name] = true
					end
				else
					down[name] = false
					lift2 = math.max(lift2, now.Y - root.Position.Y)
				end
			end
		end
	end
	check(slip < 0.05 and steps >= 5, "Colosso " .. pace[1] .. ": o pé apoiado fica preso no chão", string.format("%d passos, maior deslize %.3f", steps, slip))
end
-- parado: nunca congela
SIM.frames(120)
local still = body.RSword.Position
SIM.frames(40)
check((body.RSword.Position - still).Magnitude > 0.1, "Colosso parado: a espada continua se mexendo", (body.RSword.Position - still).Magnitude)
-- transições: nenhuma peça dá salto entre dois quadros
local worst, where = 0, ""
local last = {}
for i = 1, 700 do
	if i % 95 == 10 then
		local art = GameConfig.Arsenal[math.floor(i / 95) % 6 + 1]
		if art.Shape ~= "Dash" then
			Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "Arsenal", root.Position, Vector3.new(1, 0, 0), art.Id)
		end
	elseif i % 60 == 0 then
		Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "TitanSlash", root.Position, Vector3.new(1, 0, 0), i // 60 % 3 + 1)
	end
	SIM.frames(1)
	for _, name in ipairs({ "Torso", "Head", "RFoot", "LFoot", "RShin", "LShin" }) do
		local at = body[name].Position
		if last[name] and (at - last[name]).Magnitude > worst then
			worst, where = (at - last[name]).Magnitude, name
		end
		last[name] = at
	end
end
check(worst < 4.5 * require(RS.Modules.Colosso).Grow, "Colosso: golpes emendados sem salto no corpo", string.format("%s %.2f studs num quadro", where, worst))
print("  objetos com o Colosso e golpes em campo: " .. #folder:GetDescendants())
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "TitanEnd", root.Position)
SIM.frames(900)
check(#folder:GetChildren() == 0, "arsenal: tudo some no fim", #folder:GetChildren())
end

print(string.format("RESULTADO GUERRA_TELA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
