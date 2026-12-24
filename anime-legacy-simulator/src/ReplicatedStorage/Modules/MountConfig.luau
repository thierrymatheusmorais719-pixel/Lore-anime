--!strict
-- MountConfig (ModuleScript) — ReplicatedStorage > Modules > MountConfig
-- Lista das montarias que aparecem na janela Montarias (tecla H). Kind = "Mar": anda na água e usa a ficha de
-- BoatConfig.Mounts com o mesmo Id.

export type Mount = {
	Id: string,
	Name: string,
	Where: string, -- onde ela anda, para o jogador
	About: string,
	Kind: string,
	Species: string, -- malha em SeaMeshes
	Gear: { { Species: string, Piece: string, On: string } }, -- sela e arreios: malha, peça e em que peça do corpo ficam presos
	Hold: string?, -- peça que não balança: a da sela, para quem monta não atravessar o bicho
	Eye: Vector3, -- câmera da miniatura, vezes o tamanho do bicho
}

local MountConfig = {}
MountConfig.MenuKey = Enum.KeyCode.H
MountConfig.Mounts = {
	{ Id = "MontariaBaleia", Name = "Baleia-jubarte", Where = "Mar", About = "Leva dois, corre e salta para fora da água.", Kind = "Mar", Species = "Baleia",
		Gear = { { Species = "SelaBaleia", Piece = "Sela", On = "S3" } }, Hold = "S3", Eye = Vector3.new(-46, 20, -52) },
} :: { Mount }

function MountConfig.get(id: any): Mount?
	for _, mount in ipairs(MountConfig.Mounts) do
		if mount.Id == id then
			return mount
		end
	end
	return nil
end

return MountConfig
