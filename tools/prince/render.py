"""Orthographic cel pass on Blender triangles, fixed pixel grid and a 1px contour."""
import moderngl as gl
import numpy as np
from PIL import Image,ImageFilter
from pathlib import Path
import json,sys

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'rig19'))
from pipeline import options, WEAPONS
actor,base,out=options()
out=next((Path(arg.split('=',1)[1]) for arg in sys.argv if arg.startswith('--out=')),out)
out.mkdir(parents=True,exist_ok=True)
ctx=gl.create_standalone_context()
data=np.load(base/'mesh.npz')
clips=json.loads((base/'clips.json').read_text())
prog=ctx.program(vertex_shader="""#version 330
in vec3 pos,n,col;
in float bone;
uniform mat4 bones[64];
uniform vec2 viewport;
out vec3 color;
void main(){
 mat4 b=bones[int(bone)];
 vec3 v=(b*vec4(pos,1)).xyz;
 gl_Position=vec4((v.x-12.)/240.,(108.-v.z)/162.,v.y/256.,1);
 gl_Position.xy*=viewport;
 vec3 normal=normalize(mat3(b)*n);
 if(normal.y>0.)normal=-normal;
 float light=dot(normal,normalize(vec3(.45,-.45,.85)));
 vec3 base=col/255.;
 color=base*(light<.04?vec3(.52,.49,.68):light<.45?vec3(.79,.78,.88):vec3(1.));
 if(light>.9) color+=vec3(.14,.13,.13);
 if(normal.x<-.74&&normal.z>.0)color+=vec3(.19,.22,.28);
}""",fragment_shader="""#version 330
in vec3 color;
out vec4 pixel;
void main(){pixel=vec4(color,1);}
""")
prog['viewport'].value=(1,1)
vao=ctx.vertex_array(prog,[(ctx.buffer(data['v'].tobytes()),'3f 3f 3f 1f','pos','n','col','bone')])
ctx.enable(gl.DEPTH_TEST)

if 'stances' in sys.argv:
    # Game view, facing the chest, profile, then three moments of the flick.
    page=Image.new('RGB',(6*370,5*229),'#62718b')
    fbo=ctx.simple_framebuffer((960,648),components=4)
    fbo.use()
    matrices=data['m']
    for row,clip in enumerate(('cool','flash','boss','tired','somber')):
        first,n=clips[clip]
        for col,(phase,angle) in enumerate([(1,0),(1,-.41),(1,-1.98),(.22,0),(.56,0),(.78,0)]):
            c,s=np.cos(angle),np.sin(angle)
            spin=np.array([[c,-s,0,0],[s,c,0,0],[0,0,1,0],[0,0,0,1]],'f')
            m=spin@matrices[first+round(phase*(n-1))]
            mats=np.zeros((64,4,4),'f')
            mats[:len(m)]=m.transpose(0,2,1)
            prog['bones'].write(mats.tobytes())
            fbo.clear()
            vao.render()
            img=Image.frombytes('RGBA',fbo.size,fbo.read(components=4,alignment=1))
            img=img.crop((86,118,826,576)).resize((370,229),Image.Resampling.BOX)
            page.paste(img,(370*col,229*row),img)
    page.save(base/'stances.png')
    sys.exit(0)

for size in [160]:
    mounted='--ride' in sys.argv or '--raider' in sys.argv
    density=112 if mounted else (136 if '--foe' in sys.argv else size)
    scale=density/178
    w,h=round(480*scale),round(324*scale)
    # Extra margin for taller rigs, without shrinking the actor or shifting the feet.
    cx,cy=round(w*228/480),round(h*270/324)
    if density!=size or actor!=1 or '--responses' in sys.argv:
        pad=180 if density!=size else (160 if actor in WEAPONS else 48)
        prog['viewport'].value=(w/(w+2*pad),h/(h+2*pad))
        w+=2*pad
        h+=2*pad
        cx+=pad
        cy+=pad
    fbo=ctx.simple_framebuffer((w*2,h*2),components=4)
    fbo.use()
    cells=[];unique={};duplicates={}
    meta=[None]*len(data['m'])
    review=Image.new('RGB',(360*5,285*4),'#7f8698')
    picks=[0,43,51,59,62,71,99,109,116,119,128,159,168,209,219,249,260,279,307,364]
    for i,m in enumerate(data['m']):
        if 'review' in sys.argv and i not in picks:continue
        fbo.clear()
        mats=np.zeros((64,4,4),'f')
        mats[:len(m)]=m.transpose(0,2,1)
        prog['bones'].write(mats.tobytes())
        vao.render()
        img=Image.frombytes('RGBA',fbo.size,fbo.read(components=4,alignment=1)).resize((w,h),Image.Resampling.BOX)
        alpha=img.getchannel('A').point(lambda a:255 if a>=100 else 0)
        x,y,r,b=alpha.getbbox()
        assert min(x,y,w-r,h-b)>1,(i,x,y,r,b,w,h)
        box=x-1,y-1,r+1,b+1
        alpha=alpha.crop(box)
        tile=Image.new('RGBA',alpha.size,(19,16,44,0))
        tile.putalpha(alpha.filter(ImageFilter.MaxFilter(3)))
        tile.paste(img.crop(box),(0,0),alpha)
        tile.putalpha(alpha.filter(ImageFilter.MaxFilter(3)))
        signature=(box,__import__('hashlib').sha256(tile.tobytes()).digest())
        if signature in unique:
            duplicates[i]=unique[signature]
            continue
        unique[signature]=i
        cells.append((i,tile,x-1-cx,y-1-cy))
        if i in picks:
            j=picks.index(i)
            review.paste(tile,(j%5*360+148+cells[-1][2],j//5*285+255+cells[-1][3]),tile)
    review.save(base/('poses%d.png'%size))
    if 'review' in sys.argv:continue
    x=y=row=page=0
    def save_page():
        suffix=chr(97+page) if page else ''
        sheet.crop((0,0,4096,y+row)).save(out/f'edge{size}{suffix}.png')
    sheet=Image.new('RGBA',(4096,4096))
    for i,tile,dx,dy in sorted(cells,key=lambda a:-a[1].height):
        if x+tile.width>=4096:x=0;y+=row+2;row=0
        if y+tile.height>4096:
            save_page()
            page+=1
            x=y=row=0
            sheet=Image.new('RGBA',(4096,4096))
        sheet.paste(tile,(x,y))
        meta[i]=[x,y,tile.width,tile.height,dx,dy,page]
        x+=tile.width+2
        row=max(row,tile.height)
    for i,j in duplicates.items():meta[i]=meta[j]
    save_page()
    assert page<4
    print(size,page+1,len(cells))
    def point(mat,z):
        v=mat@[0,0,z,1]
        return [round(float(v[0]),2),round(float(-v[2]),2)]
    if actor in WEAPONS:
        trace=json.loads((base/'trace.json').read_text())
    else:
        trace=[point(m,10)+point(m,112) for m in data['m'][:,int(data['sword'])]]
    (out/f'edge_frames{size}.gd').write_text('extends RefCounted\nconst CLIPS := '+json.dumps(clips)+'\nconst FRAMES := [\n'+''.join('    '+str(row)+',\n' for row in meta)+']\nconst TRACE := [\n'+''.join('    '+str(row)+',\n' for row in trace)+']\n')
