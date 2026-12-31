"""Leitor de arquivos do Roblox (.rbxm e .rbxl). ler(caminho) devolve (objetos, blocos): objetos[ref] = {c: classe, p: propriedades, k: filhos, up: pai}.
Só lê os dados; nada do arquivo é executado."""
import struct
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

def atributos(b): # {nome: valor} dos tipos usados aqui; um tipo desconhecido encerra a leitura
    r={}
    if len(b)<4: return r
    def txt(q): # o que não é texto (curvas guardadas em bytes) fica como veio
        f=q+4+struct.unpack('<I',b[q:q+4])[0]; x=b[q+4:f]
        try: return x.decode('utf8'),f
        except UnicodeDecodeError: return x,f
    FIXO={3:'<?',5:'<f',6:'<d',0x0f:'<3f',0x10:'<2f',0x11:'<3f',0x1b:'<2f'}; q=4
    for _ in range(struct.unpack('<I',b[:4])[0]):
        k,q=txt(q); t=b[q]; q+=1
        if t==2: r[k],q=txt(q)
        elif t in FIXO: v=struct.unpack_from(FIXO[t],b,q); q+=struct.calcsize(FIXO[t]); r[k]=v[0] if len(v)==1 else v
        elif t==0x17: n=struct.unpack_from('<I',b,q)[0]; v=struct.unpack_from('<%df'%(3*n),b,q+4); q+=4+12*n; r[k]=[[round(v[3*i+1],4),round(v[3*i+2],4),round(v[3*i],4)] for i in range(n)] # curva: tempo, valor, folga
        elif t==0x19: n=struct.unpack_from('<I',b,q)[0]; v=struct.unpack_from('<%df'%(5*n),b,q+4); q+=4+20*n; r[k]=[[round(x,4) for x in v[5*i+1:5*i+5]] for i in range(n)] # cores: tempo, r, g, b
        elif t==0x14: # lugar e giro
            q+=12; i=b[q]; q+=1+(0 if i else 36); r[k]='CFrame'
        else: r[k]='?%d'%t; break
    return r

def ler(path):
    d=open(path,'rb').read(); p=32; C=[]
    while p<len(d):
        nm=d[p:p+4].rstrip(b'\0').decode(); c,u,_=struct.unpack('<III',d[p+4:p+16]); p+=16; r=d[p:p+(c or u)]; p+=len(r)
        if c:
            if r[:4]==b'\x28\xb5\x2f\xfd':
                import zstandard; r=zstandard.ZstdDecompressor().decompress(r,u)
            else: r=lz4(r,u)
        C.append((nm,r))
        if nm=='END': break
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
                for _ in R: x,q=s(b,q); v.append(atributos(x) if k=='AttributesSerialize' else x.decode('utf8','replace') if len(x)<200000 else len(x))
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
            elif ty==28: v=[('SS',struct.unpack('>I',x)[0]) for x in inter(e,n)]
            elif ty==34: # Content: endereço de imagem/malha no formato novo
                tipos=ints(e,n); m=struct.unpack('<I',e[4*n:4*n+4])[0]; q=4*n+4; uris=[]
                for _ in range(m): x,q=s(e,q); uris.append(x.decode('utf8','replace'))
                it=iter(uris); v=[next(it,'') if t==1 else '' for t in tipos]
            else: v=['?%d'%ty]*n
            for r,x in zip(R,v): O[r]['p'][k]=x
        elif nm=='PRNT':
            n=struct.unpack('<I',b[1:5])[0]; a=refs(b[5:],n); c=refs(b[5+4*n:],n)
            for x,y in zip(a,c): O[x]['up']=y; (O[y]['k'].append(x) if y in O else None)
    return O,SS

EIXOS=[(1,0,0),(0,1,0),(0,0,1),(-1,0,0),(0,-1,0),(0,0,-1)]
def giro(r):
    """Matriz 3x3 (9 números). Giros retos vêm no arquivo como um número: para onde apontam o X e o Y."""
    if r[0]!='id': return list(r)
    x,y=EIXOS[(r[1]-1)//6],EIXOS[(r[1]-1)%6]; z=(x[1]*y[2]-x[2]*y[1],x[2]*y[0]-x[0]*y[2],x[0]*y[1]-x[1]*y[0])
    return [v for linha in zip(x,y,z) for v in linha]
