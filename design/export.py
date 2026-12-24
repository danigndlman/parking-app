import json,os,shutil,subprocess
A='/home/user/honim/Honim/Resources/Assets.xcassets/Art'; O='/home/user/art/out/'
info={"author":"xcode","version":1}
os.makedirs(A,exist_ok=True); json.dump({"info":info},open(A+'/Contents.json','w'))
def put(name,files):
    d=f'{A}/{name}.imageset'; os.makedirs(d,exist_ok=True); im=[]
    for f,dark in files:
        shutil.copy(O+f+'.png',d)
        e={"filename":f+'.png',"idiom":"universal","scale":"3x"}
        if dark: e["appearances"]=[{"appearance":"luminosity","value":"dark"}]
        im.append(e)
    json.dump({"images":im,"info":info},open(d+'/Contents.json','w'),indent=2)
put('scene',[('scene-day',0),('scene-night',1)])
for f in sorted(os.listdir(O)):
    n=f[:-4]
    if f.endswith('.png') and not n.startswith('scene'): put(n,[(n,0)])
C='/home/user/honim/Honim/Resources/Assets.xcassets/'
def col(h): return {"color-space":"srgb","components":{"red":"0x"+h[:2],"green":"0x"+h[2:4],"blue":"0x"+h[4:],"alpha":"1.000"}}
for n,l,d in(('Sun','FFC531','FFC531'),('SunShade','D99A00','A87700'),('CurbShade','0A4598','0A3F94'),('Ink','14213D','14213D'),('Violet','7A4FE0','7A4FE0'),('Mint','128361','128361'),('Panel','FFFFFF','16204A'),('PanelFill','EFF3F9','22305F')):
    os.makedirs(C+n+'.colorset',exist_ok=True)
    json.dump({"colors":[{"idiom":"universal","color":col(l)},{"idiom":"universal","appearances":[{"appearance":"luminosity","value":"dark"}],"color":col(d)}],"info":info},open(C+n+'.colorset/Contents.json','w'),indent=2)
