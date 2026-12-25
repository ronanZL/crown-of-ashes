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
        hull={b:tree(b,i) for b in ['Chest','Waist','Hem','Sword','ThighL']}
        for bone in ['CuffL',visible[0]]:
            arm=tree(bone,i)
            for b,obj in hull.items():
                if arm.overlap(obj):
                    overlap.setdefault((bone,b),[]).append(i-start)
    a,e=[m[i,names.index(k),:3,3] for k in ['ArmL','CuffL']]
    w=e+27*m[i,names.index('CuffL'),:3,2]
    angle=np.degrees(np.arccos((a-e)@(w-e)/(30*27)))
    assert not overlap, (name,overlap)
    assert 150<angle<165 and w[0]>a[0]+12 and w[2]<e[2]-23
    target = dict(cool="SoftL",flash="TightL",boss="TightL",tired="OpenL",somber="OpenL")
    assert visible==[target[name]]
    tip=m[start:start+n,names.index("Sword")]@[0,0,112,1]
    print(name,angle,visible,tip[:,2].min())
    assert tip[:,2].min()>0
print("STANCE_OK")

