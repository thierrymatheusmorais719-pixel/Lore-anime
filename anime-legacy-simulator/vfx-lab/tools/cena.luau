-- Toca um efeito e exporta quadros. ARGS: id;rig;tempos ou ini-fim-passo;camera(x,y,z,ax,ay,az,fov);anda;cores;dia
local partes = string.split(ARGS, ";")
local id, rig, quando, cam, anda, paleta = partes[1], partes[2] or "R6", partes[3] or "1", partes[4] or "", partes[5] or "", tonumber(partes[6] or "1") or 1
local Vfx = game:GetService("ReplicatedStorage").Vfx
local Malhas, Tocador, Config = require(Vfx.Malhas), require(Vfx.Tocador), require(Vfx.Config)
local player = SIM.addPlayer("Teste", 1)
SIM.setupClient(player)
if player.Character then
	player.Character:Destroy()
end
Malhas.prepara()
print("GEOS " .. LAB.geosJson())
local quem = LAB.boneco(rig, CFrame.new(0, 3, 0))
local alvo
if Config.Efeitos[id].Tipo == "Golpe" then
	alvo = LAB.boneco("R6", CFrame.new(0, 3, if id == "FioDaMare" then -6.5 else -20) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(150, 96, 84))
end
local c = {}
for v in string.gmatch(cam, "[^,]+") do
	table.insert(c, tonumber(v))
end
if #c < 7 then
	c = { 9, 7, -15, 0, 3.6, 0, 55 }
end
local tempos = {}
local a, b, passo = string.match(quando, "^([%d.]+)%-([%d.]+)%-([%d.]+)$")
if a then
	for x = tonumber(a), tonumber(b), tonumber(passo) do
		table.insert(tempos, x)
	end
else
	for v in string.gmatch(quando, "[^,]+") do
		table.insert(tempos, tonumber(v))
	end
end
local opcoes = { Cores = Config.Efeitos[id].Cores[paleta].Lista }
local camera = workspace.CurrentCamera
camera.CFrame = CFrame.lookAt(Vector3.new(c[1], c[2], c[3]), Vector3.new(c[4], c[5], c[6]))
if anda ~= "" then
	quem.HumanoidRootPart.AssemblyLinearVelocity = Vector3.new(0, 0, -tonumber(anda))
end
if Config.Efeitos[id].Tipo == "Aura" then
	Tocador.veste(quem, id, opcoes, true)
else
	Tocador.toca(id, quem, { p = opcoes, meu = true, alvo = alvo and alvo.HumanoidRootPart.Position })
end
local t, i = 0, 1
while i <= #tempos do
	if t >= tempos[i] - 1e-6 then
		local r = quem.HumanoidRootPart.Position * Vector3.new(1, 0, 1)
		local olho, mira, fov = Vector3.new(c[1], c[2], c[3]) + r, Vector3.new(c[4], c[5], c[6]) + r, c[7]
		if camera.CameraType == Enum.CameraType.Scriptable then
			olho, mira, fov = camera.CFrame.Position, camera.CFrame.Position + camera.CFrame.LookVector * 10, camera.FieldOfView
		else
			local cf = CFrame.lookAt(olho, mira)
			camera.CFrame = cf
		end
		LAB.foto(string.format("%s_%05.2f", id, tempos[i]), olho, mira, fov)
		i += 1
	end
	LAB.quadro(1 / 60)
	t += 1 / 60
end
print("PICO " .. LAB.pico)
