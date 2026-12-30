#!/usr/bin/env python3
"""Foto aproximada do painel (árvore real de Painel.luau desenhada em HTML).
Uso: python3 vfx-lab/tools/painel_foto.py <luau> <API-Dump.json> <saida.png> [largura altura] [rolagem]"""
import json, os, subprocess, sys, tempfile
import rodar
out = tempfile.mktemp(suffix=".txt")
with open(out, "w") as f: rodar.roda(sys.argv[1], sys.argv[2], os.path.join(rodar.AQUI, "painel.luau"), "", f)
linhas = open(out, encoding="utf-8").read().splitlines(); g = [l[4:] for l in linhas if l.startswith("GUI ")]
print("\n".join(l for l in linhas if not l.startswith("GUI ")))
W, H = (sys.argv[4:6] + ["1280", "720"])[:2] if len(sys.argv) > 5 else ("1280", "720"); rola = sys.argv[6] if len(sys.argv) > 6 else "0"
html = """<body style="margin:0;background:linear-gradient(#1a2440,#3a4256 60%%,#3b404b 60%%);height:100vh;position:relative;overflow:hidden;font-family:'Helvetica Neue',Arial,sans-serif"><script>
const T=%s,u=(s,o)=>`calc(${s*100}%% + ${o}px)`,c=(x,a=1)=>x?`rgba(${x},${a})`:'transparent';
function no(g,pai,lista){const d=document.createElement('div'),s=d.style;s.boxSizing='border-box';s.width=u(g.s[0],g.s[1]);s[g.auto?'minHeight':'height']=u(g.s[2],g.s[3]);s.background=c(g.bg,1-g.bt);s.borderRadius=g.r+'px';
if(lista){s.position='relative';s.flexShrink=0}else{s.position='absolute';s.left=u(g.p[0],g.p[1]);s.top=u(g.p[2],g.p[3]);s.transform=`translate(${-g.a[0]*100}%%,${-g.a[1]*100}%%)`}
if(g.lim){s.minWidth=g.lim[0]+'px';s.minHeight=g.lim[1]+'px';s.maxWidth=g.lim[2]+'px';s.maxHeight=g.lim[3]+'px'}
if(g.pad)s.padding=g.pad.map(x=>x+'px').join(' ');if(g.lista){s.display='flex';s.flexDirection=g.lista=='Vertical'?'column':'row';s.gap=g.gap+'px'}if(g.rola){s.overflowY='auto'}
if(g.t){const t=document.createElement('div');t.textContent=g.t;t.style.cssText=`font-size:${g.ts*.93}px;color:${c(g.tc)};line-height:1.15;font-weight:${/Bold/.test(g.f)?700:/Medium/.test(g.f)?600:400};text-align:${g.x.toLowerCase()};width:100%%;white-space:${g.wrap?'normal':'nowrap'};overflow:hidden;text-overflow:ellipsis`;if(/Mono/.test(g.f))t.style.fontFamily='monospace';s.display='flex';s.alignItems='center';d.append(t)}
pai.append(d);g.f_.forEach(x=>no(x,d,!!g.lista));if(g.rola)d.scrollTop=%s}
T.forEach(g=>no(g,document.body,false))</script>""" % (g[0], rola)
JS = "const{chromium}=require('playwright');(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:%s,height:%s}});await p.setContent(require('fs').readFileSync(0,'utf8'));await p.screenshot({path:%s});await b.close()})()" % (W, H, json.dumps(os.path.abspath(sys.argv[3])))
raiz = subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip()
subprocess.run(["node", "-e", JS], input=html, text=True, check=True, env=dict(os.environ, NODE_PATH=raiz)); os.remove(out)
