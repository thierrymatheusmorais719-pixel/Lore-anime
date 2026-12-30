--!strict
-- AparenciaConfig (ModuleScript) — ReplicatedStorage > Modules > AparenciaConfig
-- Tudo o que o jogador pode escolher na página APARÊNCIA da tela inicial. As peças, os rostos e as cores são do arquivo do dono do jogo
-- (Character_Customization): os modelos moram em ReplicatedStorage > Modelos > Aparencia, uma pasta por tipo e um modelo por opção.
-- 0 = fica o que já é do avatar do Roblox. Nada aqui dá força: é só visual e é de graça.

local rgb = Color3.fromRGB
local AparenciaConfig = {}

export type Slot = {
	Id: string,
	Name: string,
	Group: string, -- aba da página
	Kind: string, -- "Peca" (modelo), "Rosto" (imagem na cabeça) ou "Cor"
	None: string?, -- o que se lê na opção 0; sem isto, não existe opção 0
	Models: { string }?, -- nome do modelo de cada opção, na pasta com o nome do Id
	Icons: { number }?, -- imagem de cada opção do rosto
	Colors: { Color3 }?,
}
AparenciaConfig.Groups = { { Id = "Cabelo", Name = "CABELO" }, { Id = "Rosto", Name = "ROSTO" }, { Id = "Roupa", Name = "ROUPA" }, { Id = "Corpo", Name = "CORPO" } }
AparenciaConfig.Slots = {
	{ Id = "Cabelo", Name = "CABELO", Group = "Cabelo", Kind = "Peca", None = "Meu", Models = { "1", "2", "3", "4" } },
	{ Id = "Barba", Name = "BARBA", Group = "Cabelo", Kind = "Peca", None = "Sem", Models = { "1", "2", "3", "4", "5", "6", "7" } },
	{ Id = "CorCabelo", Name = "COR DO CABELO E DA BARBA", Group = "Cabelo", Kind = "Cor", Colors = {
		rgb(20, 20, 20), rgb(60, 40, 20), rgb(110, 70, 40), rgb(220, 160, 60), rgb(255, 240, 200), rgb(180, 60, 40), rgb(240, 240, 240), rgb(120, 120, 120), rgb(50, 80, 180), rgb(255, 100, 150), rgb(100, 255, 100), rgb(150, 50, 200),
	} },
	{ Id = "Olhos", Name = "OLHOS", Group = "Rosto", Kind = "Rosto", None = "Meu", Icons = { 9508618276, 9508619854, 9508623607, 9508625664, 9508627651, 9508638059, 9508658585, 9508660528, 9508662488, 9508664552, 9508666739 } },
	{ Id = "Boca", Name = "BOCA", Group = "Rosto", Kind = "Rosto", None = "Sem", Icons = { 9508428078, 9508618129, 9508619686, 9508623341, 9508625513, 9508627299, 9508637788, 9508658405, 9508660230, 9508662225, 9508664359, 9508666514 } },
	{ Id = "Nariz", Name = "NARIZ", Group = "Rosto", Kind = "Rosto", None = "Sem", Icons = { 9508617933, 9508619489, 9508623147, 9508625342, 9508626974, 9508637540, 9508658253, 9508659912, 9508661999, 9508666335 } },
	{ Id = "Camisa", Name = "CAMISA", Group = "Roupa", Kind = "Peca", None = "Minha", Models = { "1", "2", "3", "4" } },
	{ Id = "Calca", Name = "CALÇA", Group = "Roupa", Kind = "Peca", None = "Minha", Models = { "1", "2" } },
	{ Id = "Costas", Name = "CAPA", Group = "Roupa", Kind = "Peca", None = "Minha", Models = { "1", "2", "3" } },
	{ Id = "Pele", Name = "COR DA PELE", Group = "Corpo", Kind = "Cor", None = "Minha", Colors = {
		rgb(255, 223, 196), rgb(237, 194, 158), rgb(209, 168, 129), rgb(173, 126, 89), rgb(120, 80, 50), rgb(80, 50, 30), rgb(200, 200, 255), rgb(100, 200, 100), rgb(200, 80, 80), rgb(80, 80, 100),
	} },
	{ Id = "Raca", Name = "RAÇA (ORELHAS E CHIFRES)", Group = "Corpo", Kind = "Peca", None = "Humano", Models = { "Elf", "Demon", "Beast" } },
	{ Id = "Chapeu", Name = "GOLA", Group = "Corpo", Kind = "Peca", None = "Sem", Models = { "1" } },
} :: { Slot }
AparenciaConfig.Face = { "Olhos", "Boca", "Nariz" }

local byId: { [string]: Slot } = {}
for _, slot in ipairs(AparenciaConfig.Slots) do
	byId[slot.Id] = slot
end
function AparenciaConfig.slot(id: any): Slot?
	return if type(id) == "string" then byId[id] else nil
end
function AparenciaConfig.count(slot: Slot): number
	return #((slot.Colors or slot.Models or slot.Icons) :: { any })
end
-- a escolha existe? Vale para o que chega do jogador e para o que está salvo
function AparenciaConfig.valid(id: any, index: any): boolean
	local slot = AparenciaConfig.slot(id)
	return slot ~= nil and type(index) == "number" and index % 1 == 0 and index >= (if slot.None then 0 else 1) and index <= AparenciaConfig.count(slot)
end
function AparenciaConfig.default(id: string): number
	return if byId[id].None then 0 else 1
end
function AparenciaConfig.icon(slot: Slot, index: number): string
	return "rbxassetid://" .. (slot.Icons :: { number })[index]
end

-- as escolhas viajam num atributo do jogador, como texto: "Cabelo=2,Olhos=5"
export type Look = { [string]: number }
function AparenciaConfig.encode(look: Look): string
	local list = {}
	for _, slot in ipairs(AparenciaConfig.Slots) do
		local v = look[slot.Id]
		if v and v ~= AparenciaConfig.default(slot.Id) then
			table.insert(list, slot.Id .. "=" .. v)
		end
	end
	return table.concat(list, ",")
end
function AparenciaConfig.decode(value: any): Look
	local look: Look = {}
	if type(value) == "string" then
		for id, index in string.gmatch(value, "(%a+)=(%d+)") do
			local n = tonumber(index)
			if AparenciaConfig.valid(id, n) then
				look[id] = n :: number
			end
		end
	end
	return look
end

return AparenciaConfig
