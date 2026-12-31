"""Rebuild the impact scar and street furniture: uv run --with numpy --with pillow tools/city/impact.py"""
from math import cos, sin
from random import Random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from mesh import Model, OUT, TAU, save, unit

rng = Random(7401)
rand = rng.uniform


def scar():
    # 36 m across. R: lip relief, G: carbonised cracks, B: hot seams.
    size = 1024
    s = size / 36
    marks = Image.new('L', (size, size))
    heat = Image.new('L', marks.size)
    cuts, coals = ImageDraw.Draw(marks), ImageDraw.Draw(heat)

    def split(p, a, length, width, hot, branch):
        n = max(3, int(length * 2.2))
        for i in range(n):
            b = a + rand(-.54, .54)
            q = p + np.array([cos(b), sin(b)]) * length * s / n
            w = width * (1 - i/n) ** .68 * rand(.6, 1.4)
            line = [tuple(p), tuple(q)]
            cuts.line(line, 255, max(1, int(w*s)))
            if hot and rng.random() < .9:
                coals.line(line, rng.randint(125, 255), max(1, int(w*s*.29)))
            if branch and rng.random() < .18:
                split(q, a+rng.choice([-1,1])*rand(.42,1.22), rand(.6,3), w*.46, hot, False)
            p = q

    for i in range(90):
        a = (i+rand(-.4,.4)) * TAU / 90
        start = rand(.4, 4.7) if i%2 else rand(5, 9)
        point = size/2 + np.array([cos(a),sin(a)])*start*s
        split(point, a, rand(8,16)-start, rand(.12,.55), i%3 != 0, True)
    for r in [2.4, 5.8, 7.6, 8.3]:
        for i in range(36):
            a = i * TAU/36
            point = size/2 + np.array([cos(a),sin(a)])*(r+rand(-.43,.43))*s
            split(point, a+1.68, rand(.38,1.48), rand(.05,.23), r<8 and i%2, False)
    y,x = (np.indices((size,size), dtype=np.float32) - size/2)/s
    a = np.arctan2(y,x)
    r = np.hypot(x,y) + .4*np.sin(a*7) + .21*np.sin(a*19) + .14*np.sin(a*43+y)
    h = np.exp(-((r-7.9)/1.14)**2)*.73 + .24*np.exp(-((r-4.9)/.54)**2)
    h *= .8 + .17*np.sin(a*38+r) + .19*np.sin(a*73-r*2)
    relief = Image.fromarray(np.uint8(255*np.clip(h,0,1)))
    cracks = Image.blend(marks, marks.filter(ImageFilter.GaussianBlur(6)), .4)
    glow = Image.blend(heat, heat.filter(ImageFilter.GaussianBlur(5)), .36)
    Image.merge('RGB', (relief, cracks, glow)).save(OUT/'impact.png')


def fan():
    m = Model('Obsidian')
    # Prismatic growth around shattered piers. Cold glass faces, hairline red edges.
    for i in range(25):
        a = TAU*i/25
        length = (6.6, 4.2, 3.8, 5.1)[i] if i<4 else rand(.62,3.8)
        root = np.array([rand(-1.32,1.32), -.25, rand(-.75,.75)])
        axis = unit(np.array([rand(-.9,.9),1,rand(-.55,.55)]))
        tip = root + length*axis
        u = unit(np.cross(axis,[0,0,1]))
        v = np.cross(axis,u)
        ring = [length*.116*(u*cos(a+j*TAU/5)+v*sin(a+j*TAU/5)) for j in range(5)]
        neck = [root+axis*length*rand(.63,.83)+d*.74 for d in ring]
        for j in range(5):
            c = rng.choice(['1d202b','181620','433c4d','24202c','565165'])
            m.face([root+ring[j-1],root+ring[j],neck[j],neck[j-1]],c)
            m.face([neck[j-1],neck[j],tip],rng.choice([c,'736c75','352937']))
            if rng.random()<.47:
                m.rod(root+ring[j],neck[j],.014*length,'fa4317',4,end=.006)
    return m


def overpass():
    m = Model('Span')
    # Broken roadway faces local +Z; alternating shear planes and exposed tendons.
    for side in (-1,1):
        x = side*1.72
        m.box((x,1.54,-1.7),(.86,3.48,1.32),'918983',1,.14)
        m.box((x,.26,-1.7),(1.6,.52,2.1),'625955',1,.12)
        m.box((x,2.87,-1.7),(1.14,.32,1.56),'4b4341')
        m.box((side*2.83,4.14,-.52),(.18,.46,5.86),'a69c8d',1)
        for i in range(7):
            m.box((side*2.83,4.27,-3.04+i*.79),(.21,.17,.41),'ca7638')
        m.rod((side*2.83,4.37,-3.3),(side*2.83,4.37,2.75),.057,'484141',6)
        m.rod((side*2.83,4.37,2.75),(side*2.94,3.68,3.36),.057,'484141',6)
    m.box((0,3.22,-1.64),(5.23,.54,1.57),'7a736d',1)
    for i in range(12):
        x = (i-5.5)*.49
        z = rand(1.59,2.81)
        m.box((x,3.67,(z-3.5)/2),(.489,.56,z+3.5),'91887e',1)
        m.box((x,3.98,(z-3.5)/2),(.49,.08,z+3.5),'454346',1)
        m.rod((x,3.65,z),(x+rand(-.24,.24),rand(2.5,3.88),z+rand(.35,.76)),.042,'874537',5)
    for z in (-2.59,-.84,.91):
        m.box((0,4.03,z),(.11,.022,.86),'e4bf79')
    return m


def wreck():
    m = Model('Wreck')
    m.box((0,.45,0),(3.48,.44,1.49),'a95235',1,.12)
    m.box((-.17,.79,0),(1.99,.53,1.35),'292a30',9,.18)
    m.box((-.19,1.07,0),(1.7,.1,1.29),'966e52',1,.12)
    m.box((1.22,.71,0),(.93,.1,1.34),'774535',1)
    for side in (-1,1):
        z = .69*side
        for x in (-1.1,1.05):
            m.rod((x,.28,z-.14),(x,.28,z+.14),.3,'17171a',10)
            m.rod((x,.28,z-.15),(x,.28,z+.15),.14,'746761',8)
        for x in (-1.06,-.27,.66):
            m.box((x,.84,z),(.078,.44,.047),'754b3c')
        m.box((1.74,.48,z*.74),(.04,.12,.32),'c59c6a')
        m.box((side*1.76,.29,0),(.09,.15,1.41),'635c56')
    m.box((.13,.53,1.08),(1.04,.54,.09),'843424',1,rot=-.86)
    return m


if __name__ == '__main__':
    scar()
    save('impact.glb', [fan(),overpass(),wreck()])
