"""Lê o pacote de movimento do dono do jogo ("35+ General Movement Animations Pack", .rbxm com KeyframeSequence) e gera
src/ReplicatedStorage/Modules/AnimationSystem/MovimentoPack.luau.
Uso (Python com numpy):  python -I converter_movimento.py pacote.rbxm saida.luau [dash]
Com "dash" no fim, lê o sistema de dash do dono e gera o DashPack.luau; com "golpes", lê o kamehameha.rbxm e gera o GolpePack.luau;
com "sukuna" e mais dois arquivos (chute, cleave e desmantelar, nesta ordem), gera o SukunaPack.luau; com "espadas", lê o Sword_combo.rbxm e gera o EspadaPack.luau; com "katana", lê o katanashit2.rbxm e gera o KatanaPack.luau (o clique de quem usa espada); com "crimson", lê o Crimson_String.rbxl e gera o RubroPack.luau (o clique do Ichigo); com "osichigo", lê o osichigo.rbxl e gera o IchigoFinalPack.luau; com "tanjiro", lê o tanjirothing.rbxl e gera o TanjiroCenaPack.luau; com "zoro", lê o greenslashos.rbxm e gera o ZoroPack.luau;
com "v2", lê o OS_Movement_V2.rbxl e gera o MovimentoV2Pack.luau; com "ichigo", lê o IchigoAnims.rbxm e gera o IchigoPack.luau; com "bankai", lê o Bankai_OS.rbxl e gera o BankaiPack.luau (a cena do despertar);
com "zangetsu", lê o ichigo_stuff.rbxm e gera o ZangetsuPack.luau (parado, andar, correr e sacar com a espada na mão).
Cada quadro guarda posição e giro das seis peças (42 números), porque neste pacote braços e pernas também saem do lugar da junta. Assim a pose
no jogo é a do arquivo; o erro medido sai no fim.
PLAN: nome no jogo -> (nome no arquivo, repete?, tipo de passada, "pose" (uma pose só; a respiração é do jogo) ou None, descrição).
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
if sys.argv[3:4]==["sukuna"] and len(sys.argv)>4: # três arquivos num pacote só: cada um é lido por este mesmo programa e as linhas dos clipes são juntadas
    import subprocess,os,tempfile
    linhas=[]; cabeca=None
    for arq,parte in zip([sys.argv[1]]+sys.argv[4:],("chute","cleave","desmantelar")):
        t=tempfile.mktemp(); print(subprocess.run([sys.executable,"-I",os.path.abspath(__file__),arq,t,"sukuna-"+parte],check=True,capture_output=True,text=True).stdout.strip())
        tx=open(t,encoding="utf-8").read().split("\n"); os.remove(t); cabeca=cabeca or [l for l in tx if not l.startswith("Clips.") and l not in("return Clips","")]; linhas+=[l for l in tx if l.startswith("Clips.")]
    open(sys.argv[2],"w",encoding="utf-8").write("\n".join(cabeca+linhas+["","return Clips",""])); sys.exit()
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
AX=[np.eye(3)[i] for i in range(3)]+[-np.eye(3)[i] for i in range(3)]
def M(v):
    pos,r=v; m=np.eye(4); m[:3,3]=pos
    if r[0]=='id': i=r[1]-1; x,y=AX[i//6],AX[i%6]; m[:3,:3]=np.array([x,y,np.cross(x,y)]).T
    else: m[:3,:3]=np.array(r).reshape(3,3)
    return m
nm=lambda r:O[r]['p'].get('Name') if r in O else None
if sys.argv[3:]==["crimson"]: # quem apanha tem uma animação com o mesmo nome: fica só a de quem corta. O cabo aponta a lâmina para -Z
    for r,o in O.items():
        if nm(r)=="Hilt": o['p']['Name']="ds handle"
        if o['c']=='KeyframeSequence' and nm(O[o['up']]['up'])=="Target": o['p']['Name']="alvo"
if sys.argv[3:]==["osichigo"]: # o cabo da espada deste arquivo também aponta a lâmina para -Z
    for r,o in O.items():
        if nm(r)=="Bankai_handle" and o['c'] in("Part","Pose"): o['p']['Name']="ds handle"
if sys.argv[3:]==["tanjiro"]:
    for r,o in O.items():
        if nm(r)=="RightHilt" and o['c'] in("Part","Pose"): o['p']['Name']="ds handle"
J={}
for r,o in O.items():
    if o['c']=='Motor6D' and nm(o['p']['Part1']) not in J: J[nm(o['p']['Part1'])]=(nm(o['p']['Part0']),M(o['p']['C0']),M(o['p']['C1']))
PARTS=["Torso","Head","Right Arm","Left Arm","Right Leg","Left Leg"]
SEQ={}
for r,o in O.items():
    if o['c']!='KeyframeSequence': continue
    tr={n:[] for n in PARTS}
    for k in o['k']:
        if O[k]['c']!='Keyframe': continue
        st=list(O[k]['k'])
        while st:
            q=st.pop()
            if O[q]['c']=='Pose' and nm(q) in tr and O[q]['p'].get('Weight',1)>0: tr[nm(q)].append((O[k]['p']['Time'],M(O[q]['p']['CFrame'])))
            st+=O[q]['k']
    for n in tr: tr[n].sort(key=lambda x:x[0])
    if sys.argv[3:]==['v2'] and nm(O[o['up']]['up'])!='movement': continue # as conversas e o vendedor do arquivo não entram
    if nm(r) in SEQ and len(SEQ[nm(r)][2]['Torso'])>len(tr['Torso']): continue # o mesmo nome aparece em dois corpos (quem bate e quem apanha): fica a animação completa
    if any(tr.values()): SEQ[nm(r)]=(o['p'].get('Loop'),max(t[-1][0] for t in tr.values() if t),tr)
def orth(m):
    u,_,v=np.linalg.svd(m[:3,:3]); m=m.copy(); m[:3,:3]=u@v; return m
def at(K,t):
    if not K: return np.eye(4)
    ts=[k[0] for k in K]
    if t<=ts[0]: return K[0][1]
    if t>=ts[-1]: return K[-1][1]
    i=int(np.searchsorted(ts,t,side='right'))-1; a=(t-ts[i])/(ts[i+1]-ts[i]); A,B=K[i][1],K[i+1][1]
    # giro pelo caminho curto (como o Roblox), não mistura de matriz
    R=A[:3,:3].T@B[:3,:3]; c=max(-1,min(1,(np.trace(R)-1)/2)); th=math.acos(c); m=np.eye(4); m[:3,3]=A[:3,3]*(1-a)+B[:3,3]*a
    if th<1e-4: m[:3,:3]=A[:3,:3]
    elif th>3.1: m[:3,:3]=orth(A*(1-a)+B*a)[:3,:3] if a!=.5 else A[:3,:3]
    else:
        ax=np.array([R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]])/(2*math.sin(th)); K_=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); x=th*a
        m[:3,:3]=A[:3,:3]@(np.eye(3)+math.sin(x)*K_+(1-math.cos(x))*K_@K_)
    return m
def fk(tr,t):
    P={"HumanoidRootPart":np.eye(4)}
    for n in PARTS: p,a,b=J[n]; P[n]=P[p]@a@at(tr[n],t)@np.linalg.inv(b)
    return P

PLAN={
 "MovIdle":("Walk Stop",True,"pose","parado: a pose em pé em que o Walk Stop termina (o pacote não tem um parado próprio)"), "MovGuard":("Crouch Idle",True,"pose","guarda de luta: a pose do Crouch Idle"),
 "MovWalk":("Walk1",True,"frente","andar"), "MovWalk2":("Walk2",True,"frente","andar 2"), "MovJog":("Run4",True,"frente","trote (velocidade normal)"),
 "MovRun1":("Run1",True,"frente","corrida 1"), "MovRun2":("Run2",True,"frente","corrida 2, mais baixa"), "MovRun3":("Run3",True,"frente","corrida 3, bem deitada"),
 "MovSideR":("Walk Right",True,"direita","passo para a direita"), "MovSideL":("Walk Left",True,"esquerda","passo para a esquerda"),
 "MovStop":("Walk Stop",False,None,"parar"), "MovJump":("Jump",False,None,"pulo"), "MovClimb":("Climb",True,None,"escalar"),
 "MovLand1":("Land1",False,None,"pouso leve 1"), "MovLand3":("Land3",False,None,"pouso leve 2"), "MovLand2":("Land2",False,None,"pouso forte, mãos no chão"),
 "MovRollL":("Land Roll Left",False,None,"rolamento 1"), "MovRollR":("Land Roll Right",False,None,"rolamento 2"), "MovDashB":("DashBack",False,None,"esquiva para trás"),
 "MovDashR1":("RightDash1",False,None,"esquiva para a direita 1"), "MovDashR2":("RightDash2",False,None,"esquiva para a direita 2"), "MovDashR3":("DashRight3",False,None,"esquiva para a direita 3"),
 "MovDashL1":("LeftDash1",False,None,"esquiva para a esquerda 1"), "MovDashL2":("LeftDash2",False,None,"esquiva para a esquerda 2"), "MovDashL3":("LeftDash3",False,None,"esquiva para a esquerda 3"),
}
NOME="MovimentoPack"
if sys.argv[3:]==["v2"]: # MOVIMENTO V2 do dono do jogo (OS_Movement_V2.rbxl): o jeito de andar e as mecânicas novas (deslizar, parede, obstáculo, beirada, pulo longo)
    NOME="MovimentoV2Pack"; PLAN={"V2Parado":("Idle",True,None,"parado"),"V2Anda":("Walk W",True,"frente","andar"),"V2Trote":("Jog W",True,"frente","trote (velocidade normal)"),"V2Corre":("Run",True,"frente","corrida"),
     "V2Tras":("Jog S",True,"tras","de costas"),"V2LadoD":("Jog D",True,"direita","para a direita"),"V2LadoE":("Jog A",True,"esquerda","para a esquerda"),
     "V2Para":("Jog W Stop",False,None,"parar do trote"),"V2ParaCorrida":("RunStop",False,None,"frear da corrida"),"V2Pula":("Jump",False,None,"pulo"),"V2Cai":("Fall",True,None,"no ar"),
     "V2PulaCorrendo":("RunJump",False,None,"pulo correndo"),"V2CaiCorrendo":("RunFall",True,None,"no ar depois do pulo correndo"),"V2Pousa":("Land",False,None,"pouso"),"V2PousaTrote":("JogLand",False,None,"pouso no trote"),
     "V2PousaCorrendo":("RunLand",False,None,"pouso correndo"),"V2Rola":("Roll",False,None,"rolamento"),"V2Escala":("Climb",True,None,"escada"),
     "V2DeslizaEntra":("SlideStart",False,None,"entra no deslize"),"V2Desliza":("SlideLoop",True,None,"deslizando"),"V2ParedeE":("RunLeft",True,None,"corre na parede da esquerda"),"V2ParedeD":("RunRight",True,None,"corre na parede da direita"),
     "V2SaltaE":("JumpLeft",False,None,"salta da parede da esquerda"),"V2SaltaD":("JumpRight",False,None,"salta da parede da direita"),
     "V2Passa1":("Vault",False,None,"passa por cima 1"),"V2Passa2":("Vault2",False,None,"passa por cima 2"),"V2Passa3":("Vault3",False,None,"passa por cima 3"),
     "V2Beira":("Normal",False,None,"sobe a beirada"),"V2BeiraRapida":("Fast",False,None,"sobe a beirada correndo"),"V2BeiraLonga":("Long",False,None,"agarra caindo e sobe"),"V2PuloLongo":("JumpLong",False,None,"pulo longo")}
if sys.argv[3:]==["dash"]:
    NOME="DashPack"; PLAN={"DashFrente1":("Dash1",False,None,"dash para a frente 1"),"DashFrente2":("Dash2",False,None,"dash para a frente 2"),"DashDireita":("DashRight",False,None,"dash para a direita"),
     "DashEsquerda":("DashLeft",False,None,"dash para a esquerda"),"DashTras":("BackDash",False,None,"dash para trás")}
RITMO={} # nome -> pontos (segundo no jogo, segundo no arquivo): acerta a soltura com o CastTime da habilidade sem mudar nenhuma pose
if sys.argv[3:]==["golpes"]:
    NOME="GolpePack"; PLAN={"Kamehameha":("Kamehameha",False,None,"Energy Wave (Goku): junta, segura e solta aos 1,6 s"),"KamehamehaRapido":("Kamehameha",False,None,"Ultimate Energy Wave (Goku): só a soltura, aos 0,21 s")}
    RITMO={"Kamehameha":[(0,0),(.62,1.05),(1.08,1.95),(1.6,2.5),(3.1,3)],"KamehamehaRapido":[(0,2),(.21,2.5),(1.05,3)]}
# Cortes de espada: cada golpe do clique é feito de trechos do arquivo, [(segundo no jogo, segundo no arquivo), ...]. O corte bate perto de 0,11 s, junto com o
# dano do servidor (o sexto golpe, aos 0,5 s). Entre um trecho e o seguinte a pose passa de um para o outro.
TRECHOS={}; FURA=None; PUNHO=None
if sys.argv[3:]==["espadas"]:
    NOME="EspadaPack"; PUNHO="Hilt"; a,b,c=[(0,.5),(.07,.6)],[(0,1.04),(.07,1.15)],[(0,1.75),(.07,1.86)]; em=lambda s,d: [(x+d,y) for x,y in s]
    TRECHOS={"Espada1":("Sword combo","corte 1 (marca Hit de 0,57 s)",[[(0,.45),(.1,.5667),(.16,.63),(.44,.8)]]),
     "Espada2":("Sword combo","corte 2 (marca Hit de 1,12 s)",[[(0,1.0),(.1,1.1167),(.17,1.17),(.46,1.33)]]),
     "Espada3":("Sword combo","corte 3 (marca Hit de 1,83 s)",[[(0,1.7),(.12,1.8333),(.2,1.97),(.5,2.15)]]),
     "Espada4":("Sword combo","rajada: os três cortes seguidos, duas vezes",[a,em(b,.11),em(a,.22),em(b,.33),em(a,.44),em(c,.55)+[(.95,2.15)]]),
     "Espada5":("Sword combo","estocada em avanço (marcas Hit de 3,03 s e Release)",[[(0,2.86),(.12,3.0333),(.17,3.05)],[(.21,3.2),(.33,3.32),(.55,3.45)]]),
     "Espada6":("Sword combo","corte final do arquivo, de cima para baixo",[[(0,4.68),(.4,5.0),(.52,5.1),(.75,5.25),(1.25,5.7)]])}
# KATANA NOVA (katanashit2.rbxm): uma sequência só, de 3,95 s. O arquivo corta em 0,47 · 0,78 · 1,48 · 1,76 · 2,13 · 2,65 s, sobe girando e desce em 3,43 s; cada clique fica com um pedaço, na ordem
if sys.argv[3:]==["katana"]:
    NOME="KatanaPack"; PUNHO="Handle"; em=lambda s,d: [(x+d,y) for x,y in s]; g=lambda a,b: [(0,a),(.075,b)]
    TRECHOS={"Katana1":("movething","corte 1 (0,47 s do arquivo)",[[(0,.40),(.1,.475),(.17,.51),(.44,.66)]]),
     "Katana2":("movething","corte 2 (0,78 s)",[[(0,.66),(.1,.775),(.18,.83),(.46,.92)]]),
     "Katana3":("movething","corte 3 (1,48 s)",[[(0,1.36),(.12,1.485),(.2,1.56),(.5,1.68)]]),
     "Katana4":("movething","rajada: seis cortes do meio do arquivo",[g(1.70,1.79),em(g(2.07,2.16),.11),em(g(.42,.5),.22),em(g(1.43,1.52),.33),em(g(.72,.81),.44),em(g(2.59,2.68),.55)+[(.95,2.74)]]),
     "Katana5":("movething","corte 6 (2,65 s) já saindo do chão",[[(0,2.53),(.11,2.65),(.2,2.76),(.52,2.95)]]),
     "Katana6":("movething","gira no ar e desce com tudo (3,43 s)",[[(0,2.95),(.36,3.33),(.5,3.43),(.6,3.5),(1.3,3.95)]]),
     "Pesado1":("movething","um corte só, com peso: prepara devagar e corta aos 0,45 s (Guts)",[[(0,1.05),(.34,1.38),(.45,1.485),(.6,1.6),(1.0,1.7)]]),
     "Pesado3":("movething","três cortes pesados, aos 0,35, 0,75 e 1,2 s (Guts)",[[(0,.2),(.27,.4),(.35,.475),(.5,.6),(.67,.69),(.75,.775),(.9,.88)],[(1.05,1.36),(1.2,1.485),(1.34,1.6),(1.7,1.72)]])}
# ICHIGO, o clique (Crimson_String.rbxl): os quatro cortes do arquivo batem em 0,567 · 1,15 · 1,72 · 2,787 s
if sys.argv[3:]==["crimson"]:
    NOME="RubroPack"; PUNHO="ds handle"; em=lambda s,d: [(x+d,y) for x,y in s]; a,b=[(0,.5),(.07,.59)],[(0,1.08),(.07,1.17)]
    TRECHOS={"Rubro1":("Crimson String","corte 1",[[(0,.46),(.09,.567),(.17,.65),(.46,.88)]]),
     "Rubro2":("Crimson String","corte 2",[[(0,1.04),(.09,1.15),(.17,1.24),(.46,1.46)]]),
     "Rubro3":("Crimson String","corte 3",[[(0,1.6),(.1,1.72),(.18,1.8),(.5,2.1)]]),
     "Rubro4":("Crimson String","rajada: os cortes 1 e 2, três vezes",[a,em(b,.11),em(a,.22),em(b,.33),em(a,.44),em(b,.55)+[(.95,1.46)]]),
     "Rubro5":("Crimson String","corte 2 com mais preparação",[[(0,.95),(.1,1.15),(.18,1.24),(.56,1.5)]]),
     "Rubro6":("Crimson String","a pancada final: ergue e desce aos 0,5 s",[[(0,2.2),(.3,2.55),(.5,2.787),(.62,2.9),(1.3,3.7)]])}
# ICHIGO, o ataque da Bankai (osichigo.rbxl): a cena inteira, no tempo do arquivo
if sys.argv[3:]==["osichigo"]: NOME="IchigoFinalPack"; PUNHO="ds handle"; LIVRE=True; TRECHOS={"IchigoFinal":("cutscene","Getsuga Tensho da Bankai: junta a energia, ergue a espada e corta",[[(0,0),(14.12,14.12)]])}
# TANJIRO, a cena do despertar (tanjirothing.rbxl): o corpo inteiro, no tempo do arquivo
if sys.argv[3:]==["tanjiro"]: NOME="TanjiroCenaPack"; PUNHO="ds handle"; LIVRE=True; TRECHOS={"TanjiroCena":("awakening","a cena do despertar inteira",[[(0,0),(3.85,3.85)]])}
# GUTS: a pancada do GutsSlam (sobe aos 0,1 s e acerta o chão aos 0,9 s, como no arquivo) e o corpo da cena do capacete
if 'LIVRE' not in globals(): LIVRE=False
def lua_moon(alvo): # as poses que só existem no Moon Animator: o valor guardado é o C1 da junta. alvo = nome do corpo na cena
    for r,ob in O.items():
        if ob['c']!='StringValue' or '"Items"' not in str(ob['p'].get('Value','')): continue
        for i,it in enumerate(json.loads(ob['p']['Value'])['Items'],1):
            if it['Path']['InstanceNames'][-1]!=alvo: continue
            item=next(k for k in ob['k'] if nm(k)==str(i)); rig=next(k for k in O[item]['k'] if nm(k)=='Rig'); tr={n:[] for n in PARTS}
            for jt in O[rig]['k']:
                d={nm(k):k for k in O[jt]['k']}; n=O[d['_hier']]['p']['Value'].split('.')[-1]
                if n not in tr: continue
                c1=M(O[d['default']]['p']['Value'])
                for bloco in O[d['_keyframes']]['k']:
                    for v in O[next(k for k in O[bloco]['k'] if nm(k)=='Values')]['k']: tr[n].append(((int(nm(bloco))+int(nm(v)))/60,np.linalg.inv(M(O[v]['p']['Value']))@c1))
                tr[n].sort(key=lambda x:x[0])
            return tr
if sys.argv[3:]==["guts"]: NOME="GutsPack"; PUNHO="Handle"; FURA="x"; TRECHOS={"GutsPancada":("s","salta e desce o espadão aos 0,9 s",[[(0,0),(1.15,1.15),(1.7,2.27)]])}
if sys.argv[3:]==["guts-cena"]: NOME="GutsCenaPack"; PUNHO="ds handle"; LIVRE=True; TRECHOS={"GutsCena":("guts cutscene ","a cena do capacete inteira",[[(0,0),(6.25,6.25)]])}; 
if sys.argv[3:]==["aizen"]: # a cena tem dois corpos: o primeiro anda até a tela escurecer (quadro 197) e o segundo, que só existe no Moon Animator, continua
    NOME="AizenCenaPack"; LIVRE=True; um=SEQ["KeyframeSequence"][2]; dois,prova=lua_moon("aizen new"),lua_moon("Aizen Player"); C=197.5/60
    print("conferencia Moon x KeyframeSequence:",round(max(np.abs(at(prova[n],t)-at(um[n],t)).max() for n in PARTS for t in np.linspace(0,7.4,40)),4))
    SEQ["junto"]=(False,7.45,{n:[k for k in um[n] if k[0]<C]+[k for k in dois[n] if k[0]>C] for n in PARTS}); TRECHOS={"AizenCena":("junto","a cena do despertar inteira",[[(0,0),(7.45,7.45)]])}
if sys.argv[3:]==["zoro"]:
    NOME="ZoroPack"; PUNHO="HandleKtana"; a,b=[(0,.17),(.07,.29)],[(0,.61),(.07,.71)]; em=lambda s,d: [(x+d,y) for x,y in s]
    TRECHOS={"Zoro1":("KatanaSlashes","corte 1",[[(0,.12),(.1,.24),(.17,.32),(.46,.5)]]),
     "Zoro2":("KatanaSlashes","corte 2",[[(0,.56),(.1,.66),(.18,.75),(.46,.95)]]),
     "Zoro3":("KatanaSlashes","corte 3",[[(0,2.47),(.12,2.6),(.19,2.67),(.5,2.95)]]),
     "Zoro4":("KatanaSlashes","rajada: os cortes 1 e 2 seguidos, três vezes",[a,em(b,.11),em(a,.22),em(b,.33),em(a,.44),em(b,.55)+[(.95,1.0)]]),
     "Zoro5":("KatanaSlashes","corte 2 com a preparação, de baixo para cima",[[(0,.5),(.12,.66),(.2,.76),(.56,1.1)]]),
     "Zoro6":("KatanaSlashes","corte 3 com a espada erguida antes",[[(0,2.0),(.42,2.5),(.5,2.6),(.57,2.67),(.9,2.95),(1.3,3.4)]])}
# SUKUNA: o corte do cleave vai em 0,78 s no arquivo e o do salto em 1,17 s; o chute desce em 0,97 s. Aqui cada um cai na hora do dano
if sys.argv[3:]==["sukuna-chute"]:
    TRECHOS={"SukunaChute":("Spin Kick","sexto golpe do clique: gira nas mãos e o calcanhar desce aos 0,5 s",[[(0,.1),(.06,.24),(.33,.73),(.43,.9),(.5,.97),(.62,1.05),(1.1,1.4)]])}
if sys.argv[3:]==["sukuna-cleave"]:
    g=[(0,.67),(.1,.8)]; em=lambda s,d: [(x+d,y) for x,y in s]
    TRECHOS={"SukunaCleave":("ANIM","cleave: a mão sobe e corta aos 0,45 s",[[(0,.07),(.3,.6),(.45,.79),(.56,.9),(1.15,1.7)]]),
     "SukunaCleaveRapido":("ANIM","cleave maior (Despertar): solta aos 0,35 s",[[(0,.25),(.22,.6),(.35,.79),(.46,.9),(.95,1.6)]]),
     "SukunaCorte":("ANIM","um corte solto do clique, aos 0,11 s",[[(0,.62),(.11,.79),(.2,.9),(.5,1.3)]]),
     "SukunaRajada":("ANIM","a rajada do clique: o corte repetido",[em(g,.22*i) for i in range(3)]+[[(.66,.7),(.74,.85),(.95,1.2)]]),
     "SukunaCombo":("ANIM","as cinco cortadas seguidas, a primeira aos 0,3 s e uma a cada 0,13 s",[[(0,.3),(.2,.62),(.3,.8)]]+[em([(0,.68),(.07,.8)],.36+.13*i) for i in range(3)]+[[(.75,.68),(.82,.8),(.95,.95),(1.35,1.7)]]),
     "SukunaComboLento":("ANIM","o mesmo, com a primeira aos 0,43 s",[[(0,.07),(.3,.62),(.43,.8)]]+[em([(0,.68),(.07,.8)],.49+.13*i) for i in range(3)]+[[(.88,.68),(.95,.8),(1.08,.95),(1.5,1.7)]])}
if sys.argv[3:]==["sukuna-desmantelar"]:
    TRECHOS={"SukunaDesmantelar":("Eclipse Animation","desmantelar: o mortal e o corte de cabeça para baixo, aos 0,55 s",[[(0,.2),(.3,.8),(.55,1.17),(.68,1.32),(.95,1.7),(1.25,2.1)]])}
if sys.argv[3:4] and sys.argv[3].startswith("sukuna"): NOME="SukunaPack"
# ICHIGO: os três golpes e o corpo da cena do Bankai, no tempo do arquivo (o som e os efeitos foram feitos para ele). 30 quadros por segundo nos longos
QPS={"IchigoFinal":30}
if sys.argv[3:]==["ichigo"]: NOME="IchigoPack"; PLAN={"IchigoGetsuga":("Getsuga",False,None,"Getsuga: o corte com a espada na mão esquerda, aos 0,98 s"),"IchigoScream":("Scream",False,None,"Scream: o grito, aos 1,15 s"),"IchigoCero":("Ichigo",False,None,"Cero: junta a carga aos 0,32 s e solta aos 1,82 s")}; QPS={"IchigoScream":30,"IchigoCero":30}
if sys.argv[3:]==["bankai"]: NOME="BankaiPack"; PLAN={"IchigoBankai":("KeyframeSequence",False,None,"a cena do Bankai inteira")}
if sys.argv[3:]==["zangetsu"]: NOME="ZangetsuPack"; PUNHO="handle"; PLAN={"ZangetsuParado":("idle",True,None,"parado"),"ZangetsuAnda":("walk",True,"frente","andar"),"ZangetsuCorre":("run",True,"frente","correr"),"ZangetsuSaca":("equip",False,None,"sacar a espada"),"ZangetsuGiro":("skill1",False,None,"avança girando a espada")}; QPS={"ZangetsuParado":20}
if TRECHOS: PLAN={k:(v[0],False,None,v[1]) for k,v in TRECHOS.items()}
mao={} # giro do punho dentro da mão ao longo do arquivo
def punho(t): # lâmina para -Z e fio para -Y, no espaço do braço
    p0,a,b=J[PUNHO]; m=(a@at(mao["k"],t)@np.linalg.inv(b))[:3,:3]
    if PUNHO in("handle","ds handle"): return m # neste arquivo o cabo já aponta a lâmina para -Z e o fio para -Y
    frente,cima=(-m[:,2],m[:,1]*FIO) if PUNHO=="Handle" and FURA!="x" else (m[:,2],m[:,0]) if PUNHO=="Hilt" else (m[:,0],m[:,2]*FIO)
    z=-frente; return np.array([np.cross(cima,z),cima,z]).T
FIO=1
ESP=np.array([[1,0,0],[0,math.cos(math.radians(-55)),-math.sin(math.radians(-55))],[0,math.sin(math.radians(-55)),math.cos(math.radians(-55))]]) # Espada.Grip: como a mão do jogo já segura o cabo
if PUNHO:
    K=[]; src=next(iter(PLAN.values()))[0]
    for r,ob in O.items():
        if ob['c']=='KeyframeSequence' and nm(r)==src:
            for k in ob['k']:
                st=list(O[k]['k']) if O[k]['c']=='Keyframe' else []
                while st:
                    q=st.pop(); st+=O[q]['k']
                    if O[q]['c']=='Pose' and nm(q)==PUNHO: K.append((O[k]['p']['Time'],M(O[q]['p']['CFrame'])))
    mao["k"]=sorted(K,key=lambda x:x[0])
def pega(src): # os quadros do cabo na animação `src` (só os que valem) e o lugar dele no braço
    K=[]
    for r,ob in O.items():
        if ob['c']=='KeyframeSequence' and nm(r)==src and not K:
            for q in O:
                if O[q]['c']=='Pose' and nm(q)==PUNHO and O[q]['p'].get('Weight',1)>0:
                    k=q
                    while O[k]['c']=='Pose': k=O[k]['up']
                    if O[k]['c']=='Keyframe' and O[k]['up']==r: K.append((O[k]['p']['Time'],M(O[q]['p']['CFrame'])))
    return sorted(K,key=lambda x:x[0])
def cabo(t): m=np.eye(4); m[:3,:3]=punho(t); m[:3,3]=(J[PUNHO][1]@at(mao["k"],t))[:3,3]+np.array([0,1,0]); return m
def local(tr,t): # as juntas num instante do arquivo
    return {**{n:at(tr[n],t) for n in PARTS},"mao":np.eye(4) if not PUNHO else (lambda m:(m.__setitem__((slice(3),slice(3)),punho(t)),m)[1])(np.eye(4))}
def trecho(tr,segs,t):
    for i,s in enumerate(segs):
        if t<=s[-1][0] or i==len(segs)-1:
            if t>=s[0][0]: return local(tr,float(np.interp(t,*zip(*s))))
            A,B=local(tr,segs[i-1][-1][1]),local(tr,s[0][1]); k=(t-segs[i-1][-1][0])/(s[0][0]-segs[i-1][-1][0]); return {n:at([(0,A[n]),(1,B[n])],k) for n in A}
def monta(L): # sem o caminho que o corpo anda no arquivo (quem move o personagem é o jogo) e com o pé acima do chão
    P={"HumanoidRootPart":np.eye(4)}
    for n in PARTS: p,a,b=J[n]; P[n]=P[p]@a@L[n]@np.linalg.inv(b)
    d=np.array([P["Torso"][0,3],0,P["Torso"][2,3]])*(0 if LIVRE else 1); low=min((P[n]@np.array([x,-1,z,1]))[1] for n in("Right Leg","Left Leg") for x in(-.5,.5) for z in(-.5,.5)); d[1]=min(0,low+3.05)
    for n in PARTS: P[n]=P[n].copy(); P[n][:3,3]-=d
    P["mao"]=L["mao"]; return P
ORDER=["Torso","Head","Right Arm","Left Arm","Right Leg","Left Leg"]
def quat(R): # a conta estável: parte do maior dos quatro
    t=np.array([R[0,0]-R[1,1]-R[2,2],R[1,1]-R[0,0]-R[2,2],R[2,2]-R[0,0]-R[1,1],np.trace(R)]); k=int(np.argmax(t)); a=math.sqrt(1+t[k])/2; b=.25/a
    s=lambda i,j:(R[i,j]+R[j,i])*b; d=[(R[2,1]-R[1,2])*b,(R[0,2]-R[2,0])*b,(R[1,0]-R[0,1])*b]
    return np.array([[a,s(0,1),s(0,2),d[0]],[s(0,1),a,s(1,2),d[1]],[s(0,2),s(1,2),a,d[2]],[d[0],d[1],d[2],a]][k])
def unquat(q):
    x,y,z,w=q/np.linalg.norm(q); return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def row(P,prev): # cabeça e braços no espaço do tronco; tronco e pernas no espaço do personagem
    r=[]; inv=np.linalg.inv(P["Torso"])
    for n in ORDER:
        m=inv@P[n] if n in("Head","Right Arm","Left Arm") else P[n]; q=quat(m[:3,:3])
        if n in prev and np.dot(prev[n],q)<0: q=-q
        prev[n]=q; r+=[round(x*1000) for x in list(m[:3,3])+list(q)]
    return r
def back(r): # a conta do jogo
    P={}
    for i,n in enumerate(ORDER):
        m=np.eye(4); v=np.array(r[i*7:i*7+7])/1000; m[:3,3]=v[:3]; m[:3,:3]=unquat(v[3:]); P[n]=P["Torso"]@m if n in("Head","Right Arm","Left Arm") else m
    return P
def far(P,r): # maior distância entre os cantos das peças do arquivo e as do jogo
    q=back(r); return max(np.linalg.norm((P[k]-q[k])@np.array([x,y,.5,1])) for k in ORDER for x in(-.5,.5) for y in(-1,1))
def sole(P,n): return (P[n]@np.array([0,-1,0,1]))[:3]
def wave(f): # fase (0 a 1) em que a primeira harmônica de f tem o pico
    n=len(f); c=sum(f[i]*np.exp(-2j*math.pi*i/n) for i in range(n)); return (-np.angle(c)/(2*math.pi))%1
def cycle(src,kind): # começo da volta (pé direito à frente) e quanto o chão anda numa volta
    T,tr=SEQ[src][1:]; N=240; X=[fk(tr,T*i/N) for i in range(N)]
    ax,s=(2,1) if kind=="frente" else (2,-1) if kind=="tras" else (0,-1 if kind=="direita" else 1); v=[]
    for n in("Right Leg","Left Leg"): # o pé apoiado = perto do ponto mais baixo e indo para trás; a velocidade média dele nesse tempo é a do chão
        y=np.array([sole(x,n)[1] for x in X]); p=np.array([sole(x,n)[ax] for x in X]); step=[(p[(i+1)%N]-p[i])*N*s for i in range(N)]; low=y<y.min()+.13
        v+=[d for i,d in enumerate(step) if low[i] and low[(i+1)%N] and d>1]
    R,L=[np.array([sole(x,n) for x in X]) for n in("Right Leg","Left Leg")]
    return wave(L[:,2]-R[:,2]),wave(R[:,1]-L[:,1]),float(np.mean(v))
o=["--!strict","-- %s (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > %s"%(NOME,NOME),
"-- GERADO por tools/anim/converter_movimento.py a partir do pacote de animações enviado pelo dono do jogo. Não editar à mão.",
"-- Cada quadro tem 42 números, em milésimos: para tronco, cabeça, braço direito, braço esquerdo, perna direita e perna esquerda, a posição",
"-- (x, y, z) e o giro (quatérnio). Tronco e pernas em volta do personagem; cabeça e braços em volta do tronco.",
"-- AnimationConfig.Troca diz onde cada animação entra.","",
"export type Clip = { Time: number, Loop: boolean, Count: number, Stride: number?, Wide: boolean?, Hand: { number }?, Grip: { number }?, Data: { number } }","local Clips: { [string]: Clip } = {}"]
passo="Walk1" if "Walk1" in SEQ else "Walk W" if "Walk W" in SEQ else "Walk"; first,up,_=cycle(passo,"frente") if passo in SEQ else (0,0,0); lead=(up-first)%1
for name,(src,loop,kind,note) in PLAN.items():
    T,tr=SEQ[src][1:]; ph,stride=0,None; ritmo=RITMO.get(name); T=ritmo[-1][0] if ritmo else TRECHOS[name][2][-1][-1][0] if TRECHOS else T
    pose=kind=="pose"; kind=None if pose else kind
    if kind:
        ph,up,stride=cycle(src,kind)
        if kind!="frente": ph=(up-lead)%1 # de lado: o pé direito sobe na mesma hora em que sobe no andar
    n=2 if pose else 48 if kind else max(8,round(T*QPS.get(name,60))); rows=[]; prev={}
    if PUNHO=="handle": mao["k"]=pega(src)
    def quadro(u):
        if PUNHO=="handle": t=((u+ph)%1)*T if loop else u*T; return {**fk(tr,t),"mao":cabo(t)}
        if TRECHOS: return monta(trecho(tr,TRECHOS[name][2],u*T))
        if ritmo: return fk(tr,float(np.interp(u*T,*zip(*ritmo))))
        return fk(tr,T*(1 if src=="Walk Stop" else 0)) if pose else fk(tr,((u+ph)%1)*T if loop else u*T)
    for i in range(n+1): rows.append(row(quadro(i/n),prev))
    err=max(far(quadro(i/n),rows[i]) for i in range(n+1)); mid=max(far(quadro((i+.5)/n),[(a+b)/2 for a,b in zip(rows[i],rows[i+1])]) for i in range(n))
    lam=""
    if PUNHO: # o giro da espada na mão, quatro números por quadro; e quanto o fio vai na frente no corte (1 = de fio, 0 = de lado)
        W=[(quadro(i/n),) for i in range(n+1)]; H=[];pv=None;fio=[]
        for (P,) in W:
            q=quat(P["mao"][:3,:3]@ESP.T); q=-q if pv is not None and np.dot(pv,q)<0 else q; pv=q; H+=[round(x*1000) for x in q]
        ponta=[P["Right Arm"]@np.block([[P["mao"][:3,:3],np.array([[0],[-1],[0]])],[np.zeros((1,3)),1]]) for (P,) in W]
        for i in range(n):
            v=(ponta[i+1]@np.array([0,0,-4,1])-ponta[i]@np.array([0,0,-4,1]))[:3]; fio.append((np.linalg.norm(v),float(-ponta[i][:3,1]@v/max(1e-6,np.linalg.norm(v)))))
        lam=" Hand = { %s },"%", ".join(map(str,H))
        if PUNHO=="handle": lam+=" Grip = { %s },"%", ".join(str(round(x*1000)) for (P,) in W for x in P["mao"][:3,3]+np.array([0,-.15,0])+P["mao"][:3,:3]@ESP.T@np.array([0,.1,0])) # lugar da ponta do braço (RightHand) que deixa o cabo onde está no arquivo
        print("     ponta: pico %.0f studs/s em %.2f s, fio à frente %.2f"%(max(fio)[0]*n/T,fio.index(max(fio))*T/n,np.average([f for _,f in fio],weights=[v for v,_ in fio])))
        eixo=sum(np.cross(ponta[i][:3,2],ponta[i+1][:3,2]) for i in range(max(1,fio.index(max(fio))-4),min(n,fio.index(max(fio))+5))); print("     eixo do giro",(eixo/np.linalg.norm(eixo)).round(2))
    if loop: A,B=back(rows[0]),back(rows[-1]); assert max(np.abs(A[k]-B[k]).max() for k in ORDER)<.05,name
    print("%-10s %-16s T %.3f quadros %d erro no quadro %.3f, entre quadros %.3f studs%s"%(name,src,T,n,err,mid," | passada %.2f (natural a %.1f studs/s)"%(stride,stride/T) if stride else ""))
    o.append("Clips.%s = { Time = %g, Loop = %s, Count = %d, %sWide = true,%s Data = { %s } } -- %s"%(name,round(T,4),str(loop).lower(),n,"Stride = %g, "%round(stride,2) if stride else "",lam,", ".join(str(x) for r in rows for x in r),note))
texto="\n".join(o+["","return Clips",""]); open(sys.argv[2],"w",encoding="utf-8").write(texto); print(len(texto)//1024,"KB")
