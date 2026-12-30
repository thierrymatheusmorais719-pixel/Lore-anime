--!strict
-- PiscaClient (LocalScript) — StarterPlayerScripts > Controllers > PiscaClient
-- OLHOS VIVOS: cada personagem com rosto escolhido na página APARÊNCIA pisca de tempos em tempos (às vezes duas vezes seguidas), aperta os olhos quando
-- apanha e fica de olhos fechados quando cai. Só anima o que está perto e à vista, e não cria nada: as peças são de Palpebra.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Palpebra = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Palpebra"))
local CLOSE, OPEN = 0.07, 0.12 -- segundos para fechar e para abrir
local FAR = 110 -- studs: mais longe que isso ninguém nota

type Eyes = { head: BasePart, next: number, start: number?, hold: number, again: boolean, shut: number, hum: Humanoid?, life: number, links: { RBXScriptConnection } }
local list: { [Instance]: Eyes } = {}
local loop: RBXScriptConnection? = nil

local function blink(e: Eyes, now: number, hold: number)
	e.start, e.hold = now, hold
end
local function hidden(e: Eyes): boolean -- cabeça escondida, ou outro olhar por cima do rosto
	if e.head.Transparency >= 0.9 then
		return true
	end
	local face = e.head:FindFirstChild("AparenciaRostoTodo") or e.head:FindFirstChild("AparenciaOlhos")
	return face ~= nil and face:IsA("Decal") and face.Transparency >= 0.5
end
local function step()
	local now = os.clock()
	local camera = workspace.CurrentCamera
	for folder, e in pairs(list) do
		local shut = 0
		if e.hum and e.hum.Health <= 0 then
			shut = 1
		elseif e.start then
			local t = now - e.start
			shut = if t < CLOSE then t / CLOSE elseif t < CLOSE + e.hold then 1 else 1 - (t - CLOSE - e.hold) / OPEN
			if shut <= 0 then
				shut, e.start = 0, nil
				e.next = now + (if e.again then 0.08 else 2.2 + math.random() * 3.6)
				e.again = not e.again and math.random() < 0.18
			end
		elseif now >= e.next then
			blink(e, now, 0.03)
		end
		if shut ~= e.shut then
			if shut > 0 and (hidden(e) or not camera or (camera.CFrame.Position - e.head.Position).Magnitude > FAR) then
				shut = 0
			end
			if shut ~= e.shut then
				if e.shut == 0 then
					for _, part in ipairs(folder:GetChildren()) do
						if part.Name == "Palpebra" and part:IsA("BasePart") then
							part.Color = e.head.Color -- a pele pode ter mudado (Modo Rikudou, modelo do lutador)
						end
					end
				end
				e.shut = shut
				Palpebra.set(folder, shut)
			end
		end
	end
end

local function drop(folder: Instance)
	local e = list[folder]
	if e then
		list[folder] = nil
		for _, link in ipairs(e.links) do
			link:Disconnect()
		end
		if not next(list) and loop then
			loop:Disconnect()
			loop = nil
		end
	end
end
local function add(folder: Instance)
	local head = folder.Parent
	if list[folder] or not head or not head:IsA("BasePart") then
		return
	end
	local model = head:FindFirstAncestorWhichIsA("Model")
	local hum = model and model:FindFirstChildOfClass("Humanoid")
	local e: Eyes = { head = head, next = os.clock() + 0.8 + math.random() * 2, hold = 0, again = false, shut = 0, hum = hum, life = if hum then hum.Health else 0, links = {} }
	list[folder] = e
	Palpebra.set(folder, 0) -- cópia feita no meio de uma piscada
	if hum then
		table.insert(e.links, hum.HealthChanged:Connect(function(life: number)
			if life < e.life - 0.5 and not e.start then
				blink(e, os.clock(), 0.16)
			end
			e.life = life
		end))
	end
	loop = loop or RunService.Heartbeat:Connect(step)
end
CollectionService:GetInstanceAddedSignal(Palpebra.Tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(Palpebra.Tag):Connect(drop)
for _, folder in ipairs(CollectionService:GetTagged(Palpebra.Tag)) do
	add(folder)
end
