"""Sector 07 forward facilities, in metres. Run alongside mesh.py with NumPy."""
from math import sin, cos, pi
import random
import numpy as np
from mesh import Model, save, unit, TAU

ink = '101824'
navy = '12325b'
blue = '244c74'
trim = '6583a1'
ivory = 'b7c6cd'
slate = '384758'
ice = '82e6ff'
heat = 'ff942e'


class Outpost(Model):
    def panel(self, x, y, z, w, h, d, color=navy, bevel=.07, tex=0):
        self.box((x,y,z), (w,h,d), color, tex, bevel)

    def beam(self, a, b, r=.04, color=trim):
        self.rod(a,b,r,color,6)

    def pad(self, w=3.88, d=3.88):
        self.panel(0,.1,0,w,.21,d,ink,.26)
        self.panel(0,.238,0,w-.12,.095,d-.12,slate,.21,1)
        for side in (-1,1):
            for end in (-1,1):
                x,z = side*(w/2-.24),end*(d/2-.29)
                self.panel(x,.25,z,.36,.37,.52,ink)
                self.panel(x,.45,z,.28,.06,.37,ivory)
                self.panel(x,.36,z+end*.266,.19,.055,.021,ice,0,3)
        self.sign((0,.289,d/2-.17),w*.44,.13,5,True)

    def hall(self,x,z,w,d,h):
        p=self.panel
        p(x,h/2+.14,z,w,h-.28,d,navy,.18,1)
        for y,width,col in [(.44,.22,slate),(h-.28,.34,ink),(h,.11,trim),(h+.09,.13,blue)]:
            p(x,y,z,w+.11,width,d+.11,col,.17)
        p(x,h+.18,z,w-.24,.075,d-.23,navy,.09,1)
        for side in (-1,1):
            for i in range(3):
                a=x+side*(w/2+.02)
                b=z+(i-1)*d*.28
                p(a,h-.26,b,.12,.16,d*.23,ice if i==1 else trim,.01,3 if i==1 else 0)
                p(a,.6+(h-1.3)*.5,b,.14,h-1.18,d*.25,blue,.026)
            for end in (-1,1):
                a=x+side*(w/2-.14)
                b=z+end*(d/2-.09)
                p(a,(h+.23)*.5,b,.22,h-.16,.3,ink)
                p(a,(h+.43)*.5,b,.14,h-.67,.34,ivory,.03)
                p(a,h-.32,b,.18,.17,.36,blue,.04)
            a=x+side*(w/2+.099)
            self.sign((a,h*.52,z),d*.28,(h-1.18)*.72,7,False,side*pi/2)
            for end in (-1,1):
                b=z+end*d*.328
                p(a,.62,b,.104,.115,d*.13,trim,.01)
                p(a,h-.86,b,.104,.06,d*.13,ink,.01)
        self.sign((x,h*.47,z-d/2-.009),w*.58,h*.46,7,False,pi)

    def gate(self,x,z,w,h):
        p=self.panel
        p(x,.28+h*.5,z,w,h,.17,ink)
        for i in range(6):
            p(x,.28+(i+.5)*h/6,z+.101,w-.19,h/6-.024,.055,slate,.006)
        p(x,h+.34,z+.11,w+.3,.23,.44,blue)
        p(x,h+.3,z+.34,w-.12,.055,.026,ice,0,3)
        for side in (-1,1):
            a=x+side*(w/2-.015)
            p(a,h/2+.25,z+.1,.17,h+.1,.24,navy)
            p(a,.78,z+.23,.048,.74,.03,heat,0,3)

    def mast(self,x,y,z,h):
        self.cyl(x,y+.12,z,.175,.24,ink,10)
        self.beam((x,y,z),(x,y+h,z),.039,trim)
        self.cyl(x,y+h-.02,z,.065,.095,heat,8,3)
        for dx in [-.12,.12]:
            self.panel(x+dx,y+.48*h,z,.071,h*.58,.13,ivory,.012)
            self.beam((x+dx,y+.23*h,z),(x,y+.23*h,z))

    def vent(self,x,y,z,w,d):
        self.panel(x,y+.065,z,w,.13,d,ink,.045)
        self.sign((x,y+.132,z),w-.08,d-.09,11,True)

    def dish(self,x,y,z,r):
        # Offset parabolic receiver: double skin, radial stays and feed horn.
        center=np.array([x,y,z]); normal=unit(np.array([-.58,.91,.53]))
        u=unit(np.cross([0,1,0],normal));v=np.cross(normal,u)
        def point(i,k):
            a=i*TAU/16
            return center+r*(k*(u*cos(a)+v*sin(a))+.43*k*k*normal)
        tip=center+normal*r*1.06
        for i in range(16):
            for lo,hi in [(.11,.6),(.6,1)]:
                q=[point(i,lo),point(i,hi),point(i+1,hi),point(i+1,lo)]
                self.face(q,ivory if i not in [1,2,9,10] else blue)
                self.face([a-normal*.014 for a in reversed(q)],slate)
            self.beam(point(i,1),point(i+1,1),.033,ink)
            if i%4==0:
                self.beam(point(i,1),tip,.016,slate)
                self.beam(center,point(i,1),.02,trim)
        self.rod(tip-normal*.2,tip,.069,ink)
        self.rod(tip,tip+normal*.064,.056,ice,8,3)
        self.rod(center-normal*.2,center+normal*.1,.14,navy)


def reception():
    m=Outpost('recruitment_center');p=m.panel
    m.pad(5.88);m.hall(.6,-.21,3.75,2.55,2.17)
    # Tall communications spine and a staggered street-level reception desk.
    m.hall(-1.86,-.11,1.39,2.98,3.07)
    p(-1.85,3.31,-.21,1.28,.13,2.54,ink,.14)
    m.cyl(-1.85,3.59,-.14,.29,.51,trim)
    m.cyl(-1.85,3.52,-.14,.34,.108,ice,12,3)
    m.dish(-1.85,3.94,-.14,.866)
    m.mast(-1.48,3.32,-1.1,1.58)
    m.sign((-1.86,1.94,1.403),.782,1.13,6)
    for z in (-1.25,1.03):
        m.beam((-2.592,.44,z),(-2.592,2.53,z),.041,slate)
        for y in (.57,1.67,2.4):p(-2.602,y,z,.104,.071,.135,trim,.025)
    for x in (-.95,1.11):
        for z in (-.97,.44):m.cyl(x,2.56,z,.052,.09,slate,6)
    for i in range(6):p(-.29+i*.333,2.18,1.48,.023,.038,.701,trim,.004)
    for i in (-1,1):
        p(.55+i*1.48,2.183,1.427,.39,.052,.698,slate,.013)
        p(.55+i*1.48,2.219,1.561,.31,.028,.091,heat,.01)
    for i in range(4):p(-1.86,.67+i*.11,1.401,.81,.056,.054,trim)
    for j in range(2):m.vent(1.89,2.39,-.7+1.02*j,.79,.89)
    p(.09,2.43,-.27,2.32,.23,1.81,blue,.16)
    # split chevrons: read as a recruitment rank from the RTS camera
    for z in [-.77,-.28,.21]:
        for side in [-1,1]:
            m.box((.09+side*.385,2.56,z),(.89,.038,.181),ivory,0,.02,-side*.39)
    p(.55,1.2,1.082,3.29,1.42,.19,ink)
    for side in [-1,1]:
        p(.55+side*.39,1.12,1.2,.736,1.52,.07,slate)
        p(.55+side*.391,1.43,1.25,.512,.42,.067,'5088b2')
        p(.55+side*.85,1.06,1.28,.085,1.52,.16,ice,.028,3)
        p(.55+side*1.31,1.1,1.18,.634,1.56,.123,blue)
        p(.55+side*1.31,1.34,1.27,.44,.48,.103,ink)
        for j in range(3):p(.55+side*1.31,1.27+.079*j,1.33,.27-.04*j,.03,.02,ice,0,3)
        m.beam((.55+side*1.41,1.55,1.19),(.55+side*1.41,1.98,1.78),.043,ivory)
    p(.55,2,1.37,3.51,.19,.89,navy,.13)
    p(.55,2.12,1.45,3.54,.09,.78,ivory,.105)
    p(.55,1.96,1.816,2.68,.054,.024,ice,0,3)
    for i in range(3):p(.55,.307+.06*i,1.67-.149*i,2.09-.089*i,.102,.274,trim,.026)
    return m


def barracks():
    m=Outpost('barracks');m.pad(5.88,5.88);m.hall(0,-.25,4.91,4.36,2.07)
    for x in (-1.17,1.17):
        m.gate(x,1.95,1.78,1.41)
        m.panel(x,2.45,-.24,2.15,.45,4.07,blue,.29)
        for z in [-1.65,-.8,.06,.66,1.63]:m.panel(x,2.65,z,2.18,.16,.172,trim,.067)
        m.vent(x,2.68,-.41,1.51,1.39)
    m.hall(-1.59,-1.64,1.66,1.53,3.42);m.mast(-1.66,3.65,-1.72,1.16)
    m.sign((1.14,2.682,1.145),1.4,.756,6,True)
    for x in (-1.17,1.17):
        for j in (-1,1):m.panel(x+j*.67,.297,2.479,.058,.025,.651,ivory,.012)
        m.sign((x,.3,2.478),.88,.198,5,True)
    return m


def works(heavy):
    m=Outpost('factory' if heavy else 'manufactory');p=m.panel
    m.pad(5.88 if heavy else 3.88);x=-.85 if heavy else -.6;w=3.48 if heavy else 2.04
    m.hall(x,-.17,w,2.85,2.3 if heavy else 1.97);m.gate(x,1.29,w-.46,1.48 if heavy else 1.22)
    y=2.54 if heavy else 2.21
    if heavy:
        for i in range(3):m.vent(x,y,-1+i*.831,w-.44,.673)
    else:
        for i in (-1,1):
            z=-.17+i*.642
            m.cyl(x,y+.08,z,.591,.193,slate)
            m.cyl(x,y+.211,z,.47,.11,ink)
            for j in range(6):m.box((x,y+.286,z),(.89,.043,.063),trim,0,.015,j*pi/6)
            m.cyl(x,y+.31,z,.145,.107,heat,8)
        for a in (-1.45,.23):p(a,y+.172,-.16,.085,.187,2.49,ivory)
    a=1.84 if heavy else 1.07
    for i,z in enumerate([-1.02,.21]):
        h=3.83-.74*i if heavy else 1.93-.275*i
        r=.58 if heavy else .46
        for j,col in enumerate([slate,blue,ink,trim,heat,navy]):
            m.cyl(a,.29+(h-.29)*(j+.5)/6,z,r*(1-.072*j),(h-.29)/6,col)
        m.cyl(a,h,z,r*.78,.163,slate);m.cyl(a,h+.086,z,r*.57,.02,ink)
        m.beam((a,1.34,z),(x,1.34,z),.16,trim)
    for i in range(3):p(a,.57+.19*i,1.23,r*2,.14,.741,heat if i==1 else blue)
    if heavy:
        for b in [-2.32,.64]:p(b,2.23,.89,.197,1.81,.31,ink)
        p(x,3.21,.89,3.31,.33,.4,heat);m.sign((x,3.21,1.099),2.99,.22,5)
        p(x-.55,3.24,.89,.49,.52,.53,slate)
        for i in range(5):p(x+1.34,2.73+i*.112,1.104,.287,.042,.08,trim,.01)
        m.beam((x-.55,3.18,1.163),(x-.55,2.645,1.163),.027,ink)
        p(x-.55,2.66,1.163,.196,.12,.171,heat)
    return m


def compact(name):
    m=Outpost(name);p=m.panel;m.pad()
    if name=='hangar':
        for y,r,h,c in [(.49,1.62,.52,navy),(.77,1.71,.1,trim),(.879,1.78,.15,blue),(.97,1.58,.055,ink)]:m.cyl(0,y,0,r,h,c,12)
        m.sign((0,1.002,0),2.18,2.18,4,True)
        for x in (-1.45,1.45):
            for z in (-1.45,1.45):
                p(x,.64,z,.38,.78,.47,navy);p(x,1.07,z,.28,.088,.38,ice,.02,3)
        m.mast(-1.55,1.13,-1.52,1.73)
    elif name=='power_station':
        m.hall(0,-1.04,3.21,1.22,2.16)
        for x in (-.84,.84):
            m.cyl(x,1.35,.58,.68,2.08,blue,10)
            for j in range(6):m.cyl(x,.65+j*.29,.58,.71,.122,slate if j%2 else ink,10)
            for y,r,h,c in [(2.21,.72,.21,ivory),(2.44,.56,.25,ice),(2.64,.66,.17,navy),(2.76,.51,.12,ink)]:m.cyl(x,y,.58,r,h,c,10,3 if c==ice else 0)
            m.beam((x,2.78,.58),(x,3.07,.58),.09);m.beam((x,3.07,.58),(x,3.07,-1),.08,heat);m.beam((x,3.07,-1),(x,2.34,-1),.08)
    elif name=='dormitory':
        for j in range(2):
            z=-.83+1.58*j;h=2.95-1.18*j
            m.hall(0,z,3.2,1.41,h)
            for x in [-1,-.34,.34,1]:
                p(x,h-.55,z+.726,.53,.5,.088,ink)
                p(x,h-.55,z+.778,.419,.27,.028,'ffca76',.007,3)
                p(x,h-.55,z+.806,.038,.29,.046,ink,.011)
            p(0,h+.257,z,2.79,.082,1.12,blue,.076,1)
            for a in (-1.29,1.29):p(a,h+.328,z,.117,.068,.98,trim)
        for x in (-1.28,-.44,.44,1.28):m.beam((x,2.086,1.278),(x,2.348,1.278),.025)
        m.beam((-1.28,2.348,1.278),(1.28,2.348,1.278),.026,ivory)
        m.vent(.72,3.26,-.82,1.058,.78);m.sign((-.78,3.254,-.81),1,.95,6,True)
    else:
        m.hall(0,-.79,3.22,1.68,2.13);m.vent(.77,2.364,-.81,1.26,1.27)
        for x in [-1.39,1.39]:p(x,1.36,1.117,.162,2.19,.2,blue)
        p(0,2.32,1.117,3.147,.267,.33,heat);m.sign((0,2.31,1.29),2.72,.2,5)
        for j in range(3):
            for y in range([2,1,1][j]):
                x=j-1;z=.71+.21*j;p(x,.63+y*.716,z,.939,.7,1.175,[navy,trim,'97583c'][j]);m.sign((x,.63+y*.716,z+.59),.78,.563,14)
                for a in [-.32,.32]:p(x+a,.986+y*.716,z,.059,.041,1.129,ivory)
    return m


def fault():
    """A blast fan. Glowing mineral cleavage only on broken edges, never a pickup."""
    m=Model('Fault');rng=random.Random(711)
    for j in range(19):
        a=j*2.4;r=rng.uniform(.115,.294);height=rng.uniform(.78,2.12)
        if j<3:r=.39-j*.045;height=3.62-.52*j
        axis=unit(np.array([cos(a)*.8,.8 if j>2 else 1.6,sin(a)*.86]))
        start=np.array([cos(a)*.48,-.18,sin(a)*.49]);end=start+axis*height
        u=unit(np.cross(axis,[0,0,1]));v=np.cross(axis,u)
        ring=[r*(cos(i*TAU/5)*u+sin(i*TAU/5)*v) for i in range(5)]
        for i in range(5):
            p,q=ring[i-1],ring[i];b=end-axis*(height*.28)
            m.face([start+p,start+q,b+q*.72,b+p*.72],['151321','211e28','383037','100f18','29222d'][i])
            m.face([b+p*.72,b+q*.72,end], 'ff4826' if i in [2,4] and j%2 else '372633')
            if i==1 or (i==4 and j%3==0):
                m.face([start+p*1.014,start+(p*.48+q*.52)*1.025,b+p*.74],'ff4623',3)
    for j in range(24):
        a=j*2.4;t=rng.uniform(.24,1.38);r=rng.uniform(.07,.26)
        m.box((cos(a)*t,r*.22,sin(a)*t),(r*1.45,r,r*2),'3b3535',2,.035,a)
    return m


if __name__=='__main__':
    save('outposts.glb',[reception(),barracks(),works(True),works(False),
         *(compact(n) for n in ['hangar','power_station','dormitory','trading_post']),fault()])
