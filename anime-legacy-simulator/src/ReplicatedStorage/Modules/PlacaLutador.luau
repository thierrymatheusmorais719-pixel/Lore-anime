--!strict
-- PlacaLutador (ModuleScript) — ReplicatedStorage > Modules > PlacaLutador
-- Uma linha pequena em cima dos golpes: o nome do lutador em uso e, só quando existe, o estado dele (Desperto, Protegido, Na guarda,
-- Guarda fraca, Atordoado). Tudo vem dos atributos que o servidor escreve. Roda só no CLIENTE.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Modules = script.Parent
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local MoveConfig = require(Modules:WaitForChild("MoveConfig"))
local Ui = require(Modules:WaitForChild("FantasyUi"))

local PlacaLutador = {}
type State = { text: string, color: Color3 }
local RED, BLUE, GOLD = Color3.fromRGB(255, 104, 92), Color3.fromRGB(128, 196, 255), Color3.fromRGB(255, 206, 96)

-- o estado mais importante agora; nil = nada a dizer
function PlacaLutador.state(player: Player, now: number): State?
	local function at(name: string): number
		local v = player:GetAttribute(name)
		return if type(v) == "number" then v else 0
	end
	local stun = at("StunUntil") - now
	if stun > 0 then
		return { text = string.format("Atordoado %.1f", stun), color = RED }
	elseif player:GetAttribute("Blocking") == true then
		local posture = player:GetAttribute("Posture")
		local weak = type(posture) == "number" and posture < MoveConfig.Block.Posture * 0.35
		return if weak then { text = "Guarda fraca", color = RED } else { text = "Na guarda", color = BLUE }
	elseif at("ShieldUntil") - now > 0 then
		return { text = string.format("Protegido %.1f", at("ShieldUntil") - now), color = BLUE }
	elseif player:GetAttribute("Awakened") == true and not (player.Character and player.Character:GetAttribute("EmCena")) then -- a cena do despertar não leva escrita
		return { text = "Desperto", color = GOLD }
	end
	return nil
end

function PlacaLutador.mount(parent: Instance, position: UDim2, anchor: Vector2, align: Enum.TextXAlignment): TextLabel
	local player = Players.LocalPlayer
	local label = Ui.label(parent, "PlacaLutador", "", position, UDim2.fromOffset(330, 18), 15, align)
	label.AnchorPoint = anchor
	label.RichText = true
	label.TextStrokeTransparency = 0.25
	local due = 0
	RunService.Heartbeat:Connect(function()
		local clock = os.clock()
		if clock < due then
			return
		end
		due = clock + 0.1
		local power = GameConfig.getPower((player:GetAttribute("EquippedPower") or GameConfig.DefaultPowerId) :: any)
		local state = PlacaLutador.state(player, workspace:GetServerTimeNow())
		local want = if power then string.format('<font color="#%s">%s</font>', power.AuraColor:Lerp(Color3.new(1, 1, 1), 0.45):ToHex(), power.Name) else ""
		if state then
			want ..= string.format('  ·  <font color="#%s">%s</font>', state.color:ToHex(), state.text)
		end
		if label.Text ~= want then
			label.Text = want
		end
	end)
	return label
end

return PlacaLutador
