import requests,io,numpy as np,math,concurrent.futures as cf
from PIL import Image
Z=13;s=requests.Session()
def tx(lon):return (lon+180)/360*2**Z
def ty(lat):r=math.radians(lat);return (1-math.log(math.tan(r)+1/math.cos(r))/math.pi)/2*2**Z
x0,x1=int(tx(-15.92)),int(tx(-15.27));y0,y1=int(ty(28.25)),int(ty(27.66))
def g(a):
    x,y=a;r=s.get(f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{Z}/{x}/{y}.png");r.raise_for_status()
    i=np.asarray(Image.open(io.BytesIO(r.content)).convert("RGB")).astype(np.float32);return a,i[...,0]*256+i[...,1]+i[...,2]/256-32768
H=np.zeros(((y1-y0+1)*256,(x1-x0+1)*256),np.float32)
with cf.ThreadPoolExecutor(16) as ex:
    for (x,y),t in ex.map(g,[(x,y) for x in range(x0,x1+1) for y in range(y0,y1+1)]):H[(y-y0)*256:(y-y0+1)*256,(x-x0)*256:(x-x0+1)*256]=t
np.savez_compressed("elev.npz",H=H,x0=x0,y0=y0,Z=Z);print(H.shape,H.min(),H.max())
