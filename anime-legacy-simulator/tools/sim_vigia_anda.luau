-- Testes do corpo do Vigia da Tempestade em campo (só cliente): passos, pés no chão, ladeira, giro, o jogador no peito, e quem chega depois.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V, CF = Vector3.new, CFrame.new
local M = game:GetService("ReplicatedStorage").Modules
SIM.groundPlanes = { { y = 0, center = V(0, 0, 0), radius = 9000 } }
local p = SIM.addPlayer("Dono", 981)
SIM.setupClient(p, 1600, 900)
workspace.CurrentCamera.CFrame = CF(0, 60, 200)
local fx = Instance.new("Folder")
fx.Name = "LocalFx"
fx.Parent = workspace
require(M.Vfx).start(fx)
local Vigia, Cliente, HeroMoves = require(M.VigiaAlado), require(M.VigiaCliente), require(M.HeroMoves)
local me = SIM.makeR6(1)
me.Name = "Dono"
me.Parent = workspace
me:PivotTo(CF(0, 3, 0))
me.Humanoid.MaxHealth, me.Humanoid.Health = 100, 100
p.Character = me
local root = me.HumanoidRootPart
task.spawn(Vigia.preload)
SIM.frames(240)
local steps, lift = 0, 0
Cliente.start({ lift = function(n) lift = n end, sound = function() end, rest = function() end, face = function() end, step = function() steps += 1 end })
p:SetAttribute("VigiaUntil", workspace:GetServerTimeNow() + 150) -- como se tivesse acabado de entrar no servidor: só o atributo, sem o golpe
SIM.frames(150)
check(Vigia.active(me), "quem só recebe o atributo também vê o gigante")
check(lift > 100 and lift < 120, "a câmera sobe para o alto do gigante", lift)
local function part(name) return workspace:FindFirstChild("Vigia", true):FindFirstChild(name) end
local function sole(n) local f = part(n) return f.Position.Y - f.Size.Y / 2, f.Position.Z end
-- quanto a coxa passa para fora do pano da saia (medidas da escultura; o pano fica a 0,66 do osso)
local crossed, worst = 0, ""
local made = require(RS.Modules.SeaMesh).pieces("Vigia")
local function skirt(when)
	for _, flap in ipairs({ "DAba", "EAba", "DLado", "ELado", "DRabo", "ERabo" }) do
		local piece = made[flap]
		local out = V(piece.joint.X, 0, piece.joint.Z).Unit
		for _, m in ipairs({ "D", "E" }) do
			local thigh, leg, knee = part(m .. "Coxa"), made[m .. "Coxa"], made[m .. "Canela"].joint
			for k = 3, 10 do
				local spot = thigh.CFrame * ((leg.joint:Lerp(knee, k / 10) - leg.center) * Vigia.Scale)
				local r = part(flap).CFrame:PointToObjectSpace(spot) / Vigia.Scale + piece.center - piece.joint
				local side = math.abs(r:Dot(V(-out.Z, 0, out.X)))
				if side < 0.45 and r.Y < -0.4 and r.Y > -2.2 then
					local over = r:Dot(out) * math.cos(math.rad(11)) + r.Y * math.sin(math.rad(11)) + 0.6
					if over > crossed then crossed, worst = over, when .. " " .. flap .. " " .. m .. " " .. k end
				end
			end
		end
	end
end
skirt("parado")
print("ANDANDO")
local Artes, Cine = require(M.VigiaArtes), require(M.CameraCine)
local treads, shaken, tread, tremor = 0, 0, Artes.tread, Cine.shake
Artes.tread = function(...) treads += 1 tread(...) end
Cine.shake = function(power, time) shaken = math.max(shaken, power) tremor(power, time) end
steps = 0
root.CFrame = CF(0, 3, 0)
SIM.frames(120)
local slip, sunk, high, last, planted = 0, 0, 0, {}, 0
for f = 1, 480 do -- 8 s a 20 studs/s
	root.CFrame = root.CFrame + V(0, 0, -20 / 60)
	SIM.frames(1)
	if f % 4 == 0 then skirt("andando") end
	for _, n in ipairs({ "DGarra", "EGarra" }) do
		local y, z = sole(n)
		sunk, high = math.min(sunk, y), math.max(high, y)
		if f > 90 and last[n] and y < 0.02 and last[n].y < 0.02 then -- só com a sola encostada: subindo ou pousando ela já anda com a perna
			slip = math.max(slip, math.abs(z - last[n].z) * 60)
			planted += 1
		end
		last[n] = { z = z, y = y }
	end
end
print(string.format("  medidas: sola mais funda %.1f, mais alta %.1f, deslize %.1f studs/s (corpo a 20), %d passos, %d quadros de apoio", sunk, high, slip, steps, planted))
check(crossed < 0.12, "a perna não atravessa a saia: a coxa fica sempre atrás do pano", crossed .. " " .. worst)
check(steps >= 3 and steps <= 8, "dá passos de gigante", steps)
check(treads == steps and shaken > 0.6, "cada passo racha e queima o chão, e quem está na testa dele sente", treads .. " / " .. shaken)
check(sunk > -2 and high > 8, "levanta os pés e não afunda no chão", sunk .. " / " .. high)
check(planted > 200 and slip < 3, "o pé que pisa não desliza", slip)
check(((part("Tronco").Position - root.Position) * V(1, 0, 1)).Magnitude < 40, "o gigante acompanha o dono", ((part("Tronco").Position - root.Position) * V(1, 0, 1)).Magnitude)
local _, cfs = __MOCK_SOLVE(me)
check((cfs[me.Torso].Position - Vigia.core(me)).Magnitude < 12, "o jogador continua na testa", (cfs[me.Torso].Position - Vigia.core(me)).Magnitude)
HeroMoves.play(me, function() return {} end, 0.4, true)
HeroMoves.stop(me)
SIM.frames(40)
_, cfs = __MOCK_SOLVE(me)
check((cfs[me.Torso].Position - Vigia.core(me)).Magnitude < 12, "outro golpe não derruba o jogador da testa")
root.CFrame = CFrame.lookAt(root.Position, root.Position + V(10, 0, 0))
SIM.frames(240)
check(part("Tronco").CFrame.LookVector.X > 0.9, "vira para onde o dono vira", part("Tronco").CFrame.LookVector.X)
print("LADEIRA")
local c = root.Position
SIM.groundPlanes = { { y = 6, center = V(c.X, 0, c.Z + 30), radius = 22 }, { y = 0, center = V(0, 0, 0), radius = 9000 } } -- o pé direito (sul) em cima de um degrau de 6 studs
SIM.frames(120)
local d, e = sole("DGarra"), sole("EGarra")
check(math.abs(d - 6) < 1.5 and math.abs(e) < 2.5, "cada pé pisa na altura do seu chão", d .. " / " .. e)
print("CORTES")
SIM.groundPlanes = { { y = 0, center = V(0, 0, 0), radius = 9000 } }
SIM.frames(90)
local far, deep = {}, {}
for step = 1, 3 do
	Vigia.slash(me, step, V(1, 0, 0), 0.62, function(_, tip) far[step], deep[step] = tip.X - root.Position.X, tip.Y end)
	SIM.frames(75)
	print(string.format("  corte %d: ponta a %.0f studs, altura %.0f", step, far[step] or -1, deep[step] or -1))
	check(far[step] and far[step] > 88 and far[step] < 165 and math.abs(deep[step]) < 17, "corte " .. step .. ": a lâmina desce até o chão, na frente", (far[step] or 0) .. " / " .. (deep[step] or 0))
end
print("FIM")
local rest = #workspace:GetDescendants()
p:SetAttribute("VigiaUntil", 0)
SIM.frames(240)
check(workspace:FindFirstChild("Vigia", true) == nil and lift == 0 and #workspace:GetDescendants() < rest, "some da tela e a câmera volta")
_, cfs = __MOCK_SOLVE(me)
check((cfs[me.Torso].Position - root.Position).Magnitude < 2, "o jogador desce para o chão", (cfs[me.Torso].Position - root.Position).Magnitude)
print("SEM A MALHA (guardião de ossos)")
local real = Vigia.ready
Vigia.ready = function() return false end
p:SetAttribute("VigiaUntil", workspace:GetServerTimeNow() + 20)
SIM.frames(120)
local function skull() for _, x in ipairs(workspace:GetDescendants()) do if x.Name == "Cranio" then return x end end return nil end
check(skull() ~= nil and skull().Transparency == 0, "ele aparece no lugar do gigante")
root.CFrame = root.CFrame + V(80, 0, 0)
SIM.frames(300)
check(skull() ~= nil and ((skull().Position - root.Position) * V(1, 0, 1)).Magnitude < 20, "continua em campo e acompanha o dono", skull() and ((skull().Position - root.Position) * V(1, 0, 1)).Magnitude)
p:SetAttribute("VigiaUntil", 0)
SIM.frames(150)
check(skull() == nil, "e some quando o tempo acaba")
Vigia.ready = real
print(string.format("RESULTADO VIGIA ANDA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, x in ipairs(SIM.errors) do print("  ERRO " .. tostring(x)) end
