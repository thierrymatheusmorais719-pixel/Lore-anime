-- Testes das skins: montagem do rig com as medidas reais dos .glb, NPCs vestidos no servidor, animação e PlayerSkin.
local SSS = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local EnemyRig = require(SSS.EnemyRig)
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
local function near(a, b, e)
	return (a - b).Magnitude < (e or 0.02)
end

local importers = {
	{ "igual ao arquivo", CFrame.new(), 1 },
	{ "girado 180° e longe da origem", CFrame.new(40, 7, -90) * CFrame.Angles(0, math.pi, 0), 1 },
	{ "deitado (Z para cima) e 100x menor", CFrame.Angles(-math.pi / 2, 0, 0), 0.01 },
	{ "escala 3,57 e giro de 90°", CFrame.Angles(0, math.pi / 2, 0), 3.571 },
}
for _, id in ipairs({ "Heroi", "Bandido", "NinjaRenegado", "CapitaoEspiritual", "BossImperador" }) do
	for _, imp in ipairs(importers) do
		local scale = id == "BossImperador" and 3 or 1
		local m = EnemyRig.assemble(SIM.skinTemplate(id, imp[2], imp[3]), scale)
		local good, why = m ~= nil, "não montou"
		if m then
			-- leva para outro lugar e confere onde as JUNTAS colocam cada peça (não as posições guardadas)
			local at = CFrame.new(10, 50, -20) * CFrame.Angles(0, 0.7, 0)
			m.HumanoidRootPart.CFrame = at
			local parts, cfs = __MOCK_SOLVE(m)
			for _, d in ipairs(SIM.skins[id]) do
				if d[1] ~= "Raiz" then
					local p = m:FindFirstChild(d[1])
					-- no arquivo o personagem olha para +Z; no Roblox, para -Z (meia-volta)
					local want = at * (Vector3.new(-d[2], d[3], -d[4]) * scale)
					if not p or not cfs[p] or not near(cfs[p].Position, want, 0.02 * scale) or not near(p.Size, Vector3.new(d[5], d[6], d[7]) * scale, 0.02 * scale) then
						good, why = false, d[1]
					end
				end
			end
			good = good and #parts == #SIM.skins[id]
		end
		check(good, id .. " montado: importador " .. imp[1], why)
	end
end
local m = EnemyRig.assemble(SIM.skinTemplate("CapitaoEspiritual"), 1)
local halo = m:FindFirstChild("Torso__Aureola_Neon_54EAFF")
check(halo.Position.Z > 0.5 and m["Right Arm"].Position.X > 1, "frente = -Z: auréola nas costas e braço direito em +X")
check(halo.Material == Enum.Material.Neon and halo.TextureID == "" and math.abs(halo.Color.G - 0xEA / 255) < 0.01, "detalhe Neon sem textura e com a cor do nome")
check(m.Torso.TextureID == "importada" and not halo.CanCollide, "textura mantida; detalhe não colide")
local broken = SIM.skinTemplate("Bandido")
broken["Left Leg"]:Destroy()
check(EnemyRig.assemble(broken, 1) == nil, "skin incompleta é recusada (usa o boneco de blocos)")

-- servidor inteiro com as skins no lugar (uma delas fora, para testar o plano B)
local folder = Instance.new("Folder")
folder.Name = "EnemyTemplates"
folder.Parent = ServerStorage
for _, id in ipairs({ "Bandido", "NinjaRenegado", "BossImperador" }) do
	SIM.skinTemplate(id, CFrame.Angles(0, math.pi, 0), 1).Parent = folder
end
local ps = Instance.new("Folder")
ps.Name = "PlayerSkins"
ps.Parent = ServerStorage
SIM.skinTemplate("Heroi").Parent = ps
for _, s in ipairs(GAME.server) do
	SIM.runScript(s)
end
SIM.run(2)
local count, skinned, dummy = 0, 0, 0
local boss
for _, e in ipairs(workspace.Enemies:GetChildren()) do
	count += 1
	if e.Torso.ClassName == "MeshPart" then
		skinned += 1
	elseif e:GetAttribute("EnemyId") == "CapitaoEspiritual" then
		dummy += 1
	end
	boss = e:GetAttribute("IsBoss") and e or boss
end
check(count == 23 and dummy > 0 and skinned + dummy == count, "NPCs nascem com skin; sem skin, boneco de blocos", skinned .. "+" .. dummy .. "/" .. count)
check(math.abs(boss.HumanoidRootPart.Size.Y - 6) < 0.01 and boss.Humanoid.RigType == Enum.HumanoidRigType.R6, "boss com 3x o tamanho")
local sc = game:GetService("StarterPlayer"):FindFirstChild("StarterCharacter")
check(sc ~= nil and sc.Torso:FindFirstChild("Right Shoulder") ~= nil and sc:FindFirstChildOfClass("Humanoid") ~= nil, "Heroi vira StarterCharacter")

-- animação no cliente
local lp = SIM.addPlayer("Jogador", 1)
SIM.run(1)
SIM.setupClient(lp)
local step = SIM.Signal()
game:GetService("RunService").Stepped = step
workspace.CurrentCamera.CFrame = CFrame.new(boss.HumanoidRootPart.Position)
local animator
for _, s in ipairs(GAME.client) do
	if s.Name == "EnemyAnimator" then
		animator = s
	end
end
SIM.runScript(animator)
local function frames(n)
	for _ = 1, n do
		step:Fire(0, 1 / 60)
	end
end
local function angle(name)
	local v = boss:FindFirstChild(name, true).Transform.UpVector
	return math.deg(math.acos(math.clamp(v.Y, -1, 1)))
end
local function maxAngle(name)
	local a = 0
	for _ = 1, 200 do
		frames(1)
		a = math.max(a, angle(name))
	end
	return a
end
boss.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
check(maxAngle("Right Hip") < 3, "parado: pernas quietas")
boss.HumanoidRootPart.AssemblyLinearVelocity = Vector3.new(18, 0, 0)
local a = maxAngle("Right Hip")
check(a > 25 and a < 50, "andando: passada nas pernas", a)
local warn = Instance.new("Part")
warn.Name = "SlamWarning"
warn.Parent = workspace.BossFx
boss.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
frames(90)
local _, cfs = __MOCK_SOLVE(boss)
check(cfs[boss["Right Arm"]].Position.Y > cfs[boss.Torso].Position.Y + 3 and cfs[boss["Left Arm"]].Position.Y > cfs[boss.Torso].Position.Y + 3, "aviso da pancada: boss ergue os dois braços")
warn:Destroy()
frames(120)
_, cfs = __MOCK_SOLVE(boss)
check(cfs[boss["Right Arm"]].Position.Y < cfs[boss.Torso].Position.Y + 1, "depois do aviso os braços descem")
print(string.format("RESULTADO SKINS: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
