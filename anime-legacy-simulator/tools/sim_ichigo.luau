-- Testes do ICHIGO com os arquivos do dono do jogo: servidor REAL e cliente REAL no simulador (Getsuga, Scream, Cero, a cena do Bankai, as espadas e a limpeza).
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
	if s.Name == "ClientController" or s.Name == "AuraClient" then SIM.runScript(s) end
end
local char = p.Character
local root = char.HumanoidRootPart
for name, at in pairs({ RightHand = V(1.5, -1, 0), Head = V(0, 1.5, 0), Torso = V(0, 0, 0), ["Left Arm"] = V(-1.5, 0, 0), ["Right Arm"] = V(1.5, 0, 0), ["Left Leg"] = V(-0.5, -2, 0), ["Right Leg"] = V(0.5, -2, 0) }) do -- o boneco do teste é R15: ganha os membros do R6
	if not char:FindFirstChild(name) then
		local limb = Instance.new("Part")
		limb.Name, limb.Size = name, if name == "Torso" then V(2, 2, 1) elseif name == "Head" then V(1.2, 1.2, 1.2) else V(1, 2, 1)
		limb.CFrame, limb.Parent = root.CFrame * CFrame.new(at), char
	end
end
DM.givePower(p, "Umbral") DM.equipPower(p, "Umbral")
SIM.frames(1500)
local EAST = V(1, 0, 0)
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function frames(n, from) for _ = 1, n do workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + (from or V(-9, 5, -12)), root.Position) SIM.frames(1) end end
local kit = PowerConfig.kit("Umbral")
local Dados, Arquivo, Ichigo, Cena = require(RS.Modules.IchigoDados), require(RS.Modules.VfxArquivo), require(RS.Modules.VfxIchigo), require(RS.Modules.CenaBankai)
local Library, Hero, Audio, Espada = require(RS.Modules.AnimationSystem.ProceduralPoseLibrary), require(RS.Modules.HeroMoves), require(RS.Modules.Audio), require(RS.Modules.Espada)
local folder = require(RS.Modules.Vfx).kit.folder()
local played, heard = {}, {}
local clip, sound = Hero.clip, Audio.play
Hero.clip = function(model, names, ...) table.insert(played, if type(names) == "table" then names[1] else names) return clip(model, names, ...) end
Audio.play = function(name, ...) heard[name] = (heard[name] or 0) + 1 return sound(name, ...) end

print("ARQUIVOS")
local lost, on = {}, 0
for _, n in ipairs({ "Getsuga", "Scream", "Cero", "Carga", "Bankai" }) do
	local m = RS.Modelos:FindFirstChild("Ichigo" .. n)
	if not m then table.insert(lost, n) else
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Beam") then
				if (d.Texture or "") == "" then table.insert(lost, n .. " " .. d.Name .. " sem imagem") end
				on += if d.Enabled then 1 else 0
			end
		end
		for _, list in ipairs({ Dados[n].malhas or {}, Dados[n].faixas, Dados[n].particulas }) do
			for id in pairs(list) do if not m:FindFirstChild(id, true) then table.insert(lost, n .. " " .. id) end end
		end
	end
end
check(#lost == 0 and on == 0, "toda peça dos dados existe no modelo, com imagem e desligada", table.concat(lost, ", ") .. " / " .. on)
for _, n in ipairs({ "Golpe", "Selada", "Bankai" }) do check(RS.Modelos.IchigoEspadas:FindFirstChild(n) ~= nil and #Dados.espadas[n] > 0, "espada " .. n) end
check(Library.Clips.IchigoBankai and math.abs(Library.Clips.IchigoBankai.Time - GameConfig.Awakening.BankaiScene) < 0.02 and math.abs(Dados.Bankai.dura - Library.Clips.IchigoBankai.Time) < 0.02, "a cena, o corpo e o servidor têm a mesma duração")
local names = {}
for _, list in ipairs({ kit.Abilities, kit.Awake }) do for _, a in ipairs(list) do table.insert(names, a.Slot .. "=" .. a.Name) end end
print("     " .. table.concat(names, ", "))
check(#kit.Abilities == 5 and #kit.Awake == 5, "nenhuma tecla ficou vazia")
check(not table.concat(names):find("Barrage") and not table.concat(names):find("Spiritual") and not table.concat(names):find("Final"), "os golpes antigos saíram")
check(Espada.has(char) and char.Katana:FindFirstChild("Lamina") ~= nil and char.Katana:FindFirstChild("Cabo") == nil, "a espada da mão é a do arquivo")

local rows = (require(SSS.Combat.ArtesGuerra) :: any).Targets
local function near(d)
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and not string.find(m:GetAttribute("EnemyId") or "Boss", "Boss") and h.MaxHealth > 50 then
			SIM.teleport(p, r.Position - EAST * d)
			root.CFrame = CFrame.lookAt(root.Position, V(r.Position.X, root.Position.Y, r.Position.Z))
			SIM.frames(2)
			local list = rows.around(p, r.Position, 3)
			if #list > 0 and list[1].model == m then list[1].health = 1e9 return m, r, list[1] end
		end
	end
	return nil
end
local function mold(name) -- cópias deste efeito à vista
	local n = 0
	for _, m in ipairs(folder:GetChildren()) do if m.Name == name then n += 1 end end
	return n
end
local function lit() -- faixas, emissores e malhas acesos agora
	local n = 0
	for _, m in ipairs(folder:GetChildren()) do
		if m.Name:match("^Ichigo") then
			for _, d in ipairs(m:GetDescendants()) do
				if (d:IsA("ParticleEmitter") or d:IsA("Beam")) and d.Enabled then n += 1 elseif d:IsA("BasePart") and d.Transparency < 0.99 then n += 1 elseif d:IsA("Decal") and d.Transparency < 0.99 then n += 1 end
			end
		end
	end
	return n
end

print("GOLPES")
local awake = false
local function use(a, d, time, side)
	SIM.run(1)
	char.Humanoid.Health = char.Humanoid.MaxHealth
	p:SetAttribute("Stamina", 100)
	p:SetAttribute("Awakened", awake)
	a.Cooldown = 1
	local m, r, foe = near(d)
	check(m ~= nil, "há um inimigo a " .. d)
	r.Anchored = true
	if side then r.CFrame += V(0, 0, side) end
	played = {}
	local n, first, last, seen, most = #SIM.messages(p, "DamageIndicator"), nil, nil, {}, 0
	local count, fixed, hidden = 0, 0, 0
	
	p:SetAttribute("Awakened", awake)
	fire("TechniqueRequest", a.Id, EAST)
	for i = 1, math.round(time * 60) do
		if (p:GetAttribute("Awakened") == true) ~= awake then p:SetAttribute("Awakened", awake) end -- no Roblox, repetir o mesmo valor não avisa ninguém
		if side then r.CFrame = CFrame.new(root.Position + V(40, 0, side)) end -- o inimigo do teste anda sozinho: fica fora da linha
		frames(1, V(-20, 9, -14))
		for _, x in ipairs({ "IchigoGetsuga", "IchigoScream", "IchigoCero", "IchigoCarga" }) do if mold(x) > 0 then seen[x] = true end end
		if char:FindFirstChild("EspadaDaCena") then seen.Espada = true if char.Katana.Lamina.Transparency == 1 then hidden += 1 end end
		most = math.max(most, lit())
		if root.Anchored then fixed = i / 60 end
		local now = #SIM.messages(p, "DamageIndicator") - n
		if now > count then count = now last = i / 60 first = first or last end
	end
	r.Anchored = false
	return if side then 1e9 - foe.health else count, first or -1, last or -1, seen, most, fixed, hidden
end
local A, B = kit.Abilities, kit.Awake
local function test(a, d, want, clipName, piece, song)
	local before = heard[song] or 0
	local n, first, last, seen, most, fixed, hidden = use(a, d, 7.4)
	print(string.format("     %s: %d acertos, de %.2f a %.2f s, parado %.2f s, %d peças acesas no pico", a.Name, n, first, last, fixed, most))
	check(n >= want, a.Name .. ": acerta " .. want .. " vez(es)", n)
	check(first >= a.CastTime - 0.05 and first <= a.CastTime + 0.4, a.Name .. ": o dano sai na marca do arquivo", first)
	check(table.find(played, clipName) ~= nil, a.Name .. ": toca " .. clipName, table.concat(played, ", "))
	check(seen[piece], a.Name .. ": mostra " .. piece)
	check((heard[song] or 0) == before + 1, a.Name .. ": toca o som do arquivo uma vez", heard[song])
	check(lit() == 0, a.Name .. ": tudo apaga no fim", lit())
	check(char:FindFirstChild("EspadaDaCena") == nil and char.Katana.Lamina.Transparency == 0, a.Name .. ": a espada volta para a mão")
	if a.Slot == "Z" then check(seen.Espada and hidden > 30, a.Name .. ": a espada do arquivo corta na mão esquerda", hidden) end
	if a.Slot == "V" then check(seen.IchigoCarga, a.Name .. ": a carga aparece na frente do rosto") end
end
-- sem a Bankai: golpes próprios, azuis; o grito e o Cero não existem aqui
local function base(a, d, want, whole)
	local n, first, last, seen, _, fixed = use(a, d, whole)
	print(string.format("     %s: %d acertos, de %.2f a %.2f s, parado %.2f s", a.Name, n, first, last, fixed))
	check(n >= want, a.Name .. ": acerta " .. want .. " vez(es)", n)
	if a.CastTime > 0.2 then check(first >= a.CastTime - 0.05 and first <= a.CastTime + 0.6, a.Name .. ": o dano sai na hora da pancada", first) end
	check(next(seen) == nil, a.Name .. ": não usa nada da Bankai")
	check(char.Katana.Lamina.Transparency == 0, a.Name .. ": a espada continua na mão")
	local left = 0
	for _, x in ipairs(folder:GetChildren()) do if x:IsA("BasePart") and string.find(x.Name, "Getsuga") and x.Transparency < 0.99 and x.Position.Y > -100 then left += 1 end end
	check(left == 0, a.Name .. ": a lua some no fim", left)
end
for _, a in ipairs(A) do check(a.Name ~= "Scream" and a.Name ~= "Cero", "sem a Bankai: " .. a.Slot .. " não é grito nem Cero") end
check(B[2].Name == "Scream" and B[4].Name == "Cero", "na Bankai o grito e o Cero continuam")
base(A[1], 25, 1, 3)
base(A[2], 7, 6, 4)
check(table.find(played, "ZangetsuGiro") ~= nil, "combo: toca a animação do arquivo do dono", table.concat(played, ", "))
base(A[3], 15, 1, 2.5)
base(A[4], 60, 1, 5)
check(use(A[4], 40, 5, 40) == 0, "Getsuga gigante: quem está fora da linha não leva")
do -- a guarda só devolve se alguém bater nela (os inimigos do mapa podem bater durante o teste)
	local was = #SIM.messages(p, "PowerEffect")
	local n, back = use(A[5], 6, 2.5), false
	for k, m in ipairs(SIM.messages(p, "PowerEffect")) do
		if k > was then for _, v in pairs(m) do back = back or v == "quebra" end end
	end
	check(n == 0 or back, "guarda: só machuca quando devolve um golpe", n)
end
awake = true
test(B[1], 25, 1, "IchigoGetsuga", "IchigoGetsuga", "IchigoGetsuga")
test(B[2], 9, 10, "IchigoScream", "IchigoScream", "IchigoScream")
test(B[4], 60, 10, "IchigoCero", "IchigoCero", "IchigoCero")
awake = false
p:SetAttribute("Awakened", false)
SIM.run(2)

print("BANKAI")
local Cine = require(RS.Modules.CameraCine)
local shots, real = nil, Cine.play
Cine.play = function(list, time) shots = { list = list, time = time } return real(list, time) end
local gui = p.PlayerGui
local function texts() -- tudo o que está escrito e à vista
	local list = {}
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("TextLabel") and d.Visible and (d.TextTransparency or 0) < 1 then list[d.Text or ""] = true end
	end
	return list
end
near(12)
local foeWas = texts()
fire("AttackRequest", nil)
for _ = 1, 400 do -- enche a energia batendo
	if (p:GetAttribute("Energy") or 0) >= GameConfig.Awakening.MaxEnergy then break end
	local m = near(4)
	fire("AttackRequest", m)
	SIM.frames(24)
end
check((p:GetAttribute("Energy") or 0) >= 100, "a energia encheu", p:GetAttribute("Energy"))
SIM.run(1)
played = {}
root.CFrame = CFrame.lookAt(root.Position, root.Position + EAST)
local close = near(8)
workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + V(-9, 5, 0), root.Position)
SIM.frames(1)
fire("AwakenRequest")
SIM.frames(1)
check(p:GetAttribute("Awakened") == true, "despertou")
check(played[1] == "IchigoBankai", "o corpo faz a cena do arquivo", table.concat(played, ", "))
check(shots ~= nil and math.abs(shots.time - 9.92) < 0.02, "a câmera do arquivo liga")
local titles, aura, sword1, sword2, together, moved, glow, still, peak = {}, 0, 0, 0, 0, 0, 0, 0, 0
local spot = root.Position
local hp = char.Humanoid.Health
for i = 1, 594 do
	SIM.frames(1)
	for t in pairs(texts()) do if (t:upper():find("BANKAI") or t:upper():find("DESPERT") or t:find("dano x")) and not foeWas[t] then titles[t] = true end end
	if root.Anchored then still += 1 end
	if i == 100 then check(close.HumanoidRootPart.LocalTransparencyModifier == 1, "o inimigo da frente não tapa a câmera") end
	moved = math.max(moved, (root.Position - spot).Magnitude)
	local n = 0
	for _, d in ipairs(char:GetChildren()) do if d.Name == "EspadaDaCena" then n += 1 end end
	if n > 1 then together += 1 end
	if n == 1 then if i < 200 then sword1 += 1 elseif i > 215 then sword2 += 1 end end
	peak = math.max(peak, lit())
	if char:FindFirstChild("FormaDesperta") and char.FormaDesperta.Enabled then glow += 1 end
	if folder:FindFirstChild("Aura", true) then aura += 1 end
end
local said = {}
for t in pairs(titles) do table.insert(said, t) end
check(#said == 0, "nenhum título na tela durante a cena", table.concat(said, " | "))
check(still >= 585 and moved < 0.1, "o corpo fica parado a cena inteira", still .. " / " .. moved)
check(sword1 > 180 and sword2 > 350 and together <= 1, "a espada selada vira a da Bankai", sword1 .. " " .. sword2 .. " " .. together)
check(peak > 30, "os efeitos da cena acendem", peak)
check(glow == 0, "o contorno do Despertar espera a cena acabar", glow)
fire("TechniqueRequest", B[1].Id, EAST)
SIM.frames(40)
check(not root.Anchored, "solta o corpo no fim")
check((close.HumanoidRootPart.LocalTransparencyModifier or 0) == 0, "e volta a aparecer no fim")
check(char:GetAttribute("EmCena") == nil and char:FindFirstChild("EspadaDaCena") == nil, "a cena se desfaz")
check(char.Katana.Lamina.MeshId == RS.Modelos.IchigoEspadas.Bankai.Lamina.MeshId and char.Katana.Lamina.Transparency == 0, "fica com a espada da Bankai na mão", char.Katana.Lamina.Transparency)
SIM.run(4)
check(lit() == 0 and mold("IchigoBankai") == 0, "os efeitos da cena foram embora", lit())
check(p:GetAttribute("Awakened") == true, "o Despertar continua depois da cena")
SIM.run(GameConfig.awakenTime("Umbral"))
check(not p:GetAttribute("Awakened"), "o Despertar acaba")
SIM.run(1)
check(char.Katana.Lamina.ClassName == "Part", "a espada volta a ser a selada", char.Katana.Lamina.ClassName)

print("CÂMERA")
local body = CFrame.lookAt(V(10, 5, 20), V(11, 5, 20))
local list, worst = Cena.shots(body), 0
for f = 0, 594 do
	local t = f / 60
	local a = list[1]
	for _, s in ipairs(list) do if t >= s.At then a = s end end
	local n = table.find(list, a)
	local eye, look, fov, roll = a.Move(math.clamp((t - a.At) / math.max(0.01, (list[n + 1] or a).At - a.At), 0, 1))
	local got = CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, math.rad(roll))
	local want, wide = Cena.lens(t)
	want = body * want
	worst = math.max(worst, (got.Position - want.Position).Magnitude, (got.LookVector - want.LookVector).Magnitude * 10, (got.UpVector - want.UpVector).Magnitude * 10, math.abs(fov - wide))
end
check(worst < 0.1, "a câmera segue a do arquivo em todos os quadros", worst)
SIM.run(30)
check(Arquivo.count() == 0, "as peças guardadas são apagadas quando ninguém usa", Arquivo.count())
print(string.format("RESULT %d OK, %d falhas", ok, bad))
