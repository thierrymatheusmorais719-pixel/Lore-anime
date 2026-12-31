-- Testes dos GOLPES da forma de QUATRO CAUDAS contra um inimigo comum: servidor REAL e cliente REAL no simulador. O modelo é o do arquivo do dono do jogo.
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
local four, Caudas = GameConfig.ModoQuatroCaudas, require(RS.Modules.QuatroCaudas)
local kit = PowerConfig.TailKits.Vendaval
local char = p.Character
local root = char.HumanoidRootPart
for _, name in ipairs({ "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do -- o boneco do teste é R15: ganha os membros do R6
	if not char:FindFirstChild(name) then
		local limb = Instance.new("Part")
		limb.Name, limb.Size = name, if name == "Torso" then V(2, 2, 1) else V(1, 2, 1)
		limb.CFrame, limb.Parent = root.CFrame, char
	end
end
local function form() return workspace:FindFirstChild("QuatroCaudas", true) end
local function eye(from) workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + from, root.Position) end
local function frames(n, from) for _ = 1, n do eye(from or V(-9, 5, -12)) SIM.frames(1) end end

stand(300)
fire("TechniqueRequest", four.Id, EAST)
SIM.run(four.Charge + 1)
check(Caudas.worn(char), "a forma está ligada")
for _, a in ipairs(kit) do a.Cooldown = 1 end
do -- contra um inimigo comum: o concreto prende e bate três vezes, a fúria joga para o alto e crava, a broca puxa
	local rows = (require(SSS.Combat.ArtesGuerra) :: any).Targets
	local function near(d) -- um inimigo comum, com a fera a `d` studs dele
		for _, m in ipairs(workspace.Enemies:GetChildren()) do
			local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
			if h and r and h.Health > 0 and not string.find(m:GetAttribute("EnemyId") or "Boss", "Boss") and h.MaxHealth > 50 then
				SIM.teleport(p, r.Position - EAST * d)
				root.CFrame = CFrame.lookAt(root.Position, V(r.Position.X, root.Position.Y, r.Position.Z))
				SIM.frames(2)
				local list = rows.around(p, r.Position, 3)
				if #list > 0 and list[1].model == m then
					for _, other in ipairs(rows.around(p, r.Position, 110)) do -- só ele por perto: os golpes pegam quem estiver mais próximo
						if other.model ~= m then other.root.CFrame += V(0, 0, 260) end
					end
					list[1].health = 1e9
					return m, r, h, list[1]
				end
			end
		end
		return nil
	end
	local function use(a, d, time, each)
		SIM.run(5)
		care()
		p:SetAttribute("Stamina", 100)
		local m, r, h, foe = near(d)
		if not m then return nil end
		local steps, before = {}, #SIM.messages(p, "DamageIndicator")
		local n = #SIM.messages(p, "PowerEffect")
		fire("TechniqueRequest", a.Id, EAST)
		for i = 1, math.round(time * 60) do
			frames(1, V(-20, 9, -14))
			if each then each(i, r, foe) end
		end
		local more = {}
		for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > n and x[3] == a.Id then table.insert(more, tostring(x[6])) end end
		for k, x in ipairs(SIM.messages(p, "DamageIndicator")) do if k > before and x[5] == m then table.insert(steps, x[2] / (if x[4] then GameConfig.CritMultiplier or 2 else 1)) end end
		return steps, more, r
	end
	local X, still, block, held = kit[2], 0, 0, nil
	local steps = use(X, 13, X.CastTime + 2.2, function(i, r)
		if i == 20 then held = r.Position end
		if held and i < (X.CastTime + 2 * X.Interval - 0.05) * 60 then still = math.max(still, (r.Position - held).Magnitude) end
		local f = workspace:FindFirstChild("FeraGolpe", true)
		if f then block = math.max(block, #f:GetChildren()) end
	end)
	check(steps and #steps == 3 and steps[3] > steps[1] * 1.4, "X: o concreto bate três vezes e a última pesa mais", steps and #steps)
	check(still < 3 and block == 6, "X: quem está embaixo fica preso até o fim, e o bloco são seis cacos", still .. " " .. block)
	local top, floor, close = 0, nil, 1e9
	local st, more, r = use(kit[4], 24, 3.2, function(i, r)
		floor = floor or r.Position.Y
		top = math.max(top, r.Position.Y - floor)
		if i > 40 and i < 90 then close = math.min(close, (form().Tronco.Position - r.Position).Magnitude) end
	end)
	check(st and #st >= 12 and st[#st] > st[1] * 4, "V: doze acertos no ar e o da queda", st and #st)
	check(top > 5 and r and math.abs(r.Position.Y - floor) < 3, "V: sobe com o inimigo e crava no chão", top)
	check(close < 14 and table.find(more, "crava") ~= nil, "V: a fera aparece batendo em volta dele", close)
	local fs = use(kit[5], 9, 2.4)
	check(fs and #fs == 9 and fs[9] > fs[1] * 3, "F: oito voltas e o estouro", fs and #fs)
	local zs, zm = use(kit[1], 30, 1.8)
	check(zs and #zs == 2 and table.find(zm, "esmaga") ~= nil, "Z: agarra e depois esmaga no mesmo lugar", zs and #zs)
	SIM.run(3)
	frames(3)
	local off = (form().Tronco.Position - root.Position).Magnitude
	check(off < 4, "depois dos golpes o corpo volta para o lugar", off)
	local _, there = near(5)
	RS.Remotes.PowerEffect:FireClient(p, p, "Vendaval", "Hit", there.Position, 1, true)
	frames(9)
	local function claws(lit) -- as garras do arquivo do dono: folhas com imagem
		local n = 0
		for _, d in ipairs(workspace:GetDescendants()) do
			if d.Name == "GarraFolha" and (not lit or d:FindFirstChildOfClass("SurfaceGui").Enabled) then n += 1 end
		end
		return n
	end
	check(claws(true) >= 4, "o clique usa as garras de fogo do arquivo, as quatro de uma vez", claws(true))
	for i = 1, 30 do
		RS.Remotes.PowerEffect:FireClient(p, p, "Vendaval", "Hit", there.Position, i % 6 + 1, true)
		frames(4)
	end
	check(claws() <= 32, "clicando sem parar, nunca passa de oito jogos de garras", claws())
	SIM.run(26)
	check(claws() == 0, "sem golpes, as garras saem do jogo", claws())
	-- a explosão vermelha da Bijudama dela
	local function count(name) local n = 0 for _, d in ipairs(workspace:GetDescendants()) do if d.Name == name then n += 1 end end return n end
	local C = kit[3]
	RS.Remotes.PowerEffect:FireClient(p, p, "Vendaval", C.Id, there.Position, EAST, C.Size, 0.3, 0)
	frames(20)
	RS.Remotes.PowerEffect:FireClient(p, p, "Vendaval", C.Id, there.Position, EAST, "tiro", 60, 0)
	local most = 0
	for _ = 1, 150 do frames(1) most = math.max(most, count("BlocoRubro")) end
	check(most > 20, "a Bijudama dela parte o chão em blocos (explosão própria)", most)
	SIM.run(9)
	check(count("BlocoRubro") == 0 and not game:GetService("Lighting"):FindFirstChild("ClaraoRubro"), "e tudo some no fim", count("BlocoRubro"))
	-- a cena interrompida no meio
	p:SetAttribute("QuatroCaudas", false)
	SIM.run(2)
	p.PlayerGui.MainHUD.Enabled = true
	p:SetAttribute("QuatroCaudasCarga", workspace:GetServerTimeNow() + four.Charge)
	SIM.run(5)
	check(form() ~= nil and p.PlayerGui.MainHUD.Enabled == false, "a cena está no meio, com a fera já no lugar")
	p:SetAttribute("QuatroCaudasCarga", 0)
	SIM.run(1.2)
	check(form() == nil and p.PlayerGui.MainHUD.Enabled and not p.PlayerGui:FindFirstChild("CenaQuatroCaudas") and not game:GetService("Lighting"):FindFirstChild("CenaQuatroCaudas") and not require(RS.Modules.CameraCine).Active, "interrompida, a tela, a câmera e o corpo voltam ao normal")
	SIM.run(3)
end
check(workspace:FindFirstChild("CaudaSolta", true) == nil and workspace:FindFirstChild("FeraGolpe", true) == nil, "as caudas, as mãos e os cacos dos golpes somem depois")
print(string.format("RESULTADO GOLPES DA FERA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
