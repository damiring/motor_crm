import io, math, os
import resvg_py
from PIL import Image

G='#3E4A56'; O='#F2A11D'; S='#7C8B99'; NAVY='#1F3040'; NAVY2='#16222E'; WHITE='#FFFFFF'
FONT='Montserrat, DejaVu Sans, Arial, sans-serif'
def n(v): return ('%.2f'%v).rstrip('0').rstrip('.')

def block(cx=64, cy=52, w=76, h=36, r=9, bores=(-24,-8,8,24), br=8.2, color=G, hole=WHITE):
    s=f'<rect x="{n(cx-w/2)}" y="{n(cy-h/2)}" width="{w}" height="{h}" rx="{r}" fill="{color}"/>'
    s+=''.join(f'<circle cx="{n(cx+dx)}" cy="52" r="{br}" fill="{hole}"/>' for dx in bores)
    return s

def boring(x=88, ytop=20, ybot=52, bar=G, cut=O):
    s=f'<rect x="{n(x-4)}" y="{ytop}" width="8" height="{n(ybot-ytop)}" rx="4" fill="{bar}"/>'
    s+=f'<path d="M {n(x-2)} {n(ybot-4)} L {n(x-9)} {n(ybot+5)} L {n(x-2)} {n(ybot+9)} Z" fill="{cut}"/>'
    s+=f'<path d="M {n(x+4)} {n(ybot-9)} C {n(x+13)} {n(ybot-8)} {n(x+16)} {n(ybot-19)} {n(x+9)} {n(ybot-24)}" fill="none" stroke="{cut}" stroke-width="3.6" stroke-linecap="round"/>'
    return s

def gauge(y=94, x1=56, x2=96, color=S, sw=3.4, tip=5.2):
    mx=(x1+x2)/2
    return (f'<line x1="{x1}" y1="{y}" x2="{x2}" y2="{y}" stroke="{color}" stroke-width="{sw}" stroke-linecap="round"/>'
            f'<circle cx="{x1}" cy="{y}" r="{tip}" fill="{color}"/><circle cx="{x2}" cy="{y}" r="{tip}" fill="{color}"/>'
            f'<rect x="{n(mx-2.2)}" y="{n(y-1)}" width="4.4" height="13" rx="2.2" fill="{color}"/>'
            f'<rect x="{n(mx-7)}" y="{n(y+10)}" width="14" height="4.4" rx="2.2" fill="{color}"/>')

def micrometer(cx=50, cy=52, r=31, sw=6.6, color=S, jaw_to=78):
    a=math.radians(55); x1=cx+r*math.cos(a); y1=cy-r*math.sin(a)
    s=(f'<path d="M {n(x1)} {n(y1)} A {r} {r} 0 1 0 {n(x1)} {n(cy+r*math.sin(a))}" fill="none" stroke="{color}" stroke-width="{sw}" stroke-linecap="butt"/>')
    for yy in (y1, cy+r*math.sin(a)):
        s+=f'<rect x="{n(x1-sw/2)}" y="{n(yy-sw/2)}" width="{n(jaw_to-x1+sw/2)}" height="{sw}" rx="{sw/2}" fill="{color}"/>'
    return s

def mark(full=True, block_color=G, hole=WHITE, bar=G, cut=O, steel=S, show_gauge=True):
    s=micrometer(color=steel) if full else ''
    # четвёртая гильза не рисуется — в ней стоит борштанга
    s+=block(color=block_color, hole=hole, bores=(-24,-8,8))
    s+=boring(bar=bar, cut=cut)
    if full and show_gauge: s+=gauge(color=steel)
    return s

def svg(inner, w=128, h=128, vb=None, extra=''):
    vb = vb or f'0 0 {w} {h}'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" width="{w}" height="{h}">{extra}{inner}</svg>'

OUT='/home/user/motor_crm/logo'; os.makedirs(OUT,exist_ok=True)
F={}
F['mark.svg']=svg(mark())
F['mark-compact.svg']=svg(mark(False))
F['mark-mono.svg']=svg(mark(block_color=G, hole=WHITE, bar=G, cut=G, steel=G))

# ---- словесный знак (горизонтально) ----
lockup=(f'<g transform="translate(-4,4) scale(0.78)">{mark(False)}</g>'
 f'<text x="110" y="60" font-family="{FONT}" font-size="31" font-weight="800" letter-spacing="0.4" fill="{G}">МОТОРНЫЙ</text>'
 f'<text x="110" y="94" font-family="{FONT}" font-size="31" font-weight="800" letter-spacing="0.4" fill="{G}">СЕРВИС</text>'
 f'<text x="112" y="117" font-family="{FONT}" font-size="10" font-weight="700" letter-spacing="2.55" fill="{O}">РАСТОЧКА · ХОНИНГОВКА · ГИЛЬЗОВКА</text>')
F['lockup.svg']=svg(lockup, 480, 136, vb='0 0 480 136')

# ---- вертикально (вывеска) ----
vert=(f'<g transform="translate(70,0) scale(0.9) translate(-64,-64) translate(64,64)">{mark()}</g>'
 f'<text x="130" y="176" font-family="{FONT}" font-size="27" font-weight="800" letter-spacing="0.4" fill="{G}" text-anchor="middle">МОТОРНЫЙ</text>'
 f'<text x="130" y="208" font-family="{FONT}" font-size="27" font-weight="800" letter-spacing="0.4" fill="{G}" text-anchor="middle">СЕРВИС</text>'
 f'<text x="130" y="232" font-family="{FONT}" font-size="9" font-weight="700" letter-spacing="2.4" fill="{O}" text-anchor="middle">РАСТОЧКА · ХОНИНГОВКА ДВС</text>')
F['lockup-vertical.svg']=svg(vert, 260, 250, vb='0 0 260 250')

# ---- печать ----
cx=cy=128; R=118
arc_top=f'M {cx-96} {cy} A 96 96 0 0 1 {cx+96} {cy}'
arc_bot=f'M {cx-88} {cy} A 88 88 0 0 0 {cx+88} {cy}'
seal=(f'<circle cx="{cx}" cy="{cy}" r="{R}" fill="none" stroke="{G}" stroke-width="3.4"/>'
 f'<circle cx="{cx}" cy="{cy}" r="{R-8}" fill="none" stroke="{G}" stroke-width="1.3"/>'
 f'<defs><path id="at" d="{arc_top}"/><path id="ab" d="{arc_bot}"/></defs>'
 f'<text font-family="{FONT}" font-size="16" font-weight="800" letter-spacing="3.4" fill="{G}"><textPath href="#at" startOffset="50%" text-anchor="middle">МОТОРНЫЙ СЕРВИС</textPath></text>'
 f'<text font-family="{FONT}" font-size="8.4" font-weight="700" letter-spacing="1.45" fill="{O}"><textPath href="#ab" startOffset="50%" text-anchor="middle">РАСТОЧКА · ХОНИНГОВКА · ГИЛЬЗОВКА</textPath></text>'
 f'<g transform="translate({cx},{cy}) scale(0.82) translate(-64,-56)">{mark()}</g>')
F['seal.svg']=svg(seal, 256, 256)

# ---- иконка приложения ----
icon=(f'<rect width="128" height="128" fill="{NAVY}"/>'
 f'<g transform="translate(64,66) scale(0.74) translate(-64,-62)">'
 + block(color=WHITE, hole=NAVY, bores=(-24,-8,8)) + boring(bar=WHITE, cut=O) + '</g>')
F['app-icon.svg']=svg(icon)

# ---- словесный знак для тёмного фона ----
lockup_dark=(f'<g transform="translate(-4,4) scale(0.78)">'
 + block(color=WHITE, hole=NAVY, bores=(-24,-8,8)) + boring(bar=WHITE, cut=O) + '</g>'
 f'<text x="110" y="60" font-family="{FONT}" font-size="31" font-weight="800" letter-spacing="0.4" fill="{WHITE}">МОТОРНЫЙ</text>'
 f'<text x="110" y="94" font-family="{FONT}" font-size="31" font-weight="800" letter-spacing="0.4" fill="{WHITE}">СЕРВИС</text>'
 f'<text x="112" y="117" font-family="{FONT}" font-size="10" font-weight="700" letter-spacing="2.55" fill="{O}">РАСТОЧКА · ХОНИНГОВКА · ГИЛЬЗОВКА</text>')
F['lockup-dark.svg']=svg(lockup_dark, 480, 136, vb='0 0 480 136')

for k,v in F.items(): open(os.path.join(OUT,k),'w').write(v+'\n')

def png(path,size,bg=None,h=None):
    kw=dict(svg_path=path,width=size)
    if h: kw['height']=h
    if bg: kw['background']=bg
    return Image.open(io.BytesIO(resvg_py.svg_to_bytes(**kw))).convert('RGBA')

for name,size,h in [('mark',512,None),('mark-compact',512,None),('mark-mono',512,None),('seal',600,None),
                    ('lockup',1440,408),('lockup-dark',1440,408),('lockup-vertical',780,750),('app-icon',512,None)]:
    png(f'{OUT}/{name}.svg',size,bg=None,h=h).save(f'{OUT}/{name}.png')
# готовые иконки приложения
img=png(f'{OUT}/app-icon.svg',512)
img.save(f'{OUT}/app-icon-512.png')
img.resize((192,192),Image.LANCZOS).save(f'{OUT}/app-icon-192.png')
img.resize((180,180),Image.LANCZOS).save(f'{OUT}/app-icon-180.png')
print('built',len(F),'svg')
