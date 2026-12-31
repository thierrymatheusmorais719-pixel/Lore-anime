--!strict
-- AuraClient (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > AuraClient
-- Liga a aura do personagem (VfxAuraPack, do pacote do dono do jogo; quem não está nele usa a desenhada, VfxAura) em quem está DESPERTO e desliga quando o Despertar acaba. Fora do Despertar ninguém tem aura.
-- Quem decide é o servidor: ele escreve o atributo Awakened no Player; aqui fica só o desenho, em todos os jogadores.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local VfxAura = require(Modules:WaitForChild("VfxAura"))
local VfxAuraPack = require(Modules:WaitForChild("VfxAuraPack"))
local VfxRastro = require(Modules:WaitForChild("VfxRastro"))
local VfxRegente = require(Modules:WaitForChild("VfxRegente"))

local host = Instance.new("Folder")
host.Name = "Auras"
host.Parent = workspace

local auras: { [Player]: VfxAura.Aura } = {}
local packs: { [Player]: VfxAuraPack.Aura } = {}

local function colors(player: Player): (Color3, Color3)
	local power = GameConfig.getPower((player:GetAttribute("EquippedPower") or GameConfig.DefaultPowerId) :: any)
	if not power then
		return Color3.fromRGB(255, 206, 96), Color3.new(1, 1, 1)
	end
	local color = if power.Id == GameConfig.Banshoman.Power then VfxRastro.Blue.c else power.AuraColor -- o fogo do Shinra desperto é azul
	local _, sat = color:ToHSV()
	if sat < 0.15 then -- poder branco: a cor vem da segunda, senão a aura some no céu claro
		local _, other = power.SecondaryColor:ToHSV()
		color = if other >= 0.15 then power.SecondaryColor else Color3.fromRGB(120, 186, 255)
	end
	return color, color:Lerp(Color3.new(1, 1, 1), 0.82)
end

-- a aura do pacote; devolve se este personagem tem uma
local function packed(player: Player, char: Model?, root: Instance?, on: boolean, hidden: boolean, dt: number, camera: Camera): boolean
	local a = packs[player]
	local id = player:GetAttribute("EquippedPower") :: any
	local tint: Color3? = nil
	if id == GameConfig.Banshoman.Power then -- Shinra: azul na Pressão da Morte, dourada no Banshoman
		tint = if player:GetAttribute(GameConfig.Banshoman.Attribute) == true then VfxRastro.Star.c else VfxRastro.Blue.c
	end
	if a and (a.root ~= root or not a.root.Parent or (on and (a.leaving ~= nil or a.id ~= id or a.tint ~= tint))) then -- renasceu, trocou de personagem ou despertou de novo
		VfxAuraPack.destroy(a)
		packs[player] = nil
		a = nil :: any
	end
	if not a and on and id and char and root and root:IsA("BasePart") then
		a = VfxAuraPack.new(char, root, id, host, tint) :: any
		packs[player] = a
	end
	if not a then
		return false
	end
	if not on then
		VfxAuraPack.leave(a)
	end
	if not VfxAuraPack.step(a, dt, camera, hidden) then
		VfxAuraPack.destroy(a)
		packs[player] = nil
	end
	return true
end

Players.PlayerRemoving:Connect(function(player: Player)
	local pack = packs[player]
	packs[player] = nil
	if pack then
		VfxAuraPack.destroy(pack)
	end
	local a = auras[player]
	auras[player] = nil
	if a then
		VfxAura.destroy(a)
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local a = auras[player]
		local on = player:GetAttribute("Awakened") == true
		if not a and not packs[player] and not on then
			continue
		end
		local char = player.Character
		on = on and not (char and char:GetAttribute("EmCena")) -- a cena do Bankai não leva aura por cima
		if not a and not packs[player] and not on then
			continue
		end
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local head = char and char:FindFirstChild("Head")
		local hidden = VfxRegente.dressed(char) or not head or not head:IsA("BasePart") or head.Transparency >= 0.95 or head.LocalTransparencyModifier >= 0.9
		if packed(player, char, root, on, hidden, math.min(dt, 0.1), camera) then
			if a then -- trocou de personagem no meio: a desenhada sai
				VfxAura.destroy(a)
				auras[player] = nil
			end
			continue
		end
		if a and (a.root ~= root or not a.root.Parent or (on and a.leaving)) then -- renasceu, trocou de corpo ou despertou de novo
			VfxAura.destroy(a)
			auras[player] = nil
			a = nil :: any
		end
		if not a and on and char and root and root:IsA("BasePart") then
			local color, hot = colors(player)
			a = VfxAura.new(char, root, color, hot, host)
			auras[player] = a
		end
		if a then
			if not on then
				VfxAura.leave(a)
			else
				VfxAura.recolor(a, colors(player))
			end
			if not VfxAura.step(a, math.min(dt, 0.1), camera, hidden, host) then
				VfxAura.destroy(a)
				auras[player] = nil
			end
		end
	end
end)
