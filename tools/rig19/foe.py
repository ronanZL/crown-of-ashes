"""Red guard kit in bound rig19 bone space. Forward is +X, units are cm."""
from copy import deepcopy

if __package__:
    from .look import Mesh
else:
    from look import Mesh

BLACK, IRON, STEEL = '211927', '514653', 'ada5a1'
WINE, RED, FLAME = '841832', 'd72736', 'ff5135'
BRASS, LIGHT = 'eba45a', 'ffec94'


def _mask(parts, actor):
    head = Mesh(parts, 'Head')
    plume = Mesh(parts, 'Locks')
    # The dark gap between the brow and the bevor carries a continuous eye slit.
    head.loft(BLACK, (1,0,-14,10,10), (0,0,-3,15,14), (0,0,8,15,14))
    head.loft(IRON, (2,0,-15,8,8), (2,0,-10,13,13), (1,0,-3,15,15), n=8)
    head.loft(RED, (-2,0,2,19,17), (-2,0,10,17,16),
              (-4,0,17,12,12), (-5,0,20,5,5))
    head.loft(BRASS, (-2,0,2,19.5,17.5), (-2,0,4,19,17.5))
    head.loft(STEEL, (15,0,-11,.4,.4), (16,0,-3,3,3), (16,0,5,2,2), n=4)
    for s in (-1,1):
        head.line(LIGHT, 1.25, (15,s*2,-1), (13,s*8,0), (8,s*12,1))
        head.loft(IRON, (-2,s*12,-13,6,2), (-4,s*14,4,10,4), n=6)
        head.oval(BRASS, -2,s*18,2,3,1,3, n=6)
        head.line(STEEL, 1, (17,0,-4), (12,s*10,-3), (5,s*14,-2))
    # Cloth and crests follow secondary motion. Hard fittings stay on Head.
    if actor in (5,7):
        head.loft(WINE, (-10,0,-16,12,19), (-8,0,5,16,20),
                  (-4,0,18,17,15), (-3,0,23,12,9))
        for s in (-1,1):
            head.line(RED, 2.5, (2,s*16,-14), (4,s*17,6), (9,s*11,17), (12,0,22))
        if actor == 7:
            head.loft(RED, (-2,0,10,30,29), (-2,0,14,28,26), n=12)
            head.loft(BRASS, (-2,0,9,31,30), (-2,0,11,31,30), n=12)
            head.loft(WINE, (-3,0,13,20,19), (-7,0,26,14,12),
                      (-18,0,38,8,6), (-36,0,42,.4,.4))
            head.oval(BRASS, 9,-13,19,4,3,7, n=4)
            head.oval(FLAME, 10,-15,19,3,2,5, n=4)
        plume.loft(RED, (-35,0,-17,.4,.4), (-23,0,-6,6,5), (-16,0,6,5,5))
        return
    if actor in (2,4):
        for s in (-1,1):
            y = s*16
            if actor == 4:
                head.loft('ffdeb0', (0,y,4,6,6), (-7,y,15,5,5), (-19,y,24,.3,.3), n=6)
            else:
                head.loft(BRASS, (-4,y,3,6,4), (-6,y,15,9,3),
                          (-13,y,32,.4,.4), n=6)
                head.loft(IRON, (-5,y*1.1,6,4,3), (-8,y*1.1,16,5,2),
                          (-12,y*1.1,25,.3,.3), n=6)
    if actor == 1:
        plume.loft(WINE, (-38,0,7,.4,.4), (-28,0,17,10,5), (-18,0,24,9,4))
    head.oval(BRASS, -5,0,19,6,5,4)
    plume.loft(RED, (-6,0,18,3,3), (-9,0,23,7,5),
               (-18,0,26,10,4), (-29,0,28,.3,.3), n=8)
    plume.loft(FLAME, (-8,0,21,3,3), (-10,0,27,6,4),
               (-17,0,32,.3,.3), n=6)


def _armor(parts, actor):
    chest = Mesh(parts, 'Chest')
    chest.loft(WINE, (0,0,-2,11,15), (0,0,28,13,21), (0,0,40,9,14))
    chest.loft(IRON, (1,0,7,12,16), (2,0,23,15,22), (1,0,34,13,21))
    chest.loft(RED, (-2,0,30,17,23), (-3,0,38,18,21), (-3,0,46,14,16))
    for s in (-1,1):
        chest.line(BRASS, 1.5, (17,0,21), (13,s*14,28), (0,s*21,33))
    chest.oval(BRASS, 17,0,23,2,5,7, n=4)
    chest.oval(FLAME, 19,0,23,1,3,4, n=4)
    if actor == 5:
        chest.rod('653034', (-14,6,5), (-21,-20,44), 7)
        chest.rod(BRASS, (-21,-18,41), (-21,-21,45), 8)
        for i in (-1,0,1):
            end = (-25,-36+i*5,64+i*3)
            chest.rod(BRASS, (-21,-20+i*3,43), end, 1)
            chest.rod('fff2ce', (-24,-30+i*5,56+i*3), end, 2.2)
    waist = Mesh(parts, 'Waist')
    waist.loft(BLACK, (0,0,3,15,19), (0,0,11,15,18))
    waist.oval(BRASS, 15,0,7,2,6,4, n=4)
    hem = Mesh(parts, 'Hem')
    hem.loft(WINE, (0,0,-15,18,23), (0,0,7,14,17))
    hem.loft(RED, (17,0,-21,2,3), (16,0,-12,3,12), (13,0,4,3,10))
    if actor == 7:
        hem.loft(WINE, (-4,0,-43,22,26), (0,0,-12,18,23))
        hem.loft(BRASS, (-4,0,-44,23,27), (-4,0,-41,23,27))
    for side in 'LR':
        arm = Mesh(parts, 'Arm'+side)
        arm.loft(WINE, (0,0,0,8,8), (0,0,30,6,6))
        arm.oval(BLACK, 0,0,29,6.5,6.5,6)
        if actor in (5,7):
            arm.loft(RED, (0,0,-5,4,4), (0,0,3,10,10), (0,0,14,8,8))
            arm.loft(BRASS, (0,0,13,8.5,8.5), (0,0,15,8.5,8.5))
            continue
        if actor in (2,4):
            arm.oval(IRON, 0,0,2,15,15,14)
            arm.loft(RED, (0,0,-10,9,9), (0,0,3,17,17))
            arm.loft(BRASS, (0,0,2,17.3,17.3), (0,0,5,17.3,17.3))
        else:
            arm.oval(IRON, 0,0,4,11,11,11)
            arm.loft(RED, (0,0,-7,5,5), (0,0,1,12,12), (0,0,7,13,13))
            arm.loft(BRASS, (0,0,6,13.3,13.3), (0,0,8,13.3,13.3))
        if actor == 2:
            arm.loft(STEEL, (0,0,8,14,14), (0,0,17,11,11))
            shin = Mesh(parts, 'Shin'+side, False)
            shin.loft(RED, (0,0,7,10.5,10.5), (0,0,12,10,10))
    if actor == 2:
        for i in range(3):
            hem.loft(IRON if i%2 else STEEL, (0,0,-20+i*7,21-i,27-i*2),
                     (0,0,-13+i*7,18-i,24-i*2))
        for key in ('Chest','Waist','ArmL','ArmR'):
            vertices = parts[key][0]
            height = 1.075 if key=='Chest' else 1.025 if key.startswith('Arm') else 1
            vertices[:] = [(1.11*x,1.15*y,z*height) for x,y,z in vertices]


def _tails(parts, actor):
    # Two pointed coat tails share the cape chain. Overlap neighbouring joints.
    widths = (12,12,11,10,9,7,4,.3)
    if actor in (2,7):
        widths = (13,14,15,16,17,18,17,13)
    elif actor == 5:
        widths = (9,8,6,5,4,3,2,.3)
    for i in range(7):
        panel = Mesh(parts, f'Cape{i}')
        for s in (-1,1):
            panel.loft(RED if s < 0 else WINE, (0,s*(10+i),-2,4,widths[i]),
                       (0,s*(11+i),17,4,widths[i+1]), n=8)
            panel.rod(FLAME, (0,s*(10+i+widths[i]),-1),
                      (0,s*(11+i+widths[i+1]),16), 1.2)


def dress(actor, parts):
    """Return independent meshes after pipeline.bind, preserving weapon geometry."""
    if actor not in (3,1,4,5,7,2):
        raise ValueError(f'Unsupported enemy actor {actor}')
    result = deepcopy(parts)
    palette = {'16b6ae':FLAME, '392453':WINE, '8194c1':BRASS, '5774aa':IRON,
               '363658':IRON, '46304b':BLACK, '22285b':WINE, 'e2e6fa':STEEL,
               '394466':BLACK, 'a9b8d9':IRON, 'd6e3fa':STEEL, '93a6d4':IRON,
               '495681':BLACK, '191634':BLACK, 'f4b843':BRASS,
               'eeeaf9':IRON, 'b4aec8':BLACK, '56333c':BLACK, '222552':WINE,
               'c9d9f1':STEEL, '198fff':FLAME, '6589b6':WINE,
               '333e79':WINE, '404567':IRON, '686981':BLACK, '403343':BLACK,
               '253451':WINE, '58657d':RED, '10443f':WINE, '1a755d':RED,
               '1e8b69':FLAME, '43e7cc':FLAME, '102f40':BLACK, '18575d':WINE}
    for _,_,colors in result.values():
        colors[:] = [palette.get(c,c) for c in colors]
    _mask(result, actor)
    _armor(result, actor)
    _tails(result, actor)
    return result
