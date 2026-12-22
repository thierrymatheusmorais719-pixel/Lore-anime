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
