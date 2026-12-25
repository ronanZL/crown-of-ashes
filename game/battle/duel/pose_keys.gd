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
    "sword_rise":[
        [-9,13,0.57, -6,15, 15,-4, 0.05],
        [4,10,0.35, 9,15, -8,4, 0.18],
        [11,0,-0.09, 17,-4, -18,15, -0.32]],
    "axe":[
        [-7,2,-0.28, -6,-22, 0,0, -2.39],
        [6,5,0.33, 15,-19, 0,0, -1.58],
        [11,7,0.57, 7,3, 0,0, -0.25]],
    "axe_crit":[
        [-7,12,-0.43, -8,-21, 0,0, -2.63],
        [1,-3,-0.15, 5,-24, 0,0, -1.98],
        [12,11,0.76, 7,0, 0,0, -0.39]],
    "axe_back":[
        [-9,9,0.32, -10,9, 0,0, 0.02],
        [0,6,-0.16, 7,9, 0,0, 0.02],
        [10,3,0.23, 16,1, 0,0, -0.29]],
    "lance":[
        [-6,6,0.19, -4,12, 0,0, 0.20],
        [4,8,0.38, 6,14, 0,0, 0.23],
        [10,3,0.29, 14,4, 0,0, -0.14]],
    "lance_crit":[
        [-11,12,0.43, -9,17, 0,0, 0.14],
        [1,11,0.56, 5,17, 0,0, 0.20],
        [11,0,0.08, 17,-2, 0,0, -0.25]],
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
            "sword": track = "sword_rise" if critical else "sword_back"
            "axe": track = "axe_back"
            "bow": track = "bow_side"
    var keys: Array = KEYS[track]
    var times := Vector3(0.25,0.333,0.397)
    if track=="sword_crit": times = Vector3(0.19,0.335,0.405)
    if follow: times = Vector3(0.205,0.27,0.382)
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
    var wind := 1.0-release
    match track:
        "sword_back":
            turn = -6*wind
            sweep = 0.37
            follow_through = Vector2(-6,4)
        "sword_rise":
            turn = 5*wind
            sweep = -1.28
            follow_through = Vector2(-8,-15)
        "axe_crit":
            # 冲刺止于 0.28，高举定帧在 0.295。
            if can_jump:
                var air := clampf((t-0.30)/0.16,0,1)
                lift = 4*air*(1-air)*23
        "axe_back":
            turn = -5*wind
            sweep = -0.77 if critical else -0.42
            follow_through = Vector2(-7,-8)
            if critical:
                hip.y += 4*wind
                lean -= 0.36*wind
        "lance","lance_crit":
            sweep = -0.94 if critical else -0.56
            follow_through = Vector2(-10,-9)
            if follow:
                turn = -5*wind
                hip.x += 6*wind
                pitch -= 0.22*wind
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
