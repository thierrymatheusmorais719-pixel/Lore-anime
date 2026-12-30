-- Mock MÍNIMO da API do Roblox para rodar os construtores de modelos fora do Studio.
-- Não simula física/render; serve para pegar erros de execução (nil, propriedade, matemática).

local function clamp(x, a, b)
	return math.max(a, math.min(b, x))
end

-- Vector3 --------------------------------------------------------------------
local V3 = {}
V3.__index = V3
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a, b)
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__unm = function(a)
	return v3(-a.X, -a.Y, -a.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		return v3(b.X * a, b.Y * a, b.Z * a)
	elseif type(b) == "number" then
		return v3(a.X * b, a.Y * b, a.Z * b)
	end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b)
	if type(b) == "number" then
		return v3(a.X / b, a.Y / b, a.Z / b)
	end
	return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
V3.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
V3.__index = function(t, k)
	if k == "Magnitude" then
		return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
	elseif k == "Unit" then
		local m = math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
		return m > 0 and v3(t.X / m, t.Y / m, t.Z / m) or v3(0, 0, 0)
	end
	return V3[k]
end
function V3.Dot(a, b)
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
function V3.Min(a, b)
	return v3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
end
function V3.Max(a, b)
	return v3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
end
function V3.Cross(a, b)
	return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
function V3.Lerp(a, b, t)
	return a + (b - a) * t
end
Vector3 = { new = v3, zero = v3(0, 0, 0), one = v3(1, 1, 1), xAxis = v3(1, 0, 0), yAxis = v3(0, 1, 0), zAxis = v3(0, 0, 1) }
local V2 = {}
local function v2(x, y)
	return setmetatable({ X = x or 0, Y = y or 0 }, V2)
end
local function lerp2(a, b, t)
	return v2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t)
end
V2.__index = function(v, k)
	if k == "Lerp" then
		return lerp2
	end
	local m = math.sqrt(v.X * v.X + v.Y * v.Y)
	return if k == "Magnitude" then m elseif k == "Unit" then v2(v.X / m, v.Y / m) else nil
end
V2.__add = function(a, b)
	return v2(a.X + b.X, a.Y + b.Y)
end
V2.__sub = function(a, b)
	return v2(a.X - b.X, a.Y - b.Y)
end
V2.__mul = function(a, b)
	return if type(b) == "number" then v2(a.X * b, a.Y * b) elseif type(a) == "number" then v2(a * b.X, a * b.Y) else v2(a.X * b.X, a.Y * b.Y)
end
V2.__div = function(a, b)
	return v2(a.X / b, a.Y / b)
end
Vector2 = { new = v2, zero = v2(0, 0) }

-- CFrame (rotação 3x3 + posição) -------------------------------------------------
local CFm = {}
local function cf(px, py, pz, r)
	return setmetatable({ p = v3(px, py, pz), r = r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 } }, CFm)
end
local function mulR(a, b)
	local r = {}
	for i = 0, 2 do
		for j = 0, 2 do
			r[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[3 + j + 1] + a[i * 3 + 3] * b[6 + j + 1]
		end
	end
	return r
end
local function rotV(r, v)
	return v3(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z)
end
local function transpose(r)
	return { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] }
end
CFm.__mul = function(a, b)
	if getmetatable(b) == CFm then
		local p = a.p + rotV(a.r, b.p)
		return cf(p.X, p.Y, p.Z, mulR(a.r, b.r))
	end
	return a.p + rotV(a.r, b)
end
CFm.__add = function(a, v)
	return cf(a.p.X + v.X, a.p.Y + v.Y, a.p.Z + v.Z, a.r)
end
CFm.__sub = function(a, v)
	return cf(a.p.X - v.X, a.p.Y - v.Y, a.p.Z - v.Z, a.r)
end
CFm.__index = function(t, k)
	if k == "Position" or k == "p" then
		return rawget(t, "p")
	elseif k == "Rotation" then
		return cf(0, 0, 0, t.r)
	elseif k == "LookVector" then
		return v3(-t.r[3], -t.r[6], -t.r[9])
	elseif k == "UpVector" then
		return v3(t.r[2], t.r[5], t.r[8])
	elseif k == "RightVector" or k == "XVector" then
		return v3(t.r[1], t.r[4], t.r[7])
	elseif k == "YVector" then
		return v3(t.r[2], t.r[5], t.r[8])
	elseif k == "ZVector" then
		return v3(t.r[3], t.r[6], t.r[9])
	elseif k == "X" then
		return t.p.X
	elseif k == "Y" then
		return t.p.Y
	elseif k == "Z" then
		return t.p.Z
	end
	return CFm[k]
end
function CFm.GetComponents(a)
	return a.p.X, a.p.Y, a.p.Z, table.unpack(a.r)
end
function CFm.Inverse(a)
	local rt = transpose(a.r)
	local p = rotV(rt, -a.p)
	return cf(p.X, p.Y, p.Z, rt)
end
function CFm.PointToWorldSpace(a, v)
	return a * v
end
function CFm.PointToObjectSpace(a, v)
	return a:Inverse() * v
end
function CFm.VectorToWorldSpace(a, v)
	return rotV(a.r, v)
end
function CFm.VectorToObjectSpace(a, v)
	return rotV(transpose(a.r), v)
end
function CFm.ToObjectSpace(a, b)
	return a:Inverse() * b
end
function CFm.Lerp(a, b, t)
	local p = a.p:Lerp(b.p, t)
	-- giro pelo caminho mais curto (eixo e ângulo), como no Roblox
	local d = mulR(transpose(a.r), b.r)
	local angle = math.acos(math.clamp((d[1] + d[5] + d[9] - 1) / 2, -1, 1))
	if angle < 1e-6 or t >= 1 then
		return cf(p.X, p.Y, p.Z, if t <= 0 then a.r else b.r)
	end
	local axis = v3(d[8] - d[6], d[3] - d[7], d[4] - d[2])
	if angle > math.pi - 1e-3 then -- meia volta: o eixo sai da diagonal
		local x, y, z = math.sqrt(math.max(0, (d[1] + 1) / 2)), math.sqrt(math.max(0, (d[5] + 1) / 2)), math.sqrt(math.max(0, (d[9] + 1) / 2))
		if x >= y and x >= z then
			y, z = d[2] / (2 * x), d[3] / (2 * x)
		elseif y >= z then
			x, z = d[2] / (2 * y), d[6] / (2 * y)
		else
			x, y = d[3] / (2 * z), d[6] / (2 * z)
		end
		axis = v3(x, y, z)
	end
	axis = axis.Unit
	local c, s = math.cos(angle * t), math.sin(angle * t)
	local k, x, y, z = 1 - c, axis.X, axis.Y, axis.Z
	return cf(p.X, p.Y, p.Z, mulR(a.r, { c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k }))
end
local function angles(x, y, z)
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	local rx = { 1, 0, 0, 0, cx, -sx, 0, sx, cx }
	local ry = { cy, 0, sy, 0, 1, 0, -sy, 0, cy }
	local rz = { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }
	return cf(0, 0, 0, mulR(mulR(rx, ry), rz))
end
local function lookAt(pos, target)
	local f = (target - pos)
	if f.Magnitude < 1e-9 then
		return cf(pos.X, pos.Y, pos.Z)
	end
	f = f.Unit
	local up = v3(0, 1, 0)
	if math.abs(f:Dot(up)) > 0.999 then
		up = v3(0, 0, 1)
	end
	local right = f:Cross(up).Unit
	local u = right:Cross(f)
	local back = -f
	return cf(pos.X, pos.Y, pos.Z, { right.X, u.X, back.X, right.Y, u.Y, back.Y, right.Z, u.Z, back.Z })
end
CFrame = {
	new = function(a, b, c, qx, qy, qz, qw, ...)
		if ... ~= nil then -- 12 números: posição e a matriz do giro, linha por linha
			return cf(a, b, c, { qx, qy, qz, qw, ... })
		end
		if qw ~= nil then
			-- quatérnio (x, y, z, w) -> matriz
			local l = math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw)
			local x, y, z, w = qx / l, qy / l, qz / l, qw / l
			return cf(a, b, c, {
				1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w),
				2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
				2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y),
			})
		end
		if a == nil then
			return cf(0, 0, 0)
		end
		if type(a) == "table" then
			if b then
				return lookAt(a, b)
			end
			return cf(a.X, a.Y, a.Z)
		end
		return cf(a, b or 0, c or 0)
	end,
	Angles = angles,
	fromAxisAngle = function(axis, t)
		local u, c, s = axis.Unit, math.cos(t), math.sin(t)
		local x, y, z, k = u.X, u.Y, u.Z, 1 - c
		return cf(0, 0, 0, { c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k })
	end,
	fromMatrix = function(pos, rx, ry, rz)
		rz = rz or rx:Cross(ry).Unit
		return cf(pos.X, pos.Y, pos.Z, { rx.X, ry.X, rz.X, rx.Y, ry.Y, rz.Y, rx.Z, ry.Z, rz.Z })
	end,
	fromEulerAnglesXYZ = angles,
	fromOrientation = function(x, y, z)
		return angles(0, y, 0) * angles(x, 0, 0) * angles(0, 0, z)
	end,
	lookAt = lookAt,
	identity = cf(0, 0, 0),
}

-- Color3 ---------------------------------------------------------------------
local C3 = {}
C3.__index = C3
local function c3(r, g, b)
	return setmetatable({ R = clamp(r, 0, 1), G = clamp(g, 0, 1), B = clamp(b, 0, 1) }, C3)
end
function C3.Lerp(a, b, t)
	return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
end
function C3.ToHSV(c)
	local mx, mn = math.max(c.R, c.G, c.B), math.min(c.R, c.G, c.B)
	local d = mx - mn
	local h = 0
	if d > 0 then
		if mx == c.R then
			h = ((c.G - c.B) / d) % 6
		elseif mx == c.G then
			h = (c.B - c.R) / d + 2
		else
			h = (c.R - c.G) / d + 4
		end
		h /= 6
	end
	return h, mx > 0 and d / mx or 0, mx
end
function C3.ToHex(c)
	return string.format("%02X%02X%02X", math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255))
end
Color3 = {
	new = c3,
	fromHex = function(h)
		h = string.gsub(h, "#", "")
		return c3(tonumber(string.sub(h, 1, 2), 16) / 255, tonumber(string.sub(h, 3, 4), 16) / 255, tonumber(string.sub(h, 5, 6), 16) / 255)
	end,
	fromRGB = function(r, g, b)
		return c3(r / 255, g / 255, b / 255)
	end,
	fromHSV = function(h, s, v)
		local i = math.floor(h * 6) % 6
		local f = h * 6 - math.floor(h * 6)
		local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
		local rgb = ({ { v, t, p }, { q, v, p }, { p, v, t }, { p, q, v }, { t, p, v }, { v, p, q } })[i + 1]
		return c3(rgb[1], rgb[2], rgb[3])
	end,
}

-- Tipos simples ----------------------------------------------------------------
local function ctor(name)
	return { new = function(...)
		return { __type = name, ... }
	end }
end
NumberSequence = { new = function(a, b)
	local seq = { __type = "NumberSequence", a, b }
	local list = if type(a) == "number" then { { 0, a }, { 1, b or a } } else a
	seq.Keypoints = {}
	for i, k in ipairs(list) do
		seq.Keypoints[i] = { Time = k[1], Value = k[2], Envelope = k[3] or 0 }
	end
	return seq
end }
NumberSequenceKeypoint = ctor("NumberSequenceKeypoint")
ColorSequence = { new = function(a, b)
	local seq = { __type = "ColorSequence", a, b }
	local list = a.R == nil and a or { ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(1, b or a) }
	seq.Keypoints = {}
	for i, k in ipairs(list) do
		seq.Keypoints[i] = { Time = k[1], Value = k[2] }
	end
	return seq
end }
ColorSequenceKeypoint = ctor("ColorSequenceKeypoint")
NumberRange = ctor("NumberRange")
-- UDim / UDim2 com campos reais (Scale/Offset, X/Y) e soma: a prévia da interface (tools/preview/export_ui)
-- calcula o layout a partir deles. Num bloco `do` para não gastar registradores do trecho principal
-- (o simulador concatena tudo num arquivo só e o Luau limita 200 locais por função).
do
local UDimMT = {}
UDimMT.__index = UDimMT
UDimMT.__add = function(a, b)
	return setmetatable({ __type = "UDim", Scale = a.Scale + b.Scale, Offset = a.Offset + b.Offset }, UDimMT)
end
UDimMT.__eq = function(a, b)
	return a.Scale == b.Scale and a.Offset == b.Offset
end
UDim = { new = function(sc, off)
	return setmetatable({ __type = "UDim", Scale = sc or 0, Offset = off or 0 }, UDimMT)
end }
local UDim2MT = {}
UDim2MT.__index = UDim2MT
local function udim2(xs, xo, ys, yo)
	return setmetatable({ __type = "UDim2", X = UDim.new(xs, xo), Y = UDim.new(ys, yo), Width = UDim.new(xs, xo), Height = UDim.new(ys, yo) }, UDim2MT)
end
UDim2MT.__add = function(a, b)
	return udim2(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset)
end
UDim2MT.__sub = function(a, b)
	return udim2(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset)
end
UDim2MT.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y
end
UDim2 = { new = function(xs, xo, ys, yo)
	return udim2(xs or 0, xo or 0, ys or 0, yo or 0)
end, fromScale = function(x, y)
	return udim2(x or 0, 0, y or 0, 0)
end, fromOffset = function(x, y)
	return udim2(0, x or 0, 0, y or 0)
end }
end

-- Enum: qualquer Enum.X.Y existe (os nomes são verificados por tools/api_check.py).
-- Itens são cacheados para que comparações (==) funcionem.
local enumCache = {}
Enum = setmetatable({}, { __index = function(_, enumName)
	local e = enumCache[enumName]
	if not e then
		local items = {}
		e = setmetatable({}, { __index = function(_, item)
			local v = items[item]
			if not v then
				v = { EnumType = enumName, Name = item }
				items[item] = v
			end
			return v
		end })
		enumCache[enumName] = e
	end
	return e
end })

-- Instance -------------------------------------------------------------------
local PART_CLASSES = { Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true, UnionOperation = true, SpawnLocation = true, Seat = true, VehicleSeat = true }
local IS = {
	GuiObject = { Frame = true, TextLabel = true, TextButton = true, TextBox = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, ViewportFrame = true, CanvasGroup = true, VideoFrame = true },
	GuiButton = { TextButton = true, ImageButton = true },
	LuaSourceContainer = { Script = true, LocalScript = true, ModuleScript = true },
	BasePart = PART_CLASSES,
	DataModelMesh = { SpecialMesh = true, BlockMesh = true, CylinderMesh = true, FileMesh = true },
	Decal = { Decal = true, Texture = true },
	Model = { Model = true },
	Motor6D = { Motor6D = true },
	JointInstance = { Motor6D = true, Weld = true },
	ParticleEmitter = { ParticleEmitter = true },
	Light = { PointLight = true, SpotLight = true },
}
local Inst = {}
Inst.__index = function(t, k)
	local m = rawget(Inst, k)
	if m then
		return m
	end
	local props = rawget(t, "_props")
	local v = props[k]
	if v ~= nil then
		return v
	end
	if k == "Position" and props.CFrame then
		return props.CFrame.p
	end
	local hook = __MOCK_INDEX_HOOK and __MOCK_INDEX_HOOK(t, k)
	if hook ~= nil then
		return hook
	end
	local child = rawget(t, "_childByName")[k]
	if child then
		return child
	end
	return nil
end
-- como no Roblox: só propriedade que guarda outra instância aceita nil; cor, tamanho, número ou texto com nil é erro na hora.
-- Material, CanTouch e outras que no Roblox já nascem com valor (e aqui não) passam: ler uma e copiar para outra peça é normal
local NILLABLE: { [string]: boolean } = {}
local BORN: { [string]: boolean } = { Terrain = true, BodyColors = true, Humanoid = true, Lighting = true, Camera = true, Player = true } -- nascem com tudo preenchido no Roblox
for name in string.gmatch("Archivable ActivatedCursorIcon ActivatedCursorIconContent ActivationInstance ActiveController ActiveInstance ActiveScript Adornee Anchored Animation AnimationContent AnimationId AssemblyRootPart Asset Attachment0 Attachment1 AudioContent BaseTextureContent BehaviorWeak BottomImage BottomImageContent BoundInstanceWeak BoundingUI Breakpoint BubbleChatMessageProperties CageMeshContent CageMeshId CameraButtonIcon CameraButtonIconContent CameraSubject CanCollide CanQuery CanTouch CapturesViewConfiguration CastShadow ChainRoot Character ChatWindowMessageProperties Chest ClimbSensor ColorLutContent ColorMap ColorMapContent Controller ControllingHumanoid CoreEffectFolder CoreGuiFolder CurrentCamera CurrentPage CursorIcon CursorIconContent DetailContent DirectChatRequester DisplayImage Driver EmissiveMaskContent Enabled EndAttachment EndBone EndEffector EvaluatePlayerDeviceTrust ExplorerIconContent FallbackImage FallbackImageContent FocusedDataModelSession From Generator GizmoReference Globals Graphic GroundSensor HSRAssetId HSRContent HeadBase Hole HoverHapticEffect HoverImage HoverImageContent HoverInstance Hovered Humanoid Icon IconContent Image ImageContent Index1 Index2 Index3 InputAction Instance LeftAnkle LeftClavicle LeftElbow LeftHip LeftKnee LeftLeg LeftShoulder LeftToeBase LeftWrist LinkedSource ListenerObject LocalPlayer LocalizedImageContent LocalizedTextureContent Locals Locked Massless Material MeshContent MeshId MetalnessMap MetalnessMapContent MidImage MidImageContent Middle1 Middle2 Middle3 MoonTextureContent MoonTextureId MouseIcon MouseIconContent MultipleDocumentInterfaceInstance Neck NextSelectionDown NextSelectionLeft NextSelectionRight NextSelectionUp NonUniformScaleContent NormalMap NormalMapContent Occupant OnAdEvent OnBubbleAdded OnCallInviteInvoked OnChatWindowAdded OnClientInvoke OnClose OnImmersiveBrandedAdDisclosureButtonActivated OnIncomingMessage OnInvoke OnRewardedVideoAdResult OnServerInvoke OnShowRewardedVideoAd OnStopped OverlayTextureContent Owner PackageContent PackageId PantsTemplate PantsTemplateContent Parent Part Part0 Part1 Pinky1 Pinky2 Pinky3 PlaceAvatarRules Player PlayerListConfiguration PlayerToHideFrom Plugin Pole PositionInstance PreferredBinding PrefixTextProperties PressHapticEffect PressedImage PressedImageContent PrimaryPart ProcessAssetInsertionDrag ProcessAssetInsertionDrop ProcessReceipt ReferenceCageMeshContent ReferenceInstance ReferenceMeshContent ReferenceMeshId ReferenceUIInstance Reflectance ReplicationFocus ResolvedImageContent RespawnLocation RewardImageContent RightAnkle RightClavicle RightElbow RightHip RightKnee RightLeg RightShoulder RightToeBase RightWrist Ring1 Ring2 Ring3 Root RootLocalizationTable RootPart RotateUniformScaleContent RoughnessMap RoughnessMapContent RunService Script SeatPart Selected SelectedCoreObject SelectedObject SelectionImageObject SelfViewConfiguration SendCoreUiNotification SensedPart ShirtTemplate ShirtTemplateContent ShouldDeliverCallback SideChain SkyboxBackContent SkyboxBk SkyboxDn SkyboxDownContent SkyboxFrontContent SkyboxFt SkyboxLeftContent SkyboxLf SkyboxRightContent SkyboxRt SkyboxUp SkyboxUpContent SoundGroup SoundId Source SourceInstance SourceText Spine StartAttachment StartBone StudioDefaultStyleSheet StudioInsertWidgetLayerCollectorAutoLinkStyleSheet StyleSheet SunTextureContent SunTextureId Target TargetFilter TargetInstance TargetTextChannel Team Terrain TextBox TextChannel TextContent TextSource Texture TextureContent TextureID TextureId TexturePack TexturePackContent Theme Thumb1 Thumb2 Thumb3 To TopImage TopImageContent Torso UIButton UIModifier UniformScaleContent Upvalues Value Video VideoContent Visible Waist WalkToPart WarpContent Workspace lighting localPlayer onDemandVideoPlayInUI part1 target workspace", "%S+") do
	NILLABLE[name] = true
end
Inst.__newindex = function(t, k, v)
	if v == nil and not NILLABLE[k] and not BORN[t.ClassName] and type(k) == "string" and string.match(k, "^%u") then
		error(string.format("Unable to assign property %s. Value expected, got nil (%s)", k, tostring(t.ClassName)), 2)
	end
	if k == "Parent" then
		local old = t._props.Parent
		if old then
			local a = old
			while a do -- DescendantRemoving: avisa os ancestrais antes de sair
				local dr = rawget(a._props, "DescendantRemoving")
				if dr and dr.Fire then
					dr:Fire(t)
					for _, d in ipairs(t:GetDescendants()) do
						dr:Fire(d)
					end
				end
				a = a._props.Parent
			end
			for i, c in ipairs(old._children) do
				if c == t then
					table.remove(old._children, i)
					break
				end
			end
			if old._childByName[t._props.Name] == t then
				old._childByName[t._props.Name] = nil
			end
		end
		t._props.Parent = v
		if old then -- como no Roblox: ChildRemoved avisa o pai antigo, com a peça já fora
			local cr = rawget(old._props, "ChildRemoved")
			if cr and cr.Fire then
				cr:Fire(t)
			end
		end
		if v then
			table.insert(v._children, t)
			if v._childByName[t._props.Name] == nil then
				v._childByName[t._props.Name] = t
			end
			-- como no Roblox: ChildAdded no novo pai e DescendantAdded em todos os ancestrais
			-- (para a instância e para cada descendente dela); só dispara sinais já usados
			local ca = rawget(v._props, "ChildAdded")
			if ca and ca.Fire then
				ca:Fire(t)
			end
			local a = v
			while a do
				local da = rawget(a._props, "DescendantAdded")
				if da and da.Fire then
					da:Fire(t)
					for _, d in ipairs(t:GetDescendants()) do
						da:Fire(d)
					end
				end
				a = a._props.Parent
			end
		end
		return
	end
	if k == "Name" and t._props.Parent then
		local parent = t._props.Parent
		if parent._childByName[t._props.Name] == t then
			parent._childByName[t._props.Name] = nil
		end
		if parent._childByName[v] == nil then
			parent._childByName[v] = t
		end
	end
	if (k == "CFrame" or k == "Position") and type(v) == "table" then
		local pp = v.p or v
		if pp.X ~= pp.X or pp.Y ~= pp.Y or pp.Z ~= pp.Z then
			error("NaN atribuído a " .. k .. " de " .. tostring(t._props.Name), 2)
		end
	end
	if k == "Position" and t._props.CFrame then
		local c = t._props.CFrame
		t._props.CFrame = c.Rotation + v
		return
	end
	if k == "Shape" and t._props.ClassName == "Part" then
		-- o Roblox força tamanho uniforme em esferas
		t._props.Shape = v
		return
	end
	t._props[k] = v
end

__MOCK_INDEX_HOOK = nil -- o simulador instala ganchos (sinais, métodos por classe)
__MOCK_ON_NEW = nil
local function newInstance(className)
	local t = setmetatable({ _children = {}, _childByName = {}, _attrs = {}, _props = { ClassName = className, Name = className } }, Inst)
	if PART_CLASSES[className] then
		t._props.Size = v3(4, 1, 2)
		t._props.CFrame = cf(0, 0, 0)
		t._props.Transparency = 0
		t._props.Color = c3(0.6, 0.6, 0.6)
	elseif className == "Decal" then
		t._props.Transparency = 0
	elseif className == "Motor6D" then
		t._props.C0 = cf(0, 0, 0)
		t._props.C1 = cf(0, 0, 0)
		t._props.Transform = cf(0, 0, 0)
	end
	if __MOCK_ON_NEW then
		__MOCK_ON_NEW(t, className)
	end
	return t
end
Instance = { new = function(class, parent)
	local made = newInstance(class)
	if parent then
		made.Parent = parent
	end
	return made
end }
__MOCK_V3, __MOCK_C3, __MOCK_INST, __MOCK_CF = V3, C3, Inst, CFm

function Inst.IsA(self, cls)
	if self._props.ClassName == cls or cls == "Instance" then
		return true
	end
	local set = IS[cls]
	return set ~= nil and set[self._props.ClassName] == true
end
function Inst.GetChildren(self)
	return table.clone(self._children)
end
function Inst.GetDescendants(self)
	local out = {}
	local function walk(n)
		for _, c in ipairs(n._children) do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function Inst.FindFirstChild(self, name)
	return self._childByName[name]
end
function Inst.FindFirstChildOfClass(self, cls)
	for _, c in ipairs(self._children) do
		if c._props.ClassName == cls then
			return c
		end
	end
	return nil
end
function Inst.FindFirstChildWhichIsA(self, cls, deep)
	for _, c in ipairs(self._children) do
		if c:IsA(cls) then
			return c
		end
		local inside = deep and c:FindFirstChildWhichIsA(cls, true)
		if inside then
			return inside
		end
	end
	return nil
end
function Inst.FindFirstAncestorWhichIsA(self, cls)
	local p = self.Parent
	while p do
		if p:IsA(cls) then
			return p
		end
		p = p.Parent
	end
	return nil
end
function Inst.FindFirstAncestor(self, name)
	local p = self.Parent
	while p do
		if p.Name == name then
			return p
		end
		p = p.Parent
	end
	return nil
end
function Inst.FindFirstAncestorOfClass(self, cls)
	local p = self.Parent
	while p do
		if p.ClassName == cls then
			return p
		end
		p = p.Parent
	end
	return nil
end
function Inst.SetAttribute(self, k, v)
	assert(type(k) == "string", "SetAttribute: nome inválido")
	local tv = type(v)
	assert(v == nil or tv == "string" or tv == "number" or tv == "boolean" or (tv == "table" and (getmetatable(v) == V3 or getmetatable(v) == C3 or getmetatable(v) == CFm)),
		"SetAttribute: tipo não suportado para " .. k)
	self._attrs[k] = v
end
function Inst.GetAttribute(self, k)
	return self._attrs[k]
end
function Inst.GetAttributes(self)
	return table.clone(self._attrs)
end
-- Clone: copia a subárvore (propriedades, atributos e filhos) e remapeia referências internas
-- (ex.: Part0/Part1 de Motor6D, PrimaryPart, Attachment0/1 de Trail) para as cópias, como o Roblox.
function Inst.Clone(self)
	local map = {}
	local function copy(src)
		local c = newInstance(src._props.ClassName)
		map[src] = c
		for k, v in pairs(src._props) do
			if k ~= "Parent" and type(v) ~= "function" and not (type(v) == "table" and v.Connect ~= nil) then
				c._props[k] = v
			end
		end
		for k, v in pairs(src._attrs) do
			c._attrs[k] = v
		end
		if __MOCK_TAGS then
			__MOCK_TAGS(src, c) -- a cópia leva as etiquetas
		end
		for _, ch in ipairs(src._children) do
			copy(ch).Parent = c
		end
		return c
	end
	local root = copy(self)
	for _, c in pairs(map) do
		for k, v in pairs(c._props) do
			if k ~= "Parent" and type(v) == "table" and map[v] then
				c._props[k] = map[v]
			end
		end
	end
	return root
end
function Inst.ClearAllChildren(self)
	for _, c in ipairs(self:GetChildren()) do
		c:Destroy()
	end
end
function Inst.Destroy(self)
	local function leaving(inst) -- como no Roblox: Destroying avisa antes, na peça e em tudo que está dentro
		local signal = rawget(inst._props, "Destroying")
		if signal then
			signal:Fire()
		end
		if __MOCK_TAGS then
			__MOCK_TAGS(inst, nil)
		end
		for _, c in ipairs(inst:GetChildren()) do
			leaving(c)
		end
	end
	if not rawget(self, "_destroyed") then
		leaving(self)
	end
	self.Parent = nil
	rawset(self, "_destroyed", true)
end
function Inst.IsDescendantOf(self, other)
	local p = self._props.Parent
	while p do
		if p == other then
			return true
		end
		p = p._props.Parent
	end
	return false
end
function Inst.WaitForChild(self, name)
	local c = self._childByName[name]
	if c then
		return c
	end
	if __MOCK_WAIT_HOOK then
		local h = __MOCK_WAIT_HOOK(self, name)
		if h then
			return h
		end
	end
	error("WaitForChild travaria: " .. tostring(self._props.Name) .. "." .. name)
end
function Inst.SetNetworkOwner() end
local function modelParts(m)
	local list = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end
function Inst.GetPivot(self)
	if self._props.ClassName == "Model" then
		local pp = self._props.PrimaryPart
		if pp then
			return pp.CFrame
		end
		return self._pivot or self._props.WorldPivot or cf(0, 0, 0)
	end
	return self._props.CFrame
end
local function isNaN(x)
	return x ~= x
end
function Inst.PivotTo(self, target)
	if isNaN(target.p.X) or isNaN(target.p.Y) or isNaN(target.p.Z) or isNaN(target.r[1]) or isNaN(target.r[5]) then
		error("PivotTo com NaN em " .. tostring(self._props.Name), 2)
	end
	if self._props.ClassName ~= "Model" then
		self._props.CFrame = target
		return
	end
	local pivot = self:GetPivot()
	local delta = target * pivot:Inverse()
	for _, p in ipairs(modelParts(self)) do
		local c = delta * p._props.CFrame
		-- como o motor do Roblox, mantém a rotação ortonormal (evita deriva numérica)
		local r = c.r
		local x = v3(r[1], r[4], r[7]).Unit
		local y = v3(r[2], r[5], r[8])
		y = (y - x * x:Dot(y)).Unit
		local z = x:Cross(y)
		p._props.CFrame = cf(c.p.X, c.p.Y, c.p.Z, { x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z })
	end
	self._pivot = target
end
-- Escala o modelo inteiro em volta do pivô: tamanhos, posições e juntas
function Inst.ScaleTo(self, k)
	local pivot = self:GetPivot()
	for _, p in ipairs(modelParts(self)) do
		local rel = pivot:Inverse() * p._props.CFrame
		p._props.Size = p._props.Size * k
		p._props.CFrame = pivot * (rel.Rotation + rel.Position * k)
	end
	for _, d in ipairs(self:GetDescendants()) do
		for _, key in ipairs({ "C0", "C1" }) do
			local c = d._props[key]
			if c then
				d._props[key] = c.Rotation + c.Position * k
			end
		end
	end
end
-- Posições como o Roblox as veria: peças presas por Motor6D/Weld/WeldConstraint seguem a junta (Part1 = Part0 · C0 · Transform · C1⁻¹).
-- O simulador não move peças por juntas, então a caixa usaria posições velhas (ex.: o molde do boss na origem).
local function solvedCFrames(m)
	local parts = modelParts(m)
	local joints, child = {}, {}
	for _, d in ipairs(m:GetDescendants()) do
		local cls = d._props.ClassName
		if (cls == "Motor6D" or cls == "Weld" or cls == "WeldConstraint") and d._props.Part0 and d._props.Part1 then
			table.insert(joints, d)
			child[d._props.Part1] = true
		end
	end
	local cfs = {}
	for _, p in ipairs(parts) do
		if not child[p] then
			cfs[p] = p._props.CFrame
		end
	end
	local changed = #joints > 0
	while changed do
		changed = false
		for _, j in ipairs(joints) do
			local pr = j._props
			if cfs[pr.Part0] and not cfs[pr.Part1] then
				if pr.ClassName == "WeldConstraint" then
					-- WeldConstraint guarda o deslocamento do momento em que foi ligada (as posições guardadas das duas peças)
					cfs[pr.Part1] = cfs[pr.Part0] * (pr.Part0._props.CFrame:Inverse() * pr.Part1._props.CFrame)
				else
					local tr = (pr.ClassName == "Motor6D" and pr.Transform) or cf(0, 0, 0)
					cfs[pr.Part1] = cfs[pr.Part0] * (pr.C0 or cf(0, 0, 0)) * tr * (pr.C1 or cf(0, 0, 0)):Inverse()
				end
				changed = true
			end
		end
	end
	return parts, cfs
end
__MOCK_SOLVE = solvedCFrames -- usado pelos testes e pela prévia
function Inst.GetBoundingBox(self)
	local mn, mx = v3(math.huge, math.huge, math.huge), v3(-math.huge, -math.huge, -math.huge)
	local parts, cfs = solvedCFrames(self)
	for _, p in ipairs(parts) do
		-- caixa da peça girada (como o Roblox): meia-extensão em cada eixo do mundo pelos cantos
		local pcf = cfs[p] or p._props.CFrame
		local c, s, r = pcf.p, p._props.Size, pcf.r
		local hx, hy, hz = s.X / 2, s.Y / 2, s.Z / 2
		local ex = math.abs(r[1]) * hx + math.abs(r[2]) * hy + math.abs(r[3]) * hz
		local ey = math.abs(r[4]) * hx + math.abs(r[5]) * hy + math.abs(r[6]) * hz
		local ez = math.abs(r[7]) * hx + math.abs(r[8]) * hy + math.abs(r[9]) * hz
		mn = v3(math.min(mn.X, c.X - ex), math.min(mn.Y, c.Y - ey), math.min(mn.Z, c.Z - ez))
		mx = v3(math.max(mx.X, c.X + ex), math.max(mx.Y, c.Y + ey), math.max(mx.Z, c.Z + ez))
	end
	if mn.X == math.huge then
		return cf(0, 0, 0), v3(0, 0, 0)
	end
	local c = (mn + mx) / 2
	return cf(c.X, c.Y, c.Z), mx - mn
end
function Inst.GetExtentsSize(self)
	local _, s = self:GetBoundingBox()
	return s
end

workspace = newInstance("Workspace")
game = newInstance("DataModel")
script = nil
