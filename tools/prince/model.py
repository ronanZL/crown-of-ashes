"""Blender 4.5. Local Z follows bone, camera looks along +Y. Dimensions in cm."""
import bpy, json, sys
from mathutils import Matrix, Vector
from math import pi, sin, cos, sqrt, atan2
from pathlib import Path
import numpy as np
sys.path.insert(0,str(Path(__file__).parent))
from motion import frames

bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
V=lambda *v: Vector(v)
T=Matrix.Translation
R=lambda a,axis: Matrix.Rotation(a,4,axis)
Z=V(0,0,1)
ink='191634'
blue='3946af'
navy='222552'
hair='343e99'
gold='f4b843'
silver='c9d9f1'
red='ad2544'
boot='56333c'
skin='ffbf91'
parts={}

def rings(name,c,levels,n=12):
    vs,fs,colors=parts.setdefault(name,([],[],[]))
    start=len(vs)
    for j,(x,y,z,w,d) in enumerate(levels):
        for i in range(n):
            a=2*pi*i/n
            vs.append((x+w*cos(a),y+d*sin(a),z))
            if j:
                u=start+(j-1)*n+i
                v=start+(j-1)*n+(i+1)%n
                fs.extend([(u,v,v+n),(u,v+n,u+n)])
                colors.extend([c,c])
    for base,sign in [(start,-1),(len(vs)-n,1)]:
        for k in range(1,n-1):
            fs.append((base,base+k,base+k+1)[::sign])
            colors.append(c)

def band(b,c,z,h,w,d,x=0,y=0,n=12):
    rings(b,c,[(x,y,z,w,d),(x,y,z+h,w,d)],n)

def oval(b,c,x,y,z,w,d,h,n=10):
    rings(b,c,[(x,y,z+h*t,w*r,d*r) for t,r in [(-1,.05),(-.68,.75),(0,1),(.68,.75),(1,.05)]],n)

def bar(b,c,p,q,r,s=None):
    a=V(*p);v=V(*q)-a
    mat=T(a)@Z.rotation_difference(v).to_matrix().to_4x4()
    band(b,c,0,v.length,r,s or r,n=6)
    vs=parts[b][0]
    vs[-12:]=[tuple(mat@V(*p)) for p in vs[-12:]]

def build():
    b='Head'
    rings(b,skin,[(5,0,-14,4,3),(2,0,-10,10,9),(0,0,0,13,12),(0,0,10,11,10)])
    oval(b,skin,12,0,-4,2.6,2,1.7)
    oval(b,navy,-3,0,4,17,15,15,16)
    for s in [-1,1]:
        oval(b,skin,-3,s*12,-3,3,2,4)
        oval(b,ink,10,6.7*s,-8,1.3,1.7,.42)
        oval(b,ink,11,6.4*s,-1,2.2,3.4,2.8)
        oval(b,'fffdfa',11.5,6.4*s,-1.5,2,3.2,2.2)
        oval(b,'244399',12.7,6*s,-1.5,1.4,1.8,2.3)
        oval(b,'ffffee',13.7,6.4*s,-.6,.6,.6,.7)
        bar(b,ink,(13,3*s,1),(9,10*s,3),.77)
        for i in range(8):
            y=(13 if i<5 else 9)*s
            x=5-i*3.6
            rings('Locks',hair if i%2 else '29327a',[(x-9,y,-9+i*1.6,0.2,.2),(x,y,2+i,6,3),(x+2,y*.7,12,4,4),(x+6,y*.35,17,.1,.1)],7)
        for i in range(3):
            rings(b,'434ead',[(14-i*2,s*(2+4*i),3-2*i,.1,.1),(12-i,s*4*i,10,4,5),(4,s*4*i,17,5,4),(-6,s*3*i,21-i,0.1,.1)],8)
        for i in range(3):
            bar(b,gold,(15-i,6*s,7+i),(11-i,12*s,9+i*1.4),.78)
        bar(b,gold,(16,0,5),(10,s*13,10),1.4)
    for i in range(4):
        rings('Locks','434daa', [(-9,0,6+i,7,10),(-14,0,9+i*2,6,7),(-23+i,0,8+i*4,.1,.1)],7)
    oval(b,gold,16,0,7,2,4,5,4)
    oval(b,'168bf5',18,0,7,1,2,3,4)
    b='Chest'
    rings(b,navy,[(0,0,0,10,14),(0,0,32,12,21),(0,0,39,9,14)])
    rings(b,silver,[(4,0,3,7,10),(4,0,24,11,18),(3,0,34,10,18)],10)
    bar(b,boot,(11,-12,3),(15,13,34),2.6)
    for sign in [-1,1]:
        bar(b,gold,(15,0,21),(12,sign*13,30),1.25)
        bar(b,ink,(14,0,18),(11,sign*13,27),.8)
    band(b,skin,35,12,6,6)
    band(b,red,35,9,10,11)
    band(b,gold,43,1,10.4,11.5)
    oval(b,blue,-2,0,34,16,26,6)
    oval(b,gold,15,0,33,3,5,5)
    oval(b,'126ce1',17,0,33,2,3.4,3.4)
    b='Hem'
    rings(b,navy,[(0,0,-16,19,23),(0,0,10,11,14)])
    band(b,gold,-16,1.6,19.5,23.5)
    for s in [-1,1]:
        bar(b,gold,(18,5*s,-15),(11,3*s,6),.95)
    b='Waist'
    band(b,boot,5,6,14,17)
    band(b,gold,4,7,2,5,14)
    bar(b,blue,(5,17,8),(-57,19,-21),3)
    for i in [0,.16,.93]:
        bar(b,gold,(5-62*i,17+2*i,8-29*i),(2-62*i,17+2*i,6-29*i),3.7)
    for s in ['L','R']:
        b='Thigh'+s
        rings(b,'eeeaf9',[(0,0,-3,8,9),(0,0,21,8,8),(0,0,46,5.6,6)])
        oval(b,'b4aec8',0,0,45,6,6,6)
        b='Shin'+s
        rings(b,boot,[(0,0,-2,7,7),(0,0,9,8,8),(0,0,35,5,5),(0,0,44,6,6)])
        band(b,gold,1,2,7.8,7.8)
        band(b,ink,4,4,8,8)
        oval('Foot'+s,boot,5,0,-2,13,6,6)
        band('Foot'+s,ink,-9,3,13,6,5)
        b='Arm'+s
        rings(b,navy,[(0,0,0,7,7),(0,0,12,8,8),(0,0,25,5.7,5.7),(0,0,30,6,6)])
        band(b,'374586',19,2,7,7)
        oval(b,ink,0,0,29,6.3,6.3,5)
        oval(b,silver,0,0,2,10,10,9)
        band(b,ink,5,1,9.5,9.5)
        band(b,gold,6,2,9.4,9.4)
        band(b,silver,8,4,8,8)
        b='Cuff'+s
        oval(b,navy,0,0,0,6,6,7)
        rings(b,silver,[(0,0,2,7,7),(0,0,19,4,4),(0,0,24,5,5)])
        band(b,gold,3,2,7.4,7.4)
        band(b,ink,21,3,5.3,5.3)
        if s=='L': b='LegacyL'
        oval(b,'394466',0,0,27,5,5,6)
        for z in (25,28,31):
            band(b,'a9b8d9',z,1.9,5.35,5.35)
        oval(b,'d6e3fa',3,-3,25,2.6,2.6,4)
    # Keep the old grip for attacks. Three gauntlets curl the fingers toward
    # the hip, with separate knuckles, leather lining and an opposing thumb.
    for b,curl in [('OpenL',.18),('SoftL',.64),('TightL',1.)]:
        rings(b,ink,[(0,0,-1,4,3),(0,0,3,5,3.6),(0,0,7,5.4,3.3)])
        oval(b,silver,0,2,3.4,4.9,2,3.9)
        band(b,gold,0,1.1,4.9,4.2)
        for j in range(4):
            x=(j-1.5)*2.55
            length=[5.6,6,5.3,4.2][j]
            knuckle=(x,1,6.2)
            bend=(x,1-curl*3,6.2+length*(1-.48*curl))
            end=(x,-.8-4*curl,bend[2]+2-5*curl)
            bar(b,'93a6d4',knuckle,bend,1.4)
            oval(b,silver,*knuckle,1.42,1.72,1.6)
            bar(b,'495681',bend,end,1.3)
        bar(b,navy,(-4,0,2),(-6,-2,5),2.1)
        bar(b,silver,(-6,-2,5),(-5+3*curl,-3.6,8-curl),1.8)
    b='Sword'
    band(b,navy,-17,26,2,2)
    oval(b,gold,0,0,-17,3,3,4)
    for s in [-1,1]:
        bar(b,gold,(0,0,8),(s*14,0,13),2.2)
        bar(b,gold,(0,0,8),(s*11,0,8),1.4)
    rings(b,'eafbff',[(0,0,9,4.2,2),(0,0,98,2.8,1),(0,0,112,.1,.1)],4)
    bar(b,'6589b6',(0,-2,13),(0,-1,95),.75)
    oval(b,gold,0,0,10,5,3,6)
    oval(b,'198fff',0,-3,10,3,1,3)
    for i in range(7):
        b='Cape'+str(i)
        for j in range(-3,4):
            w=6+i*.52
            x=2*sin(j*3.9)
            rings(b,[blue,'293787','343999'][j%3],[(x,j*w,0,3,w*.75),(x,j*(w+.55),16,3,w*.75)],8)
            if abs(j)==3: bar(b,gold,(x,j*w*1.18,0),(x,j*(w+.55)*1.18,16),1.25)
            if i==6: band(b,gold,14,2,3.2,w*.8,x,j*(w+.55))
build()
