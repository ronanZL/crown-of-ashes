extends RefCounted

# 每个按钮只在创建时取一次图标。像素边缘与地图保持一致。
const GLYPHS := {
    "strike": [".........WW","........WCW",".......WCW.","......WCW..","..G..WCW...","..GGWCW....","...GGW.....","..OGGG.....",".OO..GG....","GO....G....","GG........."],
    "weapons": ["...GG......","..GWG..G...","..GWG.GWG..",".GGGGGGWWG.","..GWG.GWWG.","..GWG..GG..","..GWG..GG..",".GGGGG.GG..","..OO...GG..","..OO...OO..","..GG...GG.."],
    "art": [".....W.....","....WCW..G.","....WCW.GGG","...WCCCW.G.",".WWCCWCCWW.","WCCCGGGCCCW",".WWCCWCCWW.","...WCCCW...","..G.WCW....",".GGGWCW....","..G..W....."],
    "bag": ["...GGGGG...","..GO...OG..",".GOOOOOOOG.","GGGGGGGGGGG","GOOGGGGGOOG","GOOGWWWGOOG","GGGGWWWGGGG","GOOOOOOOOOG","GOOOOOOOOOG","GGOOOOOOOGG",".GGGGGGGGG."],
    "inspect": ["...WWWWW...","..WCCCCCW..",".WCCWCCCCW.",".WCWCCCCCW.",".WCCCCCCCW.",".WCCCCCCCW.","..WCCCCCW..","...WWWWWG..","........GG.",".........GG","..........G"],
    "wait": [".GGGGGGGGG.","..WCCCCCW..","..WGGGGGW..","...WGGGW...","....WGW....",".....G.....","....W.W....","...W.G.W...","..W.GGG.W..","..WGGGGGW..",".GGGGGGGGG."],
    "handbook": ["...........","GGGG...GGGG","GWWWGGGWWWG","GWCCWGWCCWG","GWWWWGWWWWG","GWCCWGWCCWG","GWWWWGWWWWG","GWWWWGWWWWG","GGGGWGWGGGG","....GGG....","..........."]
}

static func make(key: String) -> Texture2D:
    if not GLYPHS.has(key):
        return null
    var image := Image.create_empty(11,11,false,Image.FORMAT_RGBA8)
    var palette := {"W":Color("#fff1cc"), "C":Color("#74ccef"), "G":Color("#efb65d"), "O":Color("#b86234")}
    if key=="strike":
        palette = {"W":Color("#16253a"),"C":Color("#365679"),"G":Color("#813e20"),"O":Color("#16253a")}
    for y in 11:
        var row: String = GLYPHS[key][y]
        for x in 11:
            if row[x]!=".":
                image.set_pixel(x,y,palette[row[x]])
    image.resize(22,22,Image.INTERPOLATE_NEAREST)
    return ImageTexture.create_from_image(image)
