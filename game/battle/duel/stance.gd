extends RefCounted

const Relics = preload("res://personal/relics.gd")

# 偏移以骨架像素为单位。接触帧回到武器原本的瞄准点。
var hips := Vector2.ZERO
var grip := Vector2.ZERO
var angle := 0.0
var lean := 0.0
var spread := 0.0
var cloak := 0.0
var mark := ""
var hue := Color("82eeff")
var relic := false
var awake := false
var armored := false
var signature := 0


func _init(u: Dictionary) -> void:
    var role: String = u.get("role","")
    armored = role.contains("重甲") or role.contains("重装") or role.contains("重骑") or role in ["将军","破城骑士","铁血君主"]
    if armored:
        hips = Vector2(-3,3)
        spread = 5
        lean = 0.20
        grip = Vector2(2,-5)
        angle = 0.26
        cloak = -0.21
    elif role.begins_with("王族") or role in ["誓约领主","自由统帅","破誓者"]:
        lean = -0.12
        spread = -3
        angle = -0.53
        grip = Vector2(5,-3)
        cloak = 0.22
    elif role in ["剑士","盗贼","刺客"]:
        hips = Vector2(4,4)
        lean = 0.23
        spread = 4
        angle = 0.62
        grip = Vector2(2,2)
    elif role in ["剑圣","幻影剑士"]:
        hips = Vector2(-5,6)
        spread = 7
        lean = 0.32
        grip = Vector2(-9,4)
        angle = 0.82
        cloak = 0.57
    elif role in ["枪兵","枪术大师"]:
        hips = Vector2(-3,4)
        spread = 6
        grip = Vector2(-6,1)
        angle = 0.29 if role == "枪兵" else -0.49
    elif role in ["骑士","先锋骑士","圣骑士","枪骑士"]:
        lean = 0.12
        angle = -0.15
        cloak = 0.19
    elif role in ["猎人","弓箭手","狙击手","神射手"]:
        spread = 4 if role=="猎人" else 2
        lean = 0.16 if role=="猎人" else -0.11
        hips = Vector2(-2,3) if role=="猎人" else Vector2(1,-1)
    elif role in ["战士","海盗","狂战士","格斗士","龙裔","魔导人偶"]:
        spread = 5
        lean = 0.21
        hips = Vector2(-2,3)
        cloak = 0.32
    elif role in ["魔法师","暗术师","修士","神官","贤者","主教"]:
        spread = -4
        lean = 0.19 if role=="暗术师" else -0.14
        cloak = -0.13

    var id: int = u.get("id",0)
    if id in Relics.TABLE and u.get("kind","")==Relics.TABLE[id][0]:
        signature = id
    relic = id in Relics.TABLE and u.get("weapon","") == Relics.title(id)
    awake = u.get("personal",{}).get("awakened",false) or u.get("arts",{}).get("awakened",false)
    if u.get("rank","") == "boss" or u.get("sprite","") == "captain":
        mark = "boss"
        hue = Color("ff6952")
        lean += 0.17
        angle -= 0.39
        grip += Vector2(2,-6)
        spread += 3
    elif id == 1:
        mark = "dawn"
        hue = Color("ffce5a")
        cloak += 0.15
        grip.y -= 3
    elif id == 2:
        mark = "oath"
        hue = Color("72bcff")
        lean -= 0.22
        grip += Vector2(5,-5)
        angle -= 0.38
    elif id == 3:
        mark = "rose"
        hue = Color("ffaac7")
        lean += 0.14
        grip += Vector2(-5,-3)
        angle -= 0.35
        cloak += 0.33


# 专属蓄力姿态叠加在武器动作上。
func flourish(power: float) -> void:
    # 专属武器持有人的重心与握距，不改变暴击等级。
    if mark=="":
        match signature:
            10: lean -= 0.38*power
            14: hips += Vector2(6,5)*power
            16: hips += Vector2(-3,4)*power
            18: lean += 0.41*power
            19: hips += Vector2(4,6)*power
            20:
                grip += Vector2(11,-5)*power
                angle += 0.49*power
            21:
                grip += Vector2(-8,4)*power
                angle += 0.48*power
            25:
                grip += Vector2(5,8)*power
                angle -= 0.44*power
            26: lean -= 0.45*power
    match mark:
        "dawn":
            grip += Vector2(9,-8)*power
            angle -= 0.65*power
            lean -= 0.25*power
        "oath":
            grip += Vector2(12,-16)*power
            angle += 0.54*power
            hips.y += 3*power
            lean += 0.22*power
        "rose":
            grip += Vector2(-7,8)*power
            angle -= 0.33*power
            lean -= 0.38*power
        "boss":
            hips += Vector2(-4,4)*power
            lean += 0.35*power
            grip += Vector2(-5,-6)*power
            angle -= 0.26*power


func crest(canvas: Node2D, center: Vector2, strength: float) -> void:
    var ink := Color(hue,strength)
    var radius := 36+strength*(15 if awake else 8)
    match mark:
        "dawn":
            for j in 12:
                var ray := Vector2.RIGHT.rotated(TAU*j/12)
                canvas.draw_line(center+ray*28,center+ray*(radius+9*(j%2)),ink,3)
        "oath":
            var shield := PackedVector2Array([Vector2(-1,-0.7),Vector2(0,-1),Vector2(1,-0.7),
                Vector2(0.8,0.35),Vector2(0,1),Vector2(-0.8,0.35),Vector2(-1,-0.7)])
            for j in shield.size(): shield[j] = center+shield[j]*radius
            canvas.draw_polyline(shield,ink,3)
        "rose":
            for j in 5:
                var ray := Vector2.UP.rotated(TAU*j/5)
                canvas.draw_arc(center+ray*radius*0.65,radius*0.47,0,TAU,12,ink,2)
        "boss":
            for j in [-1,1]:
                for k in 3:
                    var tip := center+Vector2(j*(radius-7*k),-radius+16*k)
                    canvas.draw_line(center+Vector2(j*15,9+9*k),tip,ink,5-k)


func tier() -> int:
    if awake or mark == "boss":
        return 3
    return 2 if relic or mark != "" else 1
