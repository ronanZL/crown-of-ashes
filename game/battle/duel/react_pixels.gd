extends RefCounted

# 以接触点为原点的四像素网格。用短阶梯和断开的轮廓保留角色剪影。
const HOT := Color("fff8cf")
const GOLD := Color("ffb34c")
const ICE := Color("86edff")
const MINT := Color("99ffd3")
const FIRE := Color("ff663d")
const STEEL := Color("669af5")
var canvas: Node2D
var origin: Vector2
var grid: Vector2
var opacity := 1.0


func _init(node: Node2D, at: Vector2, direction: float) -> void:
    canvas = node
    origin = at.round()
    grid = Vector2(direction,1)*4


func _dot(at: Vector2, color: Color, width := 1, height := 1) -> void:
    var size := Vector2(width,height)*4
    canvas.draw_rect(Rect2(origin+at.round()*grid-size*0.5,size),Color(color,opacity))


func _line(a: Vector2, b: Vector2, color: Color) -> void:
    var span := (b-a).abs()
    var length := maxi(1,ceili(maxf(span.x,span.y)))
    for i in length+1:
        _dot(a.lerp(b,float(i)/length),color)


func _star(at: Vector2, color: Color, radius: int) -> void:
    _dot(at,color,2*radius+1,1)
    _dot(at,color,1,2*radius+1)
    _dot(at,HOT,radius,1)
    _dot(at,HOT,1,radius)


func contact(weapon: String, reaction: String, age: float, tier: int, follow: bool,
        reduced: bool, cut := "") -> void:
    var slip := reaction in ["duck","lean","step"]
    var block := reaction in ["shield","parry"]
    var tint := GOLD
    match weapon:
        "magic","sword": tint = ICE
        "staff": tint = MINT
        "axe","dragon": tint = FIRE
    if block or slip or reaction=="armor":
        tint = ICE
    opacity = 1.0-smoothstep(0.18,1,age)
    if reduced:
        opacity *= 0.72
        if slip:
            _dot(Vector2(-6,-1),ICE,5)
            _dot(Vector2(-3,1),HOT,3)
        else:
            _star(Vector2.ZERO,tint,3)
        return
    var out := age*(2.0-age)
    if slip:
        var rise := -3 if reaction=="duck" else (3 if reaction=="step" else 0)
        for i in 3:
            var tip := Vector2(-2+20*out-i*4,i*3-4+rise*out)
            _line(tip-Vector2((12-i*3)*(1-age),rise),tip,HOT if i==0 else ICE)
        return
    var reach := 1.0+0.09*tier
    var r := (5+7*out)*reach
    match reaction if block else weapon:
        "shield":
            for side: int in [-1,1]:
                var corner := Vector2(-7-out*4,side*(r+4))
                _line(Vector2(-1,0),corner,STEEL)
                _line(Vector2(-2,0),corner-Vector2(1,0),ICE)
                _line(corner,corner-Vector2(5,0),HOT)
        "parry":
            for side: int in [-1,1]:
                var edge := Vector2(-r-7,side*(r+2))
                _line(edge,Vector2(4,-side*3),ICE)
                _line(edge+Vector2(3,0),Vector2.ZERO,HOT)
        "sword":
            if cut in ["critical","second","riposte"]:
                _line(Vector2(-22,2),Vector2(15+9*out,-2),GOLD)
                _line(Vector2(-17,2),Vector2(11+9*out,-1),HOT)
                _star(Vector2.ZERO,HOT,3)
                return
            var axis := Vector2(1,0.25 if follow else -0.2)
            if cut!="":
                axis = Vector2(0.72,1.05) if cut in ["strike","finish"] else Vector2(1,-0.34)
            _line(-axis*21,axis*(r+4),ICE)
            _line(-axis*16+Vector2.DOWN,axis*r+Vector2.DOWN,HOT)
            _line(-axis*9+Vector2.DOWN*2,axis*3+Vector2.DOWN*2,STEEL)
        "lance":
            _line(Vector2(-23,0),Vector2(r+6,0),HOT)
            for side: int in [-1,1]:
                _line(Vector2(-18,side*3),Vector2(r+5,0),GOLD)
                _line(Vector2(-7,side*4),Vector2(r+5,0),HOT)
        "axe":
            var heel := Vector2(4,11+9*out)
            for j in 3:
                var edge := Vector2(-9+j,-10)
                var center := Vector2(j-1,0)
                _line(edge,center,HOT if j==1 else FIRE)
                _line(center,heel+Vector2(j,0),HOT if j==1 else GOLD)
            _line(Vector2(-6,4),heel,FIRE)
        "bow":
            for side: int in [-1,1]:
                _line(Vector2(-5,0),Vector2(r,side*(3+out*2)),GOLD)
                _line(Vector2(1,0),Vector2(r+3,side*2),HOT)
        "fist":
            for j in 8:
                var a := Vector2.RIGHT.rotated((j+0.5)*PI/4)
                var b := a.rotated(PI/4)
                _line(a*r,b*r,GOLD)
                _line(a*(r-1),b*(r-1),HOT)
        "magic":
            for j in 6:
                var axis := Vector2.RIGHT.rotated(j*PI/3+out*0.45)
                var tip := axis*r
                _line(tip,axis.rotated(PI/3)*r,STEEL)
                _line(axis*(r-3),axis*(r+2),ICE)
                _dot(tip,HOT)
        "staff":
            for side: int in [-1,1]:
                _line(Vector2(side*r*0.6,0),Vector2(0,r),MINT)
                _line(Vector2(side*r*0.6,0),Vector2(0,-r),HOT)
                _star(Vector2(side*(r+1),4-7*out),MINT,2)
        "dragon":
            for j in 5:
                var root := Vector2(j*4-6,5-j%2*3)
                var bend := root+Vector2(4,-4-j%3)
                _line(root,bend,FIRE)
                _line(bend,bend+Vector2(-1,-4-out*4),GOLD)
                _dot(root+Vector2(2,-2),HOT,2,2)
    # 碎屑沿攻击方向分叉，反弹时折返，低位留出面部空间。
    var count := (3 if weapon=="bow" else 5)+tier
    for j in count:
        var v := Vector2((5+j*7%13)*(-1 if block or j%3==1 else 1),j*9%19-8)
        var at := v*(0.48+out*0.87)+Vector2(0,age*age*9)
        _line(at-v*0.21*(1-age),at,tint)
        _dot(at,HOT,2 if reaction=="armor" else 1)
    if age < 0.55:
        _star(Vector2.ZERO,tint,ceili((4+tier)*(1-age*1.6)))


func landing(offset: Vector2, riding: bool, age: float) -> void:
    opacity = 0.84*sin(PI*age)
    var base := Vector2((offset.x+22)/4,32 if riding else 28)
    for j in 10:
        var side := -1 if j%2==0 else 1
        var at := base+Vector2(side*(6+age*(18+j*2)),(j%3+1)*-2*sin(PI*age))
        _dot(at,Color("cd9154"),4,2)
        _dot(at+Vector2(side,-1),Color("fff0af"),2)
