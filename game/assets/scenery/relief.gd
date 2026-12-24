extends RefCounted

const SHEET: Texture2D = preload("res://assets/scenery/depth.png")
const STEP := 11
const STONE := 12
const TRACK := 13
const BEAM := 15
const RIPPLE := 16
const LIMIT := 768

# 48×48 图块四周各留 8 像素给投影和挑檐。静态部分随布局缓存。
var ground: Array[Vector3i] = []
var roofs: Array[Vector3i] = []
var bounds: Rect2


static func _at(rows: Array, x: int, y: int) -> String:
    if y < 0 or y >= rows.size() or x < 0 or x >= rows[y].length():
        return ""
    return rows[y][x]


func build(rows: Array, chapter: int, palace: bool, route: String) -> void:
    bounds = Rect2(0,0,rows[0].length()*32,rows.size()*32)
    var port := chapter == 114 or (chapter == 9 and route == "B")
    var natural := chapter in [-1,2,3,11,14] or (chapter == 17 and route == "C")
    var ice_or_fence := chapter in [17,18] and route in ["A","B"]
    var house := chapter in [1,10,104] or port
    for y in rows.size():
        for x in rows[y].length():
            var tile: String = rows[y][x]
            var up := _at(rows,x,y-1)
            var left := _at(rows,x-1,y)
            var right := _at(rows,x+1,y)
            var down := _at(rows,x,y+1)
            match tile:
                "#":
                    if natural or ice_or_fence:
                        ground.append(Vector3i(x,y,3))
                        continue
                    if down != "#":
                        ground.append(Vector3i(x,y,0))
                    if right != "#":
                        ground.append(Vector3i(x,y,1))
                    if left != "#":
                        ground.append(Vector3i(x,y,2))
                    if up != "#" and y > 0 and not palace:
                        roofs.append(Vector3i(x,y,(10 if port else 9) if house else 8))
                "f":
                    ground.append(Vector3i(x,y,3))
                "r":
                    if left != "" and left not in "rb":
                        ground.append(Vector3i(x,y,4))
                    if up != "" and up not in "rb":
                        ground.append(Vector3i(x,y,5))
                "b":
                    var horizontal := left in ["b","="] or right in ["b","="]
                    if not horizontal and up not in ["b","="] and down not in ["b","="]:
                        horizontal = down == "r" or up == "r"
                    if horizontal and down == "r":
                        ground.append(Vector3i(x,y,6))
                    elif not horizontal and right == "r":
                        ground.append(Vector3i(x,y,7))
                ".":
                    if palace:
                        ground.append(Vector3i(x,y,STONE))
                        if up == "#" and x in [1,6,8,13]:
                            ground.append(Vector3i(x,y,BEAM))
                "=":
                    if (palace and x == 7 and y in [1,4,8,10]) or (chapter == 4 and left == "#" and right == "#"):
                        ground.append(Vector3i(x,y,STEP))
                    elif chapter in [1,2,3,6,9,10,11,101,104,107,108,112,113] and (x*13+y*7)%5 == 1:
                        if up == "=" and down == "=":
                            ground.append(Vector3i(x,y,TRACK))
                        elif left == "=" and right == "=":
                            ground.append(Vector3i(x,y,TRACK+1))
    _limit(ground,LIMIT)
    _limit(roofs,96)


static func _limit(stamps: Array[Vector3i], limit: int) -> void:
    if stamps.size() > limit:
        for i in limit:
            stamps[i] = stamps[floori(float(i)*stamps.size()/limit)]
        stamps.resize(limit)


func _draw(canvas: CanvasItem, pos: Vector2, index: int, tint: Color, clip: Rect2) -> void:
    var origin := pos - Vector2(8,8)
    var dst := Rect2(origin,Vector2(48,48)).intersection(clip)
    if dst.has_area():
        var src := Vector2(index%8,index>>3)*48 + dst.position-origin
        canvas.draw_texture_rect_region(SHEET,dst,Rect2(src,dst.size),tint)


func floor_fx(canvas: CanvasItem) -> void:
    for item: Vector3i in ground:
        _draw(canvas,Vector2(item.x,item.y)*32,item.z,Color.WHITE,bounds)
    # 主体在火光下，只有探出本格的檐口在人物前。
    for item: Vector3i in roofs:
        var point := Vector2(item.x,item.y)*32
        _draw(canvas,point,item.z,Color.WHITE,Rect2(point,Vector2(32,32)))


func ripple(canvas: CanvasItem, point: Vector2, frame: int) -> void:
    _draw(canvas,point,RIPPLE+frame,Color.WHITE,bounds)


func foreground(canvas: CanvasItem, protect: Dictionary) -> void:
    for item: Vector3i in roofs:
        var cell := Vector2i(item.x,item.y)
        var point := Vector2(cell*32)
        var alpha: float = protect.get(cell+Vector2i.UP,1.0)
        _draw(canvas,point,item.z,Color(Color.WHITE,alpha),Rect2(point-Vector2(0,8),Vector2(32,8)))
