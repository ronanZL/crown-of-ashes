extends SceneTree

const Story := preload("res://direction/story.gd")
const Relations := preload("res://direction/relations.gd")
const Chapters := preload("res://content/chapters.gd")
const Frontier := preload("res://content/frontier/scenarios.gd")
const March := preload("res://content/march/scenarios.gd")
const Council := preload("res://content/council/scenarios.gd")
const Finale := preload("res://content/finale/scenarios.gd")

class StoryPanel extends "res://ui/hud.gd":
    var clock := 0.0
    func draw_page() -> void:
        Story.draw(self,view,clock)

var hud := StoryPanel.new()
var failures := 0
var count := 0
var shots := "--shots" in OS.get_cmdline_user_args()
var selected := ""


func _init() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        failures += 1
        push_error(message)


func run() -> void:
    root.size = Vector2i(1280,720)
    root.add_child(hud)
    hud.action.connect(func(key: String): selected = key)
    for key: String in Relations.ARCS:
        var ids := key.split("-")
        for reverse in 2:
            var a := int(ids[reverse])
            var b := int(ids[1-reverse])
            for event: String in Relations.EVENTS:
                var lines := Relations.lines(event,a,b)
                if event == "choice":
                    check(lines.is_empty(),"未选择")
                    continue
                check(lines.size() == (1 if event == "death" else 2),key+event)
                if event in ["death","wounded"]:
                    check(lines.front().speaker == Relations.Book.NAMES[b],"顺序")
                if event == "death":
                    check(Relations.Book.NAMES[a] not in [lines.front().left,lines.front().right],"阵亡者离场")
                check(Relations.lines(event,a,b,{"dead_%02d"%b:true}).is_empty(),"已阵亡")
                for line in lines:
                    check(line.speaker in [line.left,line.right] and not line.text.is_empty(),key)
    for key: String in Relations.CHOICES:
        var choice: Array = Relations.CHOICES[key]
        var ids := key.split("-")
        var flags := {choice[0]:choice[1]}
        var before := flags.duplicate()
        var yes := Relations.lines("choice",int(ids[0]),int(ids[1]),flags)
        check(flags == before,"未写入战役")
        flags[choice[0]] = {"1-25":"exchange","1-21":"pursue"}.get(key,false)
        var no := Relations.lines("choice",int(ids[1]),int(ids[0]),flags)
        check(yes.size() == 2 and no.size() == 2 and yes != no,key)
    check(Relations.lines("assist",1,99).is_empty(),"未知组合")
    check(Story.PLAYERS.get_height() == 112*(17+Story.EXTRAS.size()),"图集行数")
    check(Story.scene({"chapter":2,"flags":{"bridge_cut":true}}) != Story.scene({"chapter":2}),"断桥分支")
    check(Story.mood("奥斯温，看着我。最后一批人，你送到哪儿去了？") == "angry","质问")
    for chapter in 20:
        var data: Dictionary
        if chapter < 2:
            data = Chapters.chapter(chapter)
        elif chapter <= 4:
            data = Frontier.script_for(chapter,{})
        elif chapter <= 10:
            data = March.narrative("9A" if chapter==9 else str(chapter),{})
        elif chapter <= 16:
            data = Council.story(chapter,{})
        else:
            data = Finale.narrative(str(chapter)+"S")
        await inspect(chapter,data)
    await inspect(9,March.narrative("9B",{}))
    for route in ["A","B","C"]:
        for chapter in [17,18,19]:
            await inspect(chapter,Finale.narrative(str(chapter)+route))
    if shots:
        var open := await snapshot(2.04,false,"open")
        var blink := await snapshot(2.15,false,"blink")
        var breath := await snapshot(3.0,false,"breath")
        check(open.get_region(Rect2i(178,165,145,45)).get_data() != blink.get_region(Rect2i(178,165,145,45)).get_data(),"眨眼")
        check(open.get_region(Rect2i(125,35,220,100)).get_data() != breath.get_region(Rect2i(125,35,220,100)).get_data(),"呼吸")
        var still := await snapshot(2.15,true,"still")
        var later := await snapshot(3.0,true,"later")
        check(still.get_data() == later.get_data(),"减弱动效")
    for key: String in ["advance","skip_lines"]:
        var button: Button = hud.buttons[key]
        check(button.visible and button.mouse_filter == Control.MOUSE_FILTER_STOP,key)
        for down in [true,false]:
            var click := InputEventMouseButton.new()
            click.button_index = MOUSE_BUTTON_LEFT
            click.position = button.get_rect().get_center()
            click.pressed = down
            root.push_input(click,true)
            await process_frame
        check(selected == key,"点击 "+key)
    print("M16_STORY_", "PASS" if failures==0 else "FAIL", " ",count," ",OS.get_user_data_dir())
    quit(int(failures>0))


func snapshot(time: float, reduced: bool, tag: String) -> Image:
    hud.clock = time
    hud.refresh({"mode":"dialogue","chapter":0,"opening":true,"title":"序章　王冠坠落之夜",
        "fast":false,"threat":false,"speech":Relations.lines("assist",1,3)[0],"page":"1 / 2","reduced":reduced})
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    check(image.save_png("user://story-"+tag+".png")==OK,"截图")
    return image


func inspect(chapter: int, data: Dictionary) -> void:
    for phase in ["intro","outro"]:
        for i in data[phase].size():
            var line: Dictionary = data[phase][i]
            var view := {"mode":"dialogue","chapter":chapter,"opening":phase=="intro","title":data.title,
                "location":data.get("location",""),"brief":data.get("brief",""),"fast":false,"threat":false,
                "speech":line,"page":"%d / %d" % [i+1,data[phase].size()]}
            var pair := Story.casting(view)
            check(pair[0]!=pair[1] and (line.speaker in pair or line.speaker in ["天衡","作战令"]),line.speaker)
            check(Story.scene(view) in range(9),"场景")
            hud.clock = i*0.67
            hud.refresh(view)
            await process_frame
            if shots and (chapter<=4 or (chapter==19 and i==2)):
                await RenderingServer.frame_post_draw
                var image := root.get_texture().get_image()
                check(image.save_png("user://story-%d-%s-%d.png"%[chapter,phase,i])==OK,"截图")
