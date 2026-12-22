-- Complementos do simulador para o Anime Legacy Simulator (carregado depois de sim_runtime.luau).
-- Monta a árvore do jogo (ReplicatedStorage.Modules, ServerScriptService, StarterPlayerScripts) com os
-- scripts REAIS de src/ e oferece require(ModuleScript), WaitForChild com espera, FindFirstChild recursivo etc.

local Inst = __MOCK_INST

-- WaitForChild: espera no relógio virtual (como no Roblox); com timeout devolve nil
function Inst.WaitForChild(self, name, timeout)
	local c = self._childByName[name]
	if c then
		return c
	end
	local co = coroutine.running()
	if not co or not coroutine.isyieldable() then
		error("WaitForChild travaria (fora de corrotina): " .. tostring(self._props.Name) .. "." .. name)
	end
	local limit = timeout or 15
	local waited = 0
	while waited < limit do
		SIM.task.wait(0.1)
		waited += 0.1
		c = self._childByName[name]
		if c then
			return c
		end
	end
	if timeout then
		return nil
	end
	error("WaitForChild esperou demais (no Roblox seria infinito): " .. tostring(self._props.Name) .. "." .. name)
end

local origFind = Inst.FindFirstChild
function Inst.FindFirstChild(self, name, recursive)
	local c = origFind(self, name)
	if c or not recursive then
		return c
	end
	for _, d in ipairs(self:GetDescendants()) do
		if d.Name == name then
			return d
		end
	end
	return nil
end

function Inst.GetFullName(self)
	local names = {}
	local p = self
	while p and p ~= game do
		table.insert(names, 1, p.Name)
		p = p.Parent
	end
	return table.concat(names, ".")
end

-- serviços usados pelo cliente/servidor
local Debris = game:GetService("Debris")
SIM.debris = {}
Debris.AddItem = function(_, inst, life)
	SIM.task.delay(life or 10, function()
		inst:Destroy()
	end)
end
local SoundService = game:GetService("SoundService")
SIM.sounds = {}
SoundService.PlayLocalSound = function(_, s)
	table.insert(SIM.sounds, s.SoundId)
end
workspace.FallenPartsDestroyHeight = -500
local Players = game:GetService("Players")
Players.Name = "Players"

-- Humanoid:LoadCharacter usa o personagem simples do simulador
Players.CharacterAutoLoads = true

-- require de ModuleScript (instância com _moduleFn)
local cache = {}
local baseRequire = require
require = function(x)
	if type(x) == "table" and rawget(x, "_moduleFn") then
		if cache[x] == nil then
			cache[x] = rawget(x, "_moduleFn")(x)
			assert(cache[x] ~= nil, "ModuleScript não retornou nada: " .. x.Name)
		end
		return cache[x]
	end
	return baseRequire(x)
end

-- cria instâncias de script com a função do código fonte
function SIM.module(parent, name, fn)
	local m = Instance.new("ModuleScript")
	m.Name = name
	rawset(m, "_moduleFn", fn)
	m.Parent = parent
	return m
end
function SIM.script(parent, className, name, fn)
	local s = Instance.new(className)
	s.Name = name
	rawset(s, "_scriptFn", fn)
	s.Parent = parent
	return s
end
function SIM.runScript(s)
	SIM.task.spawn(rawget(s, "_scriptFn"), s)
end

-- jogador: personagem padrão do simulador ao entrar (o jogo usa CharacterAutoLoads)
local baseAdd = SIM.addPlayer
function SIM.addPlayer(name, userId)
	local p = baseAdd(name, userId)
	if not p.Character then
		p:LoadCharacter()
	end
	return p
end

-- Ativa o cliente para um jogador: PlayerGui, LocalPlayer, câmera e RenderStepped
function SIM.setupClient(p, vw, vh)
	SIM.localPlayer = p
	Players.LocalPlayer = p
	local pg = Instance.new("PlayerGui")
	pg.Name = "PlayerGui"
	pg.Parent = p
	local cam = Instance.new("Camera")
	cam.CFrame = CFrame.new(0, 50, 0)
	cam.ViewportSize = Vector2.new(vw or 1600, vh or 900)
	workspace.CurrentCamera = cam
	local rs = game:GetService("RunService")
	rs.RenderStepped = SIM.Signal()
	rs.Heartbeat = SIM.Signal()
	return pg
end
function SIM.frames(n)
	local rs = game:GetService("RunService")
	for _ = 1, n do
		if rs.RenderStepped and rs.RenderStepped.Fire then
			rs.RenderStepped:Fire(1 / 60)
		end
		if rs.Heartbeat and rs.Heartbeat.Fire then
			rs.Heartbeat:Fire(1 / 60)
		end
		SIM.run(1 / 60, 1 / 60)
	end
end

-- elementos de GUI: o Roblox sempre tem AbsolutePosition/AbsoluteSize (o simulador não calcula layout aqui;
-- a prévia da HUD calcula de verdade em tools/preview/export_ui.luau)
local GUI = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, TextBox = true }
local baseOnNew = __MOCK_ON_NEW
__MOCK_ON_NEW = function(t, cls)
	baseOnNew(t, cls)
	if cls == "Part" or cls == "MeshPart" then
		t._props.AssemblyLinearVelocity = Vector3.zero -- no Roblox nunca é nil
	end
	if GUI[cls] then
		t._props.AbsolutePosition = Vector2.new(0, 0)
		t._props.AbsoluteSize = Vector2.new(100, 30)
		t._props.Visible = true
	end
end

function Players.GetPlayerFromCharacter(_, char)
	for _, p in ipairs(SIM.players) do
		if p.Character == char then
			return p
		end
	end
	return nil
end

-- TweenService com interpolação no relógio virtual (Quad Out), para a prévia capturar efeitos no meio
local TweenService = game:GetService("TweenService")
local function lerp(a, b, t)
	local ta = SIM.typeof(a)
	if type(a) == "number" then
		return a + (b - a) * t
	elseif ta == "Vector3" then
		return a + (b - a) * t
	elseif type(a) == "table" and a.__type == "UDim2" then
		return UDim2.new(a.X.Scale + (b.X.Scale - a.X.Scale) * t, a.X.Offset + (b.X.Offset - a.X.Offset) * t,
			a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t)
	elseif type(a) == "table" and a.R ~= nil and b.R ~= nil then
		return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
	end
	return t >= 1 and b or a
end
TweenService.Create = function(_, inst, info, goal)
	local duration = (type(info) == "table" and info[1]) or 1
	local tw = { Completed = SIM.Signal(), _cancel = false }
	function tw.Play()
		local from = {}
		for k in pairs(goal) do
			from[k] = inst[k]
		end
		SIM.task.spawn(function()
			local start = SIM.now
			while not tw._cancel do
				local t = duration > 0 and math.min(1, (SIM.now - start) / duration) or 1
				local e = 1 - (1 - t) * (1 - t)
				for k, v in pairs(goal) do
					if from[k] ~= nil then
						inst[k] = lerp(from[k], v, e)
					else
						inst[k] = v
					end
				end
				if t >= 1 then
					break
				end
				SIM.task.wait(1 / 60)
			end
			tw.Completed:Fire(Enum.PlaybackState.Completed)
		end)
	end
	function tw.Cancel()
		tw._cancel = true
	end
	return tw
end

-- Skins: SIM.skins (gerado por run_sim.py) traz nome, centro e tamanho REAIS de cada malha dos modelos/*.glb.
-- `where`/`scale` imitam um importador que gire ou redimensione o modelo.
function SIM.skinTemplate(id, where, scale)
	local m = Instance.new("Model")
	m.Name = id
	where, scale = where or CFrame.new(), scale or 1
	for _, d in ipairs(SIM.skins[id]) do
		local p = Instance.new("MeshPart")
		p.Name = d[1]
		p.Size = Vector3.new(d[5], d[6], d[7]) * scale
		p.CFrame = where * CFrame.new(Vector3.new(d[2], d[3], d[4]) * scale)
		p.TextureID = "importada"
		p.Parent = m
	end
	return m
end
