import sys,io,requests,concurrent.futures as cf,re,pyarrow.parquet as pq,pyarrow as pa,time
B="https://overturemaps-us-west-2.s3.us-west-2.amazonaws.com/"
REL="release/2026-12-16.0/"
BB=(-15.86,27.71,-15.33,28.20)
s=requests.Session(); s.mount("https://",requests.adapters.HTTPAdapter(pool_maxsize=40,max_retries=5))
def ls(p):
    out=[];tok=None
    while 1:
        r=s.get(B,params={"list-type":2,"prefix":p,**({"continuation-token":tok} if tok else {})}).text
        out+=[(k,int(z)) for k,z in re.findall(r"<Key>([^<]*)</Key>.*?<Size>(\d+)</Size>",r)]
        m=re.search(r"<NextContinuationToken>([^<]*)",r)
        if not m:return out
        tok=m[1]
def rng(k,a,b): 
    r=s.get(B+k,headers={"Range":f"bytes={a}-{b-1}"});r.raise_for_status();return r.content
class F(io.RawIOBase):
    def __init__(q,k,z,c):q.k,q.z,q.c,q.p=k,z,c,0
    def seekable(q):return True
    def readable(q):return True
    def seek(q,o,w=0):q.p=o if w==0 else q.p+o if w==1 else q.z+o;return q.p
    def tell(q):return q.p
    def read(q,n=-1):
        e=q.z if n<0 else min(q.z,q.p+n)
        o,t=q.c
        d=t[q.p-o:e-o] if q.p>=o else rng(q.k,q.p,e)
        q.p=e;return d
def one(kz,cols):
    k,z=kz
    a=max(0,z-65536);t=rng(k,a,z);n=int.from_bytes(t[-8:-4],"little")+8
    if n>z-a:a=z-n;t=rng(k,a,z)
    f=pq.ParquetFile(F(k,z,(a,t)));md=f.metadata
    ix={md.schema.column(i).path:i for i in range(md.num_columns)}
    good=[]
    for g in range(md.num_row_groups):
        rg=md.row_group(g);st=lambda c:rg.column(ix[c]).statistics
        if st("bbox.xmin").min<=BB[2] and st("bbox.xmax").max>=BB[0] and st("bbox.ymin").min<=BB[3] and st("bbox.ymax").max>=BB[1]:good.append(g)
    if not good:return None
    T=f.read_row_groups(good,columns=cols)
    b=T["bbox"].combine_chunks();import pyarrow.compute as pc
    m=pc.and_(pc.and_(pc.less(b.field("xmin"),BB[2]),pc.greater(b.field("xmax"),BB[0])),pc.and_(pc.less(b.field("ymin"),BB[3]),pc.greater(b.field("ymax"),BB[1])))
    return T.filter(m)
def go(theme,cols,out):
    t0=time.time();fs=ls(REL+theme);print(theme,len(fs),flush=True)
    with cf.ThreadPoolExecutor(32) as ex:r=[x for x in ex.map(lambda kz:one(kz,cols),fs) if x is not None and len(x)]
    T=pa.concat_tables(r,promote_options="permissive");pq.write_table(T,out);print(out,len(T),time.time()-t0,flush=True)
J={"seg":("theme=transportation/type=segment/",["id","geometry","bbox","subtype","class","names","routes","road_flags","connectors"]),
"bld":("theme=buildings/type=building/",["geometry","bbox","height","num_floors","class","subtype"]),
"plc":("theme=places/type=place/",["geometry","bbox","names","categories","confidence"]),
"div":("theme=divisions/type=division/",["geometry","bbox","names","subtype","class","population"]),
"lc":("theme=base/type=land/",["geometry","bbox","subtype","class","names"])}
J["inf"]=("theme=base/type=infrastructure/",["geometry","bbox","subtype","class","names"])
J["wat"]=("theme=base/type=water/",["geometry","bbox","subtype","class","names"])
for n in sys.argv[1:]:go(*J[n],n+".parquet")
