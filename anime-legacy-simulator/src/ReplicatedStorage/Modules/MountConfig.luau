--!strict
-- MountConfig (ModuleScript) — ReplicatedStorage > Modules > MountConfig
-- Lista das montarias que aparecem na janela Montarias (tecla H).
--   Kind = "Mar": anda na água e usa a ficha de BoatConfig.Mounts com o mesmo Id.
--   Kind = "Terra" e "Ceu": levam o próprio personagem, mais alto e mais rápido (Montaria no servidor, RideClient na tela).

export type Mount = {
	Id: string,
	Name: string,
	Where: string, -- onde ela anda, para o jogador
	About: string,
	Kind: string,
	Price: number, -- em Ienes, uma vez só; 0 = de graça
	Species: string, -- malha em SeaMeshes
	Gear: { { Species: string, Piece: string, On: string } }, -- sela e arreios: malha, peça e em que peça do corpo ficam presos
	Hold: string?, -- peça que não balança: a da sela, para quem monta não atravessar o bicho
	Eye: Vector3, -- câmera da miniatura, vezes o tamanho do bicho
	Focus: Vector3?, -- para onde a câmera da miniatura olha
	Size: number?, -- terra e céu: tamanho do bicho
	Seat: Vector3?, -- terra e céu: assento da sela, nas medidas da malha
	Speed: number?, -- quantas vezes a velocidade a pé
	Fly: { Speed: number, Boost: number }?, -- studs por segundo voando, e com Shift
}

local MountConfig = {}
MountConfig.MenuKey = Enum.KeyCode.H -- montado, a mesma tecla desce
MountConfig.Cooldown = 1.5 -- segundos entre dois pedidos de montar
MountConfig.Ceiling = 620 -- altura máxima do voo, em studs acima da água
MountConfig.Show, MountConfig.Hide = 520, 620 -- studs da câmera em que a montaria dos outros é desenhada

local function saddle(species: string, more: { string }?): { { Species: string, Piece: string, On: string } }
	local gear = { { Species = species, Piece = "Sela", On = "Body" } }
	for _, piece in ipairs(more or {}) do
		local side = string.sub(piece, -1)
		local on = if piece == "Cabresto" then "Head" elseif piece == "Redea" then (if species == "SelaUrso" then "Body" else "Neck")
			elseif string.sub(piece, 1, 6) == "GrevaF" then "FrontD" .. side else "BackD" .. side
		table.insert(gear, { Species = species, Piece = piece, On = on })
	end
	return gear
end

MountConfig.Mounts = {
	{ Id = "MontariaBaleia", Name = "Baleia-jubarte", Where = "Mar", About = "Leva dois, corre e salta para fora da água.", Kind = "Mar", Price = 0, Species = "Baleia",
		Gear = { { Species = "SelaBaleia", Piece = "Sela", On = "S3" } }, Hold = "S3", Eye = Vector3.new(-46, 20, -52) },
	{ Id = "MontariaUrso", Name = "Urso-pardo", Where = "Floresta e terra", About = "Forte e firme: sobe morro sem cansar.", Kind = "Terra", Price = 15_000, Species = "Urso",
		Gear = saddle("SelaUrso", { "Cabresto", "Redea" }), Eye = Vector3.new(-16, 11, -20), Focus = Vector3.new(0, 4.6, -0.6), Size = 0.82, Seat = Vector3.new(0, 8, 0.4), Speed = 1.9 },
	{ Id = "MontariaLobo", Name = "Lobo de Guerra", Where = "Terra", About = "De armadura. O mais rápido no chão.", Kind = "Terra", Price = 60_000, Species = "Lobo",
		Gear = saddle("SelaLobo", { "GrevaFL", "GrevaFR", "GrevaTL", "GrevaTR" }), Eye = Vector3.new(-15, 10, -20), Focus = Vector3.new(0, 5.2, -1), Size = 0.74, Seat = Vector3.new(0, 7.75, 0.3), Speed = 2.6 },
	{ Id = "MontariaDragao", Name = "Dragão Azul", Where = "Céu e terra", About = "Pule para decolar. A câmera guia o voo.", Kind = "Ceu", Price = 250_000, Species = "Dragao",
		Gear = saddle("SelaDragao", { "Cabresto", "Redea" }), Eye = Vector3.new(-27, 16.5, -35), Focus = Vector3.new(0, 6.6, 0), Size = 1.1, Seat = Vector3.new(0, 7.45, -0.1), Speed = 1.7, Fly = { Speed = 82, Boost = 135 } },
} :: { Mount }

function MountConfig.get(id: any): Mount?
	for _, mount in ipairs(MountConfig.Mounts) do
		if mount.Id == id then
			return mount
		end
	end
	return nil
end

-- quanto o personagem sobe quando monta (é o HipHeight novo: o meio do corpo fica um stud acima do assento)
function MountConfig.hip(mount: Mount): number
	return if mount.Seat and mount.Size then mount.Seat.Y * mount.Size else 0
end

return MountConfig
