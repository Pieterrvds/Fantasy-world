import os,rasterio,numpy as np
from rasterio.windows import from_bounds,Window
from PIL import Image
from concurrent.futures import ThreadPoolExecutor
os.environ.update(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",CURL_CA_BUNDLE="/root/.ccr/ca-bundle.crt",AWS_NO_SIGN_REQUEST="YES",VSI_CACHE="TRUE",GDAL_HTTP_MULTIRANGE="YES")
E0,E1,N0,N1=413000,469000,3064000,3120000   # 56 km square, UTM 28N
S=5600
def rd(n,band):
    q=n[7:9];d=n.split("_")[2]
    u=f"/vsicurl/https://sentinel-cogs.s3.us-west-2.amazonaws.com/sentinel-s2-l2a-cogs/28/R/{q}/{d[:4]}/{int(d[4:6])}/{n}/{band}.tif"
    with rasterio.open(u) as f:
        w=from_bounds(E0,N0,E1,N1,f.transform)
        k=f.count
        return f.read(window=w,boundless=True,fill_value=0,out_shape=(k,S,S))
sets=[("S2B_28RDR_20240219_0_L2A","S2B_28RDS_20240219_0_L2A"),("S2A_28RDR_20230331_0_L2A","S2A_28RDS_20230331_0_L2A"),("S2A_28RDR_20230430_0_L2A","S2A_28RDS_20230430_0_L2A")]
import sys
def one(p):
    a=rd(p[0],"TCI");b=rd(p[1],"TCI");m=(b.max(0)>0)
    return np.where(m,b,a).transpose(1,2,0)
with ThreadPoolExecutor(3) as ex: L=list(ex.map(one,sets))
for i,x in enumerate(L):Image.fromarray(x).resize((900,900)).save(f"s{i}.jpg");print(x.shape,(x.max(2)==0).mean())
np.save("sat.npy",np.median(np.stack(L),0).astype(np.uint8))
Image.fromarray(np.load("sat.npy")).resize((1400,1400),3).save("sat_prev.jpg",quality=90)
