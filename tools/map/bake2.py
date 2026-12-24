import numpy as np,pickle,json,shapely,gzip,pyarrow.parquet as pq
from bake_util import *
from scipy.ndimage import gaussian_filter,map_coordinates,uniform_filter
from scipy.spatial import cKDTree
from PIL import Image
OUT="/home/user/Fantasy-world/"
h=np.load("h.npy");roads,bridge,stations,pads,apt,rc,RWD=pickle.load(open("baked.pkl","rb"))
rng=np.random.default_rng(11)
gz,gx=np.gradient(h,CELL);slope=np.hypot(gx,gz)
sat=np.load("sat.npy")  # E 413000.., N 3120000..
wc=np.load("wc.npy")
# ---- grondkleur
T=3072
c=(np.arange(T)+.5)/T*(2*HALF)-HALF
E=c*SC+EC;Nn=NC-c*SC
ix=(E-413000)/10-.5;iy=(3120000-Nn)/10-.5
IY,IX=np.meshgrid(iy,ix,indexing="ij")
f=sat.astype(np.float32)
img=np.dstack([map_coordinates(f[...,k],[IY,IX],order=1,mode="nearest") for k in range(3)])
hh=map_coordinates(h,[(np.meshgrid(c,c,indexing="ij")[0]+HALF)/CELL,(np.meshgrid(c,c,indexing="ij")[1]+HALF)/CELL],order=1)
lum=img.mean(2,keepdims=True)
img=lum+(img-lum)*.86
img=255*(np.clip(img*1.18+6,0,255)/255)**.92
img=img*np.array([.97,1.,1.02])
img=np.clip(img,0,226)
# zeebodem: zand naar diep blauwgroen
d=np.clip(-hh/9,0,1)[...,None];bed=np.array([196,176,136])*(1-d)+np.array([22,58,70])*d
w=np.clip((.9-hh)/1.1,0,1)[...,None];img=img*(1-w)+bed*w
im=Image.fromarray(np.clip(img,0,255).astype(np.uint8));im.save(OUT+"textures/ground.webp",quality=82,method=6)
im.resize((1024,1024),3).save(OUT+"textures/map.webp",quality=88)
# ---- afstand tot weg
RP=np.vstack([r[1] for r in roads]);RW=np.concatenate([r[2] for r in roads]);RT=np.vstack([np.gradient(r[1][:,[0,2]],axis=0) for r in roads]);K=cKDTree(RP[:,[0,2]])
BRf=np.concatenate([bridge[i] for i in range(len(roads))])
def inpad(P,m=4):
    o=np.zeros(len(P),bool)
    for c2,t,a,b,y0,fd in pads:
        dd=P-c2;o|=(np.abs(dd@t)<a+m)&(np.abs(-dd[:,0]*t[1]+dd[:,1]*t[0])<b+m)
    return o
# ---- gebouwen
B=pq.read_table("bld.parquet",columns=["geometry","num_floors","class","subtype"]);geo=shapely.from_wkb(B["geometry"].to_numpy(zero_copy_only=False))
cen=shapely.centroid(geo);bb=togame(shapely.get_x(cen),shapely.get_y(cen));fl=np.array([x or 0 for x in B["num_floors"].to_pylist()]);cl=np.array([x or "" for x in B["class"].to_pylist()])
area=shapely.area(geo)*111000*98000
dens=np.zeros((896,896));np.add.at(dens,(np.clip(((bb[:,1]+HALF)/8).astype(int),0,895),np.clip(((bb[:,0]+HALF)/8).astype(int),0,895)),np.minimum(area,2500)/120)
dens=gaussian_filter(dens,1.2)
def S(F,P,cell):return F[np.clip(((P[:,1]+HALF)/cell).astype(int),0,F.shape[0]-1),np.clip(((P[:,0]+HALF)/cell).astype(int),0,F.shape[1]-1)]
BK=cKDTree(bb);tall=fl>=4;TK=cKDTree(bb[tall]);TF=fl[tall]
ind=np.isin(cl,["industrial","warehouse","greenhouse","factory"]) | (area>2500);IK=cKDTree(bb[ind])
LP=np.array([2150,-2300]);PI=np.array([330,2680])
blds=[];pos=[]
cellg={}
def free(p,r):
    a,b=int(p[0]//24),int(p[1]//24)
    for i in range(a-2,a+3):
        for j in range(b-2,b+3):
            for q,rr in cellg.get((i,j),()):
                if abs(q[0]-p[0])+abs(q[1]-p[1])<90 and np.hypot(q[0]-p[0],q[1]-p[1])<r+rr:return False
    return True
def add(p,rot,w,dp,f,ty):
    r=np.hypot(w,dp)/2*.86
    if not free(p,r):return
    co=np.array([[a*w/2,b*dp/2] for a in(-1,1) for b in(-1,1)]);cs,sn=np.cos(rot),np.sin(rot)
    Q=p+np.c_[co[:,0]*cs+co[:,1]*sn,-co[:,0]*sn+co[:,1]*cs];y=samp(h,Q)
    if y.min()<1.4 or y.max()-y.min()>4.5:return
    dd,jj=K.query(np.vstack([Q,p[None]]))
    if (dd<RW[jj]/2+1.6).any() or inpad(Q,1).any():return
    cellg.setdefault((int(p[0]//24),int(p[1]//24)),[]).append((p,r));blds.append((p[0],p[1],y.max(),y.min(),rot,w,dp,f,ty))
def style(p):
    n=S(dens,p[None],8.)[0];dT,jT=TK.query(p);dl=np.hypot(*(p-LP));dp_=np.hypot(*(p-PI))
    if dl<620 and n>7:
        f=int(np.clip(rng.normal(6 if dl<420 else 4,2.2),2,13));return 13+rng.random()*6,12+rng.random()*4,f,1
    if dp_<330 and n>3:
        if rng.random()<.45:return 24+rng.random()*14,12,int(rng.integers(4,10)),2
        return 13,11,int(rng.integers(1,4)),1
    if IK.query(p)[0]<9 and rng.random()<.6:return 20+rng.random()*14,15+rng.random()*6,2,3
    if dT<14 and rng.random()<.5:return 13+rng.random()*5,12,int(np.clip(TF[jT],3,8)),1
    return 8.5+rng.random()*5,8+rng.random()*3.5,int(rng.choice([1,2,2,3])),0
# rijen langs de weg
for ri in range(len(roads)):
    R=roads[ri][1];W=roads[ri][2];i=6
    while i<len(R)-6:
        t=(R[i+2]-R[i-2])[[0,2]];t/=np.hypot(*t)+1e-9;r=np.array([-t[1],t[0]])
        n=S(dens,R[i,[0,2]][None],8.)[0]
        if n>1.1 and not bridge[ri][i] and rng.random()<min(.92,.3+n*.12):
            for s in(1,-1):
                if rng.random()<.2:continue
                w,dp,f,ty=style(R[i,[0,2]]);off=W[i]/2+dp/2+(4.5 if W[i]<10 else 9)+rng.random()*2
                add(R[i,[0,2]]+r*s*off,np.arctan2(-t[1],t[0])+(np.pi if s<0 else 0),w,dp,f,ty)
        i+=int(rng.integers(6,10))
print("langs weg",len(blds))
C=bb[rng.permutation(len(bb))];n=S(dens,C,8.);k=(n>1.0);C=C[k]
dr,jr=K.query(C)
for p,d_,j in zip(C,dr,jr):
    if len(blds)>7200:break
    if d_>420 and rng.random()<.6:continue
    t=RT[j];w,dp,f,ty=style(p);add(p+rng.normal(0,1.5,2),np.arctan2(-t[1],t[0])+rng.integers(0,4)*np.pi/2+rng.normal(0,.06),w,dp,f,ty)
blds=np.array(blds);print("gebouwen",len(blds),np.bincount(blds[:,8].astype(int)))
blds=blds[np.argsort((blds[:,1]+HALF)//128*56+(blds[:,0]+HALF)//128)]
open(OUT+"data/houses.bin","wb").write(blds.astype("<f4").tobytes())
BB=cKDTree(blds[:,:2])
# ---- begroeiing
def cand(sp,near=None):
    a=np.arange(-HALF+sp/2,HALF,sp);xx,zz=np.meshgrid(a,a);P=np.c_[xx.ravel(),zz.ravel()]+rng.uniform(-sp*.48,sp*.48,(xx.size,2));y=samp(h,P);P=P[y>1.3]
    if near:P=P[K.query(P,distance_upper_bound=near)[0]<near]
    return P
P=np.vstack([cand(11.),cand(6.5,70)])
y=samp(h,P);sl=samp(slope,P);d,j=K.query(P);alt=y/VS;w=S(wc,P,4.)
px=sat[np.clip(((3120000-(NC-P[:,1]*SC))/10).astype(int),0,5599),np.clip(((P[:,0]*SC+EC-413000)/10).astype(int),0,5599)].astype(float)
green=(px[:,1]-(px[:,0]+px[:,2])/2)/(px.mean(1)+8);dark=px.mean(1)
N_=len(P);u=rng.random(N_);v=rng.random(N_);ty=np.full(N_,255)
south=(P[:,1]+P[:,0]*-.35)>-300
def put(m,t):
    global ty
    ty=np.where((ty==255)&m,t,ty)
tree=(w==10)
put(tree&(alt>750)&(u<.8),0)
put((alt>950)&(green>.02)&(dark<62)&(u<.45),0)
put(tree&(alt<750)&(P[:,1]<-300)&(u<.55),1)
put((w==10)&(alt<750)&(u<.5),2)
valley=(h-gaussian_filter(h,14));vv=samp(valley,P)
put((vv<-7)&(alt<650)&(alt>5)&(sl<.5)&(u<.13),2)
put((w==50)&(u<.045),2)
put((w==40)&(alt<350)&(P[:,1]<-1200)&(u<.35),9)
put((w==40)&(alt<350)&(u<.12),2)
put((alt<700)&south&(w!=50)&(sl>.16)&(u<.10),3)
put((alt<900)&(w!=50)&(sl>.1)&(u<.30),4)
put((alt<900)&(w!=50)&(u<.34),7)
put((sl>.55)&(u<.45),6)
put((u>.955)&(sl>.12),6)
put((alt<800)&(u>.9535),8)
put((green>.0)&(alt>300)&(u<.6)&(w!=50),5)
put((w!=50)&(w!=60)&(u<.36),5)
dune=(np.hypot(P[:,0]-140,(P[:,1]-2930)*1.3)<190)
# reisplekken vrijhouden
clear=json.load(open("places.json"))
ok=(ty!=255)&(d>RW[j]/2+np.where(np.isin(ty,[0,1,2,3,8,9]),4.5,1.8))&~inpad(P)&(BB.query(P)[0]>8)&(sl<np.where(ty==6,3,1.0))&~(dune&(u<.97))
for q in clear:
    ok&=np.hypot(P[:,0]-q["x"],P[:,1]-q["z"])>q.get("clear",0)
ok&=~((BRf[j])&(d<RW[j]/2+2)&(y>RP[j,1]-9))
P,ty,v,y=P[ok],ty[ok],v[ok],y[ok]
cid=((P[:,1]+HALF)//128*56+(P[:,0]+HALF)//128).astype(int);o=np.lexsort((ty,cid));P,ty,v,cid=P[o],ty[o],v[o],cid[o]
rec=np.zeros(len(P),dtype=[("x","<u2"),("z","<u2"),("t","u1"),("s","u1")]);rec["x"]=np.round((P[:,0]+HALF)/(2*HALF)*65535);rec["z"]=np.round((P[:,1]+HALF)/(2*HALF)*65535);rec["t"]=ty;rec["s"]=v*255
off=np.zeros(56*56+1,"<u4");off[1:]=np.cumsum(np.bincount(cid,minlength=56*56))
open(OUT+"data/plants.bin","wb").write(gzip.compress(off.tobytes()+rec.tobytes(),9))
print("planten",len(P),np.bincount(ty));
import os;print({f:os.path.getsize(OUT+f)//1024 for f in["data/plants.bin","data/houses.bin","textures/ground.webp","textures/map.webp"]})
json.dump(dict(json.load(open("world_part.json")),places=clear),open(OUT+"data/world.json","w"),separators=(",",":"),ensure_ascii=False)
