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
        [-7,9,0.12, 16,-3, 3,-2, -1.34],
        [0,8,0.32, 3,1, 4,7, -0.08],
        [12,4,0.51, 12,-3, -22,11, 0.0]],
    "sword_back":[
        [-8,3,-0.26, 7,-19, 14,8, -2.32],
        [3,6,0.22, 17,-15, -6,14, -1.04],
        [10,8,0.59, 12,2, -21,8, 0.04]],
    "sword_drop":[
        [-8,6,-0.28, 4,-22, 0,0, -2.18],
        [3,3,0.16, 15,-16, 0,0, -1.24],
        [10,7,0.51, 11,-2, 0,0, 0.04]],
    "axe":[
        [-7,2,-0.28, -6,-22, 0,0, -2.39],
        [6,5,0.33, 15,-19, 0,0, -1.58],
        [11,7,0.57, 7,3, 0,0, -0.25]],
    "axe_crit":[
        [-7,12,-0.43, -8,-21, 0,0, -2.63],
        [1,-3,-0.15, 5,-24, 0,0, -1.98],
        [12,11,0.76, 7,0, 0,0, -0.39]],
    "axe_back":[
        [-6,4,-0.14, 4,-18, 0,0, -1.92],
        [3,5,0.22, 12,-15, 0,0, -1.29],
        [10,9,0.52, 9,2, 0,0, -0.25]],
    "lance":[
        [-5,4,0.10, 2,7, 0,0, 0.0],
        [2,5,0.24, 7,7, 0,0, 0.0],
        [9,5,0.34, 10,7, 0,0, 0.0]],
    "lance_crit":[
        [-12,10,-0.15, -4,3, 0,0, 0.0],
        [-3,9,0.20, 1,3, 0,0, 0.0],
        [11,8,0.61, 6,4, 0,0, 0.0]],
    "bow_side":[
        [-6,10,0.32, -15,-7, 30,-49, -0.09],
        [-6,10,0.32, -15,-7, 30,-49, -0.09],
        [-8,6,-0.22, -17,-7, 29,-53, -0.15]],
    "bow":[
        [-2,1,-0.09, -13,-9, 32,-63, -0.05],
        [-2,1,-0.09, -13,-9, 32,-63, -0.05],
        [0,1,-0.17, -13,-9, 32,-63, -0.05]],
    "bow_crit":[
        [-5,8,0.16, -17,-9, 34,-59, -0.16],
        [-5,8,0.16, -17,-9, 34,-59, -0.16],
        [-3,6,-0.12, -17,-9, 34,-59, -0.16]]
}

# 接续共用收势，握点相对近肩，弓为前手相对地面。
const BRIDGE := {
    "sword": [Vector2(6,5),0.33,Vector2(12,4),0.11],
    "axe": [Vector2(7,9),0.54,Vector2(8,8),0.24],
    "lance": [Vector2(4,3),0.16,Vector2(9,1),-0.36],
    "bow": [Vector2(-3,4),-0.15,Vector2(26,-55),0.06]
}

var turn := 0.0
var lift := 0.0
var follow_through := Vector2.ZERO
var sweep := 0.0
var hip := Vector2.ZERO
var lean := 0.0
var hand := Vector2.ZERO
var support := Vector2.ZERO
var pitch := 0.0
var blend := 0.0
var release := 0.0


func _init(kind: String, critical: bool, follow: bool, t: float, mode := "", can_jump := true) -> void:
    var track := kind+("_crit" if critical else "")
    if follow:
        match kind:
            "sword": track = "sword_drop" if critical else "sword_back"
            "axe": track = "axe_crit" if critical else "axe_back"
            "bow": track = "bow_side"
    var keys: Array = KEYS[track]
    var times := Vector3(0.25,0.333,0.397)
    if track=="sword_crit": times = Vector3(0.19,0.335,0.405)
    if follow: times = Vector3(0.205,0.27,0.382)
    if kind=="axe": times = Vector3(0.28,0.305,0.399)
    if kind=="lance" and critical: times = Vector3(0.21,0.365,0.415)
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
    var wind := 1.0-release
    match track:
        "sword_back":
            turn = -6*wind
            sweep = 0.37
            follow_through = Vector2(-6,4)
        "sword_drop":
            turn = -4*wind
            sweep = 0.58
            follow_through = Vector2(-4,5)
        "axe_crit":
            if can_jump:
                var air := clampf((t-0.30)/0.16,0,1)
                lift = 4*air*(1-air)*40
        "axe_back":
            turn = -3*wind
        "lance","lance_crit":
            if follow:
                turn = -5*wind
                hip.x += 6*wind
        "bow_side":
            turn = -6
            if critical:
                support += Vector2(3,-2)
                hip.y -= 2
    # 脱靶先回拉，连暴加深蓄力，受反击后从后脚重新送肩。
    match mode:
        "miss":
            var recoil := 1.0-smoothstep(0.16,0.29,t)
            hip += Vector2(-7,-4)*recoil
            hand += Vector2(-6,-5)*recoil
            pitch -= 0.43*recoil
            lean -= 0.32*recoil
        "double":
            turn -= 3*wind
            hip += Vector2(-5,3)*wind
            pitch += (-0.12 if kind=="bow" else 0.08)*wind
            hand.x -= 5*wind
            sweep *= 1.22
        "riposte":
            hip += Vector2(-6,-4)*wind
            turn += 6*wind
            lean -= 0.25*wind
            hand += Vector2(5,-5)*wind
            pitch -= (0.09 if kind=="bow" else 0.36)*wind


static func sample_pair(a: Array, b: Array, c: Array, i: int, w: Vector3) -> Vector2:
    return Vector2(a[i],a[i+1])*w.x+Vector2(b[i],b[i+1])*w.y+Vector2(c[i],c[i+1])*w.z
