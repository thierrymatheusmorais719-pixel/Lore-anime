-- Testes do olhar que acende em cima do rosto escolhido na página APARÊNCIA (pintar o rosto inteiro demora: por isso é um teste à parte).
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local Config = require(RS.Modules.AparenciaConfig)
local Aparencia = require(SSS.Social.Aparencia)
SIM.task.spawn(Aparencia.load, { Olhos = 49 })
for _ = 1, 30 do SIM.run(1) if Aparencia.ready({ Olhos = 49 }) then break end end
local function doll(mesh)
	local b = SIM.makeR6(1)
	local shirt, tones, hat, face = Instance.new("Shirt"), Instance.new("BodyColors"), Instance.new("Accessory"), Instance.new("Decal")
	shirt.ShirtTemplate, tones.HeadColor3 = "rbxassetid://1", Color3.new(1, 0, 0)
	hat.Name, hat.AccessoryType, face.Name = "CabeloDoAvatar", Enum.AccessoryType.Hair, "face"
	local h = Instance.new("Part") h.Name, h.Parent = "Handle", hat
	for _, x in ipairs({ shirt, tones, hat }) do x.Parent = b end
	for _, x in ipairs(b.Head:GetChildren()) do if x:IsA("Decal") or x:IsA("SpecialMesh") then x:Destroy() end end
	face.Parent = b.Head
	if mesh then local m = Instance.new("SpecialMesh") m.MeshType, m.Scale, m.Parent = Enum.MeshType.Head, Vector3.one * 1.25, b.Head end
	local hook = Instance.new("Attachment") hook.Name, hook.CFrame, hook.Parent = "HatAttachment", CFrame.new(0, 0.6, 0), b.Head
	b.Parent = workspace
	return b
end
do
	local one = doll(true)
	local h = one.Head
	SIM.run(1)
	-- o olhar que acende: some só o olho; a boca e a sobrancelha do jogador ficam
	local O = require(RS.Modules.OlharTempestade)
	Aparencia.apply(one, Config.decode("Olhos=49,Boca=15,Sobrancelha=2"))
	SIM.task.spawn(O.preload)
	for _ = 1, 2000 do SIM.run(0.5) if O.image("Respingo3") then break end end
	SIM.run(0.5)
	O.mask(one, false, 3)
	local shell = h:FindFirstChild("OlharFolha")
	check(O.masked(one) and shell and h.AparenciaOlhos.Transparency == 1 and h.AparenciaOlhosIris.Transparency == 1 and h.AparenciaBoca.Transparency == 0 and h.AparenciaSobrancelha.Transparency == 0, "o olhar aceso entra só no lugar do olho")
	local lit = shell and shell:FindFirstChild("OlharAcesos", true)
	local px = lit and lit.ImageContent.Object
	local up, mid, low = 0, 0, 0
	if px then
		for y = 0, 767 do for x = 0, 767 do
			if buffer.readu8(px.pixels, (y * 768 + x) * 4 + 3) > 0 then
				local v = 0.92 - y / 384
				if v > 0.25 then up += 1 elseif v < -0.4 then low += 1 else mid += 1 end
			end
		end end
	end
	check(mid > 5000 and up == 0 and low == 0, "e o desenho dele vem sem a boca e a sobrancelha que o jogador já tem", up .. " " .. mid .. " " .. low)
	SIM.run(0.2)
	O.unmask(one)
	check(h.AparenciaOlhos.Transparency == 0 and h.AparenciaOlhosIris.Transparency == 0, "ao apagar, os olhos dele voltam")
	one:Destroy()
end
check(#SIM.errors == 0, "nenhum erro de script", SIM.errors[1])
print(string.format("RESULTADO ROSTO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
