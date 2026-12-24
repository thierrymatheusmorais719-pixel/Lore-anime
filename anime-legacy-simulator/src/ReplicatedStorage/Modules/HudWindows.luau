--!strict
-- HudWindows (ModuleScript) — ReplicatedStorage > Modules > HudWindows
-- Controla as janelas da tela (Menu, Ilhas, Mapa, Barcos e ADM): só uma fica aberta por vez. Cada script registra a sua
-- com uma função que mostra ou esconde; o botão Menu e as teclas de atalho chamam `toggle`.

local HudWindows = {}

local windows: { [string]: (boolean) -> () } = {}
local current: string? = nil
HudWindows.Lock = nil :: string? -- com um nome aqui, só essa janela abre e fecha (a tela inicial não some por causa de um atalho)

local listeners: { (boolean) -> () } = {}
-- avisa quando passa a haver (ou deixa de haver) uma janela aberta: os quadrinhos da tela saem da frente dela
function HudWindows.onChange(fn: (open: boolean) -> ())
	table.insert(listeners, fn)
end
local function tell()
	for _, fn in ipairs(listeners) do
		fn(current ~= nil)
	end
end

function HudWindows.register(name: string, show: (boolean) -> ())
	windows[name] = show
end

function HudWindows.has(name: string): boolean
	return windows[name] ~= nil
end

function HudWindows.close()
	local name = current
	if name and name == HudWindows.Lock then
		return
	end
	current = nil
	if name and windows[name] then
		windows[name](false)
		tell()
	end
end

function HudWindows.toggle(name: string)
	if HudWindows.Lock and HudWindows.Lock ~= name then
		return
	end
	local wasOpen = current == name
	HudWindows.close()
	if not wasOpen and windows[name] then
		current = name
		windows[name](true)
		tell()
	end
end

return HudWindows
