-- Testes dos golpes do Vendaval (esfera, disco, clones, multidão), normais, despertos e os dois a mais do Modo Rikudou: servidor REAL e cliente REAL no simulador.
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
local Clones = require(RS.Modules.Clones)
local function clones()
	local n, clean = 0, true
	for _, m in ipairs(workspace:GetDescendants()) do
		if m:IsA("Model") and m.Name == "Clone" then
			n += 1
			for _, x in ipairs(m:GetDescendants()) do
				if x:IsA("LuaSourceContainer") or (x:IsA("BasePart") and (x.CanCollide or x.CanQuery or not x.Anchored)) then clean = false end
			end
		end
	end
	return n, clean
end
for _, limb in ipairs({ { "Torso", 0, 0, 2, 2 }, { "Right Arm", 1.5, 0, 1, 2 }, { "Left Arm", -1.5, 0, 1, 2 }, { "Right Leg", 0.5, -2, 1, 2 }, { "Left Leg", -0.5, -2, 1, 2 } }) do -- o corpo R6 do jogador
	local part = Instance.new("Part")
	part.Name, part.Size = limb[1], V(limb[4], limb[5], 1)
	part.CFrame = p.Character.HumanoidRootPart.CFrame * CFrame.new(limb[2], limb[3], 0)
	part.Parent = p.Character
end
local shirt = Instance.new("Shirt") shirt.Parent = p.Character
local WANT = { VendavalBaseX = 5, VendavalBaseV = 9, VendavalAltaZ = 0, VendavalAltaX = 6, VendavalAltaC = 2, VendavalAltaV = 8 }
local kit = PowerConfig.kit("Vendaval")
local awake = false
local function try(a, far)
	SIM.run(1)
	p:SetAttribute("Stamina", 100)
	stand(far) care()
	local n, m = hits(), #SIM.messages(p, "PowerEffect")
	if awake then p:SetAttribute("Awakened", true) end
	fire("TechniqueRequest", a.Id, EAST)
	local most, clean, dressed = 0, true, true
	local frames = math.round((a.CastTime + a.Hits * a.Interval + (a.Cortes or 0) * a.Interval + 1.2) * 60)
	if a.Corre then frames += math.round(a.Corre.Time * 60) end
	for f = 1, frames do
		SIM.frames(1)
		if a.Corre and f > a.CastTime * 60 then -- golpe de correr: o jogador anda até o alvo, na velocidade que o servidor deu
			local root = p.Character.HumanoidRootPart
			local gap = (BOSS.HumanoidRootPart.Position - root.Position) * V(1, 0, 1)
			if gap.Magnitude > 3 and hits() == n then root.CFrame = CFrame.lookAt(root.Position, root.Position + gap) + gap.Unit * (p.Character.Humanoid.WalkSpeed / 60) end
		end
		if f % 4 == 0 and WANT[a.Id] then
			local c, k = clones()
			most, clean = math.max(most, c), clean and k
			local one = workspace:FindFirstChild("Clone", true)
			if one then dressed = dressed and one:FindFirstChildOfClass("Shirt") ~= nil and one:FindFirstChildOfClass("Humanoid") ~= nil end
		end
	end
	local sent = 0
	for i, x in ipairs(SIM.messages(p, "PowerEffect")) do if i > m and x[3] == a.Id then sent += 1 end end
	return sent, hits() - n, most, clean, dressed
end
local function round(list, title)
	print(title)
	for _, a in ipairs(list) do
		local far = if a.Shape == "Orb" then 40 elseif a.Shape == "Dash" then 24 else a.Range + 7
		if a.Shape == "Counter" or a.Shape == "Shield" then
			SIM.run(1)
			p:SetAttribute("Stamina", 100)
			stand(9) care()
			if awake then p:SetAttribute("Awakened", true) end
			local n = hits() -- o próprio chefe pode bater antes do teste, e aí o revide já saiu
			fire("TechniqueRequest", a.Id, EAST)
			SIM.frames(12)
			local lost = hurt()
			for _ = 2, a.Hits do hurt() end
			SIM.frames(20)
			check(lost == 0 and hits() > n, a.Slot .. " " .. a.Name .. ": segura " .. a.Hits .. " golpe(s) e devolve", lost .. " / " .. hits() - n)
		else
			local sent, n, most, clean, dressed = try(a, far)
			local need = if a.Cortes then a.Cortes else a.Hits
			check(sent > 0 and n >= need, a.Slot .. " " .. a.Name .. ": sai e acerta todas as vezes", n .. " de " .. need)
			if (WANT[a.Id] or 0) > 0 then
				check(most >= WANT[a.Id] and most <= Clones.Most and clean and dressed, "   os clones aparecem com a roupa, sem colisão", most)
			end
		end
	end
end
round(kit.Abilities, "NORMAIS")
SIM.run(2)
awake = true
round(kit.Awake, "DESPERTO")
awake = false
p:SetAttribute("Awakened", false)
SIM.run(2)
print("RIKUDOU")
check(try(PowerConfig.SunKits.Vendaval[4], 40) == 0, "sem o modo, o disco com a Bijudama não sai")
p:SetAttribute("Rikudou", true)
round({ PowerConfig.SunKits.Vendaval[4], PowerConfig.SunKits.Vendaval[5] }, "  com o modo")
print("LIMPEZA")
SIM.run(12)
check((clones()) == 0, "nenhum clone sobra", (clones()))
check(game:GetService("Lighting"):FindFirstChild("ClaraoBijudama") == nil, "o clarão acaba e a tela volta ao normal")
local left = 0
for _, d in ipairs(workspace:GetDescendants()) do
	if d.Name == "LutasGota" or d.Name == "LutasLamina" or d.Name == "LutasFolha" or d.Name == "SphereCore" then left += 1 end
end
check(left == 0, "nenhuma peça de golpe sobra no mapa", left)
print(string.format("RESULTADO NARUTO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
