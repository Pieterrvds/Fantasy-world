import pyarrow.parquet as pq,shapely,numpy as np,heapq,pickle,collections
from rasterio.warp import transform
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree
EC,NC,SC=440972.,3091972.,8.
def g(lon,lat):
    e,n=transform("EPSG:4326","EPSG:32628",list(np.atleast_1d(lon)),list(np.atleast_1d(lat)))
    return np.c_[(np.array(e)-EC)/SC,-(np.array(n)-NC)/SC]
R=[r for r in pq.read_table("seg.parquet").to_pylist() if r["subtype"]=="road" and r["class"] in("motorway","trunk","primary","secondary","tertiary","unclassified","residential","living_street","service")]
W=dict(motorway=.8,trunk=.8,primary=.85,secondary=.9,tertiary=1,unclassified=1.3,residential=1.8,living_street=2.2,service=3)
allxy=[np.array(shapely.from_wkb(r["geometry"]).coords)[:,:2] for r in R]
ln=[len(a) for a in allxy];cat=np.vstack(allxy);cat=g(cat[:,0],cat[:,1]);sp=np.split(cat,np.cumsum(ln)[:-1])
adj=collections.defaultdict(list);pos={}
for r,xy in zip(R,sp):
    d=np.r_[0,np.cumsum(np.hypot(*np.diff(xy,axis=0).T))];L=d[-1]
    c=sorted((k["at"]*L,k["connector_id"]) for k in r["connectors"])
    ref=[x.get("ref") for x in (r["routes"] or []) if x.get("ref")]
    for (a,i),(b,j) in zip(c,c[1:]):
        if b<=a:continue
        m=(d>a)&(d<b);P=np.vstack([[np.interp(a,d,xy[:,k]) for k in(0,1)],xy[m],[np.interp(b,d,xy[:,k]) for k in(0,1)]])
        pos[i]=P[0];pos[j]=P[-1];w=(b-a)*W[r["class"]]
        adj[i].append((j,w,P,r["class"]));adj[j].append((i,w,P[::-1],r["class"]))
# largest component
seen={};best=[]
for s in adj:
    if s in seen:continue
    st=[s];seen[s]=1;c=[]
    while st:
        u=st.pop();c.append(u)
        for e in adj[u]:
            if e[0] not in seen:seen[e[0]]=1;st.append(e[0])
    if len(c)>len(best):best=c
ids=best;KD=cKDTree(np.array([pos[i] for i in ids]))
major=[i for i in ids if any(e[3] not in("service","residential","living_street") for e in adj[i])];KM=cKDTree(np.array([pos[i] for i in major]))
def path(a,b):
    D={a:0};pr={};q=[(0,a)]
    while q:
        d,u=heapq.heappop(q)
        if u==b:break
        if d>D[u]:continue
        for v,w,P,c in adj[u]:
            if d+w<D.get(v,1e18):D[v]=d+w;pr[v]=(u,P,c);heapq.heappush(q,(d+w,v))
    o=[];u=b
    while u!=a:p=pr[u];o.append((p[1],p[2]));u=p[0]
    return o[::-1]
def route(ll,any=False):
    p=g([a for a,_ in ll],[b for _,b in ll]);n=[(ids[KD.query(x)[1]] if any else major[KM.query(x)[1]]) for x in p]
    pts=[];cl=[]
    for a,b in zip(n,n[1:]):
        for P,c in path(a,b):
            pts.append(P[:-1]);cl+=[c in("motorway","trunk")]*(len(P)-1)
    return np.vstack(pts),np.array(cl,float)
RING=[(-15.3935,27.9355),(-15.437,27.838),(-15.565,27.768),(-15.600,27.747),(-15.683,27.761),(-15.712,27.789),(-15.763,27.822),(-15.722,27.883),(-15.780,27.982),(-15.7965,28.0195),(-15.727,28.048),(-15.700,28.100),(-15.652,28.145),(-15.53,28.14),(-15.4337,28.1395)]
SEC={"GC-1 noord":[(-15.3935,27.9355),(-15.391,27.981),(-15.415,28.10),(-15.4337,28.1395)],
"GC-60":[(-15.570,27.768),(-15.567,27.887),(-15.573,27.924),(-15.594,27.958),(-15.615,27.995),(-15.600,28.006)],
"GC-15":[(-15.600,28.006),(-15.532,28.009),(-15.4985,28.033),(-15.425,28.10),(-15.4165,28.105)],
"GC-210":[(-15.600,28.006),(-15.646,28.020),(-15.695,27.995),(-15.780,27.982)],
"Tamadaba":[(-15.646,28.020),(-15.690,28.055)],
"GC-605":[(-15.594,27.958),(-15.722,27.883)],
"GC-130":[(-15.594,27.958),(-15.572,27.962),(-15.51,27.965),(-15.419,27.996),(-15.391,27.985)],
"GC-65":[(-15.437,27.838),(-15.452,27.852),(-15.541,27.912),(-15.573,27.924)],
"GC-21":[(-15.600,28.006),(-15.573,28.05),(-15.547,28.059),(-15.455,28.10),(-15.44,28.133)],
"GC-550":[(-15.4120,27.9040),(-15.446,27.905),(-15.4785,27.910),(-15.541,27.912)],
"GC-43":[(-15.540,28.1475),(-15.5235,28.1175),(-15.547,28.059)],
"Tufia":[(-15.391,27.965),(-15.3815,27.9625)],
"Faro de Maspalomas":[(-15.589,27.755),(-15.5985,27.7385)],
"Puerto de Mogan":[(-15.755,27.826),(-15.7640,27.8180)],
"Playa de La Aldea":[(-15.8005,28.0000),(-15.8190,28.0050)],
"Puerto de las Nieves":[(-15.700,28.0985),(-15.7105,28.1000)],
"Charcones":[(-15.540,28.1475),(-15.5465,28.1525)],
"Guigui":[(-15.7700,27.9400),(-15.8120,27.9270)],
"Bandama":[(-15.4640,28.0450),(-15.4575,28.0352)],
"GC-75":[(-15.547,28.059),(-15.583,28.110),(-15.60,28.145)]}
def resamp(P,c,step=2.):
    d=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))];k=np.r_[True,np.diff(d)>1e-6];d=d[k];P=P[k];c=c[k]
    s=np.linspace(0,d[-1],int(d[-1]/step)+1);return np.c_[np.interp(s,d,P[:,0]),np.interp(s,d,P[:,1])],np.interp(s,d,c)
def smooth(P,c,rmin=22,sep=24,s0=6):
    P,c=resamp(P,c);e0,e1=P[0].copy(),P[-1].copy()
    P=np.c_[gaussian_filter1d(P[:,0],s0/2,mode="nearest"),gaussian_filter1d(P[:,1],s0/2,mode="nearest")]
    for it in range(400):
        P,c=resamp(P,c);n=len(P)
        t=np.gradient(P,axis=0);t/=np.linalg.norm(t,axis=1)[:,None]+1e-9
        k=3;dt=np.zeros(n);dt[k:-k]=np.arccos(np.clip((t[2*k:]*t[:-2*k]).sum(1),-1,1))/(2*k*2.)
        bad=dt>1/rmin
        pr=cKDTree(P[::2]).query_pairs(sep,output_type="ndarray")*2
        pr=pr[(pr[:,1]-pr[:,0])*2>sep*2.2] if len(pr) else pr
        for a,b in pr:bad[a:b+1]=True
        if not bad.any():break
        m=np.convolve(bad.astype(float),np.ones(15)/15,"same");m=np.clip(m*3,0,1)[:,None]
        Q=np.c_[gaussian_filter1d(P[:,0],4,mode="nearest"),gaussian_filter1d(P[:,1],4,mode="nearest")]
        P=P*(1-m)+Q*m
    print("  it",it,"len",round(len(P)*2),"bad",bad.sum());return P,c
if __name__=="__main__":
    out={}
    for n,l in [("ring",RING)]+list(SEC.items()):
        P,c=route(l,n in('Tufia','Faro de Maspalomas','Puerto de Mogan','Playa de La Aldea','Puerto de las Nieves','Charcones','Guigui','Bandama'))
        if n=='Guigui':
            t=g([-15.8175,-15.8225,-15.8280],[27.9365,27.9440,27.9480]);P=np.vstack([P,t]);c=np.r_[c,0,0,0]
        print(n,round(np.hypot(*np.diff(P,axis=0).T).sum()));out[n]=(P,)+smooth(P,c)
    pickle.dump(out,open("roads.pkl","wb"))
    from PIL import Image,ImageDraw
    im=Image.open("sat_prev.jpg");d=ImageDraw.Draw(im);f=lambda P:[tuple(((p*SC+[EC-413000,3120000-NC])/40)) for p in P]
    for n,(r,p,c) in out.items():
        d.line(f(p),fill=(255,220,0) if n=="ring" else (0,220,255),width=2)
    im.save("roads.jpg",quality=88)
