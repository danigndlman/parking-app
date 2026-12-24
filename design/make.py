"""Draws every illustration of the app as SVG. render.js turns them into PNG."""
import random
COL={'sun':('#FFD54A','#FFB300','#D98200'),'coral':('#FF8A75','#F2503B','#B92E1E'),'mint':('#7FE3C4','#23B78D','#0E8062'),
     'sky':('#8CC8FF','#2F86F0','#1457B5'),'pearl':('#FFFFFF','#E6EBF2','#A9B4C3')}
def svg(w,h,body): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">{body}</svg>'
def lin(i,stops,x2=0,y2=1): return f'<linearGradient id="{i}" x1="0" y1="0" x2="{x2}" y2="{y2}">'+''.join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o,c,a in stops)+'</linearGradient>'
def rad(i,stops): return f'<radialGradient id="{i}">'+''.join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o,c,a in stops)+'</radialGradient>'

def wheel(x,y,r=34):
    sp=''.join(f'<rect x="-3.5" y="-{r*.55}" width="7" height="{r*.5}" rx="3" fill="#8E9BAE" transform="rotate({a})"/>' for a in range(0,360,60))
    return f'<g transform="translate({x} {y})"><circle r="{r}" fill="#1B2230"/><circle r="{r*.82}" fill="#2B3445"/><circle r="{r*.64}" fill="#DCE3EC"/><circle r="{r*.55}" fill="#B9C4D3"/>{sp}<circle r="{r*.17}" fill="#F7FAFD"/></g>'

def side(c,p='s',shadow=True):
    l,m,d=COL[c]
    defs=lin(p+'b',[(0,l,1),(.45,m,1),(1,d,1)])+lin(p+'g',[(0,'#BFE6FF',1),(1,'#3C6C9E',1)],.4,1)+rad(p+'s',[(0,'#04102A',.45),(1,'#04102A',0)])+rad(p+'h',[(0,'#FFF6C9',.95),(1,'#FFF6C9',0)])
    sh=f'<ellipse cx="205" cy="212" rx="190" ry="14" fill="url(#{p}s)"/>' if shadow else ''
    return f'''<defs>{defs}</defs>{sh}
<path d="M22 150C18 118 34 104 62 100C84 56 116 26 178 24H222C268 26 296 58 318 92C362 96 388 112 390 148C391 168 384 180 368 180H44C28 180 23 170 22 150Z" fill="url(#{p}b)"/>
<path d="M178 24H222C268 26 296 58 318 92L300 94C280 58 256 40 218 38H182C130 40 104 62 86 100L62 100C84 56 116 26 178 24Z" fill="#fff" opacity=".28"/>
<path d="M94 98C108 64 134 48 180 47H190V98Z" fill="url(#{p}g)"/><path d="M203 47H216C250 48 272 68 288 98H203Z" fill="url(#{p}g)"/>
<path d="M120 98L150 50Q160 48 170 47.500L140 98Z" fill="#fff" opacity=".38"/><path d="M226 98L246 56L258 63L242 98Z" fill="#fff" opacity=".3"/>
<path d="M24 138Q200 122 389 138Q390 144 389 150Q200 134 23 150Z" fill="#fff" opacity=".22"/>
<path d="M197 104V172M100 104Q98 140 112 172" stroke="{d}" stroke-width="3" fill="none" opacity=".6"/><rect x="208" y="116" width="30" height="8" rx="4" fill="{d}" opacity=".75"/><rect x="112" y="116" width="30" height="8" rx="4" fill="{d}" opacity=".75"/>
<path d="M286 96q18-4 20 8q0 10-14 10q-8 0-8-8z" fill="{m}" stroke="{d}" stroke-width="2"/>
<ellipse cx="376" cy="127" rx="32" ry="26" fill="url(#{p}h)"/><path d="M352 114Q378 114 386 134Q372 142 356 136Q348 124 352 114Z" fill="#FFFBE6" stroke="#fff" stroke-width="3"/>
<path d="M24 118Q42 116 44 130Q42 142 22 142Z" fill="#FF4A3D"/><path d="M26 122Q36 121 37 129L24 130Z" fill="#FFB0A6"/>
<path d="M22 160H390Q388 180 368 182H44Q24 182 22 160Z" fill="#26304A"/><rect x="140" y="176" width="130" height="7" rx="3" fill="#121A2B"/>
<path d="M54 182a46 46 0 0 1 92 0zM264 182a46 46 0 0 1 92 0z" fill="#141B2A"/>{wheel(100,180)}{wheel(310,180)}'''

def rear(c):
    l,m,d=COL[c]
    return svg(260,240,f'''<defs>{lin('b',[(0,l,1),(.5,m,1),(1,d,1)])}{lin('g',[(0,'#D4EFFF',1),(1,'#33608F',1)],.3,1)}{rad('s',[(0,'#04102A',.55),(1,'#04102A',0)])}{rad('t',[(0,'#FF3B2E',.7),(1,'#FF3B2E',0)])}</defs>
<ellipse cx="130" cy="216" rx="126" ry="20" fill="url(#s)"/>
<rect x="34" y="166" width="44" height="54" rx="14" fill="#161D2B"/><rect x="182" y="166" width="44" height="54" rx="14" fill="#161D2B"/>
<path d="M130 18C178 18 190 22 200 46L214 92C236 98 240 112 240 136V170Q240 196 214 196H46Q20 196 20 170V136C20 112 24 98 46 92L60 46C70 22 82 18 130 18Z" fill="url(#b)"/>
<path d="M130 18C178 18 190 22 200 46L203 56Q130 40 57 56L60 46C70 22 82 18 130 18Z" fill="#fff" opacity=".35"/>
<path d="M72 54Q130 42 188 54L200 92Q130 100 60 92Z" fill="url(#g)"/><path d="M92 51L112 49L98 95L74 93Z" fill="#fff" opacity=".4"/>
<path d="M46 92Q130 106 214 92" stroke="{d}" stroke-width="3" fill="none" opacity=".5"/>
<circle cx="48" cy="126" r="34" fill="url(#t)"/><circle cx="212" cy="126" r="34" fill="url(#t)"/>
<rect x="26" y="110" width="46" height="32" rx="13" fill="#E5261A"/><rect x="188" y="110" width="46" height="32" rx="13" fill="#E5261A"/><rect x="33" y="115" width="26" height="10" rx="5" fill="#FF9C92"/><rect x="195" y="115" width="26" height="10" rx="5" fill="#FF9C92"/>
<rect x="88" y="120" width="84" height="26" rx="6" fill="#FFD43B" stroke="#1B2230" stroke-width="3"/><rect x="91" y="123" width="12" height="20" rx="2" fill="#0A57C2"/><path d="M112 133h50" stroke="#1B2230" stroke-width="8" stroke-dasharray="7 5"/>
<path d="M20 160H240V170Q240 196 214 196H46Q20 196 20 170Z" fill="#26304A"/><rect x="96" y="172" width="68" height="8" rx="4" fill="#475571"/>
<rect x="6" y="84" width="34" height="20" rx="10" fill="{m}"/><rect x="220" y="84" width="34" height="20" rx="10" fill="{m}"/>''')

def top(c):
    l,m,d=COL[c]
    return svg(150,250,f'''<defs>{lin('b',[(0,d,1),(.18,m,1),(.5,l,1),(.82,m,1),(1,d,1)],1,0)}{lin('g',[(0,'#A9DBFF',1),(1,'#2F5C8C',1)],.6,1)}{rad('s',[(0,'#04102A',.5),(.7,'#04102A',.3),(1,'#04102A',0)])}{lin('h',[(0,'#FFF3B0',0),(1,'#FFF3B0',.8)])}</defs>
<path d="M38 34L10 0H66L54 34ZM96 34L84 0H140L112 34Z" fill="url(#h)"/>
<ellipse cx="75" cy="140" rx="72" ry="110" fill="url(#s)"/>
<g fill="#161D2B"><rect x="19" y="62" width="14" height="38" rx="6"/><rect x="117" y="62" width="14" height="38" rx="6"/><rect x="19" y="176" width="14" height="38" rx="6"/><rect x="117" y="176" width="14" height="38" rx="6"/></g>
<rect x="14" y="98" width="18" height="12" rx="6" fill="{m}"/><rect x="118" y="98" width="18" height="12" rx="6" fill="{m}"/>
<path d="M75 26C108 26 122 36 124 66V206C124 228 112 236 75 236C38 236 26 228 26 206V66C28 36 42 26 75 26Z" fill="url(#b)"/>
<path d="M36 108Q75 88 114 108L106 130Q75 120 44 130Z" fill="url(#g)"/><path d="M44 200Q75 208 106 200L112 216Q75 228 38 216Z" fill="url(#g)"/>
<path d="M34 114L42 134V196L34 206ZM116 114L108 134V196L116 206Z" fill="#2F5C8C"/>
<path d="M46 134Q75 124 104 134V196Q75 203 46 196Z" fill="{l}"/><path d="M54 138Q66 133 74 132V198Q62 198 54 196Z" fill="#fff" opacity=".4"/>
<path d="M48 104Q75 88 60 40" stroke="#fff" stroke-width="5" fill="none" opacity=".25"/>
<ellipse cx="44" cy="40" rx="11" ry="8" fill="#FFFBE0"/><ellipse cx="106" cy="40" rx="11" ry="8" fill="#FFFBE0"/><rect x="36" y="228" width="20" height="7" rx="3" fill="#FF3B2E"/><rect x="94" y="228" width="20" height="7" rx="3" fill="#FF3B2E"/>''')

def pin(kind):
    a,b={'best':('#2F8CFF','#0A4FB8'),'lot':('#3F8BE8','#0A57C2'),'full':('#A3ADBB','#6C7888')}[kind]
    return svg(120,146,f'''<defs>{lin('b',[(0,a,1),(1,b,1)])}{rad('s',[(0,'#04102A',.5),(1,'#04102A',0)])}</defs><ellipse cx="60" cy="136" rx="30" ry="8" fill="url(#s)"/>
<path d="M32 6H88Q114 6 114 32V80Q114 106 88 106H78L60 134L42 106H32Q6 106 6 80V32Q6 6 32 6Z" fill="url(#b)" stroke="#fff" stroke-width="7" stroke-linejoin="round"/>
<path d="M32 12H88Q108 12 108 32V42Q60 58 12 42V32Q12 12 32 12Z" fill="#fff" opacity=".2"/>
<path fill="#fff" fill-rule="evenodd" d="M40 26H64a21 21 0 0 1 0 42H54V88H40ZM54 39V55H62a8 8 0 0 0 0-16Z"/>''')

def palm(x,y,s,leaf,trunk):
    lv=''.join(f'<path d="M0 0Q{dx*.55} {dy-22} {dx} {dy}Q{dx*.5} {dy-4} 0 0Z" fill="{leaf}"/>' for dx,dy in((-52,8),(52,8),(-40,-22),(40,-22),(-20,-42),(22,-42),(-44,34),(44,34)))
    return f'<g transform="translate({x} {y}) scale({s})"><path d="M-5 0Q-2 70 -9 150H9Q6 70 5 0Z" fill="{trunk}"/>{lv}<circle r="7" fill="{trunk}"/></g>'

def bauhaus(x,y,w,h,wall,shade,win,floors,lit,seed):
    r=random.Random(seed); fh=h/floors; o=f'<rect x="{x}" y="{y-h}" width="{w}" height="{h}" rx="6" fill="{wall}"/><rect x="{x+w*.8}" y="{y-h}" width="{w*.2}" height="{h}" rx="6" fill="{shade}"/>'
    for f in range(floors):
        yy=y-h+f*fh+fh*.24
        n=int(w//34)
        for k in range(n):
            o+=f'<rect x="{x+12+k*(w-24)/n:.1f}" y="{yy:.1f}" width="{(w-24)/n-8:.1f}" height="{fh*.42:.1f}" rx="3" fill="{lit if r.random()<.45 else win}"/>'
        o+=f'<path d="M{x-8} {yy+fh*.5:.1f}h{w*.55}q10 0 10 8v5h-{w*.55+10}z" fill="{shade}"/>'
    return o+f'<rect x="{x+w*.2}" y="{y-h-16}" width="{w*.3}" height="18" rx="3" fill="{shade}"/>'

def scene(night,W=1200,H=760):
    r=random.Random(4)
    if night: sky=[(0,'#0B1B4D',1),(.5,'#27408F',1),(.82,'#8A5BA8',1),(1,'#F0897A',1)];wall,shade,win,lit='#46569A','#374585','#2A3670','#FFD977';far='#32418A';leaf,tr='#1D6E6B','#3A3A66';road='#1E2748';pave='#4C5A94';sea='#2C4A9C'
    else: sky=[(0,'#2E93F2',1),(.55,'#8FD0FF',1),(1,'#FFF1D2',1)];wall,shade,win,lit='#FFFDF7','#E3E6EC','#7DB4DB','#A9D8F5';far='#A9D3F2';leaf,tr='#2FA56F','#A77B53';road='#4A5468';pave='#D9DEE6';sea='#4BB2E0'
    o=f'<defs>{lin("k",sky)}{rad("u",[(0,"#FFF7D6",1),(.35,"#FFE9A0",.75),(1,"#FFE9A0",0)])}</defs><rect width="{W}" height="{H}" fill="url(#k)"/>'
    o+=f'<circle cx="930" cy="{190 if night else 170}" r="{110 if night else 190}" fill="url(#u)"/><circle cx="930" cy="{190 if night else 170}" r="{42 if night else 58}" fill="#FFF6D8"/>'
    if night: o+=''.join(f'<circle cx="{r.randint(0,W)}" cy="{r.randint(0,300)}" r="{r.choice([1.5,2,3])}" fill="#fff" opacity="{r.choice([.5,.8,1])}"/>' for _ in range(60))
    cl='#fff' if not night else '#7C86C9'
    for x,y,s in((150,130,1),(620,90,.8),(1090,300,.7)): o+=f'<g transform="translate({x} {y}) scale({s})" fill="{cl}" opacity="{.9 if not night else .35}"><rect x="-90" y="0" width="190" height="42" rx="21"/><circle cx="-24" cy="2" r="36"/><circle cx="32" cy="-6" r="46"/></g>'
    # Three towers on the horizon, one round, one three-sided, one square.
    o+=f'<g fill="{far}"><rect x="470" y="190" width="84" height="380" rx="40"/><path d="M572 230L640 206V570H572Z"/><rect x="660" y="260" width="76" height="310"/>'+''.join(f'<rect x="{x}" y="{570-h}" width="{w}" height="{h}" rx="5"/>' for x,w,h in((20,90,170),(120,70,240),(300,80,200),(390,70,150),(750,90,170),(860,70,230),(1010,80,190),(1100,100,250)))+'</g>'
    for x,w,h,f,s in((-20,190,300,4,1),(190,170,240,3,2),(800,180,270,4,3),(1000,220,320,4,5)): o+=bauhaus(x,590,w,h,wall,shade,win,f,lit,s)
    o+=palm(400,390,1.25,leaf,tr)+palm(752,410,1.1,leaf,tr)
    for x in(440,500,560,620,680): o+=f'<ellipse cx="{x}" cy="582" rx="46" ry="30" fill="{leaf}"/>'
    o+=f'<rect y="586" width="{W}" height="44" fill="{pave}"/>'
    # The blue and white kerb.
    n=12; w=W/n
    o+=''.join(f'<path d="M{i*w} 622h{w}v22h-{w}z" fill="{"#1767D8" if i%2==0 else "#fff"}"/><path d="M{i*w} 610h{w}v12h-{w}z" fill="{"#4B93F2" if i%2==0 else "#F2F6FB"}"/>' for i in range(n))
    o+=f'<rect y="644" width="{W}" height="{H-644}" fill="{road}"/><path d="M0 730H{W}" stroke="#fff" stroke-width="8" stroke-dasharray="70 50" opacity=".6"/>'
    o+=f'<g><rect x="268" y="420" width="12" height="196" rx="5" fill="#8995A8"/><rect x="224" y="350" width="100" height="100" rx="20" fill="#1767D8" stroke="#fff" stroke-width="7"/><path fill="#fff" fill-rule="evenodd" d="M252 370H280a22 22 0 0 1 0 44H267V434H252ZM267 384V400H278a8 8 0 0 0 0-16Z"/></g>'
    return svg(W,H,o)

files={f'scene-{"night" if n else "day"}':scene(n) for n in(0,1)}
for c in COL: files|={f'car-side-{c}':svg(410,230,side(c)),f'car-rear-{c}':rear(c),f'car-top-{c}':top(c)}
for k in('best','lot','full'): files['pin-'+k]=pin(k)
for k,v in files.items(): open(f'/home/user/art/out/{k}.svg','w').write(v)
