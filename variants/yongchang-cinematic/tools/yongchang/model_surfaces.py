"""Generate seamless height-derived materials for the editable scenery kits."""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
LIB = ROOT / "assets/yongchang/materials/workshop"
# Base sRGB, surface family, roughness and metal fraction.
PALETTES = {
    "T01-lacquer": ((100,48,40),"wood",.48,0),
    "T01-cypress": ((111,84,60),"wood",.67,0),
    "T01-plaster": ((174,165,147),"lime",.86,0),
    "T01-tile": ((75,82,81),"stone",.53,0),
    "T01-paving": ((109,119,120),"stone",.44,0),
    "T01-bronze": ((139,113,68),"metal",.46,.78),
    "T02-rubble": ((115,117,110),"stone",.88,0),
    "T02-granite": ((145,145,134),"stone",.77,0),
    "T02-lime": ((187,181,160),"lime",.90,0),
    "T02-slate": ((85,89,85),"stone",.63,0),
    "T02-beam": ((96,77,62),"wood",.84,0),
    "T03-earth": ((122,105,83),"earth",.92,0),
    "T03-gravel": ((144,136,115),"stone",.86,0),
    "T03-leaf": ((82,98,66),"leaf",.71,0),
    "T04-hemp": ((167,142,108),"weave",.91,0),
    "T04-indigo": ((77,98,104),"weave",.86,0),
    "T04-cord": ((148,121,82),"rope",.87,0),
    "T04-hide": ((111,81,61),"hide",.72,0),
}


def make_maps(name, seed):
    rgb, family, rough, _ = PALETTES[name]
    n = 2048 if name.startswith(("T01","T02")) else 1024
    rng = np.random.default_rng(seed)
    y,x = (np.arange(n,dtype="float32")[:,None]/n, np.arange(n,dtype="float32")[None,:]/n)
    def noise(cells):
        field = rng.uniform(-1,1,(cells,cells)).astype("float32")
        # Wrap through the tile edge during cubic upsampling.
        field = np.pad(field,2,mode="wrap")
        return np.asarray(Image.fromarray(field).resize((n,n),Image.Resampling.BICUBIC,
                          box=(2,2,cells+2,cells+2)))
    broad, micro = noise(9), noise(142)
    grain = rng.normal(0,.12,(n,n)).astype("float32")
    relief = .46*broad+.23*micro+grain
    if family=="wood":
        relief += .48*np.sin(2*np.pi*(x*48+noise(8)*1.2+y*.0))**7
    elif family in ("weave","rope"):
        u,v=np.cos(2*np.pi*(x*(100 if family=="weave" else 47)+y*(0 if family=="weave" else 45))),np.cos(2*np.pi*y*102)
        relief += .46*(u*v+.45*v)
    elif family=="leaf":
        relief += .39*np.cos(2*np.pi*(8*x+4*abs(y-.5)))**12
    elif family in ("stone","earth","hide"):
        relief += .36*abs(noise(60))-.26*(micro>.52)
    color = np.clip(np.asarray(rgb)[None,None,:]*(1+relief[:,:,None]*.23),0,255).astype("uint8")
    prefix=LIB/name
    Image.fromarray(color).save(str(prefix)+"-color.jpg",quality=89)
    dx=(np.roll(relief,1,1)-np.roll(relief,-1,1))*.75
    dy=(np.roll(relief,-1,0)-np.roll(relief,1,0))*.75
    normal=np.stack((dx,dy,np.ones_like(dx)),axis=-1)
    normal/=np.linalg.norm(normal,axis=2,keepdims=True)
    Image.fromarray(((normal+1)*127.5).astype("uint8")).save(str(prefix)+"-normal.jpg",quality=90)
    Image.fromarray((np.clip(rough+relief*.075,0,1)*255).astype("uint8")).save(str(prefix)+"-rough.jpg",quality=86)


if __name__=="__main__":
    LIB.mkdir(exist_ok=True,parents=True)
    for i,key in enumerate(PALETTES):
        make_maps(key,420+i)
