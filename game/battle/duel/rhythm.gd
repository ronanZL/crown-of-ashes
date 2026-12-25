extends RefCounted

# 首击准备、命中停顿、末击收势、受击幅度、震屏、近战间距、贴身准备、衔接收势。
const Style = preload("res://battle/duel/rig19/style.gd")
const PROFILES := {
    "sword": [0.58, 0.075, 0.46, 24.0, 4.0, 246.0, 0.28, 0.16],
    "lance": [0.66, 0.095, 0.50, 30.0, 5.0, 286.0, 0.34, 0.18],
    "axe": [0.91, 0.145, 0.59, 44.0, 9.0, 211.0, 0.54, 0.23],
    "bow": [0.80, 0.090, 0.46, 16.0, 3.0, 0.0, 0.52, 0.17],
    "fist": [0.46, 0.060, 0.39, 29.0, 5.0, 136.0, 0.22, 0.14],
    "magic": [0.79, 0.115, 0.50, 24.0, 4.0, 0.0, 0.51, 0.19],
    "staff": [0.73, 0.045, 0.48, 12.0, 1.0, 0.0, 0.46, 0.17],
    "dragon": [0.90, 0.175, 0.60, 43.0, 8.0, 0.0, 0.57, 0.23],
}
const IMPACT := 0.47
const REVEAL := 0.51
const BOW_LOOSE := 0.365

# planted 始终表示命中锚点，离场站位由最后一步决定。
var margin := 22.0
var formation_clip := ""
var withdraw := 0.0
var performer := 0
var buckler := false
var guard_point := Vector2.ZERO
var responding := false
var answering := false
var stepping := false
var leap := false
var entry := 0.0
const BACK := 60.0*268.0*0.83/178.0
var withdrawals := 1
var cycles := 0
var takeoff := 0.0
var recovery := 0.0
var landing := 0.0
var exit_clip := ""
var exit_x := 0.0
var overrun := 0.0
var feet := Vector2.ZERO
var planted := Vector2.ZERO
var follow := false
var chain_mode := ""
var counter := false
var chained := false
var tier := 0
var exhausted := false
var kind: String
var cut := ""
var linked := false
var start: float
var cue: float
var contact: float
var release: float
var end: float
var recoil: float
var shake: float
var distance: float


func _init(weapon: String, event: Dictionary, offset: float, default_tier := 1,
        previous: Dictionary = {}, has_next := false, positions := Vector2(325,955),
        team := 0, mounted := false) -> void:
    kind = weapon
    var spec: Array = PROFILES.get(kind, PROFILES.sword)
    var crit: bool = event.hit and event.crit
    if crit:
        tier = clampi(int(event.get("crit_tier",default_tier)),1,3)
    start = offset
    feet = positions
    planted = feet
    chained = has_next
    if not previous.is_empty():
        follow = previous.source==event.source and previous.target==event.target
        counter = previous.target==event.source
        if follow:
            if not previous.get("hit",true):
                chain_mode = "miss"
            elif crit and previous.get("crit",false):
                chain_mode = "double"
        elif counter and event.get("riposte",false):
            chain_mode = "riposte"
    if event.get("one_hand",false) or event.get("bank",false):
        linked = event.get("same_next",false)
        if follow:
            if chain_mode=="double": cut = "finish"
            elif crit: cut = "second"
            elif chain_mode=="miss": cut = "miss"
            elif previous.get("crit",false): cut = "draw"
            else: cut = "follow"
        elif crit:
            cut = "riposte" if chain_mode=="riposte" else "critical"
        else:
            cut = "strike"
    var gap: float = spec[5]*(0.78 if mounted else 1.0)
    if gap>0:
        var advance := maxf(0,feet.y-feet.x-gap)
        planted[team] += advance*(1.0 if team==0 else -1.0)
    distance = absf(planted[team]-feet[team])
    cue = start + (REVEAL + (tier-1)*0.035 if crit else 0.0)
    if chain_mode=="double":
        cue = start + 0.235
    var prep: float = spec[0]
    if not previous.is_empty():
        # 同人续击省去起手。异种武器反击仍需按补步距离留出时间。
        var close: float = spec[6] * (0.86 if follow else 1.0)
        prep = lerpf(close, prep, smoothstep(30, 200, distance))
        if crit:
            prep = maxf(prep, spec[0]*0.68)
    if cut!="" and kind=="sword":
        # 连击不回到待机。暴击蓄力 0.24 秒，停 0.24 秒，突刺 0.12 秒。
        prep = 0.60 if thrust() else (0.43 if follow else 0.58)
        if cut=="finish": prep = 0.54
    performer = event.get("performer",0)
    var tempo := Style.tempo(performer)
    prep *= tempo.y if follow else tempo.x
    if follow and cut!="" and kind=="fist":
        # 交替手至少保留十三帧左右的换肩时间。
        prep = maxf(prep,0.22)
    contact = cue + prep
    release = contact
    if event.hit:
        release += (0.09 if cut!="" and kind=="sword" else float(spec[1]))*tempo.z
        if crit:
            release += 0.085 + (tier-1)*0.025
        # 终结由展示事件指定。与暴击叠加时缩短额外停顿。
        if event.get("finishing",false):
            release += 0.065 if crit else 0.10
    var recover: float = spec[2]
    if chained:
        recover = spec[7]
    end = release + recover*tempo.w
    recovery = end
    recoil = spec[3] * (1.25 + 0.1*tier if crit else 1.0)
    shake = spec[4] * (1.4 if crit else 1.0)


# 给受击方完整的回稳时间，反击蓄势结束后才进入下一击。
func defend(answer: bool, down: bool, strong: bool) -> void:
    responding = true
    answering = answer and not down
    var duration := 0.61 if down else (0.42 if strong else 0.32)
    recovery = maxf(recovery,release+duration)
    end = recovery+(0.20 if answering else 0.0)


func thrust() -> bool:
    return kind=="sword" and cut in ["critical","second","riposte"]


func phase(now: float) -> float:
    if now < contact:
        var p := clampf((now-cue)/(contact-cue),0.0,1.0)
        if kind=="axe":
            # 高点停住，随后迅速落斧。命中停顿仍单独由 release 控制。
            if tier>0 or leap:
                # 腾空和落斧共享准备后半段，不改变命中时刻。
                if p<0.55: return 0.295*p/0.55
                return lerpf(0.295,IMPACT,inverse_lerp(0.55,1.0,p))
            if p<0.55:
                return 0.295*p/0.55
            return lerpf(0.295,IMPACT,clampf((p-0.77)/0.23,0,1))
        if kind == "bow":
            # 贴身二射也要留出箭飞行的可读时间，弦与箭共用松手帧。
            var loose := 1.0 - minf(0.16/(contact-cue),0.30)
            if p < loose:
                return BOW_LOOSE*p/loose
            return lerpf(BOW_LOOSE,IMPACT,inverse_lerp(loose,1.0,p))
        return IMPACT*p
    return lerpf(IMPACT, 1.0, clampf((now - release) / (recovery - release), 0.0, 1.0))


# 步战图集只用于左侧我方。预备步在暴击特写之前，撤步在命中停顿及收招之后。
func plan(hit: bool, finishing: bool, next_crit: bool) -> void:
    stepping = true
    leap = kind=="axe" and cut in ["critical","second","finish","riposte"]
    var gap := planted.x-feet.x
    var stride := {"axe":68.0,"sword":86.0,"lance":76.0,"fist":64.0}
    var push := float(stride[kind])
    if leap:
        push = 178.0 if not counter else 140.0
    if follow:
        push = gap
    elif gap>=push and gap-push<55:
        push = gap
    elif gap<push and gap>=0 and not leap:
        push = gap
    takeoff = planted.x-push
    var approach := takeoff-feet.x
    cycles = roundi(absf(approach)/(112.5 if approach>0 else 75.0))
    takeoff = feet.x + cycles*BACK*(1.5 if approach>0 else -1.0)
    entry = cycles*(0.19 if kind=="fist" else 0.23)
    cue += entry
    contact += entry
    release += entry
    recovery += entry
    if leap:
        # 命中在烘焙进度 60%，双脚于 66% 落地。
        recovery = maxf(recovery,release+(0.39 if linked else 0.51))
    var settle := 1.0 if chained else (0.87-IMPACT)/(1.0-IMPACT)
    landing = release+(recovery-release)*settle*0.06/(0.18 if linked else 0.40)
    end = recovery
    exit_x = planted.x
    if finishing: return
    overrun = 0.0 if hit else (21.0 if kind=="axe" else 13.0)
    exit_clip = "retreat" if hit else "stumble"
    if linked:
        exit_clip = "back_critical" if tier>0 else ("back_strike" if hit else "back_miss")
    if linked and kind=="axe" and next_crit:
        withdrawals = 2 if tier==0 else 1
    elif linked and kind=="fist" and hit:
        exit_clip = ""
        return
    exit_x = planted.x+overrun-withdrawals*BACK
    end += (0.18 if kind=="fist" else (0.42 if withdrawals>1 else 0.25)) + (0.08 if not hit else 0.0)


func step_clip(now: float) -> String:
    if not stepping or now<start: return ""
    if now<start+entry: return "approach" if takeoff>feet.x else "retreat"
    return exit_clip if now>=recovery and now<end else ""


func step_phase(now: float) -> float:
    if now<start+entry and entry>0:
        return fposmod((now-start)*cycles/entry,1.0)
    return fposmod(exit_progress(now)*withdrawals,1.0)


func exit_progress(now: float) -> float:
    return clampf((now-recovery)/maxf(0.001,end-recovery),0,1)


func quantized(progress: float, count: int) -> float:
    return roundf(progress*count*20)/(count*20.0)


func foot_x(now: float) -> float:
    if now<start: return feet.x
    if now<start+entry: return lerpf(feet.x,takeoff,quantized((now-start)/entry,cycles))
    if now>=recovery and exit_clip!="":
        return lerpf(planted.x+overrun,exit_x,quantized(exit_progress(now),withdrawals))
    var t := phase(now)
    var progress := advance(t)
    if kind=="sword": progress = Style.step(performer,thrust(),t)
    return lerpf(takeoff,planted.x,progress)+overrun*smoothstep(IMPACT,0.68,t)


func tracking(now: float) -> float:
    if not stepping: return 0.0
    var amplitude := clampf((planted.x-takeoff)*0.16,0.0,32.0)
    return -amplitude*smoothstep(cue,contact,now)*(1.0-smoothstep(release,end,now))


func advance(t: float) -> float:
    if leap:
        var flight := clampf(inverse_lerp(0.19*IMPACT/0.6,IMPACT,t),0,1)
        return lerpf(flight,smoothstep(0,1,flight),0.23)
    if distance<=0.0 and not stepping:
        return 0.0
    # 先踩稳再出手，斧头在举到最高处时已结束迈步。
    var plant := 0.28 if kind=="axe" else (0.42 if kind=="sword" else 0.40)
    # 剑暴击的举剑动作留在原地，到送肩时再踏出。
    var launch := 0.235 if kind=="sword" and tier>0 else 0.035
    if kind=="lance" and tier>0:
        launch = 0.23
        plant = 0.445
    var p := clampf(inverse_lerp(launch,plant,t),0,1)
    return lerpf(p,smoothstep(0,1,p),0.48)


func impulse(t: float) -> float:
    if t < IMPACT:
        return 0.0
    # 轻箭短促回弹，拳套在最初几帧压实后卸力，重斧延迟回正。
    match kind:
        "bow":
            return smoothstep(IMPACT,0.53,t)*(1.0-0.24*smoothstep(0.53,0.59,t)) * (
                1.0-smoothstep(0.60,0.84,t))
        "fist":
            return smoothstep(IMPACT,0.54,t)*(1.0-smoothstep(0.59,0.83,t))
        "axe", "dragon":
            return smoothstep(IMPACT,0.59,t)*(1.0-smoothstep(0.68,0.95,t))
    return smoothstep(IMPACT,0.56,t)*(1.0-smoothstep(0.64,0.92,t))
