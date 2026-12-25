# Run in Blender with model.py loaded in the same namespace.
from pathlib import Path
import runpy
globals().update(runpy.run_path(str(Path(__file__).with_name("model.py"))))
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'rig19'))
from pipeline import ACTORS, bind, options, WEAPONS, traces
actor,base,_=options()
parts,motion_bank=bind(actor,parts,frames())
if '--steps' in sys.argv:
    from footwork import build
    motion_bank=build(actor,motion_bank)
    assert len(motion_bank)==126
if '--responses' in sys.argv:
    from pipeline import responses
    motion_bank=responses(actor,motion_bank)
if any(x in sys.argv for x in ('--ride','--raider','--foe')):
    from formation import assemble
    parts,motion_bank=assemble(actor,parts,motion_bank,'--foe' not in sys.argv,'--ride' not in sys.argv)
if actor in WEAPONS:
    (base/'trace.json').write_text(json.dumps(traces(actor,motion_bank),allow_nan=False))
rig=bpy.data.armatures.new(ACTORS[actor])
obj=bpy.data.objects.new(ACTORS[actor],rig)
scene.collection.objects.link(obj)
bpy.context.view_layer.objects.active=obj
bpy.ops.object.mode_set(mode='EDIT')
for key in parts:
    bone=rig.edit_bones.new(key)
    bone.head=(0,0,0)
    bone.tail=(0,8,0)
bpy.ops.object.mode_set(mode='POSE')
clips={}
poses=[]
for frame,(name,pose) in enumerate(motion_bank,1):
    if name not in clips:
        scene.timeline_markers.new(name,frame=frame)
        clips[name]=[frame-1,0]
    clips[name][1]+=1
    poses.append([np.array(pose[k]) for k in parts])
    for key in parts:
        pb=obj.pose.bones[key]
        q=pose[key].to_quaternion()
        if pb.rotation_quaternion.dot(q)<0:q.negate()
        pb.rotation_quaternion=q
        pb.location=pose[key].translation
        pb.scale=pose[key].to_scale()
        for prop in ['location','rotation_quaternion','scale']:
            pb.keyframe_insert(prop,frame=frame)
bpy.ops.object.mode_set(mode='OBJECT')
materials={}
verts=[]
for idx,(key,(vs,fs,cs)) in enumerate(parts.items()):
    mesh=bpy.data.meshes.new(key)
    mesh.from_pydata(vs,[],fs)
    mesh.update()
    item=bpy.data.objects.new(key,mesh)
    scene.collection.objects.link(item)
    item.parent=obj
    item.parent_type='BONE'
    item.parent_bone=key
    item.location=(0,-8,0)
    pal=list(dict.fromkeys(cs))
    for col in pal:
        if col not in materials:
            mat=bpy.data.materials.new(col)
            mat.diffuse_color=tuple((x/255)**2.2 for x in bytes.fromhex(col))+(1,)
            materials[col]=mat
        mesh.materials.append(materials[col])
    for face,col in zip(mesh.polygons,cs):
        face.material_index=pal.index(col)
        for vi in face.vertices:verts.append((*vs[vi],*face.normal,*bytes.fromhex(col),idx))
scene.frame_end=len(poses)
scene.render.fps=48
scene.frame_set(1)
bpy.ops.object.camera_add(location=(0,-500,90),rotation=(pi/2,0,0))
scene.camera=bpy.context.object
scene.camera.data.type='ORTHO'
scene.camera.data.ortho_scale=440
scene.render.resolution_x=880
scene.render.resolution_y=600
scene.render.film_transparent=True
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=str((base/(ACTORS[actor]+'.blend')).resolve()))
np.savez(base/'mesh.npz',bones=list(parts),v=np.array(verts,'f'),m=np.array(poses,'f'),sword=list(parts).index('Sword'))
(base/'clips.json').write_text(json.dumps(clips))
