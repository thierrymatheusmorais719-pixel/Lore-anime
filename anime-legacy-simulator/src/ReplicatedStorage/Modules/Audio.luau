--!strict
-- Audio (ModuleScript) — ReplicatedStorage > Modules > Audio
-- Toca os sons em camadas, no lugar certo do mundo e com poucas vozes. Mesa de som (SoundGroups):
--   Mestre > Efeitos (conjuração e impacto), Graves (com eco) e Musica (abaixa um pouco quando há uma explosão).
-- Roda só no CLIENTE.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local Modules = script.Parent
local AudioConfig = require(Modules:WaitForChild("AudioConfig"))

local Audio = {}
local FALL = AudioConfig.Distance

local function bus(name: string, parent: Instance): SoundGroup
	local found = parent:FindFirstChild(name)
	if found and found:IsA("SoundGroup") then
		return found
	end
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Volume = 1
	g.Parent = parent
	return g
end
local master = bus("Mestre", SoundService)
local buses = { Efeitos = bus("Efeitos", master), Graves = bus("Graves", master), Musica = bus("Musica", master) }
Audio.Buses = buses
if not buses.Graves:FindFirstChildOfClass("EchoSoundEffect") then
	local echo = Instance.new("EchoSoundEffect")
	echo.Delay, echo.Feedback, echo.WetLevel, echo.DryLevel = 0.24, 0.3, -9, 0
	echo.Parent = buses.Graves
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain, eq.MidGain, eq.HighGain = 4, -2, -14
	eq.Parent = buses.Graves
end

type Voice = { host: Attachment, sound: Sound, serial: number, at: number, fade: Tween? }
local voices: { Voice } = {}
local anchor: Part? = nil
local function voice(): Voice
	if not anchor or not anchor.Parent then -- uma peça só guarda todos os pontos de som
		local p = Instance.new("Part")
		p.Name = "AudioHost"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Transparency, p.Size, p.CFrame = 1, Vector3.one, CFrame.new()
		p.Parent = workspace
		anchor = p
		table.clear(voices)
	end
	local oldest: Voice? = nil
	for _, v in ipairs(voices) do
		-- um som que ainda está baixando não conta como parado: pegar a voz dele calaria o golpe antes de sair
		if not v.sound.IsPlaying and os.clock() - v.at > (if v.sound.IsLoaded == false then 5 else 0.5) then
			return v
		end
		if not oldest or v.at < oldest.at then
			oldest = v
		end
	end
	if #voices >= AudioConfig.MaxVoices then
		return oldest :: Voice
	end
	local host = Instance.new("Attachment")
	host.Parent = anchor
	local s = Instance.new("Sound")
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance, s.RollOffMaxDistance = FALL.Near, FALL.Far
	s.Parent = host
	local v = { host = host, sound = s, serial = 0, at = 0 }
	table.insert(voices, v)
	return v
end

local function start(layer: AudioConfig.Layer, volume: number, pitch: number, pos: Vector3?): (Voice, number)
	local v = voice()
	v.serial += 1
	v.at = os.clock()
	local serial, s = v.serial, v.sound
	if v.fade then -- a voz era de um som que estava sumindo: sem isto o novo sairia mudo
		v.fade:Cancel()
		v.fade = nil
	end
	s:Stop()
	local alt = layer.Alt
	local pick = if alt then math.random(0, #alt) else 0
	s.SoundId = if alt and pick > 0 then alt[pick] else layer.Id
	s.TimePosition = if pick == 0 then layer.From or 0 else 0
	s.Volume = layer.Volume * volume
	s.PlaybackSpeed = layer.Pitch * pitch
	s.SoundGroup = (buses :: any)[layer.Bus or "Efeitos"]
	local camera = workspace.CurrentCamera
	if pos then
		v.host.WorldPosition = pos
		s.RollOffMinDistance, s.RollOffMaxDistance = FALL.Near, FALL.Far
	else -- som da tela: junto do ouvido, sem perder volume
		v.host.WorldPosition = if camera then camera.CFrame.Position else Vector3.zero
		s.RollOffMinDistance, s.RollOffMaxDistance = 5000, 10000
	end
	s:Play()
	if layer.Length then
		task.delay(layer.Length, function()
			if v.serial == serial then -- some em 0,06 s: parar de repente estala no ouvido
				local fade = TweenService:Create(s, TweenInfo.new(0.06), { Volume = 0 })
				v.fade = fade
				fade:Play()
			end
			task.wait(0.07)
			if v.serial == serial then
				s:Stop()
			end
		end)
	end
	return v, serial
end

local last: { [string]: number } = {}
local LATE = 0.35 -- segundos esperando um som que ainda está baixando antes de tocar a reserva
-- os sons dos jutsus são de outros usuários: baixa antes da luta e anota os que não vieram, para tocar a reserva no lugar
local broken: { [string]: boolean } = {}
function Audio.missing(file: string, status: Enum.AssetFetchStatus)
	if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
		broken[file] = true
	end
end
-- o áudio que o dono do jogo pôs em ReplicatedStorage > SonsDoIchigo; nil = ainda vazio, ou o Roblox não deixou tocar
local function owner(name: string): (string?, number)
	local s: Instance? = nil
	for _, place in ipairs(if AudioConfig.Dono[name] then { "SonsDoIchigo", "SonsDoShinra" } else {}) do
		local shelf = game:GetService("ReplicatedStorage"):FindFirstChild(place)
		s = s or (shelf and shelf:FindFirstChild(AudioConfig.Dono[name]))
	end
	local number = s and s:IsA("Sound") and string.match(s.SoundId, "%d+")
	if not number then
		return nil, 0
	end
	local file = "rbxassetid://" .. number -- aceita só o número também
	return if broken[file] then nil else file, (s :: Sound).Volume
end
-- OS SONS PRONTOS: cada arquivo fica num Sound de verdade, já baixado. O Roblox só baixa áudio a partir de um objeto Sound; com o número solto numa lista ele não vem
-- (era por isso que o primeiro golpe saía mudo e os dos jutsus caíam no som de reserva)
local ready: { [string]: Sound } = {}
local shelf = SoundService:FindFirstChild("SonsProntos") or Instance.new("Folder")
shelf.Name = "SonsProntos"
shelf.Parent = SoundService
local function keep(file: string?, list: { Instance })
	if not file or file == "" or ready[file] then
		return
	end
	local s = Instance.new("Sound")
	s.Name = string.match(file, "[%w_]+$") or "Som"
	s.SoundId, s.Volume = file, 0
	s.Parent = shelf
	ready[file] = s
	table.insert(list, s)
end
-- false = ainda não chegou
local function loaded(file: string): boolean
	local s = ready[file]
	return not broken[file] and (s == nil or s.IsLoaded ~= false)
end
task.spawn(function()
	local first: { Instance }, rest: { Instance } = {}, {}
	for name in pairs(AudioConfig.Dono) do
		keep((owner(name)), first)
	end
	for _, file in pairs(AudioConfig.Proprios) do
		keep(file, first)
	end
	for _, file in pairs(AudioConfig.Falas) do
		keep(file, first)
	end
	for _, j in pairs(AudioConfig.Jutsus) do
		keep(j.Id, first)
	end
	for _, layers in pairs(AudioConfig.Sounds) do
		for _, layer in ipairs(layers) do
			keep(layer.Id, rest)
			for _, alt in ipairs(layer.Alt or {}) do
				keep(alt, rest)
			end
		end
	end
	for _, file in pairs(AudioConfig.Loops) do
		keep(file, rest)
	end
	for _, list in ipairs({ rest, first }) do -- primeiro os curtos, que são a reserva de todos
		pcall(function()
			ContentProvider:PreloadAsync(list :: any, Audio.missing)
		end)
	end
	if next(broken) then -- uma queda da internet não pode calar um golpe até o fim da partida: tenta os que falharam mais uma vez
		task.wait(20)
		local again: { Instance } = {}
		for file in pairs(broken) do
			if ready[file] then
				table.insert(again, ready[file])
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(again :: any, function(file: string, status: Enum.AssetFetchStatus)
				if status == Enum.AssetFetchStatus.Success then
					broken[file] = nil
				end
			end)
		end)
	end
	local lost = {}
	for file in pairs(broken) do
		table.insert(lost, file)
	end
	if #lost > 0 then
		warn("[Sons] o Roblox não entregou " .. #lost .. " de " .. (#first + #rest) .. " sons; toca a reserva no lugar: " .. table.concat(lost, ", "))
	end
end)
-- A FALA do personagem neste golpe, por cima do som dele. Se o áudio ainda está baixando, ela sai um pouco depois; se não vier, não há fala
local spoke: { [string]: number } = {}
function Audio.say(name: string, pos: Vector3?)
	local file = AudioConfig.Falas[name]
	local me = game:GetService("Players").LocalPlayer
	local camera = workspace.CurrentCamera
	if not file or broken[file] or (me and me:GetAttribute("SomOff")) or (pos and camera and (camera.CFrame.Position - pos).Magnitude > FALL.Far) then
		return
	end
	local now = os.clock()
	if now - (spoke[name] or -1) < 0.3 then
		return
	end
	spoke[name] = now
	start({ Id = file, Volume = AudioConfig.VolumeFala, Pitch = 1 }, 1, 1, pos)
end
-- o som deste golpe: o dele, se tiver; senão, o do elemento
function Audio.of(ability: string, element: string): string
	return if AudioConfig.Jutsus[ability] then ability else element
end
-- pos = nil toca "na tela" (golpes do próprio jogador); com pos, vem daquele ponto e não toca de longe
function Audio.play(name: string, volume: number?, pitch: number?, pos: Vector3?)
	local me = game:GetService("Players").LocalPlayer
	if me and me:GetAttribute("SomOff") then
		return -- tela inicial > Configurações > Som de combate
	end
	local own = AudioConfig.Proprios[name]
	local jutsu = AudioConfig.Jutsus[name]
	local mine, loud = owner(name)
	local common = AudioConfig.Sounds[if jutsu then jutsu.Reserva else name]
	-- o som do golpe, do preferido para a reserva. O que ainda está baixando toca assim mesmo (o Roblox começa quando ele chega); se demorar, entra a reserva
	local second: { AudioConfig.Layer }? = if own and own ~= "" then { { Id = own, Volume = 1, Pitch = 1 } }
		elseif jutsu and not broken[jutsu.Id] then { { Id = jutsu.Id, Volume = jutsu.Volume, Pitch = jutsu.Pitch or 1 } }
		else common
	local layers = if mine then { { Id = mine, Volume = loud, Pitch = 1 } } else second
	if not layers then
		return
	end
	local camera = workspace.CurrentCamera
	if pos and camera and (camera.CFrame.Position - pos).Magnitude > FALL.Far then
		return
	end
	local now = os.clock()
	if now - (last[name] or -1) < 0.045 then
		return -- vinte inimigos atingidos no mesmo instante = um som
	end
	last[name] = now
	local tone = if mine then pitch or 1 else (pitch or 1) * (0.97 + math.random() * 0.06) -- um pouco diferente a cada vez
	for _, layer in ipairs(layers) do
		if layer.Delay and layer.Delay > 0 then
			task.delay(layer.Delay, start, layer, volume or 0.5, tone, pos)
		else
			local v, serial = start(layer, volume or 0.5, tone, pos)
			if layers ~= common and not loaded(layer.Id) then
				task.delay(LATE, function()
					if v.serial ~= serial or loaded(layer.Id) then
						return
					end
					-- não chegou a tempo: cala este (ele ainda serve no próximo golpe) e toca o seguinte da fila
					v.serial += 1
					v.sound:Stop()
					local spare = if mine and second and second ~= common and loaded(second[1].Id) then second else common
					for _, other in ipairs(spare or {}) do
						start(other, volume or 0.5, tone, pos)
					end
					if mine then
						Audio.say(name, pos)
					end
				end)
			end
		end
	end
	if not mine and AudioConfig.Falas[name] then
		Audio.say(name, pos)
	end
	if name == "Blast" or name == "Ultimate" then
		Audio.duck()
	end
end

-- a voz de um personagem, com o Sound na mão de quem chamou (a boca lê o volume dele). nil = ainda sem áudio, ou som desligado. `near` = toca na tela inteira
function Audio.voice(name: string, head: Instance?, near: boolean): Sound?
	local file, loud = owner(name)
	local me = game:GetService("Players").LocalPlayer
	if not file or not loaded(file) or not head or (me and me:GetAttribute("SomOff")) then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "Voz"
	s.SoundId, s.Volume, s.SoundGroup = file, loud, buses.Efeitos
	if not near then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance, s.RollOffMaxDistance = FALL.Near, FALL.Far
	end
	s.Parent = if near then SoundService else head
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	game:GetService("Debris"):AddItem(s, 20)
	return s
end

-- som contínuo preso em `part`. Devolve (parar, está tocando?): se o arquivo não carregar, quem chamou usa o som de reserva
function Audio.loop(name: string, part: BasePart, volume: number, pitch: number?): (() -> (), () -> boolean)
	local own = AudioConfig.Proprios[name]
	local id = if own and own ~= "" then own else AudioConfig.Loops[name]
	local me = game:GetService("Players").LocalPlayer
	if not id or (me and me:GetAttribute("SomOff")) then
		return function() end, function()
			return id ~= nil
		end
	end
	local s = Instance.new("Sound")
	s.Name = "Loop" .. name
	s.SoundId, s.Looped, s.Volume, s.PlaybackSpeed = id, true, volume, pitch or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance, s.RollOffMaxDistance = FALL.Near, FALL.Far
	s.SoundGroup = buses.Efeitos
	s.Parent = part
	s:Play()
	local over = false
	return function()
		if over then
			return
		end
		over = true
		TweenService:Create(s, TweenInfo.new(0.15), { Volume = 0 }):Play()
		task.delay(0.2, function()
			s:Destroy()
		end)
	end, function()
		return s.IsLoaded == true
	end
end

-- A MÚSICA DE UM MOMENTO (a expansão de domínio): entra inteira e cala a música do lugar até acabar. Devolve (parar, volume de 0 a 1)
local songs = 0
function Audio.song(song: { Id: string, Arquivo: string?, Reserva: string, Volume: number }): (() -> (), (share: number) -> ())
	local s = Instance.new("Sound")
	s.Name = "MusicaDominio"
	local own = if string.match(song.Id, "^%d+$") then "rbxassetid://" .. song.Id else song.Id -- aceita só o número também
	if own == "" and song.Arquivo and game:GetService("RunService"):IsStudio() then
		own = song.Arquivo -- teste no Studio, com o arquivo do computador
	end
	s.SoundId, s.Looped, s.Volume, s.SoundGroup = if own ~= "" then own else song.Reserva, true, song.Volume, bus("Dominio", master)
	s.Parent = buses.Musica.Parent
	songs += 1
	TweenService:Create(buses.Musica, TweenInfo.new(0.4), { Volume = 0 }):Play()
	s:Play()
	local over = false
	if own ~= "" then
		task.delay(if own == song.Arquivo then 1 else 3, function() -- não carregou (arquivo fora da pasta, áudio bloqueado ou não liberado para este jogo)
			if not over and not s.IsLoaded then
				warn("[Música do domínio] não carregou: " .. own .. " — tocando a reserva")
				s.SoundId = song.Reserva
				s:Play()
			end
		end)
	end
	return function()
		if over then
			return
		end
		over = true
		songs -= 1
		TweenService:Create(s, TweenInfo.new(1), { Volume = 0 }):Play()
		if songs == 0 then
			TweenService:Create(buses.Musica, TweenInfo.new(2), { Volume = 1 }):Play()
		end
		task.delay(1.1, function()
			s:Destroy()
		end)
	end, function(share: number)
		if not over then
			s.Volume = song.Volume * share
		end
	end
end

-- abaixa a música por um instante para o golpe aparecer
function Audio.duck()
	if songs > 0 then
		return -- a música do domínio não abaixa, e a do lugar continua calada
	end
	buses.Musica.Volume = 0.45
	TweenService:Create(buses.Musica, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Volume = 1 }):Play()
end

return Audio
