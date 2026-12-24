import os,rasterio,numpy as np
from rasterio.warp import reproject,Resampling
from rasterio.transform import from_origin
from rasterio.windows import from_bounds
os.environ.update(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",CURL_CA_BUNDLE="/root/.ccr/ca-bundle.crt")
E0,N1=440972-28672,3091972+28672
dst=np.zeros((1792,1792),np.uint8);dt=from_origin(E0,N1,32,32)
for t in("N27W018","N27W015","N27W018"):
    pass
for t in("N27W018",):
    with rasterio.open(f"/vsicurl/https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map/ESA_WorldCover_10m_2021_v200_{t}_Map.tif") as f:
        w=from_bounds(-15.95,27.6,-15.2,28.3,f.transform);a=f.read(1,window=w)
        reproject(a,dst,src_transform=f.window_transform(w),src_crs=f.crs,dst_transform=dt,dst_crs="EPSG:32628",resampling=Resampling.mode)
np.save("wc.npy",dst);print(np.unique(dst,return_counts=True))
