import json,struct,sys,io
from PIL import Image
def rd(p):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n])
    off=20+n; bn=struct.unpack('<I',b[off:off+4])[0]; bin_=b[off+8:off+8+bn]; return j,bin_
def wr(p,j,bin_):
    s=json.dumps(j,separators=(',',':')).encode(); s+=b' '*((4-len(s)%4)%4)
    bin_+=b'\0'*((4-len(bin_)%4)%4)
    out=b'glTF'+struct.pack('<II',2,12+8+len(s)+8+len(bin_))+struct.pack('<I',len(s))+b'JSON'+s+struct.pack('<I',len(bin_))+b'BIN\0'+bin_
    open(p,'wb').write(out)
def fix(src,dst,maxsz=1024,q=78,big_names=()):
    j,b=rd(src)
    for i in j['scenes'][0]['nodes']: j['nodes'][i].pop('translation',None)
    views=j['bufferViews']; data=[]
    imgview={im['bufferView']:im for im in j.get('images',[]) if 'bufferView' in im}
    for k,v in enumerate(views):
        chunk=b[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
        if k in imgview:
            im=Image.open(io.BytesIO(chunk)); nm=imgview[k].get('name','')
            lim=1024 if any(s in nm for s in big_names) else maxsz
            if max(im.size)>lim: im=im.resize((lim*im.size[0]//max(im.size),lim*im.size[1]//max(im.size)),Image.LANCZOS)
            bio=io.BytesIO(); im.save(bio,'WEBP',quality=q,method=6); chunk=bio.getvalue()
        data.append(chunk)
    nb=b''
    for k,v in enumerate(views):
        while len(nb)%4: nb+=b'\0'
        v['byteOffset']=len(nb); v['byteLength']=len(data[k]); nb+=data[k]
    j['buffers'][0]['byteLength']=len(nb)
    wr(dst,j,nb)
if __name__=='__main__':
    src,dst,mx=sys.argv[1],sys.argv[2],int(sys.argv[3]); big=sys.argv[4].split(',') if len(sys.argv)>4 else ()
    fix(src,dst,mx,big_names=big)

import struct as _st
def _vals(j,b,a):
    acc=j['accessors'][a]; v=j['bufferViews'][acc['bufferView']]; o=v.get('byteOffset',0)+acc.get('byteOffset',0)
    n={'SCALAR':1,'VEC3':3,'VEC4':4}[acc['type']]*acc['count']
    return _st.unpack('<%df'%n,b[o:o+4*n]), {'SCALAR':1,'VEC3':3,'VEC4':4}[acc['type']]
def slim_anims(j,b,tol=1e-4):
    nodes=j['nodes']
    for an in j.get('animations',[]):
        keep=[]
        for ch in an['channels']:
            s=an['samplers'][ch['sampler']]; vals,w=_vals(j,b,s['output']); path=ch['target']['path']; nd=nodes[ch['target']['node']]
            rest={'rotation':nd.get('rotation',[0,0,0,1]),'translation':nd.get('translation',[0,0,0]),'scale':nd.get('scale',[1,1,1])}.get(path)
            if rest is None: keep.append(ch); continue
            const=all(abs(vals[i]-rest[i%w])<tol for i in range(len(vals)))
            if not const: keep.append(ch)
        used=sorted({c['sampler'] for c in keep}); remap={o:i for i,o in enumerate(used)}
        an['samplers']=[an['samplers'][o] for o in used]
        for c in keep: c['sampler']=remap[c['sampler']]
        an['channels']=keep
    # compact accessors
    refs=[]
    def walk(o,path=()):
        if isinstance(o,dict):
            for k,v in o.items():
                if k in ('accessors','bufferViews','buffers','images','textures','materials','nodes','meshes','skins','scenes','samplers') and path==(): 
                    if k not in ('meshes','skins','animations'): continue
                walk(v,path+(k,))
        elif isinstance(o,list):
            for x in o: walk(x,path)
    used=set()
    for m in j['meshes']:
        for p in m['primitives']:
            used|=set(p['attributes'].values()); 
            if 'indices' in p: used.add(p['indices'])
            for t in p.get('targets',[]): used|=set(t.values())
    for s in j.get('skins',[]): 
        if 'inverseBindMatrices' in s: used.add(s['inverseBindMatrices'])
    for an in j.get('animations',[]):
        for s in an['samplers']: used|={s['input'],s['output']}
    order=sorted(used); am={o:i for i,o in enumerate(order)}
    j['accessors']=[j['accessors'][o] for o in order]
    for m in j['meshes']:
        for p in m['primitives']:
            p['attributes']={k:am[v] for k,v in p['attributes'].items()}
            if 'indices' in p: p['indices']=am[p['indices']]
            if 'targets' in p: p['targets']=[{k:am[v] for k,v in t.items()} for t in p['targets']]
    for s in j.get('skins',[]):
        if 'inverseBindMatrices' in s: s['inverseBindMatrices']=am[s['inverseBindMatrices']]
    for an in j.get('animations',[]):
        for s in an['samplers']: s['input']=am[s['input']]; s['output']=am[s['output']]
    # compact bufferViews
    bvu=sorted({a['bufferView'] for a in j['accessors'] if 'bufferView' in a}|{a['sparse'][k]['bufferView'] for a in j['accessors'] if 'sparse' in a for k in ('indices','values')}|{im['bufferView'] for im in j.get('images',[]) if 'bufferView' in im})
    bm={o:i for i,o in enumerate(bvu)}
    j['bufferViews']=[j['bufferViews'][o] for o in bvu]
    for a in j['accessors']:
        if 'bufferView' in a: a['bufferView']=bm[a['bufferView']]
        if 'sparse' in a:
            for k in ('indices','values'): a['sparse'][k]['bufferView']=bm[a['sparse'][k]['bufferView']]
    for im in j.get('images',[]):
        if 'bufferView' in im: im['bufferView']=bm[im['bufferView']]
def fix2(src,dst,maxsz=1024,q=78):
    j,b=rd(src); slim_anims(j,b); 
    import tempfile,os
    t=dst+'.tmp'; wr(t,j,b); fix(t,dst,maxsz,q); os.remove(t)
