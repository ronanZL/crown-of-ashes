"""Validate exported victory silhouettes and check triangles against the torso."""
import bpy, json, numpy as np
from mathutils.bvhtree import BVHTree
from functools import lru_cache

names=list(bpy.data.objects['Adrian'].pose.bones.keys())
m=np.load('builds/mesh.npz')['m']
clips=json.load(open('builds/clips.json'))

@lru_cache(None)
def mesh(key):
    data=bpy.data.objects[key].data
    return np.array([v.co[:] for v in data.vertices]),[p.vertices[:] for p in data.polygons]

def tree(key,i):
    v,f=mesh(key)
    mat=m[i,names.index(key)]
    return BVHTree.FromPolygons(v@mat[:3,:3].T+mat[:3,3],f,all_triangles=True)

for name in ['cool','flash','boss','tired','somber']:
    start,n=clips[name]
    overlap={}
    for i in range(start,start+n):
        visible=[k for k in ['OpenL','SoftL','TightL','LegacyL'] if np.linalg.norm(m[i,names.index(k),:3,0])>.5]
        assert len(visible)==1
        hull={b:tree(b,i) for b in ['Chest','Waist','Hem','Sword','ThighL','ThighR']}
        for bone in ['CuffL',visible[0],'CuffR','Sword']:
            arm=tree(bone,i)
            for b,obj in hull.items():
                if bone in ('Sword','CuffR') and b=='Sword':
                    continue
                if arm.overlap(obj):
                    overlap.setdefault((bone,b),[]).append(i-start)
    a,e=[m[i,names.index(k),:3,3] for k in ['ArmL','CuffL']]
    w=e+27*m[i,names.index('CuffL'),:3,2]
    angle=np.degrees(np.arccos((a-e)@(w-e)/(30*27)))
    assert not overlap, (name,overlap)
    ids=slice(start,start+n)
    def axis(b):
        return m[ids,names.index(b),:3,2]
    def degrees(a,b):
        return np.degrees(np.arccos(np.clip((a*b).sum(axis=-1),-1,1)))
    upper,lower,edge = map(axis,['ArmR','CuffR','Sword'])
    assert 155 < 180-degrees(upper[-1],lower[-1]) < 170
    def spread(v):
        return np.degrees(np.arctan2(-v[...,0],-v[...,2]))
    assert 24.9 < spread(upper[-1]) < 35
    wrist = spread(edge)-spread(lower)
    assert np.all((wrist[-4:]>10)&(wrist[-4:]<20))
    assert degrees(lower,edge).max()<62
    tip=m[ids,names.index('Sword')]@[0,0,112,1]
    assert tip[:,2].min()>15
    assert np.max(np.linalg.norm(np.diff(tip[:,:3],axis=0),axis=1))<70
    # Blade rebounds, chest rises and falls, and the fingers relax.
    assert spread(edge).max()>spread(edge[-1])+1
    assert np.ptp(m[i-6:i+1,names.index('Chest'),2,3])>.35
    if name in ('boss','flash'):
        assert 65<angle<95 and w[1]<-20 and w[2]>e[2]+9
        assert (w[0]<10) == (name=='boss')
    else:
        assert 150<angle<165 and w[0]>a[0]+12 and w[2]<e[2]-23
    print(name,'wrist',wrist[-1],'left elbow',angle,'tip height',tip[:,2].min())
    target = dict(cool="SoftL",flash="TightL",boss="TightL",tired="OpenL",somber="OpenL")
    assert visible==[target[name]]
print('M18E_STANCE_OK')
