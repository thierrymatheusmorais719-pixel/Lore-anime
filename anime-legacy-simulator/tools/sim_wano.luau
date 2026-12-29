-- Testes do mapa de Wano (arquivo do dono do jogo): lugar, chão, blocos, escadas de mão, chegada e o desenho no cliente REAL.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_wano.luau
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local SeaConfig, T, Wano, Planta = require(RS.Modules.SeaConfig), require(RS.Modules.SeaTerrain), require(RS.Modules.Wano), require(RS.Modules.WanoPlanta)
local WATER, V = SeaConfig.Water, Vector3.new
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then ok += 1 else bad += 1 end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
print("INÍCIO")
local isle = SeaConfig.get("Wano")
local far, who = math.huge, ""
for _, other in ipairs(SeaConfig.Isles) do
	if other ~= isle then
		check((other.Center - isle.Center).Magnitude > 1500, "longe de " .. other.Name, math.floor((other.Center - isle.Center).Magnitude))
	end
end
check(isle.Center.Magnitude - isle.Radius > 5000, "longe da ilha inicial (studs do centro)", math.floor(isle.Center.Magnitude))
local sea = Instance.new("Folder")
require(SSS.World.Sea.SeaBuilder).build(isle, sea)
sea.Parent = workspace
local model = sea.Wano
local blocks = model.Colisao:GetChildren()
local visible, soft = 0, 0
for _, b in ipairs(blocks) do
	if b.Name == "Chao" then
		visible += if b.Transparency < 1 then 1 else 0
		soft += if b.CanCollide == false or not b.Anchored then 1 else 0
	end
end
check(#blocks > 1500 and #blocks < 2400 and visible == 0 and soft == 0, "blocos do chão invisíveis, presos e firmes", #blocks)
-- topo mais alto dos blocos embaixo de uma altura
local function top(x, z, under)
	local best = -1e3
	for _, b in ipairs(blocks) do
		local r = b.CFrame:PointToObjectSpace(V(isle.Center.X + x, b.Position.Y, isle.Center.Z + z))
		if math.abs(r.X) <= b.Size.X / 2 and math.abs(r.Z) <= b.Size.Z / 2 then
			local y = b.Position.Y + b.Size.Y / 2
			if y <= under then best = math.max(best, y) end
		end
	end
	return best
end
local tried, holes, worst = 0, 0, 0
for x = -481.3, 480, 24 do
	for z = -401.7, 480, 24 do
		local rise = Wano.rise(x, z)
		if rise and Wano.ring(x, z) > 12 then
			tried += 1
			local y = top(x, z, WATER + rise + 2.6)
			if y < WATER + rise - 1.5 then holes += 1; worst = math.min(worst, y - WATER - rise) end
		end
	end
end
check(tried > 700 and holes == 0, "nenhum buraco no chão (pontos / buracos)", tried .. " / " .. holes .. " / " .. worst)
-- do cais até dentro da caveira a pé
local a, last, jump = math.rad(isle.Dock), nil, 0
for d = T.shore(isle, a) - 34, T.shore(isle, a) - 150, -3 do
	local x, z = math.cos(a) * d, math.sin(a) * d
	local h = T.ground(isle, x, z)
	if last then jump = math.max(jump, math.abs(h - last)) end
	last = h
end
check(jump < 2.2, "a subida do cais é contínua", jump)
check(#model.EnemySpawns:GetChildren() == 24, "samurais", #model.EnemySpawns:GetChildren())
local ladders = Wano.ladders()
check(#ladders > 20 and #ladders < 90, "escadas de mão nos canais e no mar", #ladders)
local lost = 0
for x = -480, 480, 20 do
	for z = -480, 480, 20 do
		if Wano.ring(x, z) > 15 and not Wano.dry(x, z) then
			local best = 1e3
			for _, l in ipairs(ladders) do best = math.min(best, (l.Foot * V(1, 0, 1) - V(x, 0, z)).Magnitude) end
			lost = math.max(lost, best)
		end
	end
end
check(lost < 260, "de qualquer canal há uma escada por perto (studs)", math.floor(lost))
-- desenho
local names, n = {}, 0
for page = 1, 80 do
	local m = RS.Modules.SeaMeshes:FindFirstChild("Wano" .. page)
	if not m then break end
	for _, e in ipairs(require(m)) do names[e.Name] = e; n += 1 end
end
local missing = 0
for _, p in ipairs(Planta.Pieces) do missing += if names[p.Name] then 0 else 1 end
check(n == 74 and missing == 0 and #Planta.Pieces == 103, "todas as peças do arquivo na planta", n .. " / " .. #Planta.Pieces)
local player = SIM.addPlayer("Visitante", 9)
SIM.localPlayer = player
player.Character = SIM.makeCharacter(player)
SIM.setupClient(player, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "WanoClient" then SIM.runScript(s) end
end
workspace.CurrentCamera.CFrame = CFrame.new(0, 20, 0)
SIM.run(3)
check(workspace:FindFirstChild("WanoMapa") == nil, "longe dali nada é desenhado")
workspace.CurrentCamera.CFrame = CFrame.new(isle.Center + V(0, 60, -500))
local limit = 0
while limit < 60 and not (workspace:FindFirstChild("WanoMapa") and #workspace.WanoMapa:GetChildren() > 60) do SIM.run(1); limit += 1 end
SIM.run(3)
local map = workspace:FindFirstChild("WanoMapa")
check(map ~= nil and #map:GetChildren() > 60, "chegando perto, o mapa aparece (peças)", map and #map:GetChildren())
local low, high = 1e3, -1e3
for _, p in ipairs(map and map:GetChildren() or {}) do low, high = math.min(low, p.Position.Y - p.Size.Y / 2), math.max(high, p.Position.Y + p.Size.Y / 2) end
check(math.abs(low - WATER) < 5 and high > 170, "pé na água e topo da montanha", low .. " / " .. high)
workspace.CurrentCamera.CFrame = CFrame.new(0, 20, 0)
SIM.run(4)
check(workspace:FindFirstChild("WanoMapa") == nil, "indo embora, some")
check(#SIM.errors == 0, "sem erros", SIM.errors[1])
print("RESULTADO wano: " .. ok .. " OK, " .. bad .. " FALHA")
