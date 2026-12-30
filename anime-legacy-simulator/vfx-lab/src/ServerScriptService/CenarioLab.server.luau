--!strict
-- CenarioLab (Script) — ServerScriptService. Monta os bonecos de teste em Workspace > Bonecos.
--   "Boneco R6" e "Boneco R15": fazem os efeitos no lugar do jogador (prévia, sem dano)
--   "Alvo ...": recebem dano de verdade, calculado pelo servidor, e se curam sozinhos

local Players = game:GetService("Players")

local pasta = Instance.new("Folder")
pasta.Name = "Bonecos"
pasta.Parent = workspace

local function descreve(pele: Color3, camisa: Color3, calca: Color3): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	d.HeadColor, d.LeftArmColor, d.RightArmColor = pele, pele, pele
	d.TorsoColor, d.LeftLegColor, d.RightLegColor = camisa, calca, calca
	return d
end

local function boneco(nome: string, rig: Enum.HumanoidRigType, lugar: CFrame, camisa: Color3, cura: boolean)
	local ok, r = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(descreve(Color3.fromRGB(214, 178, 148), camisa, Color3.fromRGB(58, 62, 78)), rig)
	end)
	if not ok then
		warn(`[VfxLab] não criei {nome}: {r}`)
		return
	end
	local modelo = r :: Model
	local hum = modelo:FindFirstChildOfClass("Humanoid")
	local raiz = modelo:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not raiz then
		modelo:Destroy()
		return
	end
	modelo.Name = nome
	local animar = modelo:FindFirstChild("Animate")
	if animar then
		animar:Destroy() -- o script de animação padrão brigaria com as poses dos efeitos
	end
	hum.DisplayName = nome
	hum.BreakJointsOnDeath = false
	hum.HealthDisplayType = if cura then Enum.HumanoidHealthDisplayType.AlwaysOn else Enum.HumanoidHealthDisplayType.AlwaysOff
	local altura = if rig == Enum.HumanoidRigType.R6 then 3 else hum.HipHeight + raiz.Size.Y / 2
	modelo:PivotTo(lugar + Vector3.yAxis * altura)
	raiz.Anchored = true
	if cura then
		hum.MaxHealth, hum.Health = 500, 500
		local vez = 0
		hum.HealthChanged:Connect(function(vida: number)
			if vida < hum.MaxHealth then
				vez += 1
				local minha = vez
				task.delay(3, function() -- três segundos sem apanhar: vida cheia de novo
					if minha == vez then
						hum.Health = hum.MaxHealth
					end
				end)
			end
		end)
	end
	modelo.Parent = pasta
end

local R6, R15 = Enum.HumanoidRigType.R6, Enum.HumanoidRigType.R15
local VIRA = CFrame.Angles(0, math.pi, 0)
local azul, tijolo = Color3.fromRGB(96, 116, 158), Color3.fromRGB(158, 88, 74)
task.spawn(boneco, "Boneco R6", R6, CFrame.new(-26, 0, 0), azul, false)
task.spawn(boneco, "Boneco R15", R15, CFrame.new(26, 0, 0), azul, false)
task.spawn(boneco, "Alvo perto", R6, CFrame.new(0, 0, -8) * VIRA, tijolo, true)
task.spawn(boneco, "Alvo do lado", R15, CFrame.new(5, 0, -10) * VIRA, tijolo, true)
task.spawn(boneco, "Alvo longe", R6, CFrame.new(0, 0, -26) * VIRA, tijolo, true)
