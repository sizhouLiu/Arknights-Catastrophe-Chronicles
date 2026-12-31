"""Convert CC0 scans to compact runtime materials. Pass the cache folder as argv[1]."""
from pathlib import Path
from PIL import Image
import numpy as np
import sys,subprocess
from mesh import OUT
cache=Path(sys.argv[1])
cache.mkdir(exist_ok=True,parents=True)

def scan(name,key):
    path=cache/(name+'_'+key+'.jpg')
    if not path.exists():
        url=f'https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/{name}/{name}_{key}_1k.jpg'
        subprocess.run(['curl','-fLsS',url,'-o',str(path)],check=True)
    return np.asarray(Image.open(path).convert('RGB'),dtype='f')
for name,short in [('asphalt_02','asphalt'),('concrete_debris','dust'),('dirty_concrete','stains'),('cracked_concrete_wall','cracks'),('metal_plate_02','alloy')]:
    color=scan(name,'diff')
    normal=scan(name,'nor_gl')
    arm=scan(name,'arm')
    color*=np.clip(arm[:,:,:1]/255,.23,1)
    # Store tangent X and Y with the original roughness in B.
    normal[:,:,2]=arm[:,:,1]
    for img,suffix in [(color,''),(normal,'_nr')]:
        if short=='stains' and suffix: continue
        Image.fromarray(img.astype('uint8')).save(OUT/(short+suffix+'.jpg'),quality=91,subsampling=0)
