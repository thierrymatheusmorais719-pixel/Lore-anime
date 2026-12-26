--!strict
-- EnemySkin (ModuleScript) — ServerScriptService > Combat > EnemySkin
-- Personagens R15 oficiais do Roblox: o próprio Roblox monta o avatar com cabeça animada, cabelo, roupa e acessórios
-- do catálogo (HumanoidDescription), e as animações de parado e andando são as oficiais dele.
-- Os itens de cada inimigo ficam em GameConfig.EnemySkins.
-- * Item que não carregar é ignorado (com aviso no Output); os outros continuam.
-- * Se nada carregar, tenta de novo até conseguir. Nunca usa boneco improvisado.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local EnemySkin = {}

local REQUEST_TIMEOUT = 15 -- segundos esperando cada resposta do catálogo
local RETRY_DELAY = 5

--------------------------------------------------------------------------------
-- MONTAGEM DO AVATAR
--------------------------------------------------------------------------------
type Item = { slot: string, id: number }

local function describe(skin: GameConfig.EnemySkin, items: { Item }, scale: number): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	d.HeadColor = skin.SkinColor
	d.TorsoColor = skin.SkinColor
	d.LeftArmColor = skin.SkinColor
	d.RightArmColor = skin.SkinColor
	d.LeftLegColor = skin.SkinColor
	d.RightLegColor = skin.SkinColor
	-- o tamanho vai na descrição: o Roblox escala corpo, acessórios, juntas e altura do quadril juntos
	local shape = skin.Build or { Height = 1, Width = 1 }
	d.HeightScale = scale * shape.Height
	d.WidthScale = scale * shape.Width
	d.DepthScale = scale * shape.Width
	d.HeadScale = scale * (shape.Head or 1)
	for _, item in ipairs(items) do
		if item.slot == "Head" then
			d.Head = item.id
		elseif item.slot == "Shirt" then
			d.Shirt = item.id
		elseif item.slot == "Pants" then
			d.Pants = item.id
		elseif item.slot == "Hair" then
			d.HairAccessory = tostring(item.id)
		elseif item.slot == "Hat" then
			d.HatAccessory = tostring(item.id)
		elseif item.slot == "FaceAccessory" then
			d.FaceAccessory = tostring(item.id)
		elseif item.slot == "Front" then
			d.FrontAccessory = tostring(item.id)
		elseif item.slot == "Back" then
			d.BackAccessory = tostring(item.id)
		elseif item.slot == "Neck" then
			d.NeckAccessory = tostring(item.id)
		end
	end
	return d
end

-- pede o avatar ao Roblox; devolve nil + motivo se falhar ou demorar demais
local function build(skin: GameConfig.EnemySkin, items: { Item }, scale: number): (Model?, string?)
	local done, model, err = false, nil :: Model?, nil :: string?
	task.spawn(function()
		local ok, result = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(describe(skin, items, scale), Enum.HumanoidRigType.R15)
		end)
		if done then
			return -- respondeu depois do limite
		end
		if ok and result then
			model = result
		else
			err = tostring(result)
		end
		done = true
	end)
	local started = os.clock()
	while not done and os.clock() - started < REQUEST_TIMEOUT do
		task.wait()
	end
	if not done then
		done = true
		err = "sem resposta"
	end
	return model, err
end

local function request(id: string, skin: GameConfig.EnemySkin, scale: number): Model?
	local items: { Item } = {}
	for slot, assetId in pairs(skin.Items) do
		table.insert(items, { slot = slot, id = assetId })
	end
	local model = build(skin, items, scale)
	if model then
		return model
	end
	-- algum item falhou: testa todos ao mesmo tempo, um por um, e fica com os que funcionam
	local good: { Item } = {}
	local pending = #items
	for _, item in ipairs(items) do
		task.spawn(function()
			local test, err = build(skin, { item }, scale)
			if test then
				test:Destroy()
				table.insert(good, item)
			else
				warn(string.format("[EnemySkin] %s: item %s (%d) não carregou: %s", id, item.slot, item.id, err or "?"))
			end
			pending -= 1
		end)
	end
	while pending > 0 do
		task.wait()
	end
	return (build(skin, good, scale)) -- sem nenhum item, ainda é o avatar R15 padrão do Roblox
end

local function prepare(model: Model): Model
	for _, child in ipairs(model:GetDescendants()) do
		if child:IsA("LuaSourceContainer") then
			child:Destroy() -- o script Animate só funciona em jogadores; aqui quem anima é EnemySkin.animate
		elseif child:IsA("BasePart") then
			child.Anchored = false
			if child.Parent and child.Parent:IsA("Accessory") then
				child.CanCollide = false
				child.CanTouch = false
			end
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.RequiresNeck = false
	end
	return model
end

--------------------------------------------------------------------------------
-- MOLDES: a primeira chamada de cada inimigo ESPERA o catálogo; as outras clonam
--------------------------------------------------------------------------------
local molds: { [string]: Model } = {}
local loading: { [string]: boolean } = {}

function EnemySkin.wear(id: string, skin: GameConfig.EnemySkin, scale: number): Model
	while loading[id] do
		task.wait()
	end
	if not molds[id] then
		loading[id] = true
		while not molds[id] do
			local model = request(id, skin, scale)
			if model and model:FindFirstChild("HumanoidRootPart") and model:FindFirstChildOfClass("Humanoid") then
				molds[id] = prepare(model)
			else
				warn("[EnemySkin] " .. id .. ": o Roblox não respondeu; tentando de novo.")
				task.wait(RETRY_DELAY)
			end
		end
		loading[id] = nil
	end
	return molds[id]
end

function EnemySkin.load(config: GameConfig.Enemy): Model
	return EnemySkin.wear(config.Id, GameConfig.EnemySkins[config.Id] or GameConfig.EnemySkins.Bandido, config.Scale)
end

function EnemySkin.create(config: GameConfig.Enemy): Model
	return EnemySkin.load(config):Clone()
end

-- altura da sola do pé, medida no próprio avatar: cada um tem uma altura diferente
local function soleOf(model: Model, root: BasePart, hip: number): number
	local low: number? = nil
	for _, name in ipairs({ "LeftFoot", "RightFoot" }) do
		local foot = model:FindFirstChild(name)
		if foot and foot:IsA("BasePart") then
			local cf, half = foot.CFrame, foot.Size / 2
			local bottom = cf.Position.Y - math.abs(cf.RightVector.Y) * half.X - math.abs(cf.UpVector.Y) * half.Y - math.abs(cf.LookVector.Y) * half.Z
			low = math.min(low or bottom, bottom)
		end
	end
	return low or root.Position.Y - root.Size.Y / 2 - hip
end

-- põe o avatar de pé com a sola do sapato na altura de `cf`, olhando para a frente dele
function EnemySkin.stand(model: Model, cf: CFrame)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local hip = if humanoid.HipHeight and humanoid.HipHeight > 0 then humanoid.HipHeight else 2
	model:PivotTo(cf * CFrame.new(0, hip + root.Size.Y / 2, 0) * root.CFrame:ToObjectSpace(model:GetPivot())) -- pelo tronco, não importa qual é a peça principal
	model:PivotTo(model:GetPivot() + Vector3.new(0, cf.Position.Y - soleOf(model, root, hip), 0))
end

--------------------------------------------------------------------------------
-- ANIMAÇÕES OFICIAIS (o servidor toca e o Roblox mostra para todos os jogadores)
--------------------------------------------------------------------------------
local WALK_STUDS = 12 -- velocidade (studs/s) em que a passada oficial combina com o chão, no tamanho normal

local function loadTrack(animator: Animator, id: number, priority: Enum.AnimationPriority, looped: boolean): AnimationTrack?
	local animation = Instance.new("Animation")
	animation.AnimationId = "rbxassetid://" .. id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		warn("[EnemySkin] animação " .. id .. " não carregou: " .. tostring(track))
		return nil
	end
	track.Priority = priority
	track.Looped = looped
	return track
end

-- quem fica parado (NPC de missão): respira do seu jeito, olha em volta de vez em quando e cumprimenta quem chega.
-- Devolve a função que faz o cumprimento.
function EnemySkin.idle(model: Model, skin: GameConfig.EnemySkin): () -> ()
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return function() end
	end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	local idle = loadTrack(animator, skin.IdleAnimation, Enum.AnimationPriority.Idle, true)
	if idle then
		idle:Play()
	end
	local look = if skin.LookAnimation then loadTrack(animator, skin.LookAnimation, Enum.AnimationPriority.Movement, false) else nil
	local greet = if skin.Greet then loadTrack(animator, skin.Greet, Enum.AnimationPriority.Action, false) else nil
	if look then
		task.spawn(function()
			while model.Parent do
				task.wait(6 + math.random() * 9)
				if model.Parent and not (greet and greet.IsPlaying) then
					look:Play(0.35)
				end
			end
		end)
	end
	return function()
		if greet and not greet.IsPlaying then
			greet:Play(0.25)
		end
	end
end

local idles: { [Model]: AnimationTrack } = setmetatable({}, { __mode = "k" }) :: any
local attacks: { [Model]: AnimationTrack } = setmetatable({}, { __mode = "k" }) :: any

-- Chame com o modelo já no Workspace. Parado: respira e se mexe. Andando: passada no ritmo da velocidade.
function EnemySkin.animate(model: Model, config: GameConfig.Enemy)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	local skin = GameConfig.EnemySkins[config.Id] or GameConfig.EnemySkins.Bandido
	local idle = loadTrack(animator, skin.IdleAnimation, Enum.AnimationPriority.Idle, true)
	local walk = loadTrack(animator, skin.WalkAnimation, Enum.AnimationPriority.Movement, true)
	local attack = loadTrack(animator, GameConfig.Animations.AttackR15[1], Enum.AnimationPriority.Action, false)
	if attack then
		attacks[model] = attack
	end
	if idle then
		idles[model] = idle
		idle:Play()
		idle.TimePosition = math.random() * 1.5 -- cada um num ponto diferente, para não se mexerem todos iguais
	end
	if walk then
		hum.Running:Connect(function(speed: number)
			if speed > 0.75 then
				if not walk.IsPlaying then
					walk:Play(0.2)
				end
				walk:AdjustSpeed(math.clamp(speed / (WALK_STUDS * config.Scale), 0.4, 2))
			elseif walk.IsPlaying then
				walk:Stop(0.25)
			end
		end)
	end
end

-- ninguém por perto: a animação de parado também descansa (tocando, ela custa no servidor e na tela de todos)
function EnemySkin.doze(model: Model, asleep: boolean)
	local track = idles[model]
	if not track then
		return
	elseif asleep then
		track:Stop(0.3)
	else
		track:Play(0.3)
		track.TimePosition = math.random() * 1.5
	end
end

function EnemySkin.attack(model: Model)
	local track = attacks[model]
	if track then
		track:Play(0.1)
	end
end

return EnemySkin
