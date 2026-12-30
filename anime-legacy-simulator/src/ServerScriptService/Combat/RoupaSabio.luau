--!strict
-- RoupaSabio (ModuleScript) — ServerScriptService > Combat > RoupaSabio
-- A ROUPA DOS MODOS SÁBIO E RIKUDOU: itens da loja do Roblox (GameConfig.RoupaModos) que entram no corpo quando o modo liga e saem quando ele acaba.
-- No Modo Rikudou a pele também fica amarela (GameConfig.PeleModos) e o cabelo do jogador dá lugar ao do modo.
-- O personagem é R6: nele o Roblox não veste camisa 3D "por cima" (layered clothing), então o volume vem de acessórios 3D rígidos (manto e mangas) sobre camisa e calça.
-- O próprio Roblox monta os itens num boneco-molde (HumanoidDescription); daqui saem cópias. A roupa do jogador fica guardada e volta igual.
-- Item que não carregar é ignorado com aviso no Output, e o jogo tenta de novo na próxima vez.

local Players = game:GetService("Players")
local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("GameConfig"))
local OWNER = "Vendaval"
local TAG = "RoupaSabio" -- atributo das peças que este módulo colocou
local PATIENCE = 15 -- segundos esperando cada resposta da loja

local RoupaSabio = {}
type Worn = { char: Model, added: { Instance }, stored: { Instance }, hidden: { [any]: number }, skin: { { any } } }
local worn: { [Player]: Worn } = {}
local pieces: { [string]: { [string]: Instance } } = {} -- modo -> molde de cada item, pronto para copiar
local loading: { [string]: boolean } = {}

local FIELD: { [string]: string } = { Shirt = "Shirt", Pants = "Pants", Manto = "BackAccessory", MangaDireita = "ShouldersAccessory", MangaEsquerda = "ShouldersAccessory", Rosto = "FaceAccessory", Cabelo = "HairAccessory" }
local TOP: { [Enum.AccessoryType]: boolean } = { [Enum.AccessoryType.Hair] = true, [Enum.AccessoryType.Hat] = true } -- o cabelo e o chapéu do jogador atravessariam o do modo

-- um item de cada vez: se um saiu da loja, os outros continuam
local function fetch(mode: string, slot: string, id: number)
	local model: Model?, err: string?, done = nil, "sem resposta", false
	task.spawn(function()
		local ok, result = pcall(function()
			local ask = Instance.new("HumanoidDescription")
			local field = FIELD[slot];
			(ask :: any)[field] = if field == slot then id else tostring(id)
			return Players:CreateHumanoidModelFromDescriptionAsync(ask, Enum.HumanoidRigType.R6)
		end)
		if done then
			if ok and result then
				result:Destroy() -- respondeu depois do limite
			end
			return
		end
		if ok then
			model = result
		else
			err = tostring(result)
		end
		done = true
	end)
	local started = os.clock()
	while not done and os.clock() - started < PATIENCE do
		task.wait()
	end
	done = true
	local class = if slot == "Shirt" or slot == "Pants" then slot else "Accessory"
	local found = model and model:FindFirstChildOfClass(class)
	if found then
		found.Parent = nil
		for _, d in ipairs(found:GetDescendants()) do
			if d:IsA("Weld") or d:IsA("LuaSourceContainer") then
				d:Destroy() -- a solda do molde aponta para o boneco dele
			elseif d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, false, true
			end
		end
		found:SetAttribute(TAG, true)
		pieces[mode][slot] = found
	else
		warn(string.format("[RoupaSabio] %s (%d) não carregou: %s", slot, id, if model then "item vazio" else err or "?"))
	end
	if model then
		model:Destroy()
	end
end
function RoupaSabio.preload(mode: string)
	while loading[mode] do
		task.wait()
	end
	loading[mode] = true
	pieces[mode] = pieces[mode] or {}
	local left = 0
	for slot, id in pairs(GameConfig.RoupaModos[mode]) do
		if not pieces[mode][slot] then
			left += 1
			task.spawn(function()
				fetch(mode, slot, id)
				left -= 1
			end)
		end
	end
	while left > 0 do
		task.wait()
	end
	loading[mode] = false
end

function RoupaSabio.strip(player: Player)
	local w = worn[player]
	if not w then
		return
	end
	worn[player] = nil
	for _, thing in ipairs(w.added) do
		thing:Destroy()
	end
	for handle, alpha in pairs(w.hidden) do
		if handle.Parent then
			handle.Transparency = alpha
		end
	end
	for _, one in ipairs(w.skin) do
		if one[1].Parent then
			one[1][one[2]] = one[3]
		end
	end
	for _, thing in ipairs(w.stored) do
		if w.char.Parent then
			thing.Parent = w.char
		else
			thing:Destroy()
		end
	end
end
local LIMBS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local function tint(w: Worn, color: Color3)
	local function paint(thing: any, key: string)
		table.insert(w.skin, { thing, key, thing[key] })
		thing[key] = color
	end
	local body = w.char:FindFirstChildOfClass("BodyColors")
	for _, name in ipairs(LIMBS) do
		if body then
			paint(body, name .. "Color3")
		end
	end
	for _, part in ipairs(w.char:GetChildren()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			paint(part, "Color")
		end
	end
end
function RoupaSabio.wear(player: Player, mode: string)
	local skin = GameConfig.PeleModos[mode]
	RoupaSabio.preload(mode)
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not human or human.Health <= 0 or player:GetAttribute(mode) ~= true then
		return -- o modo acabou enquanto a loja respondia
	end
	RoupaSabio.strip(player)
	local w: Worn = { char = char, added = {}, stored = {}, hidden = {}, skin = {} }
	worn[player] = w
	local set = pieces[mode]
	if skin then
		tint(w, skin)
	end
	for _, thing in ipairs(char:GetChildren()) do
		if (thing:IsA("Shirt") and set.Shirt) or (thing:IsA("Pants") and set.Pants) or (thing:IsA("ShirtGraphic") and set.Shirt) then
			thing.Parent = nil
			table.insert(w.stored, thing)
		elseif thing:IsA("Accessory") and ((set.Manto and (thing.AccessoryType == Enum.AccessoryType.Back or thing.AccessoryType == Enum.AccessoryType.Shoulder)) or (set.Cabelo and TOP[thing.AccessoryType])) then
			local handle = thing:FindFirstChild("Handle") -- capa, asa ou ombreira do jogador atravessaria o manto
			if handle and handle:IsA("BasePart") then
				w.hidden[handle] = handle.Transparency
				handle.Transparency = 1
				for _, d in ipairs(handle:GetDescendants()) do -- capa de mais de uma malha
					if d:IsA("BasePart") then
						w.hidden[d] = d.Transparency
						d.Transparency = 1
					end
				end
			end
		elseif thing:IsA("Folder") and thing.Name == "Aparencia" then -- camisa e calça da página APARÊNCIA
			for _, piece in ipairs(thing:GetChildren()) do
				if (piece:GetAttribute("Aparencia") == "Camisa" and set.Shirt) or (piece:GetAttribute("Aparencia") == "Calca" and set.Pants) then
					for _, d in ipairs({ piece, table.unpack(piece:GetDescendants()) }) do
						if d:IsA("BasePart") or d:IsA("Decal") then
							w.hidden[d] = d.Transparency
							d.Transparency = 1
						end
					end
				end
			end
		end
	end
	for _, piece in pairs(set) do
		local copy = piece:Clone()
		table.insert(w.added, copy)
		if copy:IsA("Accessory") then
			human:AddAccessory(copy) -- o Roblox prende pelo ponto certo do corpo (costas, ombro direito, ombro esquerdo)
		else
			copy.Parent = char
		end
	end
end

local function ready()
	for mode in pairs(GameConfig.RoupaModos) do
		task.spawn(RoupaSabio.preload, mode)
	end
end
local function watch(player: Player)
	player:GetAttributeChangedSignal("EquippedPower"):Connect(function()
		if player:GetAttribute("EquippedPower") == OWNER then
			ready() -- já deixa pronta para quando o modo ligar
		end
	end)
	for mode in pairs(GameConfig.RoupaModos) do
		player:GetAttributeChangedSignal(mode):Connect(function()
			if player:GetAttribute(mode) == true then
				task.spawn(RoupaSabio.wear, player, mode)
			elseif not GameConfig.modeOf(player) then
				RoupaSabio.strip(player)
			end
		end)
	end
	player.CharacterRemoving:Connect(function()
		RoupaSabio.strip(player)
	end)
	if player:GetAttribute("EquippedPower") == OWNER then
		ready()
	end
end
function RoupaSabio.start()
	for _, player in ipairs(Players:GetPlayers()) do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(RoupaSabio.strip)
end

return RoupaSabio
