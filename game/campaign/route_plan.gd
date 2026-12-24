extends RefCounted

const Move = preload("res://core/contracts/movement.gd")
const NONE := Vector2i(-1,-1)
var anchor := NONE
var picking := false
var first: Array = []
var walked: Array = []


func mark(game: Node, point: Vector2i) -> void:
    var u: Dictionary = game.selected
    first = game.board_script.path_to(u,point,game.army,game.rows)
    if first.size()<2:
        return
    anchor = point
    picking = false
    var copy := u.duplicate()
    copy.pos = anchor
    copy.mov = mini(u.mov,u.get("battle",{}).get("move_limit",u.mov))
    for p: Vector2i in first.slice(1):
        copy.mov -= Move.cost(u,game.rows[p.y][p.x])
    game.moves = game.board_script.reachable(copy,game.army,game.rows)
    game.moves.erase(u.pos)
    game.path = first
    game.update_range()


func route(game: Node, dest: Vector2i) -> Array:
    var u: Dictionary = game.selected
    if anchor==NONE:
        return game.board_script.path_to(u,dest,game.army,game.rows)
    var copy := u.duplicate()
    copy.pos = anchor
    var last: Array = game.board_script.path_to(copy,dest,game.army,game.rows)
    return first+last.slice(1) if not last.is_empty() else []
