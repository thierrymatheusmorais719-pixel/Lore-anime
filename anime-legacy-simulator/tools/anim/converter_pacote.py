"""Lê um pacote de animações R6 do Roblox (.rbxm com KeyframeSequence) e gera o pacote_r6.py.
Uso (Python com numpy):  python -I converter_pacote.py pacote.rbxm saida.py      depois:  python r6.py exportar
PLAN liga o nome no jogo ao nome da animação no arquivo: { nome no jogo: (nome no arquivo, quadros por segundo; 0 = passada de 40 quadros, descrição) }.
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
    if o['c']=='Motor6D': J[nm(o['p']['Part1'])]=(nm(o['p']['Part0']),M(o['p']['C0']),M(o['p']['C1']))
PARTS=["Torso","Head","Right Arm","Left Arm","Right Leg","Left Leg"]
def fk(T):
    P={"HumanoidRootPart":np.eye(4)}
    for n in PARTS: p,a,b=J[n]; P[n]=P[p]@a@T.get(n,np.eye(4))@np.linalg.inv(b)
    return P
def eul(R): x=math.asin(max(-1,min(1,-R[1,2]))); return [math.degrees(a) for a in (x,math.atan2(R[0,2],R[2,2]),math.atan2(R[1,0],R[1,1]))]
SEQ={}
for r,o in O.items():
    if o['c']!='KeyframeSequence': continue
    K=[]
    for k in o['k']:
        if O[k]['c']!='Keyframe': continue
        T={}; st=list(O[k]['k'])
        while st:
            q=st.pop()
            if O[q]['c']=='Pose': T[nm(q)]=M(O[q]['p']['CFrame'])
            st+=O[q]['k']
        K.append((O[k]['p']['Time'],fk(T)))
    K.sort(key=lambda x:x[0]); SEQ[nm(r)]=(o['p'].get('Loop'),K)
def chan(P):
    B=P["Torso"]; R=B[:3,:3]; o={"torso":eul(R),"head":eul(R.T@P["Head"][:3,:3])}
    c=(B@np.array([0,-1,0,1]))[:3]-np.array([0,-1,0]); o["move"]=[c[0],c[1],-c[2]]
    for k,n in (("ra","Right Arm"),("la","Left Arm")): o[k]=eul(R.T@P[n][:3,:3])
    for k,n in (("rf","Right Leg"),("lf","Left Leg")):
        s=(P[n]@np.array([0,-1,0,1]))[:3]; o[k]=[s[0],s[1]+3,-s[2]]; o[k+"y"]=eul(P[n][:3,:3])[1]
    return o
out=sys.argv[2]
PLAN={"PackIdle":("idle",15,"parado"),"PackIdle2":("idle2",15,"parado, olhando em volta"),"PackWalk":("walkforward",0,"andar"),"PackRun":("runforward",0,"correr"),"PackBack":("walkbackwards",0,"andar de costas"),
 "PackStop":("walkstopforward",30,"parar de andar"),"PackJump":("jump2",30,"pulo (o jump1 é este espelhado)"),"PackFall":("fall2",15,"queda (o fall1 é este espelhado)"),"PackPoint":("point",30,"apontar")}
def lerpP(K,t):
    ts=[k[0] for k in K]; i=min(max(np.searchsorted(ts,t,side="right")-1,0),len(K)-2); a=(t-ts[i])/(ts[i+1]-ts[i]); r={}
    for n in PARTS:
        m=K[i][1][n]*(1-a)+K[i+1][1][n]*a; u,_,v=np.linalg.svd(m[:3,:3]); m=m.copy(); m[:3,:3]=u@v; r[n]=m
    return r
def near(e,p):
    if p is None: return e
    best=None
    for c in (e,[180-e[0],e[1]+180,e[2]+180]):
        c=[x+360*round((q-x)/360) for x,q in zip(c,p)]; d=sum((x-q)**2 for x,q in zip(c,p))
        if best is None or d<best[0]: best=(d,c)
    return best[1]
STRIDE={"PackWalk":4.6,"PackRun":9.2,"PackBack":-4.6}
def lock(name,feet):
    """no apoio, o pé anda para trás na velocidade do corpo; no ar, a diferença some aos poucos"""
    n=len(feet)-1; y=np.array([f[1] for f in feet[:-1]]); z=np.array([f[2] for f in feet[:-1]]); low=y<y.min()+.13
    a=max((i for i in range(n) if low[i] and not low[i-1]),key=lambda i:next(j for j in range(1,n) if not low[(i+j)%n])); m=next(j for j in range(1,n) if not low[(a+j)%n])-1
    w=STRIDE[name]*m/n; mid=(z[a]+z[(a+m)%n])/2; off=np.zeros(n)
    for j in range(m+1): off[(a+j)%n]=mid-w/2+w*j/m-z[(a+j)%n]
    e,b=off[(a+m)%n],off[a]; k=n-m; up=np.zeros(n); y0=np.median([y[(a+j)%n] for j in range(m+1)])
    for j in range(1,k): i=(a+m+j)%n; up[i]=max(0,y0+.34*math.sin(math.pi*j/k)**.45-y[i])
    for j in range(1,k): q=j/k; f=lambda x:1-min(1,x)**2*(3-2*min(1,x)); off[(a+m+j)%n]=e*f(q/.6)+b*f((1-q)/.6)
    print("   ",name,"apoio %.2f"%(m/n),"maior ajuste do pé %.2f, sobe %.2f"%(abs(off).max(),up.max())); return [f+np.array([0,up[i%n],off[i%n]]) for i,f in enumerate(feet)]
def near2(e,p): return e if p is None else [e[0]+360*round((p[0]-e[0])/360),e[1],e[2]]
def rotm(x,y,z):
    x,y,z=map(math.radians,(x,y,z)); cx,sx,cy,sy,cz,sz=math.cos(x),math.sin(x),math.cos(y),math.sin(y),math.cos(z),math.sin(z)
    return np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
res={}; worst=0; tw=0
for name,(src_,rate,note) in PLAN.items():
    loop,K=SEQ[src_]; T=K[-1][0]; n=40 if not rate else round(T*rate); rows=[]; prev={}; tw=0; yaw={k:float(np.median([eul(x[1][k][:3,:3])[1] for x in K if abs(eul(x[1][k][:3,:3])[1])<60])) for k in ("Right Leg","Left Leg")}
    feet=None
    if name in STRIDE: feet={k:lock(name,[(lerpP(K,((i/n+.5)%1)*T)[k]@np.array([0,-1,0,1]))[:3] for i in range(n+1)]) for k in ("Right Leg","Left Leg")}
    for i in range(n+1):
        u=i/n
        if not rate: u=(u+.5)%1 # começa com o pé direito tocando o chão, como as outras passadas do jogo
        P=lerpP(K,u*T); B=P["Torso"]; R=B[:3,:3]; hipc=(B@np.array([0,-1,0,1]))[:3]-np.array([0,-1,0]); row=list(hipc*1000)
        def e(k,M_):
            prev[k]=near(eul(M_),prev.get(k)); return [x*10 for x in prev[k]]
        row+=e("t",R)+e("h",R.T@P["Head"][:3,:3])+e("ra",R.T@P["Right Arm"][:3,:3])+e("la",R.T@P["Left Arm"][:3,:3])
        for k,s in (("Right Leg",.5),("Left Leg",-.5)):
            hip=(B@np.array([s,-1,0,1]))[:3]; foot=feet[k][i] if feet else (P[k]@np.array([0,-1,0,1]))[:3]; d=foot-hip; L=np.linalg.norm(d); y=yaw[k]; c,q=math.cos(math.radians(-y)),math.sin(math.radians(-y))
            v=np.array([c*d[0]+q*d[2],d[1],-q*d[0]+c*d[2]])/L; ang=near2([math.degrees(math.atan2(-v[2],-v[1])),y,math.degrees(math.asin(v[0]))],prev.get(k)); prev[k]=ang
            Rm=rotm(*ang); tw=max(tw,math.degrees(math.acos(max(-1,min(1,(np.trace(Rm.T@P[k][:3,:3])-1)/2))))); worst=max(worst,np.linalg.norm(hip+Rm@np.array([0,-L,0])-foot)); row+=[x*10 for x in ang]+[(2-L)*1000]
        rows.append([round(x) for x in row]+[0])
    wind=[(a-b) for a,b in zip(rows[0],rows[-1])]
    if loop:
        assert max(map(abs,wind))<60,(name,wind); rows[-1]=rows[0]
    m=max(abs(a-b) for r,q in zip(rows,rows[1:]) for j,(a,b) in enumerate(zip(r,q)) if j not in(0,1,2,18,22)); print(name,src_,n,"maior giro por quadro",m/10,"torção da perna perdida %.0f"%tw,"sobe perna",max(r[18] for r in rows),min(r[18] for r in rows))
    res[name]=(round(T,4),bool(loop),n,note,rows)
print("erro maior do pé (studs)",round(worst,3))
with open(out,"w") as f:
    f.write('"""Animações do pacote R6 enviado pelo dono do jogo (R6_PACK_v2.rbxm), quadro a quadro, já no formato do AnimationDefinitions.\nCada quadro: 24 números (ver o cabeçalho de AnimationDefinitions). Não são desenhadas no clipes.py: o r6.py só copia para o jogo.\nSTRIDE = studs que o corpo anda numa volta da passada."""\n')
    f.write("PACOTE = {\n"); [f.write('    "%s": (%r, %r, %d, %r, %s),\n'%(k,*v[:4],str(v[4]).replace(" ",""))) for k,v in res.items()]; f.write('}\nSTRIDE_PACOTE = {"PackWalk": 4.6, "PackRun": 9.2, "PackBack": 4.6}\n')
