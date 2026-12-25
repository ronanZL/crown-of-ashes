extends RefCounted

# 每行三张原画，坐标单位为图集像素。腰相对站姿，双手相对各自肩，
# 弓的前手相对地面。出手帧故意让腰领先手，斧刃过顶才加速。
const Rhythm = preload("res://battle/duel/rhythm.gd")
const KEYS := {
    "sword":[
        [-6,4,-0.12, -2,7, 17,1, -0.11],
        [4,6,0.29, 5,6, 5,6, -0.06],
        [10,4,0.43, 11,-2, -21,10, 0.0]],
    "sword_crit":[
        [-10,10,0.36, 1,16, 16,-4, -0.48],
        [3,9,0.51, 10,12, -6,2, -0.32],
        [13,2,0.28, 8,7, -23,14, -0.14]],
    "axe":[
        [-7,2,-0.28, -6,-22, 0,0, -2.39],
        [6,5,0.33, 15,-19, 0,0, -1.58],
        [11,7,0.57, 7,3, 0,0, -0.25]],
    "axe_crit":[
        [-9,7,-0.48, -15,-16, 0,0, -2.95],
        [6,3,0.18, 7,-24, 0,0, -1.88],
        [14,11,0.78, 5,0, 0,0, -0.39]],
    "bow":[
        [-2,1,-0.09, -13,-9, 32,-63, -0.05],
        [-2,1,-0.09, -13,-9, 32,-63, -0.05],
        [0,1,-0.17, -13,-9, 32,-63, -0.05]],
    "bow_crit":[
        [-5,8,0.16, -17,-9, 34,-59, -0.16],
        [-5,8,0.16, -17,-9, 34,-59, -0.16],
        [-3,6,-0.12, -17,-9, 34,-59, -0.16]]
}

var hip := Vector2.ZERO
var lean := 0.0
var hand := Vector2.ZERO
var support := Vector2.ZERO
var pitch := 0.0
var blend := 0.0
var release := 0.0


func _init(kind: String, critical: bool, follow: bool, t: float) -> void:
    var keys: Array = KEYS[kind+("_crit" if critical else "")]
    var times := Vector3(0.25,0.333,0.397)
    if kind=="axe": times = Vector3(0.28,0.305,0.399)
    if kind=="bow": times = Vector3(0.145,0.343,Rhythm.BOW_LOOSE)
    blend = smoothstep(0.012,times.x,t)*(1.0-smoothstep(0.533,0.70,t))
    var drive := smoothstep(times.y,times.z,t)
    release = smoothstep(times.z,Rhythm.IMPACT if kind!="bow" else 0.405,t)
    var a: Array = keys[0]
    var b: Array = keys[1]
    var c: Array = keys[2]
    var weights := Vector3(1-drive,drive-release,release)
    hip = sample_pair(a,b,c,0,weights)
    lean = weights.dot(Vector3(a[2],b[2],c[2]))
    hand = sample_pair(a,b,c,3,weights)
    support = sample_pair(a,b,c,5,weights)
    pitch = weights.dot(Vector3(a[7],b[7],c[7]))
    if follow and kind=="sword":
        hand.y -= 10-5*release
        pitch += 0.18*(1-release)


static func sample_pair(a: Array, b: Array, c: Array, i: int, w: Vector3) -> Vector2:
    return Vector2(a[i],a[i+1])*w.x+Vector2(b[i],b[i+1])*w.y+Vector2(c[i],c[i+1])*w.z
