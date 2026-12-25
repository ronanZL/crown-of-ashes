extends RefCounted

const Rhythm = preload("res://battle/duel/rhythm.gd")
const Puppet = preload("res://battle/duel/puppet.gd")
const Pixels = preload("res://battle/duel/react_pixels.gd")
const I := Rhythm.IMPACT


static func _kind(event: Dictionary, victim: Dictionary, beat: Rhythm, down: bool) -> String:
    if not event.hit:
        if Puppet.mount_id(victim) >= 0:
            return "step"
        match beat.kind:
            "bow", "sword": return "duck"
            "fist", "lance": return "lean"
            _: return "step"
    if down:
        return "retreat" if Puppet.mount_id(victim) >= 0 else "fall"
    if event.has("guard_id") or event.has("covered") or event.has("save_id"):
        return "shield"
    var armored: bool = victim.get("armored",false) or Puppet.Stance.new(victim).armored
    if event.damage == 0:
        var blade: bool = victim.get("kind","") in ["sword","lance","axe"]
        if victim.get("preview_parry",false): return "parry"
        if not armored and blade and beat.kind in ["sword","lance","axe","fist"]:
            return "parry"
        return "shield"
    if event.crit or event.damage*3 >= victim.get("max_hp",INF):
        return "heavy"
    if armored:
        return "armor"
    return "heavy" if beat.kind in ["axe","dragon"] else "light"


static func sample(event: Dictionary, victim: Dictionary, beat: Rhythm, t: float,
        down: bool, reduced: bool) -> Dictionary:
    var kind := _kind(event,victim,beat,down and t >= I)
    var pose := "idle"
    var phase := clampf(t,0,1)
    var offset := Vector2.ZERO
    var kick := beat.impulse(t)*beat.recoil
    match kind:
        "duck","lean","step","shield","parry":
            # block 和 dodge 均在半程到达最大姿幅，接触定帧时保持。
            var dodge: bool = not event.hit
            var start := 0.26 if kind == "step" else 0.31
            var end := 0.87 if dodge else (0.69 if kind == "parry" else 0.78)
            if kind == "duck":
                start = 0.33
                end = 0.75
            var load := smoothstep(start,I,t)
            var settle := smoothstep(0.54,end,t)
            if t >= start and t < end:
                pose = "dodge" if dodge else "block"
                phase = (load+settle)*0.5
            var weight := load-settle
            match kind:
                "step": offset = Vector2(57*weight,-9*sin(PI*weight))
                "lean": offset.x = 28*weight
                "duck": offset.x = 9*weight
                "parry": offset.x = kick*0.21-4*weight
                "shield": offset.x = kick*0.39
        "fall","retreat":
            pose = "defeat"
            phase = smoothstep(I,0.985,t)
            # 先卸力，再滑出。骑乘多退半身，沿用骨架的淡出。
            var slide := smoothstep(0.52,0.89,t)
            offset.x = beat.recoil*smoothstep(I,0.63,t)+(89 if kind=="retreat" else 30)*slide
        _:
            var end := 0.89 if kind=="heavy" else (0.70 if kind=="armor" else 0.80)
            if t >= I and t < end:
                pose = "hurt"
                phase = inverse_lerp(I,end,t)
            if kind=="armor":
                offset.x = kick*0.42*(1.0-smoothstep(0.58,end,t))
            elif kind=="heavy":
                offset.x = kick*(1.0 if event.crit else 1.32)
            else:
                offset.x = kick
    if beat.responding and not reduced:
        # 实体图集已经画出屈膝、侧仰和重心转移。根位移只补足离开攻击线的距离。
        match kind:
            "light","heavy","armor":
                if pose=="hurt":
                    # 首个接触帧已有轻微受力，在停顿期保持，随后才释放重心。
                    phase = lerpf(0.10,1.0,phase)
                offset *= 0.22 if kind=="armor" else (0.50 if kind=="heavy" else 0.30)
                if pose=="idle": offset = Vector2.ZERO
            "shield","parry","lean","duck":
                offset *= 0.25
            "fall":
                offset.x *= 0.40
    if reduced:
        offset = Vector2(offset.x*0.22,0)
    return {"reaction":kind,"pose":pose,"phase":phase,"offset":offset}


static func draw(canvas: Node2D, event: Dictionary, victim: Dictionary, beat: Rhythm,
        t: float, point: Vector2, d: float, down: bool, reduced: bool) -> void:
    if t < I or t >= 0.96:
        return
    var state := sample(event,victim,beat,t,down,reduced)
    var art := Pixels.new(canvas,point,d)
    var life := 0.29 if event.crit or down else 0.22
    var age := (t-I)/life
    if age < 1:
        art.contact(beat.kind,state.reaction,age,beat.tier,beat.follow,reduced,beat.cut)
    if down and event.hit and not reduced and t > 0.65:
        art.landing(state.offset,state.reaction=="retreat",inverse_lerp(0.65,0.96,t))
