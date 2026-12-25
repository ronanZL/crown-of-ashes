"""Compare evaluated bone attachments with the render pass and check both grips."""
import bpy
import numpy as np
D=np.load('builds/mesh.npz')
rig=bpy.data.objects['Adrian']
names=list(rig.pose.bones.keys())
assert len(names)==21 and bpy.context.scene.frame_end==563
print('bones',len(names),'frames',bpy.context.scene.frame_end)
errors=[]
for frame in range(1,564):
    bpy.context.scene.frame_set(frame)
    for i,name in enumerate(names):
        diff=np.max(abs(np.array(bpy.data.objects[name].matrix_world)-D['m'][frame-1,i]))
        errors.append(diff)
print('max matrix error',max(errors))
assert max(errors)<0.001
for side,ranges in [('R',[(0,563)]),('L',[(96,128),(197,223)])]:
    ds=[]
    for start,end in ranges:
        for frame in range(start,end):
            m=D['m'][frame]
            hand=m[names.index('Cuff'+side)]@[0,0,27,1]
            grip=m[names.index('Sword')]@[0,0,0 if side=='R' else -10,1]
            ds.append(np.linalg.norm(grip-hand))
    print(side,'maximum grip deviation (cm)',max(ds))
    assert max(ds)<0.001
print('M18C_RIG_OK')
