"""Repair the original V2Fun osmanthus pot in an isolated directory.

Python 3.12 + numpy and Pillow; requires the existing station fit script,
Blender 5.2.0 and blender-skill scripts. Set BLENDER or pass --blender.
Example:
  python -B fit_eden_osmanthus_pot_closed_v001.py --root . --output <temporary-directory>
No uploads or source/project writes. Set environment TEMP, TMP, TMPDIR to the scratch directory.
"""
import argparse,sys,os,hashlib,json,tempfile
from pathlib import Path
import numpy as np
sys.dont_write_bytecode=True
KEY='eden_osmanthus_pot'
SRC_SHA='a330055bc273a427d32833a7fc36e80c2eb318a634a7fcbd596be67df24c76e2'
UNFIXED_SHA='a24983fc24ec7da184ae314cdcd36964f4295782e5443a6ec12117eb2ea8ea61'
def arrays(path):
    doc,bin=f.read_glb(path)
    pr=doc['meshes'][0]['primitives'][0]
    attr=pr['attributes']
    return f.array(doc,bin,attr['POSITION']),f.array(doc,bin,attr['TEXCOORD_0']),f.array(doc,bin,pr['indices']).reshape(-1,3)
def image_hashes(doc,buf):
    digests=[]
    for im in doc['images']:
        v=doc['bufferViews'][im['bufferView']]
        off=v.get('byteOffset',0)
        digests.append(hashlib.sha256(buf[off:off+v['byteLength']]).hexdigest())
    return digests


from collections import defaultdict

def analyse(points,triangles):
    unique,labels=np.unique(points,axis=0,return_inverse=True)
    tri=labels.reshape(-1)[triangles]
    incident=defaultdict(list)
    around=defaultdict(list)
    for fi,(i,j,k) in enumerate(tri.tolist()):
        for a,b in [(i,j),(j,k),(k,i)]:
            incident[tuple(sorted((a,b)))].append(fi)
            around[a].append(fi)
    return unique,tri,incident,around

def ring(vertex,tri,incident,around):
    unseen=set(around[vertex])
    groups=[]
    while unseen:
        first=min(unseen)
        todo=[first];cluster=[]
        while todo:
            fi=todo.pop()
            if fi not in unseen: continue
            unseen.remove(fi)
            cluster.append(fi)
            for v in tri[fi]:
                if v==vertex: continue
                edge=tuple(sorted((vertex,int(v))))
                if len(incident[edge])==2:
                    todo.extend(incident[edge])
        groups.append(sorted(cluster))
    return groups

def repair(points,uv,triangles,step=.06):
    unique,tri,incident,around=analyse(points,triangles)
    abnormal={k:v for k,v in incident.items() if len(v)!=2}
    singletons=[v[0] for k,v in abnormal.items() if len(v)==1]
    assert len(singletons)==2 and singletons[0]==singletons[1]
    flake=singletons[0]
    assert np.ptp(points[triangles[flake]],axis=0).max()<.001
    triangles=np.delete(triangles,flake,axis=0)
    unique,tri,incident,around=analyse(points,triangles)
    crossings={k:v for k,v in incident.items() if len(v)!=2}
    assert len(crossings)==2 and all(len(v)==4 for v in crossings.values())
    # Work with face corners, which lets us split the edge across any UV seam.
    coords=points[triangles].copy()
    uvcoords=uv[triangles].copy()
    notes=[]
    for e,facets in crossings.items():
        orig=unique[list(e)]
        shared=orig.mean(0)
        length=float(np.linalg.norm(orig[1]-orig[0]))
        assert length<.00025
        groups=[ring(v,tri,incident,around) for v in e]
        assert [len(x) for x in groups]==[2,2]
        union=[set(faces).intersection(facets) for faces in groups[0]]
        assert all(len(x)==2 for x in union)
        v1=groups[1]
        if union[0]!=set(v1[0]).intersection(facets):v1.reverse()
        assert union[0]==set(v1[0]).intersection(facets)
        # Pull each fan towards its own opposite vertices by a few micrometres.
        for i in range(2):
            near=sorted(set(tri[list(union[i])].flatten().tolist()).difference(e))
            assert len(near)==2
            direction=unique[near].mean(0)-shared
            direction/=np.linalg.norm(direction)
            delta=direction*(step*length)
            for v,sub in zip(e,groups):
                for face in sub[i]:
                    coords[face][tri[face]==v]+=delta
        notes.append(dict(length_mm=1000*length,split_displacement_mm=step*length*1000))
    norms=np.cross(coords[:,1]-coords[:,0],coords[:,2]-coords[:,0])
    old=points[triangles]
    o=np.cross(old[:,1]-old[:,0],old[:,2]-old[:,0])
    assert np.all(np.sum(o*norms,axis=1)>0)
    return coords.reshape(-1,3),uvcoords.reshape(-1,2),np.arange(len(triangles)*3,dtype=np.int32).reshape(-1,3),notes


def broadph(geo):
    lo,hi=geo.min(1),geo.max(1)
    centers=(lo+hi)*.5
    def partition(ids):
        lower=lo[ids].min(0)
        upper=hi[ids].max(0)
        if len(ids)<=32:return lower,upper,ids,None,None
        i=np.argmax(upper-lower)
        ids=ids[np.argsort(centers[ids,i])]
        m=len(ids)//2
        return lower,upper,None,partition(ids[:m]),partition(ids[m:])
    def visit(a,b):
        if not all(a[0]<=b[1]) or not all(b[0]<=a[1]):return
        if a is b and a[2] is None:
            yield from visit(a[3],a[3]);yield from visit(a[4],a[4]);yield from visit(a[3],a[4]);return
        if a[2] is not None and b[2] is not None:
            i=a[2]; j=b[2]
            v=lo[i,None,:]<=hi[j]
            v&=hi[i,None,:]>=lo[j]
            mask=v[:,:,0]&v[:,:,1]&v[:,:,2]
            if a is b:mask&=i[:,None]<j
            row,col=np.where(mask)
            if len(row)>0:yield np.stack([i[row],j[col]],axis=1)
            return
        if b[2] is None:
            yield from visit(a,b[3]);yield from visit(a,b[4])
        else:
            yield from visit(a[3],b);yield from visit(a[4],b)
    root=partition(np.arange(len(geo))); return np.concatenate(list(visit(root,root)))

def aligned(geo,tri,idx):
    i,j=idx.T
    m=(tri[i,:,None]==tri[j,None,:]).any(axis=(1,2))
    a=geo[i[~m]]; b=geo[j[~m]]
    orig=idx[~m]
    ae=np.roll(a,-1,axis=1)-a;be=np.roll(b,-1,axis=1)-b
    def proj(n,g):
        return (n[:,None,:]*g).sum(2)
    def sep(n):
        n=n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-18)
        x,y=proj(n,a),proj(n,b)
        return np.logical_or(x.max(1)<y.min(1)-1e-13,y.max(1)<x.min(1)-1e-13)
    na=np.cross(ae[:,0],ae[:,1])
    nb=np.cross(be[:,0],be[:,1])
    mask=sep(na)|sep(nb)
    for c in range(3):
        mask|=sep(np.cross(na,ae[:,c]))
        mask|=sep(np.cross(nb,be[:,c]))
        for d in range(3):mask|=sep(np.cross(ae[:,c],be[:,d]))
    return orig[~mask]
def intersections(points,uv,triangles):
    uni,inv=np.unique(points,axis=0,return_inverse=True)
    tw=inv.reshape(-1)[triangles]
    geo=uni[tw].astype('f8')
    candidates=broadph(geo)
    return aligned(geo,tw,candidates)


def mtv(a,b,sy=0):
    ae=np.roll(a,-1,axis=0)-a;be=np.roll(b,-1,axis=0)-b
    axes=np.stack([np.cross(ae[0],ae[1]),np.cross(be[0],be[1]),*[np.cross(e,f) for e in ae for f in be]])
    axes=axes[np.linalg.norm(axes,axis=1)>1e-17]
    axes/=np.linalg.norm(axes,axis=1,keepdims=True)
    ap=axes@a.T;bp=axes@b.T
    pos=bp.max(1)-ap.min(1)
    neg=ap.max(1)-bp.min(1)
    vals=np.minimum(pos,neg)
    if sy and vals.min()>=0:
        vals=np.where(axes[:,1]*sy>0,pos,neg)
        idx=vals.argmin()
        return axes[idx]*(1. if axes[idx,1]*sy>0 else -1.)*(vals[idx]+.000002)
    idx=vals.argmin()
    if vals[idx]<0:return np.zeros(3)
    return axes[idx]*(1. if pos[idx]<neg[idx] else -1.)*(vals[idx]+.000002)
def separate(points,uv,triangles):
    uni,inv=np.unique(points,axis=0,return_inverse=True)
    tw=inv.reshape(-1)[triangles]
    old=uni.astype('f8')
    verts=old.copy()
    def norms(v):
        a,b,c=v[tw].transpose((1,0,2))
        return np.cross(b-a,c-a)
    initial=norms(old)
    # On this exact fitted source, one folded lip patch must move downward
    # consistently against both sides of its two touching neighbours.
    for cycle in range(4):
        geo=verts[tw]
        contacts=aligned(geo,tw,broadph(geo))
        if not len(contacts):break
        for i,j in contacts:
            correction=mtv(verts[tw[i]],verts[tw[j]],-1 if i in (41848,41849) else 0)
            verts[tw[i]]+=.5*correction
            verts[tw[j]]-=.5*correction
        print('iter',cycle,'remaining',len(contacts),'max mm',np.linalg.norm(verts-old,axis=1).max()*1000,'flips',np.sum(np.sum(norms(verts)*initial,axis=1)<=0))
    assert len(contacts)==0
    assert np.all(np.sum(norms(verts)*initial,axis=1)>0)
    return verts.astype('f4')[inv.reshape(-1)]


def strengthen_uv(points,uv,triangles):
    keys,inverse=np.unique(np.concatenate((points,uv),axis=1),axis=0,return_inverse=True)
    inverse=inverse.reshape(-1); axes=inverse[triangles]
    old=keys[:,3:].astype('f8')
    new=old.copy()
    def signed(coord,idx):
        edges=np.roll(coord[idx],-1,axis=1)-coord[idx]
        return (edges[:,0,0]*edges[:,1,1]-edges[:,0,1]*edges[:,1,0])*.5
    before=signed(old,axes)
    goal=1.12e-8
    for _ in range(10):
        area=signed(new,axes)
        fix=np.where(abs(area)<1.025e-8)[0]
        if not len(fix):break
        for i in fix:
            # Increase the narrowest altitude. Keep each UV seam and shared vertex intact.
            tri=axes[i]
            q=new[tri]
            edges=np.roll(q,-1,axis=0)-q
            gain=goal-abs(signed(new,axes[i:i+1])[0])
            if gain<=0:continue
            for k in np.argsort(-np.linalg.norm(edges,axis=1)):
                px,py=edges[k]
                v=tri[(k+2)%3]
                delta=np.array([-py,px])*np.sign(before[i])*gain*2/(px*px+py*py)
                adjacent=np.where(np.any(axes==v,axis=1))[0]
                new[v]+=delta
                if np.all(np.sign(signed(new,axes[adjacent]))==np.sign(before[adjacent])):break
                new[v]-=delta
    new=new.astype('f4')
    after=signed(new.astype('f8'),axes)
    assert np.all(np.sign(before)==np.sign(after))
    assert np.min(abs(after))>1e-8
    disp=np.linalg.norm(new-old,axis=1)*2048
    assert max(disp)<.25
    return new[inverse],{'changed_uv_vertices':int(np.sum(disp>0)),'max_uv_shift_texels_2048':float(max(disp))}


def stage(root,out,tools,work,source,prepped,details,old):
    doc,buf=f.read_glb(prepped)
    images=image_hashes(doc,buf)
    original_topology=details['topology']
    p,u,t=arrays(prepped)
    p,u,t,splits=repair(p,u,t)
    before=p.copy()
    contacts=intersections(p,u,t)
    assert len(contacts)==6
    p=separate(p,u,t)
    assert len(intersections(p,u,t))==0
    moved=float(np.linalg.norm(p-before,axis=1).max()*1000)
    assert moved<.015
    u,uvdetails=strengthen_uv(p,u,t)
    points,normals,uv,indices=f.normals_and_indices(p,u,t)
    assert np.allclose(np.linalg.norm(normals,axis=1),1.,atol=1e-5)
    primitive=doc['meshes'][0]['primitives'][0]
    candidate=work/(KEY+'_v001.glb')
    f.write_glb(candidate,doc,f.repack(doc,buf,primitive,points,normals,uv,indices))
    data,buf=f.read_glb(candidate)
    assert images==image_hashes(data,buf)
    points,uv,indices=arrays(candidate)
    topo=f.topology(points,uv,indices)
    for k in ['welded_boundary_edges','welded_nonmanifold_edges','inconsistent_winding_edges',
              'zero_area_faces','zero_area_uv_faces','near_zero_uv_body_area_fraction']:
        assert topo[k]==0,k
    assert f.vector(np.ptp(points,axis=0))==details['size']
    assert f.vector(points.min(0))==details['low'] and f.vector(points.max(0))==details['high']
    assert topo['signed_volume_m3']>0 and abs(topo['signed_volume_m3']/original_topology['signed_volume_m3']-1)<1e-5
    assert len(intersections(points,uv,indices))==0
    unique,tw,inc,around=analyse(points,indices)
    assert all(len(ring(v,tw,inc,around))==1 for v in around)
    assert len(unique)-len(inc)+len(tw)==-4
    # Recheck the geometric surface independent of render-split normals/UVs.
    # One position per welded vertex removes disconnected shading islands for
    # Blender's "recalculate outside" test without changing the delivered mesh.
    _,idx=np.unique(points,axis=0,return_index=True)
    proxy=work/'topology_welded.glb'
    f.write_glb(proxy,data,f.repack(data,buf,data['meshes'][0]['primitives'][0],
        unique,normals[idx],uv[idx],tw.astype('<u2')))
    ginfo=f.skill(tools,'info',proxy,'--skip-uv-overlap-check')['meshes']['per_object'][0]
    for name in ['non_manifold_edges','flipped_normal_faces','self_intersecting_faces_approx']:
        assert ginfo[name]==0,(name,ginfo[name])
    info=f.skill(tools,'info',candidate,'--skip-uv-overlap-check')['meshes']['per_object'][0]
    assert info['triangles']==len(indices) and info['uv_checks']['zero_area_faces']==0
    assert info['non_manifold_edges']==0 and info['self_intersecting_faces_approx']==0
    budget=f.skill(tools,'check',candidate,'--target','godot')
    assert budget['overall']=='PASS'
    details.update(game_tris=len(indices),game_vertices=len(points),topology=topo,
                   runtime_sha256=f.digest(candidate),bytes=candidate.stat().st_size)
    result=dict(source=source.relative_to(root).as_posix(),
          runtime='Godot Project/atlas-glitch/models/'+candidate.name,
          blender='5.2.0',decimate_ratio=.088,original_tris=old['triangles'],
          original_vertices=old['vertices'],source_images=f.maps(*f.read_glb(source)),
          src_sha256=f.digest(source),**details,
          godot_budget_checks={row['check']:row['status'] for row in budget['checks']},
          repair=dict(script='fit_eden_osmanthus_pot_closed_v001.py',
            unrepaired_sha256=UNFIXED_SHA,unrepaired_topology=original_topology,
            removed_single_face_flakes=1,split_edge_fans=splits,
            triangle_contacts_before=len(contacts),triangle_contacts_after=0,
            contact_displacement_max_mm=moved,nonmanifold_vertex_fans=0,
            welded_blender_flipped_faces=ginfo['flipped_normal_faces'],
            welded_blender_self_intersections=ginfo['self_intersecting_faces_approx'],
            blender_split_shading_island_reorientation_count=info['flipped_normal_faces'],
            orientation_check='Welded geometry is consistently wound. Recalculating outside on split UV islands independently is not a closed-surface test.',
            embedded_png_sha256=images,**uvdetails))
    output=out/candidate.name
    report=out/(KEY+'_fit_v001.json')
    if output.exists() or report.exists():raise FileExistsError('Use a fresh output directory.')
    with output.open('xb') as dst:dst.write(candidate.read_bytes())
    assert f.digest(output)==details['runtime_sha256']
    with report.open('x',encoding='utf8') as dst:dst.write(json.dumps(result,indent=2)+'\n')
    print('Completed',output.name,report.name)

def main():
    global f
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root',required=True,type=Path)
    parser.add_argument('--output',required=True,type=Path)
    parser.add_argument('--scripts',type=Path,default=Path.home()/'.codex/skills/blender-skill/scripts')
    parser.add_argument('--blender',type=Path)
    opts=parser.parse_args()
    if opts.blender:os.environ['BLENDER']=str(opts.blender.resolve())
    root=opts.root.resolve()
    out=opts.output.resolve()
    if out.is_relative_to(root):raise ValueError('Choose a staging directory outside the project.')
    out.mkdir(parents=True,exist_ok=True)
    sys.path.insert(0,str(root/'Tools/Blender'))
    import fit_station_props_v001 as f
    source=root/'Project Assets/03-3D-Assets/EdenOsmanthusPot/eden_osmanthus_pot_source_v001.glb'
    assert f.digest(source)==SRC_SHA
    tools=opts.scripts.resolve()
    with tempfile.TemporaryDirectory(prefix='pot_',dir=out) as folder:
        work=Path(folder)
        for k in ['TEMP','TMP','TMPDIR']:os.environ[k]=folder
        meta=f.skill(tools,'info',source,'--skip-uv-overlap-check')
        assert meta['blender_version']=='5.2.0'
        original=meta['meshes']['per_object'][0]
        reduced=work/'reduced.glb'
        f.skill(tools,'optimize',source,'-o',reduced,'--weld-doubles',
                '--decimate-ratio','0.088','--texture-max','2048')
        prepped=work/'unrepaired.glb'
        details=f.fit(reduced,prepped,KEY)
        assert details['runtime_sha256']==UNFIXED_SHA
        stage(root,out,tools,work,source,prepped,details,original)
if __name__=='__main__':
    main()
