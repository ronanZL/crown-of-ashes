extends SceneTree

const Card = preload("res://intel/forecast.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Combat = preload("res://core/combat/combat.gd")
const Arts = preload("res://skills/arts.gd")
const AREA := Rect2(80,32,530,316)


class Overlay extends "res://ui/hud.gd":
    var samples: Array[Dictionary] = []

    func _draw() -> void:
        for i in samples.size():
            var area := AREA
            area.position += Vector2(590*(i%2),336*floori(i/2.0))
            Card.draw(self,area,samples[i])


class Probe:
    var regular: Font
    var bold: Font
    var failures := 0
    var labels := {}

    func check(ok: bool, why: String) -> void:
        if not ok:
            failures += 1
            push_error(why)

    func draw_rect(r: Rect2, _color: Color) -> void:
        check(AREA.encloses(r),str(r))

    func label(t: String, x: int, y: int, w: int, px: int, ink: Color,
            align: HorizontalAlignment, heavy: bool) -> void:
        var font := bold if heavy else regular
        while px > 14 and font.get_string_size(t,align,-1,px).x > w:
            px -= 1
        check(font.get_string_size(t,align,-1,px).x <= w,t)
        draw_rect(Rect2(x,y-px,w,px+5),ink)
        labels[t] = ink

    func inspect(v: Dictionary, expected: Array) -> void:
        var before := v.duplicate(true)
        labels.clear()
        Card.draw(self,AREA,v)
        check(before == v,"绘制改变输入")
        for t: String in expected:
            check(labels.has(t),"缺少 "+t+" "+str(labels.keys()))


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var hud := Overlay.new()
    var probe := Probe.new()
    probe.regular = hud.regular
    probe.bold = hud.bold
    probe.inspect({},["暂无预测"])
    var army := Trial.roster()
    var a: Dictionary = army[0]
    var d: Dictionary = army[3]
    a.pos = Vector2i(5,3)
    a.hp = 16
    var v := {"selected":a,"target":d,"units":army,"rows":Trial.ROWS,"art_name":"普通攻击",
        "art_id":"","preview":Combat.preview(a,d,Trial.ROWS),"previous_preview":{}}
    probe.inspect(v,["16 → 8","18 → 8","61%","进攻  →  反击"])
    hud.samples.append(v.duplicate(true))
    v.previous_preview = v.preview
    a.spd = 12
    a.durability = 0
    d.pos = Vector2i(6,2)
    a.pos = Vector2i(5,2)
    v.preview = Combat.preview(a,d,Trial.ROWS)
    probe.inspect(v,["追击×1.2","进攻  →  反击  →  我方追击","林 防+1 避+20","耐久 0","预计击杀"])
    probe.check(probe.labels["9 + 10"] == Card.GOOD and probe.labels["18 → 0"] == Card.GOOD,"比较伤害与生命")
    hud.samples.append(v.duplicate(true))
    a.kind = "bow"
    a.weapon = "长弓".repeat(50)
    a.name = "艾德里安".repeat(20)
    a.max_range = 2
    a.pos = Vector2i(4,2)
    d.flying = true
    d.name = "帝国飞龙先锋".repeat(20)
    d.weapon = "重型斧".repeat(40)
    v.preview = Combat.preview(a,d,Trial.ROWS)
    probe.inspect(v,["无法反击","对空×3","进攻"])
    probe.check(not probe.labels.has("林 防+1 避+20"),"飞行不享树林增益")
    hud.samples.append(v.duplicate(true))
    v = hud.samples[0].duplicate(true)
    v.selected.durability = 4
    v.target.armored = true
    v.art_id = "armor"
    v.art_name = "破甲斩"
    v.selected.arts = {"equipped":["armor"]}
    v.target.arts = {"equipped":["ambush"]}
    v.target.hp = 9
    v.target.battle = {"chapter":3}
    v.selected.battle = {"chapter":3}
    v.preview = Arts.preview(v.selected,v.target,v.rows,v.units,v.art_id)
    probe.inspect(v,["破甲×3","耐久 4→0","耐久−4","双方不追击","先制反击  →  进攻","预计击杀"])
    hud.samples.append(v.duplicate(true))
    v.selected.hp = 5
    v.preview = Arts.preview(v.selected,v.target,v.rows,v.units,v.art_id)
    probe.inspect(v,["先制反击","阵亡风险","耐久−4"])
    # 分支协议样例，检查同一行出现多个支援时仍保留数值。
    v = hud.samples[0].duplicate(true)
    v.preview = Arts.preview(v.selected,v.target,v.rows,v.units)
    var p: Dictionary = v.preview
    p.branches = [{"critical":{"guard_id":2,"damage":12}}]
    probe.inspect(v,["若暴击，罗兰协防后伤害12"])
    p.steps[1].covered = v.selected.id
    p.steps[1].target = 2
    p.steps[1].guard_id = 3
    p.steps[1].prevented = 2
    probe.inspect(v,["艾琳娜协防−2  ·  罗兰代承8"])
    p.steps.reverse()
    p.steps.append({"source":3})
    p.assist = {"source":3,"damage":5,"hit":73}
    probe.inspect(v,["先制反击  →  进攻  →  协攻","艾琳娜协防−2  ·  罗兰代承8  ·  艾琳娜协攻 5伤 73%"])
    v = hud.samples[0].duplicate(true)
    v.selected.kind = "lance"
    v.target.mounted = true
    v.selected.arts = {"equipped":["predator"]}
    v.selected.battle = {"chapter":17}
    v.preview = Arts.preview(v.selected,v.target,v.rows,v.units)
    probe.inspect(v,["克骑×2","我方可追击   ·   攻速差门槛  我方2 / 敌方4"])
    v.selected.kind = "axe"
    v.selected.wt = 20
    v.target.spd = 12
    v.preview = Combat.preview(v.selected,v.target,v.rows)
    probe.inspect(v,["首击命中+5","阵亡风险","进攻  →  反击  →  敌方追击"])
    root.add_child(hud)
    await process_frame
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var path := OS.get_environment("TEMP").path_join("m15-forecast.png")
        probe.check(root.get_texture().get_image().save_png(path) == OK,path)
        print(path)
    print("M15 forecast failures=",probe.failures)
    quit(int(probe.failures > 0))
