"""Lê o efeito "DashVfx" do sistema de dash enviado pelo dono do jogo (.rbxm) e gera src/ReplicatedStorage/Modules/DashVento.luau.
Uso (Python com numpy):  python -I converter_dash.py sistema.rbxm saida.luau
"""
import math
import numpy as np
import struct,sys,json
def lz4(b,n):
    o=bytearray(); i=0
    while i<len(b):
        t=b[i]; i+=1; l=t>>4
        if l==15:
            while 1:
                x=b[i]; i+=1; l+=x
                if x!=255: break
        o+=b[i:i+l]; i+=l
        if i>=len(b): break
        off=b[i]|b[i+1]<<8; i+=2; m=(t&15)
        if m==15:
            while 1:
                x=b[i]; i+=1; m+=x
                if x!=255: break
        for _ in range(m+4): o.append(o[-off])
    return bytes(o)
d=open(sys.argv[1],'rb').read(); p=32; C=[]
while p<len(d):
    nm=d[p:p+4].rstrip(b'\0').decode(); c,u,_=struct.unpack('<III',d[p+4:p+16]); p+=16; r=d[p:p+(c or u)]; p+=len(r)
    if c:
        if r[:4]==b'\x28\xb5\x2f\xfd':
            import zstandard; r=zstandard.ZstdDecompressor().decompress(r,u)
        else: r=lz4(r,u)
    C.append((nm,r))
    if nm=='END': break
def inter(b,n,s=4): return [bytes(b[j*n+i] for j in range(s)) for i in range(n)]
zz=lambda x:(x>>1)^-(x&1)
def ints(b,n): return [zz(struct.unpack('>I',x)[0]) for x in inter(b,n)]
def fl(b,n):
    r=[]
    for x in inter(b,n): v=struct.unpack('>I',x)[0]; r.append(round(struct.unpack('>f',struct.pack('>I',(v>>1)|((v&1)<<31)))[0],4))
    return r
def refs(b,n):
    a=0;r=[]
    for x in ints(b,n): a+=x; r.append(a)
    return r
T={};O={};SS=[]
def s(b,q): l=struct.unpack('<I',b[q:q+4])[0]; return b[q+4:q+4+l],q+4+l
for nm,b in C:
    if nm=='SSTR':
        n=struct.unpack('<I',b[4:8])[0]; q=8
        for _ in range(n): q+=16; v,q=s(b,q); SS.append(v)
    elif nm=='INST':
        t=struct.unpack('<I',b[:4])[0]; c,q=s(b,4); q+=1; n=struct.unpack('<I',b[q:q+4])[0]; R=refs(b[q+4:],n); T[t]=(c.decode(),R)
        for r in R: O[r]={'c':c.decode(),'p':{},'k':[]}
    elif nm=='PROP':
        t=struct.unpack('<I',b[:4])[0]; k,q=s(b,4); k=k.decode(); ty=b[q]; q+=1; R=T[t][1]; n=len(R); v=None; e=b[q:]
        if ty==1:
            v=[];
            for _ in R: x,q=s(b,q); v.append(x.decode('utf8','replace') if len(x)<200000 else len(x))
        elif ty==2: v=[bool(x) for x in e[:n]]
        elif ty==3: v=ints(e,n)
        elif ty==4: v=fl(e,n)
        elif ty==5: v=list(struct.unpack('<%dd'%n,e[:8*n]))
        elif ty==7: v=list(zip(*[fl(e[4*n*i:],n) if i<2 else ints(e[4*n*i:],n) for i in range(4)]))
        elif ty==12: v=list(zip(*[fl(e[4*n*i:],n) for i in range(3)]))
        elif ty==13: v=list(zip(*[fl(e[4*n*i:],n) for i in range(2)]))
        elif ty==14: v=list(zip(*[fl(e[4*n*i:],n) for i in range(3)]))
        elif ty==16:
            q=0;rot=[]
            for _ in R:
                i=e[q]; q+=1
                if i: rot.append(('id',i))
                else: rot.append([round(x,4) for x in struct.unpack('<9f',e[q:q+36])]); q+=36
            pos=list(zip(*[fl(e[q+4*n*i:],n) for i in range(3)])); v=list(zip(pos,rot))
        elif ty==18: v=[struct.unpack('>I',x)[0] for x in inter(e,n)]
        elif ty==19: v=refs(e,n)
        elif ty in(21,22):
            v=[];q=0;st=12 if ty==21 else 20
            for _ in R:
                m=struct.unpack('<I',e[q:q+4])[0]; q+=4; v.append([[round(x,4) for x in struct.unpack('<%df'%(st//4),e[q+j*st:q+j*st+st])] for j in range(m)]); q+=m*st
        elif ty==23: v=[tuple(round(x,4) for x in struct.unpack('<2f',e[8*i:8*i+8])) for i in range(n)]
        elif ty==26: v=[(e[i]/255,e[n+i]/255,e[2*n+i]/255) for i in range(n)]
        elif ty==27: v=[zz(struct.unpack('>Q',x)[0]) for x in inter(e,n,8)]
        elif ty==34 or ty==0x22:
            v=['content:'+e[:0].hex()+repr(e[4*n:])[:300]]*n
        else: v=['?%d'%ty]*n
        for r,x in zip(R,v): O[r]['p'][k]=x
    elif nm=='PRNT':
        n=struct.unpack('<I',b[1:5])[0]; a=refs(b[5:],n); c=refs(b[5+4*n:],n)
        for x,y in zip(a,c): O[x]['up']=y; (O[y]['k'].append(x) if y in O else None)

FACE=["Right","Top","Back","Left","Bottom","Front"]; ORI=["FacingCamera","FacingCameraWorldUp","VelocityParallel","VelocityPerpendicular"]
LAY=["None","Grid2x2","Grid4x4","Grid8x8"]; MODE=["Loop","OneShot","PingPong","Random"]
g=lambda x:"%g"%round(x,4)
def seq(v): return "S("+", ".join(g(x) for k in v for x in k)+")"
def rng(v): return "N(%s, %s)"%(g(v[0]),g(v[1]))
import re
name=lambda r:O[r]["p"].get("Name")
root=[r for r in O if name(r)=="DashVfx"][0]; out=[]
def emitter(r,at):
    p=O[r]["p"]; tex=re.search(r"(\d+)$",p["Texture"]).group(1); count=min(22,max(4,p["Rate"]*.12)) # a conta do arquivo
    if any(abs(c-1)>1e-3 for k in p["Color"] for c in k[1:4]): print("cor diferente de branco em",name(r))
    f=[("Texture",'"rbxassetid://%s"'%tex),("Lifetime",rng(p["Lifetime"])),("Speed",rng(p["Speed"])),("SpreadAngle","Vector2.new(%s, %s)"%tuple(map(g,p["SpreadAngle"]))),("Rotation",rng(p["Rotation"])),("RotSpeed",rng(p["RotSpeed"])),
       ("Size",seq(p["Size"])),("Transparency",seq(p["Transparency"])),("Brightness",g(p["Brightness"])),("LightEmission",g(p["LightEmission"])),("LightInfluence",g(p["LightInfluence"])),("Drag",g(p["Drag"])),("ZOffset",g(p["ZOffset"])),
       ("EmissionDirection","Enum.NormalId."+FACE[p["EmissionDirection"]]),("Orientation","Enum.ParticleOrientation."+ORI[p["Orientation"]]),("LockedToPart",str(p["LockedToPart"]).lower())]
    if any(p["Acceleration"]): f.append(("Acceleration","Vector3.new(%s, %s, %s)"%tuple(map(g,p["Acceleration"]))))
    if any(k[1] or k[2] for k in p["Squash"]): f.append(("Squash",seq(p["Squash"])))
    if p["VelocityInheritance"]: f.append(("VelocityInheritance",g(p["VelocityInheritance"])))
    if p["TimeScale"]!=1: f.append(("TimeScale",g(p["TimeScale"])))
    if p["FlipbookLayout"]: f+=[("FlipbookLayout","Enum.ParticleFlipbookLayout."+LAY[p["FlipbookLayout"]]),("FlipbookMode","Enum.ParticleFlipbookMode."+MODE[p["FlipbookMode"]]),("FlipbookFramerate",rng(p["FlipbookFramerate"])),("FlipbookStartRandom",str(p["FlipbookStartRandom"]).lower())]
    out.append("\t{ Name = \"%s\", At = \"%s\", Count = %d, Props = { %s } },"%(name(r),at,count,", ".join("%s = %s"%x for x in f)))
spots=[]
AX=[(1,0,0),(0,1,0),(0,0,1),(-1,0,0),(0,-1,0),(0,0,-1)]
def turn(n): # giros retos vêm no arquivo como um número: para onde apontam o X e o Y
    x,y=AX[(n-1)//6],AX[(n-1)%6]; z=(x[1]*y[2]-x[2]*y[1],x[2]*y[0]-x[0]*y[2],x[0]*y[1]-x[1]*y[0])
    return [v for row in zip(x,y,z) for v in row]
for k in O[root]["k"]:
    if O[k]["c"]=="Attachment":
        (x,y,z),R=O[k]["p"]["CFrame"]; R=turn(R[1]) if R[0]=="id" else R
        spots.append("\t%s = CFrame.new(%s),"%(name(k),", ".join(g(v) for v in [x,y,z]+list(R))))
        for e in O[k]["k"]: emitter(e,name(k))
    elif O[k]["c"]=="ParticleEmitter": emitter(k,"")
print(len(out),"particulas,",len(spots),"pontos")
size=O[root]["p"].get("size") or O[root]["p"]["Size"]
open(sys.argv[2],"w",encoding="utf-8").write('''--!strict
-- DashVento (ModuleScript) — ReplicatedStorage > Modules > DashVento
-- O vento do dash: as partículas do sistema de dash enviado pelo dono do jogo, com as imagens, tamanhos, tempos e velocidades do arquivo.
-- GERADO por tools/vfx/converter_dash.py. Quem usa: VfxMovimento.dash. Roda só no CLIENTE.

local ContentProvider = game:GetService("ContentProvider")
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local DashVento = {}
local N = NumberRange.new
local function S(...: number): NumberSequence -- tempo, valor, variação...
	local v, keys = { ... }, {}
	for i = 1, #v, 3 do
		table.insert(keys, NumberSequenceKeypoint.new(v[i], v[i + 1], v[i + 2]))
	end
	return NumberSequence.new(keys)
end

local SIZE = Vector3.new(%s)
local SPOTS: { [string]: CFrame } = {
%s
}
local WHITE = ColorSequence.new(Color3.new(1, 1, 1)) -- no arquivo, todas são brancas
local PARTS: { { Name: string, At: string, Count: number, Props: { [string]: any } } } = {
%s
}
DashVento.Parts = PARTS

local model: Part? = nil
local function template(): Part
	if model then
		return model
	end
	local part = Instance.new("Part")
	part.Name = "DashVento"
	part.Size, part.Transparency = SIZE, 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless, part.CastShadow = false, false, false, true, false
	local at: { [string]: Instance } = { [""] = part }
	for name, spot in pairs(SPOTS) do
		local a = Instance.new("Attachment")
		a.Name, a.CFrame = name, spot
		a.Parent = part
		at[name] = a
	end
	for _, spec in ipairs(PARTS) do
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Enabled, e.Color = spec.Name, false, WHITE
		for key, value in pairs(spec.Props) do
			(e :: any)[key] = value
		end
		e:SetAttribute("Count", spec.Count)
		e.Parent = at[spec.At]
	end
	model = part
	return part
end

-- solta o vento preso no corpo. `yaw` = para onde vai o dash, em graus a partir da frente do corpo
function DashVento.play(root: BasePart, yaw: number, folder: Instance)
	local part = template():Clone()
	part.CFrame = root.CFrame * CFrame.Angles(0, math.rad(yaw), 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, part
	weld.Parent = part
	part.Parent = folder
	local share = 1 - 0.5 * Graphics.Busy -- tela lotada: metade das partículas
	for _, e in ipairs(part:GetDescendants()) do
		if e:IsA("ParticleEmitter") then
			e:Emit(math.max(1, math.floor((e:GetAttribute("Count") :: number) * share + 0.5)))
		end
	end
	task.delay(2, part.Destroy, part)
end

-- baixa as imagens antes do primeiro dash
function DashVento.preload()
	local list = {}
	for _, spec in ipairs(PARTS) do
		table.insert(list, spec.Props.Texture)
	end
	pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
end

return DashVento
'''%(", ".join(g(x) for x in size),"\n".join(spots),"\n".join(out)))
