extends RefCounted

const Scenery = preload("res://assets/scenery/scenery.gd")

var terrain := [".","."]
var weather := ""
var chapter := -1
var route := ""


func prepare(board: Node2D, units: Array[Dictionary], demo: bool) -> void:
    var view: Dictionary = {}
    if not demo and board.get("_view") is Dictionary:
        view = board.get("_view")
    var rows: Array = view.get("rows",[])
    var flags: Dictionary = view.get("flags",{})
    weather = view.get("weather",flags.get("spell_field",{}).get("weather",""))
    for i in 2:
        var cell: Vector2i = units[i].pos
        terrain[i] = ""
        if cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < rows[cell.y].length():
            terrain[i] = rows[cell.y][cell.x]
        if weather.is_empty():
            weather = units[i].get("battle",{}).get("weather","")
    if weather.is_empty() and Scenery._snow({"chapter":chapter,"route":route}):
        weather = "snow"


func draw(canvas: Node2D, clock: float, opacity: float, shift: Vector2) -> void:
    if opacity <= 0:
        return
    var snow := weather == "snow"
    var wet := weather in ["rain","storm"]
    var wind := weather in ["wind","storm"]
    if snow or wet or wind or "f" in terrain:
        var count := 86 if wet else (47 if snow else 14)
        for i in count:
            var speed := 0.6+0.13*(i%5)
            var time := clock*speed
            var fall := 520 if wet else (51 if snow else 22)
            var x := fposmod(i*337-time*(294 if wind else 87)+14*sin(time+i),1320)-20
            var y := fposmod(i*139+time*fall,610)+96
            var point := Vector2(x,y).round()+shift*speed
            if wet:
                canvas.draw_line(point,point+Vector2(-11 if wind else -4,17)*speed,
                    Color("cce8ff",opacity*0.34),2)
            elif snow:
                canvas.draw_rect(Rect2(point,Vector2.ONE*roundf(4*speed)),Color("ecfaff",opacity*0.79))
            else:
                canvas.draw_line(point,point+Vector2(13,7*sin(time*3+i)),Color("ccd774",opacity*0.72),4)
    for side in 2:
        var dir := 1 if side == 0 else -1
        var tile: String = terrain[side]
        if tile.is_empty() and not wet: continue
        var base := Vector2(1280*side,667)+shift*1.6
        var edge := Color("cce6ef" if snow else "789351",opacity)
        var dark := Color("21334b",opacity*0.87)
        for i in 14:
            var root := base+Vector2(dir*i*16,-i*7%23)
            if tile in ["r","b"] or wet:
                var ripple := fposmod(clock+i*0.27,1.0)
                var center := root+Vector2(dir*(i*71%330),-i*37%58)
                canvas.draw_line(center-Vector2(30*ripple,0),center+Vector2(30*ripple,0),
                    Color("9defff",opacity*(1.0-ripple)*0.75),3)
            if tile in ["#","=","b"]:
                var stone := Rect2(root-Vector2(16,0),Vector2(34,14+i*7%19))
                canvas.draw_rect(stone,dark)
                canvas.draw_rect(Rect2(stone.position,Vector2(32,3)),Color("bfaa86",opacity*0.72))
            elif tile in [".","f"]:
                var height := (19+i*37%51)*(1.6 if tile=="f" else 0.71)*(1.0-i/16.0)
                var tip := root+Vector2(dir*17+7*sin(clock*2+i),-height)
                canvas.draw_colored_polygon(PackedVector2Array([root-Vector2(14,0),tip,root+Vector2(14,0)]),dark)
                canvas.draw_line(tip,root,edge,3)
