import numpy as np
from rasterio.warp import transform
from scipy.ndimage import map_coordinates
EC,NC,SC,VS=440972.,3091972.,8.,1.4/8
CELL=4.;N=1793;HALF=CELL*(N-1)/2
def togame(lon,lat):
    e,n=transform("EPSG:4326","EPSG:32628",list(lon),list(lat));return np.c_[(np.array(e)-EC)/SC,-(np.array(n)-NC)/SC]
def samp(F,P,order=1):return map_coordinates(F,[(P[:,1]+HALF)/CELL,(P[:,0]+HALF)/CELL],order=order,mode="nearest")
