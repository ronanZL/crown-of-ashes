"""Compare evaluated bone attachments with the render pass and check single-hand poses."""
import bpy
import numpy as np
D=np.load('builds/mesh.npz')
rig=bpy.data.objects['Adrian']
names=list(rig.pose.bones.keys())
assert len(names)==27 and bpy.context.scene.frame_end==757
print('bones',len(names),'frames',bpy.context.scene.frame_end)
errors=[]
for frame in range(1,758):
    bpy.context.scene.frame_set(frame)
    for i,name in enumerate(names):
        diff=np.max(abs(np.array(bpy.data.objects[name].matrix_world)-D['m'][frame-1,i]))
        errors.append(diff)
print('max matrix error',max(errors))
assert max(errors)<0.001
def points(bone,z=0):
    return (D['m'][:,names.index(bone)]@[0,0,z,1])[:,:3]


def difference(a,b):
    return np.linalg.norm(a-b,axis=1)


assert difference(points('CuffR',27),points('Sword')).max()<.001
for side in 'LR':
    assert difference(points('Shin'+side,43),points('Foot'+side)).max()<.001
hilt=points('Sword',-17)
axis=points('Sword',8)-hilt
free=points('CuffL',27)
fraction=np.clip(((free-hilt)*axis).sum(axis=1)/625,0,1)
distance=difference(free,hilt+fraction[:,None]*axis)
print('Minimum distance to handle',distance.min())
assert distance.min()>8
import json
clips=json.load(open('builds/clips.json'))
for name in ('critical','second','riposte'):
    i,n=clips[name]
    lock=i+round(.24*(n-1))
    hit=i+round(.60*(n-1))
    assert points('CuffR')[lock,0]<points('Sword')[lock,0]
    assert np.linalg.norm(points('Sword')[hit]-points('Sword')[lock])>65
    assert points('FootR')[hit,0]-points('FootL')[hit,0]>90
    assert points('CuffL',27)[hit,0]<points('Chest')[hit,0]
    assert D['m'][hit,names.index('Chest'),1,0]<-.85
    assert points('ShinR')[hit,0]>points('FootR')[hit,0]
    assert difference(points('ThighL'),points('FootL'))[hit]>84
for first,links in [('strike',['follow','second','miss']),('critical',['draw','finish'])]:
    i,n=clips[first]
    for link in links:
        assert np.allclose(D['m'][i+round(.78*(n-1))],D['m'][clips[link][0]])

# Check the actual orthographic projection as well as the rig in 3D.
arm = points('Sword') - points('CuffR')
edge = points('Sword',112) - points('Sword')
tip = points('Sword',112)
angle = np.degrees(np.arctan2(np.linalg.norm(np.cross(arm,edge),axis=1),
                              (arm*edge).sum(axis=1)))
screen = np.degrees(np.arctan2(abs(arm[:,0]*edge[:,2]-arm[:,2]*edge[:,0]),
                               (arm[:,[0,2]]*edge[:,[0,2]]).sum(axis=1)))
for name in ('strike','follow','draw','miss'):
    i,n = clips[name]
    hit = i+round(.60*(n-1))
    active = slice(i+round(.4*(n-1)),i+round(.78*(n-1))+1)
    print(name,'contact angle',screen[hit],'max active 3D angle',angle[active].max())
    assert screen[hit]<5 and angle[active].max()<15
    assert 180<tip[hit,0]<195 and 100<tip[hit,2]<125
    assert tip[i:i+n,2].min()>0
    if name=='strike':
        arc = tip[i+24:i+40,2]
        assert (np.diff(arc)<0).all() and arc[0]-arc[-1]>215
    else:
        assert tip[hit-3,1]>tip[hit,1]>tip[hit+3,1]
for name in ('follow','miss','second','draw'):
    i,n = clips[name]
    assert np.linalg.norm(tip[i+1]-tip[i])<8
print('M18D_RIG_OK')
