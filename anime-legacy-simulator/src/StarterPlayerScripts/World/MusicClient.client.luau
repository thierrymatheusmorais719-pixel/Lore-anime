--!strict
-- MusicClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > MusicClient
-- Uma música para cada ilha, uma para o mar, uma de combate e a música de boss, que muda quando ele perde metade da vida. Troca sempre com
-- transição suave. O volume vem da janela Gráficos (Música: Alta, Baixa ou Muda).

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local AudioConfig = require(Modules:WaitForChild("AudioConfig"))
local Audio = require(Modules:WaitForChild("Audio"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local player = Players.LocalPlayer

type Place = { id: string, center: Vector3, reach: number }
local places: { Place } = {}
for _, island in ipairs(GameConfig.Islands) do
	table.insert(places, { id = island.Id, center = island.Center, reach = island.Radius + 260 })
end
for _, island in ipairs(SeaConfig.Isles) do
	table.insert(places, { id = island.Id, center = island.Center, reach = island.Radius + 160 })
end

local tracks: { [string]: Sound } = {}
local function track(id: string): Sound
	local s = tracks[id]
	if not s then
		s = Instance.new("Sound")
		s.Name = "Musica"
		s.SoundId = id
		s.Looped = true
		s.Volume = 0
		s.SoundGroup = Audio.Buses.Musica
		s.Parent = Audio.Buses.Musica
		tracks[id] = s
	end
	return s
end

local function boss(eye: Vector3): number? -- vida (0 a 1) do boss vivo mais perto
	local folder = workspace:FindFirstChild("Enemies")
	local best: number?, bestDist = nil, math.huge
	for _, m in ipairs(if folder then folder:GetChildren() else {}) do
		if m:GetAttribute("IsBoss") == true and m:GetAttribute("Alive") == true and m:GetAttribute("Risen") ~= 0 and m:IsA("Model") and m.PrimaryPart then
			local d = (m.PrimaryPart.Position - eye).Magnitude
			if d < (if m:GetAttribute("Risen") then 750 else 150) and d < bestDist then
				best, bestDist = (m:GetAttribute("Life") or 1) :: number, d
			end
		end
	end
	return best
end

-- luta contra inimigos comuns: o servidor marca a hora do último golpe que acertou (FightAt)
local fightSince: number? = nil
local function fighting(): boolean
	local now, last = workspace:GetServerTimeNow(), player:GetAttribute("FightAt")
	if type(last) ~= "number" or now - last > AudioConfig.Fight.Hold then
		fightSince = nil
		return false
	end
	local since = fightSince or last
	fightSince = since
	return now - since >= AudioConfig.Fight.After
end

-- Música do lobby. Para publicar, use o ID de um áudio autorizado no Roblox.
local lobbyAssetId = 0
local previewId = "rbxasset://sounds/WindLobby_59a3bb27.mp3"
local lobbyId = AudioConfig.Music.Menu
if lobbyAssetId > 0 then
	lobbyId = "rbxassetid://" .. tostring(lobbyAssetId)
elseif game:GetService("RunService"):IsStudio() then
	lobbyId = previewId
end
if lobbyId ~= AudioConfig.Music.Menu then
	local song = track(lobbyId)
	task.spawn(function()
		local deadline = os.clock() + 8
		while not song.IsLoaded and os.clock() < deadline do
			task.wait(0.15)
		end
		if not song.IsLoaded then
			lobbyId = AudioConfig.Music.Menu
		end
	end)
end

local function wanted(): (string, number)
	if player:GetAttribute("MenuLocal") then
		return lobbyId, 1
	end
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local life = boss(eye)
	if life then
		return if life <= AudioConfig.Boss.RageAt then AudioConfig.Boss.Rage else AudioConfig.Boss.Calm, AudioConfig.BossBoost
	end
	if fighting() then
		return AudioConfig.Fight.Id, AudioConfig.Fight.Boost
	end
	local found, near = "Mar", math.huge
	for _, place in ipairs(places) do
		local d = Vector2.new(eye.X - place.center.X, eye.Z - place.center.Z).Magnitude - place.reach
		if d < 0 and d < near then
			found, near = place.id, d
		end
	end
	return AudioConfig.Music[found] or AudioConfig.Music.Mar, 1
end

local current, level = "", -1
local started: { [string]: boolean } = {}
local function refresh()
	local id, boost = wanted()
	local choice = player:GetAttribute("Music")
	local volume = ((AudioConfig.MusicVolume :: any)[choice] or AudioConfig.MusicVolume.Baixa) * boost
	if id == current and volume == level then
		return
	end
	if id ~= current then
		local old = tracks[current]
		if old then
			TweenService:Create(old, TweenInfo.new(AudioConfig.Fade), { Volume = 0 }):Play()
			task.delay(AudioConfig.Fade, function()
				if current ~= old.SoundId then
					old:Pause() -- volta de onde parou se a pessoa voltar à ilha
				end
			end)
		end
	end
	current, level = id, volume
	local new = track(id)
	if volume > 0 and not new.IsPlaying then
		if started[id] then
			new:Resume()
		else
			started[id] = true
			new:Play()
		end
	end
	TweenService:Create(new, TweenInfo.new(AudioConfig.Fade), { Volume = volume }):Play()
end

task.spawn(function() -- baixa os sons curtos antes, para o primeiro golpe não sair mudo
	local list, seen = {}, {}
	for _, layers in pairs(AudioConfig.Sounds) do
		for _, layer in ipairs(layers) do
			if not seen[layer.Id] then
				seen[layer.Id] = true
				table.insert(list, layer.Id)
			end
		end
	end
	pcall(function()
		ContentProvider:PreloadAsync(list :: any)
	end)
end)
player:GetAttributeChangedSignal("Music"):Connect(refresh)
player:GetAttributeChangedSignal("MenuLocal"):Connect(refresh)
while true do
	refresh()
	task.wait(1)
end
