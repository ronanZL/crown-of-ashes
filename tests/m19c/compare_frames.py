"""Check the actual packed pixels and weapon tracks against the accepted M19-B commit."""
import ast
from io import BytesIO
from pathlib import Path
import subprocess
import sys
from PIL import Image


def read(actor,old):
    root = Path("game/assets/rig19",f"hero{actor}")
    def blob(name):
        file=root/name
        if old:
            return subprocess.check_output(["git","show",f"a7f324c:{file.as_posix()}"])
        return file.read_bytes()
    code=blob("edge_frames160.gd").decode()
    values=dict(s.split(" := ") for s in code.split("const ")[1:])
    clips,frames,trace=(ast.literal_eval(values[k]) for k in ("CLIPS","FRAMES","TRACE"))
    pages={}
    pixels=[]
    for x,y,w,h,dx,dy,page in frames:
        if page not in pages:
            pages[page]=Image.open(BytesIO(blob("edge160"+("abcd"[page] if page else "")+".png")))
        tile=pages[page].crop((x,y,x+w,y+h))
        pixels.append((dx,dy,w,h,hash(tile.tobytes())))
    return clips,pixels,trace


for actor in (list(map(int,sys.argv[1:])) or [2,11,3,4,5,14,7,10,26]):
    clips,before,old=read(actor,True)
    current,after,new=read(actor,False)
    assert clips==current and len(before)==len(after)==757
    changes={}
    errors=[]
    for name,(first,n) in clips.items():
        changes[name]=sum(before[j]!=after[j] for j in range(first,first+n))
        if name in ("strike","critical","follow","second","draw","finish","miss","riposte"):
            i=first+round((n-1)*0.6)
            errors.append(max(abs(x-y) for x,y in zip(old[i][2:],new[i][2:])))
    print(actor,changes,"tip",max(errors),flush=True)
    assert max(errors)<0.1,actor
    assert all(changes[k] for k in ("idle","strike","critical","follow","cool","flash","boss","tired","somber")),actor
