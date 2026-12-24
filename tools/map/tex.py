from PIL import Image;import numpy as np
D="/home/user/tokisangames/terrain3d/project/demo/assets/textures/";O="/home/user/Fantasy-world/textures/"
for n in("ground037","rock023"):
    a=Image.open(D+n+"_alb_ht.png");b=Image.open(D+n+"_nrm_rgh.png");print(a.size,a.mode,b.mode)
    x=np.asarray(a.convert("RGB").resize((512,512),3)).astype(float);l=x.mean(2);print(l.mean(),x.mean((0,1)))
    # detail: afwijking t.o.v. gemiddelde, in RG de normaal, B de helderheid
    nn=np.asarray(b.convert("RGB").resize((512,512),3)).astype(float)
    o=np.dstack([nn[...,0],nn[...,1],np.clip(l/l.mean()*128,0,255)]).astype(np.uint8);Image.fromarray(o).save(O+n.rstrip("0123456789")+"_detail.webp",quality=90)
