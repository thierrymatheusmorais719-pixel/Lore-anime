-- Testes do SUKUNA, tecla G: Dismantle Duplo (sukuna_sigma_slash.blend), com servidor REAL e cliente REAL no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Dono", 976)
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
DM.givePower(p, "Ruptura") DM.equipPower(p, "Ruptura")
SIM.frames(1500)
local EAST = V(1, 0, 0)
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function frames(n, from) for _ = 1, n do workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + (from or V(-9, 5, -12)), root.Position) SIM.frames(1) end end
local Sukuna = require(RS.Modules.VfxSukuna)
local Library, Hero, Audio = require(RS.Modules.AnimationSystem.ProceduralPoseLibrary), require(RS.Modules.HeroMoves), require(RS.Modules.Audio)
local folder = require(RS.Modules.Vfx).kit.folder()
local played, heard = {}, {}
local clip, sound = Hero.clip, Audio.play
Hero.clip = function(model, names, ...) table.insert(played, if type(names) == "table" then names[1] else names) return clip(model, names, ...) end
Audio.play = function(name, ...) heard[name] = (heard[name] or 0) + 1 return sound(name, ...) end

local rows = (require(SSS.Combat.ArtesGuerra) :: any).Targets
local foes = {}
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 and not string.find(m:GetAttribute("EnemyId") or "Boss", "Boss") then table.insert(foes, r) end
end
local function near(d, n) -- vai para perto do inimigo n
	local r = foes[n or 1]
	SIM.teleport(p, r.Position - EAST * d)
	root.CFrame = CFrame.lookAt(root.Position, V(r.Position.X, root.Position.Y, r.Position.Z))
	SIM.frames(2)
	local foe
	for _, f in ipairs(rows.around(p, r.Position, 3)) do if f.root == r then foe = f end end
	if foe then foe.health = 1e9 end
	return r, foe
end

print("FICHA")
local tech = GameConfig.CorteDuplo
local clip2 = Library.Clips.SukunaDuplo
check(clip2 ~= nil and math.abs(clip2.Time - 154 / 60) < 0.01 and clip2.Count == 154, "a animação do arquivo entrou inteira", clip2 and clip2.Time)
local listed = false
for _, t in ipairs(GameConfig.getPower("Ruptura").Techniques or {}) do listed = listed or t.Id == tech.Id end
check(listed, "o golpe está no Sukuna")
check(tech.Cuts[1].At < tech.Cuts[2].At and tech.Cuts[2].At < tech.Duration and tech.Duration < clip2.Time, "os cortes cabem na animação")
local sum = 0
for _, cut in ipairs(tech.Cuts) do sum += cut.Damage end
check(sum == tech.DamageMultiplier, "o dano mostrado é a soma dos cortes", sum)

print("GOLPE")
SIM.run(6) -- fôlego cheio
local r, foe = near(20)
local spot = r.CFrame
local slashes, releases, fire2 = 0, 0, Sukuna.fire
local seen: { [any]: boolean } = {}
local life, hits, steps, held, icon = foe.health, {}, foe.health, 0, false
for _, d in ipairs(p.PlayerGui:GetDescendants()) do if d:IsA("TextLabel") and d.Text == tech.Label then icon = true end end
check(icon, "o botão aparece na tela", tech.Label)
fire("TechniqueRequest", tech.Id, EAST)
for i = 1, 60 * 3 do
	r.CFrame = spot
	SIM.frames(1)
	if foe.health < steps then table.insert(hits, i / 60) steps = foe.health end
	if root.Anchored then held = i / 60 end
	for _, m in ipairs(folder:GetChildren()) do
		if m.Name == "SukunaPreparo" and not seen[m] then seen[m] = true slashes += 1 elseif m.Name == "SukunaSolta" then releases += 1 end
	end
end
check(#hits == 2, "o mesmo inimigo leva os dois cortes", #hits)
check(hits[1] and math.abs(hits[1] - tech.Cuts[1].At) < 0.1 and hits[2] and math.abs(hits[2] - tech.Cuts[2].At) < 0.1, "cada dano sai na hora do corte da animação", table.concat(hits, " "))
check(math.abs(held - tech.Duration) < 0.15, "o corpo fica firme até o fim e é solto", held)
check(table.find(played, "SukunaDuplo") ~= nil, "toca a animação do arquivo", table.concat(played, " "))
check(slashes >= 3 and releases > 0, "os cortes e o estouro do arquivo dele aparecem", slashes .. " / " .. releases)
check((heard.Lamina or 0) >= 1 and (heard.SusanooCorte or 0) >= 1, "som em cada corte")
local after = foe.health
fire("TechniqueRequest", tech.Id, EAST) SIM.run(1)
check(foe.health == after and not root.Anchored, "a recarga segura o segundo pedido")

print("ALCANCE")
local function try(place, dir) -- inimigo parado em `place` (a partir de quem usa); quantos cortes ele leva
	SIM.run(tech.Cooldown + 1)
	r, foe = near(20)
	foe.health = 1e9
	SIM.teleport(p, r.Position - place) SIM.frames(2)
	local stay, n, last = r.CFrame, 0, 1e9
	fire("TechniqueRequest", tech.Id, dir)
	for _ = 1, 150 do
		r.CFrame = stay
		SIM.frames(1)
		if foe.health < last then n += 1 last = foe.health end
	end
	return n
end
check(try(V(52, 0, 0), EAST) == 1, "longe e reto: só o primeiro corte alcança")
check(try(V(8, 0, 20), EAST) == 1, "perto e de lado: só o segundo, que é largo")
check(try(V(-20, 0, 0), EAST) == 0, "atrás dele não pega")
check(try(V(90, 0, 0), EAST) == 0, "além do alcance não pega")

print("INTERROMPIDO")
SIM.run(tech.Cooldown + 1)
r, foe = near(20)
foe.health = 1e9
spot = r.CFrame
fire("TechniqueRequest", tech.Id, EAST)
for i = 1, 150 do
	r.CFrame = spot
	SIM.frames(1)
	if i == 60 then DM.givePower(p, "Umbral") p:SetAttribute("EquippedPower", "Umbral") DM.equipPower(p, "Umbral") end
end
local lost = 1e9 - foe.health
check(lost > 0, "o primeiro corte já tinha saído", lost)
SIM.run(3)
check(1e9 - foe.health == lost, "trocou de personagem no meio: o segundo corte não sai")
SIM.run(25)
check(Sukuna.count() == 0, "nenhuma peça sobra", Sukuna.count())
check(#SIM.errors == 0, "nenhum erro de script", SIM.errors[1])
print(string.format("RESULT %d OK, %d falhas", ok, bad))
