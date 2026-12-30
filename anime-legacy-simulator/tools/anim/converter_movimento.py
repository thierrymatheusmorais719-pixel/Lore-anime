"""Lê o pacote de movimento do dono do jogo ("35+ General Movement Animations Pack", .rbxm com KeyframeSequence) e gera
src/ReplicatedStorage/Modules/AnimationSystem/MovimentoPack.luau.
Uso (Python com numpy):  python -I converter_movimento.py pacote.rbxm saida.luau [dash]
Com "dash" no fim, lê o sistema de dash do dono e gera o DashPack.luau; com "golpes", lê o kamehameha.rbxm e gera o GolpePack.luau.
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
nm=lambda r:O[r]['p'].get('Name')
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
    SEQ[nm(r)]=(o['p'].get('Loop'),max(t[-1][0] for t in tr.values() if t),tr)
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
if sys.argv[3:]==["dash"]:
    NOME="DashPack"; PLAN={"DashFrente1":("Dash1",False,None,"dash para a frente 1"),"DashFrente2":("Dash2",False,None,"dash para a frente 2"),"DashDireita":("DashRight",False,None,"dash para a direita"),
     "DashEsquerda":("DashLeft",False,None,"dash para a esquerda"),"DashTras":("BackDash",False,None,"dash para trás")}
RITMO={} # nome -> pontos (segundo no jogo, segundo no arquivo): acerta a soltura com o CastTime da habilidade sem mudar nenhuma pose
if sys.argv[3:]==["golpes"]:
    NOME="GolpePack"; PLAN={"Kamehameha":("Kamehameha",False,None,"Energy Wave (Goku): junta, segura e solta aos 1,6 s"),"KamehamehaRapido":("Kamehameha",False,None,"Ultimate Energy Wave (Goku): só a soltura, aos 0,21 s")}
    RITMO={"Kamehameha":[(0,0),(.62,1.05),(1.08,1.95),(1.6,2.5),(3.1,3)],"KamehamehaRapido":[(0,2),(.21,2.5),(1.05,3)]}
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
    ax,s=(2,1) if kind=="frente" else (0,-1 if kind=="direita" else 1); v=[]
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
"export type Clip = { Time: number, Loop: boolean, Count: number, Stride: number?, Wide: boolean?, Data: { number } }","local Clips: { [string]: Clip } = {}"]
passo="Walk1" if "Walk1" in SEQ else "Walk"; first,up,_=cycle(passo,"frente") if passo in SEQ else (0,0,0); lead=(up-first)%1
for name,(src,loop,kind,note) in PLAN.items():
    T,tr=SEQ[src][1:]; ph,stride=0,None; ritmo=RITMO.get(name); T=ritmo[-1][0] if ritmo else T
    pose=kind=="pose"; kind=None if pose else kind
    if kind:
        ph,up,stride=cycle(src,kind)
        if kind!="frente": ph=(up-lead)%1 # de lado: o pé direito sobe na mesma hora em que sobe no andar
    n=2 if pose else 48 if kind else max(8,round(T*60)); rows=[]; prev={}
    def quadro(u):
        if ritmo: return fk(tr,float(np.interp(u*T,*zip(*ritmo))))
        return fk(tr,T*(1 if src=="Walk Stop" else 0)) if pose else fk(tr,((u+ph)%1)*T if loop else u*T)
    for i in range(n+1): rows.append(row(quadro(i/n),prev))
    err=max(far(quadro(i/n),rows[i]) for i in range(n+1)); mid=max(far(quadro((i+.5)/n),[(a+b)/2 for a,b in zip(rows[i],rows[i+1])]) for i in range(n))
    if loop: A,B=back(rows[0]),back(rows[-1]); assert max(np.abs(A[k]-B[k]).max() for k in ORDER)<.05,name
    print("%-10s %-16s T %.3f quadros %d erro no quadro %.3f, entre quadros %.3f studs%s"%(name,src,T,n,err,mid," | passada %.2f (natural a %.1f studs/s)"%(stride,stride/T) if stride else ""))
    o.append("Clips.%s = { Time = %g, Loop = %s, Count = %d, %sWide = true, Data = { %s } } -- %s"%(name,round(T,4),str(loop).lower(),n,"Stride = %g, "%round(stride,2) if stride else "",", ".join(str(x) for r in rows for x in r),note))
texto="\n".join(o+["","return Clips",""]); open(sys.argv[2],"w",encoding="utf-8").write(texto); print(len(texto)//1024,"KB")
