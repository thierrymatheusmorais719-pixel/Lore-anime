-- Testes do Gear 5 novo: cena sem título, física da nuvem e do cabelo, os cinco golpes e o clique (desenho e dano).
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local M = RS.Modules
local GameConfig, PowerConfig = require(M.GameConfig), require(M.PowerConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Dono", 977)
SIM.run(2)
SIM.setupClient(p, 1600, 900)
local body = SIM.makeR6(1)
body.Name = "Dono"
if p.Character then p.Character:Destroy() end
body.Parent = workspace
p.Character = body
body:PivotTo(CFrame.new(3000, 203, 3000))
body:FindFirstChildOfClass("Humanoid").Health = 100
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
SIM.frames(200)
DM.givePower(p, "MolaRubra") DM.equipPower(p, "MolaRubra")
SIM.frames(400)
local fx, cam = workspace:FindFirstChild("LocalFx"), workspace.CurrentCamera
cam.CFrame = CFrame.lookAt(V(3000, 210, 3024), V(3000, 203, 3000))
local Nuvem, Lutas, Cena = require(M.NuvemGear5), require(M.Lutas), require(M.CenaGear5)
local fire = RS.Remotes.PowerEffect
local function texts() -- textos grandes visíveis no meio da tela
	local list = {}
	for _, d in ipairs(p.PlayerGui:GetDescendants()) do
		if d:IsA("TextLabel") and string.find(string.lower(d.Text or ""), "gear") and d.Visible then
			local up, seen = d, true
			while up and up ~= p.PlayerGui do if (up:IsA("GuiObject") and not up.Visible) or (up:IsA("ScreenGui") and not up.Enabled) then seen = false end up = up.Parent end
			if seen then list[d] = true end
		end
	end
	return list
end
print("== A CENA")
local before = texts()
local rest = #fx:GetDescendants()
p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + 150)
p:SetAttribute("Awakened", true)
fire:FireClient(p, p, "MolaRubra", "Awaken", body:GetPivot().Position)
local title, peak, swap, at = false, 0, nil, 0
for f = 1, 126 do
	SIM.frames(4) at += 4 / 60
	for d in pairs(texts()) do if not before[d] then title = true end end
	peak = math.max(peak, #fx:GetDescendants() - rest)
	if not swap and Nuvem.has(body) then swap = at end
end
check(not title, "nenhum título aparece na tela")
check(swap ~= nil and math.abs(swap - GameConfig.Awakening.Gear5Swap) < 0.3, "a roupa e a nuvem entram na hora do estouro", swap)
check(peak < 1200, "a cena não passa de 1200 objetos", peak)
local shots = Cena.shots(CFrame.new(0, 3, 0))
local order = shots[#shots].At <= Cena.Time + 0.01
for i = 2, #shots do order = order and shots[i].At > shots[i - 1].At end
check(order, "a câmera segue a ordem e acaba junto com a cena")
SIM.frames(300)
check(#fx:GetDescendants() <= rest + 2, "a cena não deixa peça", #fx:GetDescendants() - rest)
print("== A NUVEM E O CABELO")
local Ani = require(M.AnimationSystem.R6AnimationController)
Ani.detach(body)
local function where(i) return body.Torso.CFrame:PointToObjectSpace(Nuvem.points(body)[i]) end
local last = Nuvem.Half * 2
SIM.frames(240)
local still, sway = where(last), 0
for _ = 1, 60 do SIM.frames(2) sway = math.max(sway, (where(last) - still).Magnitude) end
check(sway > 0.03 and sway < 1.2, "parado, ela balança de leve", sway)
local calm = where(last)
for _ = 1, 60 do body:PivotTo(body:GetPivot() + V(0, 0, -0.4)) SIM.frames(1) end
local run, nape = where(last), where(Nuvem.Half)
check(run.Z - calm.Z > 0.6 and run.Z - calm.Z < 3, "correndo, a ponta fica para trás", run.Z - calm.Z)
check(nape.Z < 2.4, "e a parte da nuca continua junto do pescoço", nape.Z)
local over = 0
for _ = 1, 40 do SIM.frames(1) over = math.min(over, where(last).Z - calm.Z) end
check(over < -0.05, "quando ele freia, ela passa do ponto e volta", over)
SIM.frames(200)
for _ = 1, 24 do body:PivotTo(body:GetPivot() - V(0, 0.6, 0)) SIM.frames(1) end
check(where(last).Y - calm.Y > 0.5, "caindo, ela sobe", where(last).Y - calm.Y)
SIM.frames(200)
local worst, inside, broken = 0, false, false
for i = 1, 200 do
	body:PivotTo(body:GetPivot() * CFrame.Angles(0, 0.12, 0) + V(math.sin(i) * 0.7, 0, math.cos(i * 1.3) * 0.7)) SIM.frames(1)
	local list = Nuvem.points(body)
	for k = 1, last do
		worst = math.max(worst, (list[k] - list[k - 1]).Magnitude)
		if list[k] ~= list[k] then broken = true end
		local q = body.Torso.CFrame:PointToObjectSpace(list[k])
		if math.abs(q.X) < 0.8 and math.abs(q.Z) < 0.4 and math.abs(q.Y) < 1 then inside = true end
	end
end
check(worst < 2.4 and not broken, "girando e pulando ela não rasga", worst)
check(not inside, "nem atravessa o tronco")
body:PivotTo(CFrame.new(3400, 203, 3000)) SIM.frames(2)
check((Nuvem.points(body)[last] - body.Torso.Position).Magnitude < 6, "no teleporte ela vai junto", (Nuvem.points(body)[last] - body.Torso.Position).Magnitude)
body:PivotTo(CFrame.new(3000, 203, 3000)) SIM.frames(200)
local lock = body.NuvemGear5:FindFirstChild("NikaMecha1") or body.NuvemGear5:FindFirstChild("NikaMecha2")
local weld = lock and lock:FindFirstChildOfClass("Weld")
local c0 = weld and weld.C0
for _ = 1, 40 do body:PivotTo(body:GetPivot() + V(0, 0, -0.5)) SIM.frames(1) end
check(weld and (weld.C0.UpVector - c0.UpVector).Magnitude > 0.1, "a mecha do cabelo tomba para trás quando ele corre", weld and (weld.C0.UpVector - c0.UpVector).Magnitude)
print("== OS GOLPES (desenho)")
body:PivotTo(CFrame.new(3000, 203, 3000))
Ani.attach(body, p, true)
local Pose = require(M.PosePoderes)
for _, slot in ipairs({ "Z", "X", "C", "V", "F" }) do
	local a = PowerConfig.slot("MolaRubra", slot, true)
	SIM.frames(1000)
	local n0, most = #fx:GetDescendants(), 0
	local errors = #SIM.errors
	local at0 = body:GetPivot().Position
	fire:FireClient(p, p, "MolaRubra", a.Id, if a.Shape == "Burst" then at0 + V(0, 0, -a.Range) else at0, V(0, 0, -1), if a.Shape == "Shield" then a.Duration else a.Size, a.CastTime)
	for f = 1, 100 do
		if slot == "F" and f == 60 then fire:FireClient(p, p, "MolaRubra", a.Id, at0, V(0, 0, -1), "quebra", a.Size) end
		SIM.frames(4)
		most = math.max(most, #fx:GetDescendants() - n0)
	end
	check(most > 12 and most < 1500, slot .. " " .. a.Name .. ": aparece e cabe no limite de peças", most)
	SIM.frames(900)
	check(#fx:GetDescendants() <= n0 + 2 and #SIM.errors == errors, slot .. ": não deixa peça nem erro", #fx:GetDescendants() - n0)
	check(Pose.get("MolaRubra", a.Id, a.CastTime, { Hits = a.Hits, Interval = a.Interval }) ~= nil, slot .. ": tem pose própria")
end
local Nika = require(M.VfxNika)
check(Nika.awake(body), "o clique sabe que ele está no Gear 5")
for step = 1, 5 do Nika.blow(body, body:GetPivot().Position, V(0, 0, -1), step) SIM.frames(30) end
SIM.frames(300)
p:SetAttribute("Awakened", false) SIM.frames(60)
check(not Nuvem.has(body) and not Nika.awake(body), "acabou o Despertar: nuvem e golpes brancos somem")
print("RESULTADO NIKA: " .. ok .. " OK, " .. bad .. " FALHAS, " .. #SIM.errors .. " erros de script")
for i = 1, math.min(6, #SIM.errors) do print("  ERRO " .. tostring(SIM.errors[i])) end
