import numpy as np,pickle,gzip,json,math,sys,re,shapely,pyarrow.parquet as pq
from rasterio.warp import transform
from scipy.ndimage import gaussian_filter,gaussian_filter1d,map_coordinates,distance_transform_edt,zoom
from scipy.spatial import cKDTree
from PIL import Image
OUT="/home/user/Fantasy-world/"
EC,NC,SC,VS=440972.,3091972.,8.,1.4/8
CELL=4.;N=1793;HALF=CELL*(N-1)/2
rng=np.random.default_rng(5)
ax=np.arange(N)*CELL-HALF
X,Z=np.meshgrid(ax,ax)
def togame(lon,lat):
    e,n=transform("EPSG:4326","EPSG:32628",list(lon),list(lat));return np.c_[(np.array(e)-EC)/SC,-(np.array(n)-NC)/SC]
# --- hoogte
D=np.load("elev.npz");H0=D["H"];Zm=int(D["Z"])
lon,lat=transform("EPSG:32628","EPSG:4326",(X*SC+EC).ravel(),(NC-Z*SC).ravel());lon=np.array(lon);lat=np.radians(np.array(lat))
px=((lon+180)/360*2**Zm-D["x0"])*256-.5;py=((1-np.log(np.tan(lat)+1/np.cos(lat))/math.pi)/2*2**Zm-D["y0"])*256-.5
H=map_coordinates(H0,[py,px],order=1).reshape(N,N)
# echte kustlijn uit de satelliet: zee is donker en vlak
real=H.copy()
sea=(H<=0.5)
h=np.where(sea,0,H*VS+.6)
dist=distance_transform_edt(sea)*CELL
seabed=-np.minimum(1.2+dist*.09,42)
h=np.where(sea,seabed,h)
h=np.where(sea,h,gaussian_filter(h,.6))
# strandrand zachter
def samp(F,P,order=1):return map_coordinates(F,[(P[:,1]+HALF)/CELL,(P[:,0]+HALF)/CELL],order=order,mode="nearest")
# --- wegen
RD=pickle.load(open("roads.pkl","rb"))
hs=gaussian_filter(np.maximum(h,1.5),2.5)
roads=[]   # name, xyz, width
def profile(P,ends=(None,None),gmax=.115):
    y=samp(hs,P);y=np.maximum(gaussian_filter1d(y,9,mode="nearest"),2.6)
    ds=2.;m=gmax*ds
    for it in range(60):
        if ends[0] is not None:y[0]=ends[0]
        if ends[1] is not None:y[-1]=ends[1]
        a=y.copy()
        for i in range(1,len(a)):a[i]=min(max(a[i],a[i-1]-m),a[i-1]+m)
        b=y.copy()
        for i in range(len(b)-2,-1,-1):b[i]=min(max(b[i],b[i+1]-m),b[i+1]+m)
        n=(a+b)/2
        if abs(n-y).max()<.02:break
        y=n
    y=gaussian_filter1d(y,6,mode="nearest")
    for k,e in enumerate(ends):
        if e is not None:
            w=np.exp(-np.arange(len(y))*2/18.);w=w if k==0 else w[::-1];y=y+(e-(y[0] if k==0 else y[-1]))*w
    return y
_,P,c=RD["ring"]
# begin aan de vertrekhal: laatste stuk iets doortrekken
wd=9.+gaussian_filter1d(c,8,mode="nearest")*5.
y=profile(P);roads.append(("ring",np.c_[P[:,0],y,P[:,1]],wd))
print("ring grade max",np.abs(np.diff(y)).max()/2,"y",y.min(),y.max(),"len",len(P)*2)
for n,(_,P,c) in RD.items():
    if n=="ring":continue
    A=np.vstack([r[1] for r in roads]);W=np.concatenate([r[2] for r in roads]);K=cKDTree(A[:,[0,2]])
    d,i=K.query(P);free=d>20
    # stukken
    k=0;L=len(P)
    while k<L:
        if not free[k]:k+=1;continue
        e=k
        while e<L and free[e]:e+=1
        if e-k>18:
            Q=P[k:e].copy();ends=[None,None]
            if k>0 or d[0]<130:
                j=K.query(Q[0])[1];ends[0]=A[j,1]-.02;seg=A[j,[0,2]];m=max(2,int(np.hypot(*(Q[0]-seg))/2));Q=np.vstack([seg+(Q[0]-seg)*np.linspace(0,1,m,endpoint=False)[:,None],Q])
            if e<L or d[-1]<60:
                j=K.query(Q[-1])[1];ends[1]=A[j,1]-.02;seg=A[j,[0,2]];m=max(2,int(np.hypot(*(Q[-1]-seg))/2));Q=np.vstack([Q,(Q[-1]+(seg-Q[-1])*np.linspace(0,1,m+1)[1:,None])])
            Q0,Q1=Q[0].copy(),Q[-1].copy();Q=np.c_[gaussian_filter1d(Q[:,0],3,mode="nearest"),gaussian_filter1d(Q[:,1],3,mode="nearest")];Q[0],Q[-1]=Q0,Q1
            yy=profile(Q,ends,.21 if n=="Guigui" else .15);roads.append((n,np.c_[Q[:,0],yy,Q[:,1]],np.full(len(Q),{"GC-1 noord":13.,"Guigui":5.}.get(n,7.5))))
            print(n,len(Q)*2,"grade",round(np.abs(np.diff(yy)).max()/2,3),[None if v is None else round(float(v),1) for v in ends])
        k=e
# --- tankstations langs de ring (rechts van de weg), bij echte pompen
ring=roads[0][1];RK=cKDTree(ring[:,[0,2]])
def frame(i):
    a,b=ring[max(0,i-3)],ring[min(len(ring)-1,i+3)];t=(b-a)[[0,2]];t/=np.hypot(*t);return t,np.array([-t[1],t[0]])  # rechts
ST=[("Vecindario",(1890,1500)),("El Tablero",(115,2539)),("Arguineguín",(-1024,2634)),("Mogán",(-1620,1100)),("La Aldea",(-2402,-538)),("Agaete",(-1250,-1950)),("Guía",(-560,-2560)),("Bañaderos",(700,-2640))]
stations=[]
pads=[]
for n,p in ST:
    _,i=RK.query(p)
    best=None
    for j in range(max(40,i-150),min(len(ring)-40,i+150),4):
        t,r=frame(j);t2,_=frame(j+20);curv=1-t@t2
        for s in(1,-1):
            c2=ring[j,[0,2]]+r*s*(roads[0][2][j]/2+17)
            v=samp(h,np.array([c2+t*a+r*b for a in(-22,0,22) for b in(-13,0,13)]))
            sc=abs(v-ring[j,1]).mean()+curv*60+abs(j-i)*.02+(0 if s==1 else 3)+(50 if v.min()<1 else 0)
            od=min([np.hypot(*(q[1][:,[0,2]]-c2).T).min() for q in roads[1:]] or [99])
            if od<30:sc+=60
            if best is None or sc<best[0]:best=(sc,j,s,c2,t)
    _,j,s,c2,t=best;y0=float(ring[j,1])
    stations.append(dict(name=n,x=float(c2[0]),y=y0,z=float(c2[1]),dir=[float(t[0]),float(t[1])],side=s,s=j*2.))
    pads.append((c2,t,26,15,y0,5));print("station",n,j*2,s,round(best[0],1),round(y0,1))
# twee pompen in de bergen
for n,p,rn in [("San Bartolomé",(331,374),"GC-60"),("Tejeda",(-178,-553),"GC-60")]:
    best=None
    for q in roads[1:]:
        R=q[1]
        for j in range(20,len(R)-20,3):
            c0=R[j,[0,2]]
            if np.hypot(*(c0-p))>330:continue
            t=(R[j+3]-R[j-3])[[0,2]];t/=np.hypot(*t);r=np.array([-t[1],t[0]])
            for s in(1,-1):
                c2=c0+r*s*(q[2][j]/2+17);v=samp(h,np.array([c2+t*a+r*b for a in(-22,0,22) for b in(-13,0,13)]));sc=abs(v-R[j,1]).mean()+np.hypot(*(c0-p))*.01
                od=min(np.hypot(*(w[1][:,[0,2]]-c2).T).min() for w in roads if w is not q)
                if od<30:sc+=60
                if best is None or sc<best[0]:best=(sc,j,s,c2,t,float(R[j,1]))
    sc,j,s,c2,t,y0=best;stations.append(dict(name=n,x=float(c2[0]),y=y0,z=float(c2[1]),dir=[float(t[0]),float(t[1])],side=s,s=-1.));pads.append((c2,t,26,15,y0,5));print("berg",n,round(sc,1),y0)
# luchthaven
RWD=np.array([.364,-.931]);RWD/=np.hypot(*RWD)
rc=np.array([2553,462])+RWD*190;rc2=rc+np.array([.931,.364])*26
apt=float(np.median(samp(h,np.array([rc+RWD*a for a in range(-190,191,10)]))));apt=max(apt,3.5)
start=ring[0];t0,r0=frame(4)
term=start[[0,2]]
pads+= [(rc+np.array([.931,.364])*13,RWD,235,40,apt,14),(rc-np.array([.931,.364])*62,RWD,120,34,apt,10)]
print("runway",rc,apt,"ring start",start,t0)
for c2,t,a,b,y0,fade in pads:
    dx,dz=X-c2[0],Z-c2[1];u=np.abs(dx*t[0]+dz*t[1])-a;v=np.abs(-dx*t[1]+dz*t[0])-b
    d=np.hypot(np.maximum(u,0),np.maximum(v,0));w=np.clip(d/fade/2.2,0,1);w=w*w*(3-2*w)
    h=np.where(w<1,(y0-.06)*(1-w)+h*w,h)
# --- wegen in het terrein snijden, ring laatst
br=[]
for ri in list(range(1,len(roads)))+[0]:
    n,R,W=roads[ri]
    seg=np.repeat(np.arange(len(R)-1),2);f=np.tile([0,.5],len(R)-1);A=R[seg]*(1-f)[:,None]+R[seg+1]*f[:,None];AW=W[seg]
    g=samp(h,R[:,[0,2]]);gap=gaussian_filter1d(R[:,1]-g,2);b=gap>5.5
    b=np.convolve(b,np.ones(7),"same")>0;
    # te korte bruggen weg
    k=0
    while k<len(b):
        if b[k]:
            e=k
            while e<len(b) and b[e]:e+=1
            if (e-k)*2<34 or k<12 or e>len(b)-12:b[k:e]=False
            k=e
        else:k+=1
    br.append((ri,b));AB=b[seg]
    x0,x1=R[:,0].min()-70,R[:,0].max()+70;z0,z1=R[:,2].min()-70,R[:,2].max()+70
    m=(X>x0)&(X<x1)&(Z>z0)&(Z<z1);I=np.argwhere(m);PQ=np.c_[ax[I[:,1]],ax[I[:,0]]]
    d,j=cKDTree(A[:,[0,2]]).query(PQ,distance_upper_bound=64);ok=np.isfinite(d);I=I[ok];d=d[ok];j=j[ok]
    e=np.maximum(d-AW[j]/2-2.4,0);ry=A[j,1]-.45
    v=h[I[:,0],I[:,1]]
    hi=ry+e*1.15+np.maximum(e-14,0)*2.5;lo=ry-e*.62-np.maximum(e-16,0)*2
    lo=np.where(AB[j],-1e9,lo);hi=np.where(AB[j],np.where(e<3,ry-1.,hi),hi)
    h[I[:,0],I[:,1]]=np.clip(v,np.minimum(lo,hi),hi)
print("bruggen",[(roads[r][0],int(b.sum()*2)) for r,b in br if b.any()])
bridge={r:b for r,b in br}
print("h",h.min(),h.max())
# --- opslaan hoogte: float32, afgerond op 1/64 m zodat het goed inpakt
q=(np.round(h*64)/64).astype("<f4");gz_=gzip.compress(q.tobytes(),9);open(OUT+"data/height.bin","wb").write(gz_);print("height.bin",len(gz_)//1024,"KB")
M=[[round(float(f(q[a*32:a*32+33,b*32:b*32+33])),1) for f in(np.min,np.max)] for a in range(56) for b in range(56)]
np.save("h.npy",h.astype(np.float32))
J=[]
for ri,(n,R,W) in enumerate(roads):
    st=2;idx=list(range(0,len(R),st));idx+= [len(R)-1] if idx[-1]!=len(R)-1 else []
    J.append(dict(name=n,p=[round(float(v),2) for i in idx for v in (*R[i],W[i],float(bridge[ri][i]))]))
pickle.dump((roads,bridge,stations,pads,apt,rc,RWD),open("baked.pkl","wb"))
json.dump(dict(minmax=[v for m in M for v in m],roads=J,stations=stations,runway=dict(x=float(rc[0]),z=float(rc[1]),y=apt,dir=RWD.tolist())),open("world_part.json","w"))
# schaduwreliëf als controle
gy,gx=np.gradient(h,CELL);sh=np.clip(.5-.5*gx*.9+.35*gy,0,1)
im=np.dstack([sh*255]*3).astype(np.uint8);im[h<0]=[30,60,90];Image.fromarray(im[::1,::1]).save("relief.png")
