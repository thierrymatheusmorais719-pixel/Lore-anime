-- Testes do estrago dos golpes de gigante (VfxDestroco e Crateras.trample) no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local RS = game:GetService("ReplicatedStorage")
local V = Vector3.new
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(1)
local p = SIM.addPlayer("Peso", 912)
SIM.run(1)
SIM.setupClient(p, 1600, 900)
local D = require(RS.Modules.VfxDestroco)
local kit = require(RS.Modules.Vfx).kit
local folder: any = kit.folder()
if not folder then
	folder = Instance.new("Folder")
	folder.Parent = workspace
	require(RS.Modules.Vfx).start(folder)
end
local spot = V(0, 0, 0)
local function look() workspace.CurrentCamera.CFrame = CFrame.lookAt(V(-50, 25, 40), spot) end
local function pieces()
	local n = 0
	for _, d in ipairs(folder:GetDescendants()) do n += if d:IsA("BasePart") and d.Transparency < 1 then 1 else 0 end
	return n
end
look()
SIM.frames(30)
local base = pieces()
D.smash(spot, 30, 1.2)
SIM.frames(10)
local one = pieces() - base
check(one >= 13, "um golpe solta lajes e pedaços", one)
for _ = 1, 9 do D.smash(spot, 30, 1.2) end
look()
SIM.frames(10)
local many = pieces() - base
check(many <= one * D.Most, "dez golpes seguidos não passam do limite de peças", many .. " / " .. one)
for _ = 1, 10 do look() SIM.frames(60) end
check(pieces() - base <= 0, "depois tudo some da tela", pieces() - base)
D.smash(spot, 30, 1.2)
SIM.frames(10)
check(pieces() - base >= 13, "e o próximo golpe volta a soltar pedaços", pieces() - base)

-- no servidor: poupa busca e devolve o que caiu
local Crateras = require(game:GetService("ServerScriptService").World.Crateras)
local sweeps, real = 0, Crateras.sweep
Crateras.sweep = function(...) sweeps += 1 return real(...) end
for _ = 1, 6 do Crateras.trample(V(0, 3, 0), 20) end
SIM.run(0.2)
check(sweeps == 1, "seis golpes juntos fazem uma busca só", sweeps)
SIM.run(1)
Crateras.trample(V(0, 3, 0), 20)
SIM.run(0.2)
check(sweeps == 2, "passado o descanso, busca de novo", sweeps)
Crateras.sweep = real
print(string.format("RESULTADO DESTROCO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
