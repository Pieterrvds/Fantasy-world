import json,pickle,numpy as np
from bake_util import *
from scipy.spatial import cKDTree
# dag, sleutel, naam, lon/lat of spelcoördinaat, straal, vrijhouden, soort
L=[
(1,"luchthaven","Luchthaven Gran Canaria",("g",2560,225),90,0),
(1,"tufia","Tufia",(-15.3812,27.9628),90,45),
(1,"aguimes","Agüimes",(-15.4460,27.9052),110,0),
(2,"vacas","Barranco de las Vacas",(-15.4785,27.9095),70,30),
(2,"santalucia","Santa Lucía",(-15.5410,27.9118),100,0),
(2,"fataga","Fataga",(-15.5670,27.8875),110,0),
(2,"maspalomas","Duinen van Maspalomas",("g",40,2900),230,0),
(2,"ingles","Playa del Inglés",("g",430,2640),130,0),
(3,"amadores","Playa de Amadores",(-15.7245,27.7905),130,0),
(3,"puertomogan","Puerto de Mogán",("g",-2000,1822),130,0),
(3,"azulejos","Los Azulejos",("g",-1551,425),130,40),
(3,"laaldea","La Aldea",(-15.7805,27.9830),150,0),
(4,"guigui","Playa de Güi-Güi",(-15.8280,27.9480),110,40),
(4,"elpuerto","Playa de El Puerto",(-15.8185,28.0050),90,20),
(5,"balcon","Mirador del Balcón",("g",-2262,-950),90,25),
(5,"charcoazul","Charco Azul",(-15.7265,28.0470),130,40),
(5,"faneque","Roque Faneque",("g",-1500,-1560),170,0),
(5,"nieves","Puerto de las Nieves",(-15.7090,28.0995),110,20),
(5,"piscinas","Piscinas naturales van Agaete",(-15.7085,28.1045),70,20),
(6,"galdar","Gáldar",(-15.6530,28.1445),130,0),
(6,"charcones","Los Charcones de Bañaderos",(-15.5462,28.1515),90,20),
(6,"arucas","Arucas",(-15.5232,28.1180),120,0),
(6,"teror","Teror",(-15.5475,28.0590),110,0),
(6,"cruztejeda","Cruz de Tejeda",("g",8,-760),80,20),
(6,"juncos","Corral de los Juncos",(-15.5830,27.9745),80,22),
(7,"becerra","Degollada de Becerra",(-15.5880,27.9880),80,15),
(7,"nublo","Roque Nublo",("g",-152,-268),150,60),
(7,"pico","Pico de las Nieves",("g",349,-143),100,30),
(7,"morro","Ventana del Morro",(-15.5640,27.9530),80,25),
(7,"laspalmas","Las Palmas",("g",2010,-2420),260,0),
(7,"santaana","Plaza de Santa Ana",("g",2284,-2052),120,34),
(0,"bandama","Caldera de Bandama",(-15.4570,28.0320),130,0),
(0,"faro","Faro de Maspalomas",("g",1,2975),70,16),
(0,"dedo","Dedo de Dios",(-15.7120,28.0960),80,0),
(0,"valeron","Cenobio de Valerón",("g",-33,-2594),90,30),
(0,"mimbre","Llanos de la Mimbre",("g",-1100,-1330),110,20),
]
h=np.load("h.npy");roads,*_=pickle.load(open("baked.pkl","rb"))
ring=roads[0][1];K=cKDTree(ring[:,[0,2]]);A=np.vstack([r[1] for r in roads]);KA=cKDTree(A[:,[0,2]]);nm=[r[0] for r in roads for _ in r[1]]
O=[]
for d,k,n,p,r,cl in L:
    q=np.array(p[1:],float) if p[0]=="g" else togame([p[0]],[p[1]])[0]
    dr,i=K.query(q);da,ia=KA.query(q)
    y=float(samp(h,q[None])[0])
    if y<1.5 and k not in("charcones",):
        for f in np.linspace(0,1,60):
            q2=q+(A[ia,[0,2]]-q)*f
            if samp(h,q2[None])[0]>1.8 and f*da<da-9:q=q2;break
        y=float(samp(h,q[None])[0])
    O.append(dict(day=d,key=k,name=n,x=round(float(q[0]),1),y=round(y,1),z=round(float(q[1]),1),r=r,clear=cl,ring=round(float(i*2)),road=round(float(da),1)))
    print(f"{d} {k:12s} {q.round()} y={y:.1f} ring@{i*2} d={dr:.0f}  dichtste weg {nm[ia]} {da:.0f}")
json.dump(O,open("places.json","w"),ensure_ascii=False)
