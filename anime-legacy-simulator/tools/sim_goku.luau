-- Testes do Goku (Zenite): o feixe do arquivo do dono (VfxKame), a animação dele e o modelo que veste o corpo. Servidor REAL e cliente REAL no simulador.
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
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Dono", 975)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
DM.givePower(p, "Zenite") DM.equipPower(p, "Zenite")
SIM.frames(900)
local fx = workspace:FindFirstChild("LocalFx")
local EAST = V(1, 0, 0)
local BOSS
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local function root() return p.Character.HumanoidRootPart end
local function stand(d)
	SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * d)
	root().CFrame = CFrame.lookAt(root().Position, BOSS.HumanoidRootPart.Position)
	SIM.frames(2)
end
local function group(name) -- o grupo do feixe que está no mundo
	for _, d in ipairs(fx:GetDescendants()) do
		if d.Name == name and d:IsA("Model") then return d end
	end
	return nil
end
local function lit(model, class)
	local n = 0
	for _, d in ipairs(model and model:GetDescendants() or {}) do
		if d:IsA(class) and d.Enabled then n += 1 end
	end
	return n
end

-- 1. O MODELO
local kame = RS.Modelos:FindFirstChild("Kamehameha")
check(kame ~= nil and RS.Modelos:FindFirstChild("KamehamehaRapido") ~= nil, "os dois feixes estão em ReplicatedStorage > Modelos")
local beams, scripts, glow = 0, 0, 0
for _, d in ipairs(kame:GetDescendants()) do
	if d:IsA("Beam") then beams += 1 glow = math.max(glow, d.Brightness) check(d.Attachment0 ~= nil and d.Attachment1 ~= nil, "feixe " .. beams .. " com as duas pontas") end
	if d:IsA("LuaSourceContainer") then scripts += 1 end
end
check(beams == 20 and scripts == 0, "vinte feixes e nenhum script no modelo", beams .. " / " .. scripts)
check(glow <= 50, "brilho dentro do limite", glow)

-- 2. A ANIMAÇÃO
local Library = require(RS.Modules.AnimationSystem.ProceduralPoseLibrary)
local a, quick = PowerConfig.ability("Zenite", "ZeniteBaseV"), PowerConfig.ability("Zenite", "ZeniteAltaZ")
check(a.Name == "Energy Wave" and quick.Name == "Ultimate Energy Wave", "os nomes dos golpes não mudaram")
check(Library.Clips.Kamehameha and Library.Clips.Kamehameha.Wide and Library.Clips.Kamehameha.Time >= a.CastTime + a.Firma, "a animação cobre a soltura e o feixe aceso")

-- 3. O GOLPE INTEIRO, do servidor à tela
stand(60)
BOSS.Humanoid.Health = BOSS.Humanoid.MaxHealth
local hits = #SIM.messages(p, "DamageIndicator")
local life, before = BOSS.Humanoid.Health, #fx:GetDescendants()
RS.Remotes.TechniqueRequest.OnServerEvent:Fire(p, a.Id, EAST)
SIM.frames(60)
check(lit(group("Carga"), "ParticleEmitter") >= 10, "a energia junta entre as mãos", lit(group("Carga"), "ParticleEmitter"))
check(group("Saida") == nil, "o feixe ainda não saiu")
check(root().Anchored, "quem usa fica plantado enquanto junta")
SIM.frames(50) -- 1,83 s
local mouth, tip = group("Saida"), group("Ponta")
check(lit(mouth, "Beam") == 20, "o feixe sai inteiro na soltura", lit(mouth, "Beam"))
check(lit(group("Carga"), "ParticleEmitter") == 0, "e a energia das mãos se apaga")
local start, far = mouth.WaveStart.Position, tip.WaveCollision.Position
check(math.abs((far - start).Unit:Dot(EAST)) > 0.999, "reto, para onde a pessoa mirou")
SIM.frames(36) -- 2,43 s
local reach = (tip.WaveCollision.Position - mouth.WaveStart.Position).Magnitude
check(math.abs(reach - a.Range) < 6, "o feixe chega ao alcance do golpe, nem mais nem menos", reach)
check(root().Anchored, "e a pessoa segue plantada enquanto o feixe está aceso")
local note = SIM.messages(p, "DamageIndicator")[hits + 1]
check(note ~= nil and note[2] > 0, "o servidor deu o dano", note and note[2])
check(#SIM.messages(p, "DamageIndicator") - hits == 1, "uma vez só em cada inimigo", #SIM.messages(p, "DamageIndicator") - hits)
SIM.frames(70) -- 3,6 s
check(not root().Anchored, "depois a pessoa volta a andar")
check(lit(group("Saida"), "Beam") == 0, "e o feixe se apaga", lit(group("Saida"), "Beam"))
SIM.frames(1300)
check(#fx:GetDescendants() <= before + 6, "nada sobra no mundo", #fx:GetDescendants() - before)

-- 4. PAREDE: o desenho para onde o golpe para
local wall = Instance.new("Part")
wall.Size, wall.Anchored, wall.CFrame = V(4, 60, 60), true, CFrame.new(root().Position + EAST * 40)
wall.Parent = workspace.Islands
local cast = workspace.Raycast
workspace.Raycast = function(self, from, dir, params) -- o simulador não tem física: a parede de teste
	local x = wall.Position.X - 2
	if math.abs(dir.X) > 60 and from.X < x and from.X + dir.X > x then
		return { Position = V(x, from.Y, from.Z), Normal = -EAST, Distance = x - from.X, Instance = wall, Material = Enum.Material.Slate }
	end
	return cast(self, from, dir, params)
end
RS.Remotes.PowerEffect:FireClient(p, p, "Zenite", a.Id, root().Position, EAST, a.Size, a.CastTime)
SIM.frames(150)
mouth, tip = group("Saida"), group("Ponta")
reach = tip and tip.WaveCollision.Position.X - root().Position.X or -1
check(reach > 30 and reach < 46, "com parede no caminho o feixe para nela", reach)
workspace.Raycast = cast
wall:Destroy()
SIM.frames(1300)

-- 5. O FEIXE RÁPIDO do modo desperto
RS.Remotes.PowerEffect:FireClient(p, p, "Zenite", quick.Id, root().Position, EAST, quick.Size, quick.CastTime)
SIM.frames(24)
check(lit(group("Saida"), "Beam") == 20, "o feixe do modo desperto sai logo", lit(group("Saida"), "Beam"))
SIM.frames(400)
check(group("Saida") == nil, "e some logo")

-- 6. O MODELO NO CORPO: veste, esconde o que é do avatar, e devolve tudo ao trocar
local Lutas = require(RS.Modules.Lutas)
local body = SIM.makeR6(1)
body.Parent = workspace
local shirt, pants, hat, tones = Instance.new("Shirt"), Instance.new("Pants"), Instance.new("Accessory"), Instance.new("BodyColors")
shirt.ShirtTemplate, pants.PantsTemplate, tones.HeadColor3 = "rbxassetid://1", "rbxassetid://2", Color3.new(1, 0, 0)
local handle = Instance.new("Part")
handle.Name, handle.Parent = "Handle", hat
for _, x in ipairs({ shirt, pants, hat, tones }) do x.Parent = body end
local arm = body["Right Arm"]
arm.Color, arm.Transparency = Color3.new(0, 1, 0), 0
for _ = 1, 2 do Lutas.dress(body, "Zenite") end -- duas vezes: não pode duplicar nem perder o valor de antes
local pieces, welds, limbs = 0, 0, {}
for _, d in ipairs(body.Traje:GetChildren()) do
	pieces += 1
	local w = d:FindFirstChildOfClass("Weld")
	if w and w.Part0.Parent == body and w.Part1 == d and not d.Anchored and not d.CanCollide and d.Massless then welds += 1 limbs[w.Part0.Name] = (limbs[w.Part0.Name] or 0) + 1 end
end
check(pieces == 19 and welds == 19, "as 19 peças do modelo presas no corpo", pieces .. " / " .. welds)
check(limbs.Head == 1 and limbs.Torso == 4 and limbs["Right Arm"] == 4 and limbs["Left Arm"] == 4 and limbs["Right Leg"] == 3 and limbs["Left Leg"] == 3, "cada uma no seu membro")
check(shirt.ShirtTemplate == "" and pants.PantsTemplate == "" and handle.Transparency == 1 and arm.Transparency == 1 and body.Torso.Transparency == 0, "a roupa e o cabelo do avatar somem")
local old = 0
for _, d in ipairs(body.Traje:GetChildren()) do if string.sub(d.Name, 1, 5) == "Lutas" then old += 1 end end
check(old == 0, "nada da skin antiga", old)
local copy = body:Clone() -- o retrato das janelas copia o corpo já vestido
Lutas.strip(copy)
check(copy.Shirt.ShirtTemplate == "rbxassetid://1" and copy["Right Arm"].Transparency == 0 and copy:FindFirstChild("Traje") == nil, "a cópia da janela também volta ao normal")
Lutas.strip(body)
check(shirt.ShirtTemplate == "rbxassetid://1" and pants.PantsTemplate == "rbxassetid://2" and handle.Transparency == 0 and arm.Transparency == 0 and arm.Color.G == 1 and tones.HeadColor3.R == 1 and body:FindFirstChild("Traje") == nil, "ao trocar de personagem o avatar volta inteiro")
body:Destroy() copy:Destroy()
check(#SIM.errors == 0, "nenhum erro de script", SIM.errors[1])
print(string.format("RESULTADO GOKU: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do print("ERRO: " .. e) end
