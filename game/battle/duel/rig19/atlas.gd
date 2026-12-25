extends RefCounted

# 资源路径交给 ResourceLoader 解析，兼容导出后的脚本和纹理重映射。
static func load_edge(hero: int, required: Array, pages: Array[Texture2D], steps := false) -> GDScript:
    var base := "res://assets/rig19/hero%d/" % hero
    if steps: base = "res://assets/rig19/steps%d/" % hero
    return load_bank(base,required,pages)


static func load_bank(base: String, required: Array, pages: Array[Texture2D]) -> GDScript:
    var path := base+"edge_frames160.gd"
    if not ResourceLoader.exists(path): return null
    var data := load(path) as GDScript
    if data==null: return null
    var constants := data.get_script_constant_map()
    var clips: Dictionary = constants.get("CLIPS",{})
    var frames: Array = constants.get("FRAMES",[])
    var trace: Array = constants.get("TRACE",[])
    if frames.size()!=trace.size(): return null
    for key: String in required:
        var span: Array = clips.get(key,[])
        if span.size()!=2 or span[0]<0 or span[1]<=0 or span[0]+span[1]>frames.size():
            return null
    var count := 1
    for i in frames.size():
        var cell: Array = frames[i]
        if cell.size()<7 or cell[6] not in [0,1,2,3] or trace[i].size()<4: return null
        count = maxi(count,1+int(cell[6]))
    var loaded: Array[Texture2D] = []
    for i in count:
        var file := base+"edge160%s.png"%["","b","c","d"][i]
        if not ResourceLoader.exists(file): return null
        var page := load(file) as Texture2D
        if page==null: return null
        loaded.append(page)
    for cell: Array in frames:
        var page := loaded[cell[6]]
        if cell[0]<0 or cell[1]<0 or cell[2]<=0 or cell[3]<=0 or cell[0]+cell[2]>page.get_width() or cell[1]+cell[3]>page.get_height():
            return null
    pages.assign(loaded)
    return data
