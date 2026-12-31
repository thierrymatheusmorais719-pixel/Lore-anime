--!strict
-- AuraClient (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > AuraClient
-- Liga a aura 2.5D (VfxAura) em quem está DESPERTO e desliga quando o Despertar acaba. Fora do Despertar ninguém tem aura.
-- Quem decide é o servidor: ele escreve o atributo Awakened no Player; aqui fica só o desenho, em todos os jogadores.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local VfxAura = require(Modules:WaitForChild("VfxAura"))
local VfxRegente = require(Modules:WaitForChild("VfxRegente"))

local host = Instance.new("Folder")
host.Name = "Auras"
host.Parent = workspace

local auras: { [Player]: VfxAura.Aura } = {}

local function colors(player: Player): (Color3, Color3)
	local power = GameConfig.getPower((player:GetAttribute("EquippedPower") or GameConfig.DefaultPowerId) :: any)
	if not power then
		return Color3.fromRGB(255, 206, 96), Color3.new(1, 1, 1)
	end
	local color = power.AuraColor
	local _, sat = color:ToHSV()
	if sat < 0.15 then -- poder branco: a cor vem da segunda, senão a aura some no céu claro
		local _, other = power.SecondaryColor:ToHSV()
		color = if other >= 0.15 then power.SecondaryColor else Color3.fromRGB(120, 186, 255)
	end
	return color, color:Lerp(Color3.new(1, 1, 1), 0.82)
end

Players.PlayerRemoving:Connect(function(player: Player)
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
		if not a and not on then
			continue
		end
		local char = player.Character
		on = on and not (char and char:GetAttribute("EmCena")) -- a cena do Bankai não leva aura por cima
		if not a and not on then
			continue
		end
		local root = char and char:FindFirstChild("HumanoidRootPart")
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
			local head = (char :: Model):FindFirstChild("Head")
			local hidden = VfxRegente.dressed(char) or not head or not head:IsA("BasePart") or head.Transparency >= 0.95 or head.LocalTransparencyModifier >= 0.9
			if not VfxAura.step(a, math.min(dt, 0.1), camera, hidden, host) then
				VfxAura.destroy(a)
				auras[player] = nil
			end
		end
	end
end)
