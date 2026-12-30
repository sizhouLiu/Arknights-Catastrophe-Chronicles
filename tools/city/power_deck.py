"""Shipboard turbine hall. Run with Python + NumPy; distances in metres, Y up."""
from math import cos, sin, pi
from random import Random
import numpy as np
from mesh import Model, TAU, save, unit

BLACK, IRON, GUN, PANEL = '151618', '2d2c2e', '49484a', '666566'
STEEL, SILVER, WHITE = '868483', 'a6a3a0', 'c5c3bc'
BRASS, RUST, FIRE, ICE = 'bb8834', '704021', 'ff721b', '478ab0'
MID, TOP, AXIS, Z = 4.07, 8.5, 5.68, .46


class Plant(Model):
    def b(self, x, y, z, w, h, d, col=GUN, bevel=0, tex=0, yaw=0):
        self.box((x,y,z), (w,h,d), col, tex, bevel, yaw)

    def plate(self, x, y, z, w, h, d, col, bevel=.07):
        # Front-facing door with clipped corners and recessed fasteners.
        w,h=w*.5,h*.5
        k=min(w*.55,h*.55,bevel)
        outline=[(-w+k,-h),(w-k,-h),(w,-h+k),(w,h-k),(w-k,h),(-w+k,h),(-w,h-k),(-w,-h+k)]
        a,b=[[(x+i,y+j,z+dz) for i,j in outline] for dz in (-d*.5,d*.5)]
        self.face(a[::-1],col,fade=.4);self.face(b,col)
        for i in range(8):self.face([a[i-1],a[i],b[i],b[i-1]],col,fade=.75)
        if w>.24 and h>.24:
            for i in [-1,1]:
                for j in [-1,1]:self.b(x+(w-.067)*i,y+(h-.066)*j,z+d*.5,.032,.032,.022,IRON)

    def pipe(self, path, r, col, n=10):
        # Parallel rings with a transported cross section through the bends.
        v=np.array([0,0,1] if path[0][2]==path[1][2] else [1,0,0])
        prev=None
        for i,p in enumerate(np.asarray(path)):
            axis=unit(np.subtract(path[min(i+1,len(path)-1)],path[max(0,i-1)]))
            u=unit(np.cross(v,axis));v=np.cross(axis,u)
            ring=[p+r*(u*cos(t*TAU/n)+v*sin(t*TAU/n)) for t in range(n)]
            if prev:
                for j in range(n):self.face([prev[j-1],prev[j],ring[j],ring[j-1]],col)
            prev=ring

    def axle(self, x, width, r, col, y=AXIS, z=Z, n=32, tex=0, end=None):
        self.rod((x-width*.5,y,z),(x+width*.5,y,z),r,col,n,tex,end)

    def segment(self, x, w, y, z, r, thickness, a, span, col, n=3):
        # A separate curved armor tile rather than a painted band on the stator.
        def row(at, radius):
            return [(at,y+radius*cos(a+span*i/n),z+radius*sin(a+span*i/n)) for i in range(n+1)]
        lo,hi=row(x-w*.5,r),row(x+w*.5,r)
        inner,outer=row(x-w*.5,r-thickness),row(x+w*.5,r-thickness)
        for i in range(n):
            self.face([lo[i],lo[i+1],hi[i+1],hi[i]],col)
            self.face([inner[i],inner[i+1],lo[i+1],lo[i]],col,fade=.5)
            self.face([hi[i],hi[i+1],outer[i+1],outer[i]],col,fade=.7)
        self.face([lo[0],hi[0],outer[0],inner[0]],col,fade=.55)
        self.face([lo[-1],inner[-1],outer[-1],hi[-1]],col,fade=.55)

    def rail(self, a, b, count):
        a,b=np.array(a),np.array(b)
        for i in range(count+1):
            p=a+(b-a)*i/count
            self.rod(p,p+[0,.68,0],.018,BRASS,6)
            self.b(*(p+[0,.055,0]),.065,.11,.063,IRON)
        for y,r in [(.29,.011),(.68,.019)]:self.rod(a+[0,y,0],b+[0,y,0],r,BRASS,7)

    def skid(self, x, y, z, w, d):
        self.b(x,y+.027,z,w+.16,.05,d+.15,BLACK,.12)
        self.b(x,y+.131,z,w,.21,d,IRON,.12)
        self.b(x,y+.215,z,w-.14,.09,d-.12,GUN,.08)
        for side in [-1,1]:
            self.b(x,y+.235,z+side*(d*.5-.067),w-.32,.076,.092,STEEL)
            self.b(x+side*(w*.5-.136),y+.245,z,.14,.08,d-.3,BLACK)
            for s in [-1,1]:
                px=x+side*(w*.5-.23);pz=z+s*(d*.5-.15)
                self.b(px,y+.27,pz,.28,.17,.26,PANEL,.035)
                self.cyl(px,y+.37,pz,.045,.04,IRON,6)
        self.b(x,y+.172,z+d*.5,w*.5,.033,.01,BRASS)


def hall():
    m=Plant('Hull');b=m.b
    b(0,6,-5.7,34,16,.43,IRON)
    b(0,12.94,0,34,.46,14,IRON)
    for side in [-1,1]:
        x=-16 if side<0 else 12.2
        b(x,6,0,.4,15,14,IRON)
        for j in range(7):
            for y in (2.05,6.26,10.53):b(x-.27*side,y,j*1.53-4.31,.2,3.86,1.48,PANEL,.06,1)
    for i in range(-9,8):
        x=i*1.79
        for y in [1.99,MID+2.1,TOP+2.1]:
            b(x,y,-5.38,1.765,4,.26,GUN,.04,1)
            m.plate(x,y,-5.19,1.62,3.69,.08,PANEL,.11)
            b(x,y+1.26,-5.13,1.42,.11,.07,IRON)
            if i%3: b(x,y-.11,-5.13,1.3,1.68,.07,STEEL,0,7)
        if i%3==1:
            b(x,6.2,-4.89,.53,13,.47,IRON,.04)
            for y in [1.96,6.07,10.42]:
                m.plate(x,y,-4.54,.42,3.8,.3,GUN)
                for dy in [-1.53,1.53]:m.plate(x,y+dy,-4.38,.72,.68,.22,STEEL)
    # Layered floor plates, exposed ends of the beams, black service slots.
    for y,front in [(.24,5.85),(MID,2.72),(TOP,-1.59)]:
        depth=front+5.48
        b(-1.9,y-.225,front-depth*.5,28.4,.34,depth,IRON)
        for i in range(-9,7):
            x=(i+.45)*1.77
            for j in range(1+int(depth/2)):
                b(x,y-.036,front-j*2-1,1.75,.071,1.982,PANEL if (i+j)%3 else '565556',.035,1)
            b(x,y-.175,front,1.758,.26,.2,GUN,.025)
            b(x,y-.305,front+.02,1.73,.04,.18,BLACK)
            b(x,y-.043,front+.091,1.735,.037,.041,STEEL)
            for dx in [-.761,.761]:b(x+dx,y-.181,front+.105,.05,.052,.024,BLACK)
            if i%2==0:
                b(x,y-.384,front-depth*.5,.28,.18,depth,IRON)
                b(x,y-.28,front,.37,.184,.29,PANEL,.025)
        for x in [-14.1,-8.8,-4.26,3.4,9.9]:
            b(x,y-.76,-3.89,.29,.93,.48,GUN,.045)
            m.rod((x,y-1.19,-3.88),(x,y-.37,-2.76),.149,PANEL,6)
        if y!=.24:
            for i in range(4):m.rod((-15,y-.594,-3.7+.19*i),(11,y-.594,-3.7+.19*i),.076,IRON if i%2 else PANEL)
            for x in [-9,-4,1,3.34,8]:
                b(x,y-.53,-3.43,1.29,.19,.66,IRON,.055)
                b(x,y-.616,-3.13,1.02,.05,.105,'bac3c4',0,3)
    for y,x,span in [(12.05,-1.7,26.3),(TOP-.33,4.22,12.8)]:
        for dy in [-.19,.19]:b(x,y+dy,-2.16,span,.09,.23,PANEL)
        for i in range(int(span/.51)):
            a=x-span*.5+i*.51
            m.rod((a,y-.19,-2.16),(a+.31,y+.19,-2.16),.038,STEEL,5)
    for x in [-14.8,11.56]:
        for y in [2.06,MID+2.08,TOP+2.03]:
            b(x,y,-.64,.7,4,1.83,GUN,.11)
            m.plate(x,y,.325,.68,3.62,.16,PANEL,.13)
            for dy in [-1.43,1.4]:m.plate(x,y+dy,.43,.85,.53,.22,GUN)
            m.rod((x,y+1.09,.05),(x-1.12*np.sign(x),y+2.08,.05),.38,GUN,8)
    # Open-grid stairway down from the switch room to the turbine service pit.
    b(-1.64,TOP-.072,-1.088,1.29,.144,.93,PANEL)
    m.rail((-1,TOP,-1.6),(-1,TOP,-.65),1)
    m.rail((-1,TOP,-.65),(-2.28,TOP,-.65),1)
    for j in range(17):
        y=TOP-(j+1)*(TOP-MID)/18;x=-2.411-j*.261
        b(x,y-.049,-1.183,.257,.09,.723,GUN)
        b(x-.115,y-.042,-1.183,.037,.047,.718,STEEL)
        b(x-.071,y,-1.183,.062,.012,.423,BRASS)
    for z in [-1.535,-.82]:
        m.rod((-2.28,TOP-.11,z),(-6.82,MID,z),.082,IRON,6)
        m.rail((-2.28,TOP,z),(-6.82,MID,z),5)
    b(-1.9,-1.7,.15,28.4,3.19,11.32,BLACK)
    for i in range(-9,7):m.plate(i*1.77,-1.05,5.82,1.73,1.69,.086,IRON)
    m.rail((-11.94,TOP,-1.51),(-2.28,TOP,-1.51),8)
    m.rail((-1,TOP,-1.51),(10.94,TOP,-1.51),9)
    for a,c in [(-9.1,-6.51),(-5.91,-2.47),(-1.4,2.7),(4.4,6.36),(7.29,9.88)]:
        m.rail((a,MID,2.56),(c,MID,2.56),max(2,round(c-a)))
    for z in [3.14,3.79]:b(-.65,.25,z,9.41,.011,.034,BRASS)
    for j in range(31):b(-5.1+j*.288,.252,3.46,.084,.013,.55,BRASS,0,0,-.6)
    return m


def switch_room():
    m=Plant('Switchgear');b=m.b
    rand=Random(17)
    for start,y,z,count in [(1.64,TOP,-4.05,13),(-13.66,TOP,-3.91,4),(-10.4,MID,-4.15,3),(2.91,MID,-4.46,6),(-1,.24,-4.61,8)]:
        for i in range(count):
            x=start+i*.702;h=2.34 if i%5 else 2.51
            b(x,y+h*.5,z,.69,h,.92,GUN,.064)
            m.plate(x,y+h*.5,z+.47,.629,h-.11,.09,IRON)
            for j in range(9):
                yy=y+.25+j*.221
                b(x,yy,z+.526,.51,.184,.053,'393738' if j%2 else GUN)
                b(x-.05,yy,z+.56,.286,.062,.033,BLACK)
                if rand.random()>.51:b(x+.165,yy,z+.566,.045,.032,.02,rand.choice([BRASS,'395971','745020']),0,3)
                if j in (1,3,6):b(x-.054,yy,z+.579,.24,.023,.018,'486477' if i%2 else BRASS)
    for i in range(3):
        x=-2.47+i*1.35;y=TOP;z=-3.91
        b(x,y+.89,z,1.31,1.78,1,PANEL,.1)
        m.plate(x,y+.9,z+.49,1.25,1.66,.26,SILVER,.1)
        m.plate(x,y+1,z+.644,.76,.94,.083,IRON)
        b(x,y+1,z+.699,.61,.75,.028,PANEL,0,9)
        b(x,y+1.59,z+.649,.39,.037,.072,'a6b0b6',0,3)
        for side in [-1,1]:
            b(x+.51*side,y+.9,z+.644,.102,1.03,.087,GUN)
            b(x+.51*side,y+1,z+.69,.032,.79,.018,'305973',0,3)
    for i in range(6):
        x=-9.33+i*1.012;y=TOP
        b(x,y+.99,-3.21,.98,1.96,.75,GUN,.091)
        b(x,y+.58,-2.68,.98,1.16,.67,PANEL,.069)
        m.plate(x,y+.57,-2.32,.89,1,.13,STEEL)
        b(x,y+.57,-2.23,.659,.493,.054,WHITE,.0,7)
        b(x,y+1.71,-2.73,.99,.774,.29,IRON,.063)
        b(x,y+2.21,-2.84,.18,.58,.14,PANEL)
        b(x,y+2.425,-2.79,.898,.642,.175,GUN,.058)
        b(x,y+1.18,-2.37,.944,.099,.51,IRON,.031)
        for j in range(7):b(x-.36+j*.115,y+1.249,-2.34,.078,.047,.173,STEEL if j!=3 else BRASS)
    return m


def battery():
    m=Plant('Accumulators');b=m.b
    # Two staggered banks of cells, hinged covers and inset busbars.
    for x0,z0,count in [(-13.4,.85,4),(-11.3,-3.77,5)]:
        m.skid(x0+(count-1)*.49,MID,z0,count*.98,1.74)
        for i in range(count):
            x=x0+.98*i;z=z0+.707;y=MID+.277
            b(x,y+1.24,z0,.94,2.48,1.39,IRON,.14)
            m.plate(x,y+1.29,z,.857,2.34,.194,PANEL,.134)
            m.plate(x,y+1.23,z+.094,.604,2.08,.166,STEEL,.098)
            b(x,y+1.27,z+.19,.346,1.57,.086,IRON,.028)
            b(x,y+1.24,z+.235,.085,1.28,.028,ICE,0,3)
            b(x,y+1.36,z+.274,.103,.052,.047,GUN)
            b(x,y+2.22,z+.204,.211,.047,.07,BRASS)
            for dy in [.22,2.26]:
                b(x,y+dy,z0,.971,.168,1.38,GUN,.06)
                b(x,y+dy,z0+.16,.982,.086,.69,PANEL,.034)
            if i==count-1:
                for j in range(7):b(x+.48,y+.66+.185*j,z0,.061,.059,.8,'325570',0,3)
    return m


def turbine():
    m=Plant('Stator');b=m.b;a=m.axle
    m.skid(-2.82,MID,Z,7.1,3.45)
    a(-2.79,7.19,.915,IRON)
    for x,w,r in [(-5.84,.98,.99),(-4.71,1.14,1.33),(-3.44,1.35,1.44),(-2.01,1.44,1.46),(-.53,.83,1.19),(.38,.77,.927)]:
        a(x,w,r-.091,GUN,n=40)
        for s in [-1,1]:
            a(x+s*(w*.5-.041),.078,r-.019,IRON,n=40)
            a(x+s*(w*.5-.107),.076,r+.012,STEEL,n=40)
        for i in range(12):
            t=TAU*i/12
            m.segment(x,w-.312,AXIS,Z,r,.097,t+.012,TAU/12-.024,SILVER if i%4 else STEEL,4)
            if i<=5 or i==11:
                for s in [-1,1]:
                    k=t+.106;xx=x+s*(w*.5-.23)
                    m.rod((xx,AXIS+(r-.026)*cos(k),Z+(r-.026)*sin(k)),(xx,AXIS+(r+.036)*cos(k),Z+(r+.036)*sin(k)),.038,IRON,6)
                if i%3==1:
                    m.segment(x,w*.51,AXIS,Z,r+.032,.06,t+.143,.231,IRON,2)
                    m.segment(x,w*.32,AXIS,Z,r+.046,.052,t+.17,.072,STEEL,1)
        for dz in [-1.14,1.14]:
            b(x,MID+.42,Z+dz,w*.7,.319,.451,GUN,.07)
            b(x,MID+.59,Z+dz,w*.6,.069,.449,PANEL,.035)
            m.rod((x,MID+.47,Z+dz),(x,MID+1.205,Z+dz*.6),.174,GUN,8)
    # Inner armature visible through the separate housings.
    for i in range(24):
        t=i*TAU/24
        a(-1.13,.42,.077,RUST if i%2 else BRASS,AXIS+cos(t)*1.038,Z+sin(t)*1.038,8)
    for x,r,w,col in [(-1.29,1.17,.055,BLACK),(-1.24,1.084,.06,PANEL),(.789,.96,.11,PANEL),(.86,.873,.079,IRON),(.894,.747,.062,BRASS),(.93,.68,.059,IRON),(.963,.601,.036,FIRE),(.991,.549,.055,RUST),(1.02,.419,.049,FIRE)]:
        a(x,w,r,col,n=48,tex=3 if col==FIRE else 0)
    for i in range(16):
        t=TAU*i/16
        a(.907,.108,.049,SILVER,AXIS+.787*cos(t),Z+.787*sin(t),6)
    # Twin heavy oil lines and bolted clamps running round the service side.
    for dy,dz in [(-.17,1.496),(-.53,1.403),(.84,1.246)]:
        y=AXIS+dy;z=Z+dz
        a(-3.791,4.021,.113,PANEL,y,z,12)
        for j in range(7):
            x=-5.73+j*.651
            a(x,.159,.155,IRON,y,z,12);a(x-.046,.042,.164,STEEL,y,z,12)
        m.pipe([(-5.76,y,z),(-5.96,y,z),(-6.11,y-.064,z),(-6.19,y-.21,z),(-6.19,MID+.36,z)],.116,GUN)
    for x in [-5.23,-3.91,-2.85,-1.74]:
        b(x,AXIS+1.312,Z,.38,.39,.82,GUN,.046)
        b(x,AXIS+1.504,Z,.339,.074,.718,STEEL,.034)
    a(-2.98,2.34,.18,GUN,AXIS+1.58,Z-.12,12)
    for x in [-4.01,-2.17]:
        a(x,.22,.245,PANEL,AXIS+1.58,Z-.12,12)
        a(x,.051,.254,BRASS,AXIS+1.58,Z-.12,12)
    # Collector and the dozen hooked pipes on its flanged caps.
    m.skid(4.57,MID,Z,3.65,3.39)
    for dz in [-1,1]:b(4.21,MID+.686,Z+dz,1.194,1.02,.703,GUN,.121)
    for x,w,r,col in [(3.015,.31,.58,IRON),(3.231,.223,.748,PANEL),(3.352,.167,1.038,IRON),(3.93,1.013,1.105,STEEL),(3.556,.104,1.129,PANEL),(3.993,.046,1.12,IRON),(4.381,.08,1.161,SILVER),(4.569,.296,1.017,GUN)]:a(x,w,r,col)
    for i in range(12):
        t=TAU*i/12
        m.segment(3.97,.581,AXIS,Z,1.142,.055,t+.03,.457,SILVER if i%4 else PANEL)
        y,z=AXIS+.873*cos(t),Z+.873*sin(t)
        end=5.64+(i%3)*.265
        a((4.68+end)/2,end-4.68,.14,STEEL,y,z,12)
        for x in [4.71,5.29,end-.08]:
            a(x,.103,.175,IRON,y,z,12);a(x+.027,.042,.178,SILVER,y,z,12)
        curve=[(end-.04,y,z)]+[(end+.328*sin(k*pi/12),y-.328+.328*cos(k*pi/12),z) for k in range(7)]
        m.pipe(curve+[(end+.328,MID+.297,z)],.142,PANEL,12)
        m.cyl(end+.328,MID+.472,z,.182,.15,STEEL)
    for i in [-1,1]:
        y=AXIS+i*.7
        a(2.14,2.31,.124,STEEL,y,Z-.24,12)
        for x in [1.45,2.689]:a(x,.113,.159,GUN,y,Z-.24,12)
    return m


def rotor():
    m=Plant('Coupling');a=m.axle
    a(0,2.22,.299,GUN,0,0)
    for i in range(9):
        t=TAU*i/9
        a(0,2.06,.025,FIRE,.307*cos(t),.307*sin(t),6,3)
    for x in [-1,-.813,-.16,.51,.91]:
        a(x,.093,.361,STEEL,0,0)
        a(x-.052,.028,.363,FIRE,0,0,32,3)
    for i in range(8):
        t=i*TAU/8
        a(-1.066,.073,.055,'ffab44',.498*cos(t),.498*sin(t),6,3)
    return m


def reactor():
    m=Plant('Combustor');b=m.b
    x,z=8.14,.443
    m.skid(x,MID,z,2.731,3.31)
    for y,r,h,col in [(.367,1.25,.236,GUN),(.608,1.086,.217,IRON),(.793,1.006,.331,PANEL),(.702,1.038,.045,BRASS),(1.755,.885,1.851,IRON),(1.913,.912,.048,FIRE),(2.808,.943,.112,GUN),(2.955,.845,.187,STEEL),(3.068,.706,.065,IRON),(3.148,.347,.131,GUN)]:
        m.cyl(x,MID+y,z,r,h,col,32,3 if col==FIRE else 0)
    for i in range(16):
        t=i*TAU/16
        for y,h in [(1.397,.908),(2.358,.789)]:
            b(x+.898*sin(t),MID+y,z+.898*cos(t),.33,h,.113,STEEL if i%2 else PANEL,.028,0,t)
            b(x+.958*sin(t),MID+y,z+.958*cos(t),.113,h*.648,.025,GUN,0,0,t)
            if y<1.5:b(x+.978*sin(t),MID+y,z+.978*cos(t),.028,.476,.019,'ed7824',0,3,t)
        m.cyl(x+.719*sin(t),MID+3.071,z+.719*cos(t),.044,.089,GUN,6)
    for i in range(5):
        t=i*pi/4
        m.rail((x+1.47*cos(t),MID+.236,z+1.47*sin(t)),(x+1.47*cos(t+pi/4),MID+.236,z+1.47*sin(t+pi/4)),1)
    return m


def auxiliaries():
    m=Plant('Auxiliaries');a=m.axle;b=m.b
    y=1.53
    for x,z,w in [(-6.68,1.795,2.15),(-5.334,-2.362,3.51),(1.935,2.094,2.079),(1.235,-1.07,2.88)]:
        m.skid(x,.24,z,w+.599,2.357)
        a(x,w,.838,IRON,y,z)
        for i in [-1,1]:
            xx=x+i*w*.266
            a(xx,w*.406,.977,STEEL,y,z,12)
            a(xx+w*.12,.066,.998,GUN,y,z,12)
            a(xx-w*.13,.102,1.024,PANEL,y,z,12)
            m.plate(xx,y,z+.802,w*.392,1.667,.531,PANEL,.121)
            m.plate(xx,y,z+1.08,w*.289,1.369,.106,STEEL)
            b(xx,y+.133,z+1.145,w*.158,.545,.064,IRON)
            b(xx,y+.124,z+1.186,w*.132,.451,.023,PANEL,0,9)
            b(xx,y-.421,z+1.133,w*.186,.063,.042,BLACK)
            b(xx,y+.861,z+.54,w*.273,.267,.81,GUN,.055)
            b(xx,y+1.009,z+.54,w*.19,.044,.48,ICE if x<-6 else STEEL,.01,7)
            b(xx-.29,y,z+1.138,.035,1.215,.023,BRASS)
        for dx,r,col in [(0,.838,PANEL),(.062,.668,GUN),(.142,.469,STEEL),(.202,.314,BLACK)]:a(x+w*.5+dx,.123,r,col,y,z,16)
    # Return main from the cooling pump back into the lower condenser.
    points=[(-5.45,y,1.795),(-4.99,y,1.795)]+[(-4.99+.492*sin(i*pi/14),y,1.303+.492*cos(i*pi/14)) for i in range(1,8)]
    m.pipe(points+[(-4.498,y,-2.33)],.181,STEEL,12)
    for z in [1.257,.384,-.756]:m.rod((-4.498,y,z),(-4.498,y,z+.128),.227,IRON,12)
    m.rod((-7.225,y+.246,2.956),(-7.225,y+.246,3.022),.139,ICE,16,3)
    m.skid(-1.483,.24,.84,4.51,2.619)
    for j in range(5):
        x=-3.02+j*.813;h=1.27+(j%3)*.285
        b(x,h*.5+.551,.766,.784,h,2.094,GUN,.104)
        m.plate(x,h*.5+.551,1.82,.743,h-.043,.214,PANEL if j!=2 else SILVER)
        b(x,h*.5+.595,1.957,.476,h*.639,.067,IRON)
        b(x,h*.5+.574,1.997,.351,h*.494,.026,SILVER,0,7)
        b(x-.303,h*.5+.586,1.968,.041,h*.858,.035,BRASS)
        for dy in [.341,.46,.598]:b(x+.081,h*.5+dy,2.024,.063,.028,.019,'998560',0,3)
        b(x,h+.572,.566,.598,.143,1.145,STEEL,.064)
        b(x,h+.659,.566,.417,.052,.847,WHITE,0,7)
    for x in [-10.31,-8.115,-3.574,-1.247,3.177,9.133]:
        m.cyl(x,1.934,-2.686,.156,3.395,GUN)
        for y in [.621,1.837,2.961]:m.cyl(x,y,-2.686,.224,.165,STEEL)
    # Recessed maintenance portal and two separate jamb cabinets.
    x=6.159
    b(x,1.538,-.191,2.541,2.631,.575,GUN,.157)
    m.plate(x,1.547,.13,1.53,2.42,.353,IRON,.265)
    m.plate(x,1.548,.318,1.289,2.31,.08,BLACK,.229)
    b(x,1.554,.367,.024,2.185,.023,IRON)
    b(x,2.842,.374,.672,.085,.079,'c7a967',0,3)
    for side in [-1,1]:
        xx=x+.993*side
        m.plate(xx,1.481,.661,.493,1.899,1.14,PANEL)
        b(xx,1.97,1.255,.389,.336,.048,PANEL,0,9)
        b(xx,2.466,.671,.461,.077,1.113,BRASS,.061,5)
        b(x+.648*side,1.667,.39,.036,1.165,.052,'a9ada8',0,3)
        m.rail((x+.736*side,.275,2.178),(x+.736*side,.617,.751),2)
    for i in range(4):
        b(x,.24+.109*i,1.927-.361*i,1.406,.117,.371,GUN)
        b(x,.306+.109*i,2.054-.361*i,1.293,.016,.056,BRASS)
    for xx in [-12.23,-10.85,8.319,9.743]:
        b(xx,1.537,-1.61,1.325,2.569,1.277,GUN,.084)
        m.plate(xx,1.535,-.918,1.252,2.423,.133,PANEL)
        b(xx,1.536,-.825,.883,1.681,.041,PANEL,0,7)
    return m


def fan():
    m=Plant('Exhaust')
    m.cyl(0,0,0,.174,.187,IRON)
    for i in range(8):
        t=i*TAU/8
        m.b(.327*sin(t),0,.327*cos(t),.128,.062,.337,STEEL,.041,0,t+.32)
    return m


def fittings():
    m=Plant('ServiceLines');b=m.b;a=m.axle
    # Bypass valves, clamps and external heat exchanger modules.
    for x in [-5.42,-3.18,-.27,4.25]:
        m.plate(x,4.594,2.014,.568,.408,.39,GUN)
        m.plate(x,4.627,2.219,.454,.246,.044,PANEL)
        b(x,4.658,2.244,.292,.076,.025,IRON)
        for side in [-1,1]:b(x+.141*side,4.541,2.247,.041,.035,.032,BRASS)
        b(x,4.365,2.032,.69,.104,.642,IRON,.051)
    for x in [-6.2,-5.44,3.92]:
        b(x,4.952,1.623,.581,1.06,.597,PANEL,.069)
        m.plate(x,4.972,1.937,.524,.746,.156,STEEL)
        b(x,4.99,2.026,.362,.455,.023,SILVER,0,7)
        b(x,5.291,2.03,.267,.026,.019,BRASS)
    for i in range(4):
        z=-.235+.321*i;y=6.782+.129*sin(i*pi/3)
        a(4.39,1.968,.075,PANEL,y,z,10)
        for x in [3.637,4.466,5.226]:a(x,.133,.104,IRON,y,z,10)
        m.pipe([(5.34,y,z),(5.51,y,z),(5.638,y-.054,z),(5.701,y-.215,z),(5.701,MID+.34,z)],.074,STEEL)
    for x in [-4.751,-3.407,-2.016,-.536,3.932]:
        z=1.768 if x<-1 else 1.459
        for dy in [-.712,.536]:
            m.plate(x,AXIS+dy,z,.382,.21,.195,GUN,.037)
            b(x,AXIS+dy,z+.111,.199,.086,.031,PANEL)
            b(x-.077,AXIS+dy,z+.133,.048,.058,.021,BRASS)
    # Compressed air tanks and hydraulic lines between the engine and racks.
    for z in [-2.12,-.916]:
        a(1.98,3.539,.93,GUN,5.37,z)
        for j in range(7):
            x=.394+j*.504
            a(x,.216,1.027,PANEL,5.37,z)
            a(x-.07,.034,1.05,SILVER,5.37,z)
            m.cyl(x,6.478,z,.119,.291,GUN,8)
        for i in [0,1,2]:a(2.14,3.482,.083,STEEL,6.566,z-.163+i*.161,10)
    for x in [-9.86,-7.33,-4.66,-.37,2.15,5.77,8.49]:
        for y,z in [(3.324,-.412),(7.782,-2.706)]:
            b(x,y+.099,z,1.308,.174,.525,IRON,.08)
            b(x,y,z+.191,1.107,.055,.164,'b1b9bd',0,3)
            for dx in [-.486,.486]:b(x+dx,y+.235,z,.043,.34,.052,PANEL)
    for x in [-12.778,-10.644,-3.24,-.144,4.703,9.756]:
        for z in [-1.51,-1.34]:
            m.cyl(x,1.945,z,.062,3.41,PANEL)
            for y in [.74,2.133,3.028]:m.cyl(x,y,z,.089,.111,STEEL)
    for x in [-8.12,-6.01,-.027,3.49,7.573]:
        for j in range(2):
            m.rod((x-.481,.366,-.167-j*.216),(x-.481,.366,.756-j*.216),.068,GUN)
    # Coupled utility bus on the wall behind the service gap.
    for y,z,x0,x1 in [(3.302,-2.84,-13.682,10.927),(7.75,-4.07,-10.247,10.841),(11.821,-2.181,-13.7,10.812)]:
        for j in range(3):a((x0+x1)*.5,x1-x0,.066,IRON if j%2 else PANEL,y-.163*j,z,8)
        for j in range(11):b(x0+.411+j*(x1-x0)/11,y-.16,z,.149,.53,.189,GUN,.03)
    for x in [-7.256,-6.11,1.389,2.489]:
        for dy in [1.088,1.927]:
            m.plate(x,dy,3.193 if x>0 else 2.868,.29,.114,.089,GUN,.02)
    # Three canisters just inside the cutaway jambs.
    for x in [-13.58,9.55,10.146]:
        m.cyl(x,1.091,2.29,.274,1.701,GUN)
        for y in [.414,1.542,1.935]:m.cyl(x,y,2.29,.307,.132,PANEL)
        m.cyl(x,2.046,2.29,.119,.183,BRASS)
    return m


if __name__=='__main__':
    save('power_deck.glb',[hall(),switch_room(),battery(),turbine(),rotor(),reactor(),auxiliaries(),fan(),fittings()])
