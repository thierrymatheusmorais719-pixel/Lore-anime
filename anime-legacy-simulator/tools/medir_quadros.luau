-- Medidor: quanto cada rotina por quadro custa e quantas propriedades de peças ela muda. Roda o servidor e TODOS os scripts do cliente REAIS.
-- Uso: python3 tools/medir_quadros.py <luau> [ilha|mar|gigante]
-- É uma comparação entre rotinas e entre antes e depois: o tempo do simulador NÃO é o FPS do Roblox (não há placa de vídeo aqui).
local RS = game:GetService("ReplicatedStorage")
local real = getfenv(0).os.clock
local t0 = real()
for _, s in ipairs(GAME.server) do local b = real() SIM.runScript(s) if real() - b > 0.5 then print("TOTAL ligar " .. s.Name, real() - b) end end
SIM.run(3)
local p = SIM.addPlayer("Jogador", 1)
SIM.run(1)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
DM.givePower(p, "ArcoVoltaico")
DM.equipPower(p, "ArcoVoltaico")
p.CharacterAdded:Fire(p.Character)
SIM.run(0.5)
SIM.setupClient(p, 1600, 900)
local rs = game:GetService("RunService")
print("TOTAL servidor ligado", real() - t0)
local rows, now = {}, nil
local function track(event)
	local signal = rs[event]
	local connect = signal.Connect
	signal.Connect = function(self, fn)
		local row = { event = event, line = debug.info(fn, "l"), time = 0, writes = 0, news = 0, worst = 0 }
		table.insert(rows, row)
		return connect(self, function(...)
			local before, start = now, real()
			now = row
			fn(...)
			now = before
			local took = real() - start
			row.time += took
			row.worst = math.max(row.worst, took)
		end)
	end
end
track("RenderStepped") track("Heartbeat") track("Stepped")
local binds = rs.BindToRenderStep
local meta = getmetatable(workspace)
local write = meta.__newindex
local spots, counting = {}, false
local loose = { writes = 0, kinds = {} }
meta.__newindex = function(t, k, v)
	local to = now or loose
	to.writes += 1
	if to.kinds == nil then to.kinds = {} end
	to.kinds[k] = (to.kinds[k] or 0) + 1
	local same = t._props[k] == v
	if same then to.same = (to.same or 0) + 1 end
	if to == loose and counting then -- de que linha veio
		local level, line = 2, debug.info(2, "l")
		while line and line < FIRST do level += 1 line = debug.info(level, "l") end
		local key = (line or 0) .. " " .. k
		local e = spots[key] or { n = 0, same = 0 }
		spots[key] = e
		e.n += 1
		if same then e.same += 1 end
	end
	write(t, k, v)
end
for _, s in ipairs(GAME.client) do if s.Name == "AdminClient" or s.Name == "MainMenu" then continue end local b = real() print("ligando", s.Name) SIM.runScript(s) if real() - b > 1 then print("TOTAL ligar " .. s.Name, real() - b) end end
local root = p.Character.HumanoidRootPart
local function stand(at)
	root.CFrame = at
	workspace.CurrentCamera.CFrame = at * CFrame.new(0, 8, 18)
	workspace.CurrentCamera.Focus = at
end
if LUGAR == "mar" then stand(CFrame.new(1700, 8, -1300)) end
print("TOTAL cliente ligado", real() - t0)
for i = 1, if LUGAR == "mar" then 45 else 15 do SIM.frames(10) print("quadros", i * 10, real() - t0) end
print("TOTAL aquecido", real() - t0)
stand(if LUGAR == "mar" then CFrame.new(1700, 8, -1300) else root.CFrame)
if LUGAR == "gigante" then
	p:SetAttribute("VigiaUntil", workspace:GetServerTimeNow() + 150)
	SIM.frames(60)
end
for _, r in ipairs(rows) do r.time, r.writes, r.worst, r.kinds, r.same = 0, 0, 0, {}, 0 end
loose.writes, loose.kinds, loose.same = 0, {}, 0
counting = CONTAR
local N, a = 60, real()
for i = 1, N do
	root.CFrame = root.CFrame + Vector3.new(0, 0, -16 / 60)
	workspace.CurrentCamera.CFrame = workspace.CurrentCamera.CFrame + Vector3.new(0, 0, -16 / 60)
	SIM.frames(1)
end
local total = real() - a
counting = false
table.sort(rows, function(x, y) return x.time > y.time end)
print(string.format("TOTAL %.3f ms por quadro em %s (arrancou em %.0f s)", total / N * 1000, LUGAR, a - t0))
local function top(kinds) local l = {} for k, n in pairs(kinds or {}) do table.insert(l, { k, n }) end table.sort(l, function(x, y) return x[2] > y[2] end) local o = {} for i = 1, math.min(4, #l) do o[i] = l[i][1] .. "=" .. math.floor(l[i][2] / N * 10) / 10 end return table.concat(o, " ") end
for i, r in ipairs(rows) do
	if i <= 26 or r.writes > N then print(string.format("ROTINA %d %s %.3f %.2f %.1f %.1f %s", r.line, r.event, r.time / N * 1000, r.worst * 1000, r.writes / N, (r.same or 0) / N, top(r.kinds))) end
end
print(string.format("SOLTAS %.1f escritas, %.1f repetidas %s", loose.writes / N, loose.same / N, top(loose.kinds)))
local list = {}
for key, e in pairs(spots) do table.insert(list, { key, e }) end
table.sort(list, function(x, y) return x[2].n > y[2].n end)
for i = 1, math.min(16, #list) do print(string.format("ROTINA %s | %.1f escritas, %.1f repetidas", list[i][1], list[i][2].n / N, list[i][2].same / N)) end
