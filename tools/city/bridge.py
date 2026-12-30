"""Generate the bridge's rigid 3D assemblies in metres. Run with numpy from repo root."""
from math import pi, sin, cos
from random import Random
import numpy as np
from mesh import Model, save, TAU

INK, DARK, PLATE, EDGE = '181d23', '343940', '60666c', '929699'
ENAMEL, WHITE, GOLD = 'bcbfbe', 'e5e6e2', 'eebf44'
GLASS, LAMP, LIGHT = '23313a', 'effcff', 'b9dee9'


class Set(Model):
    def box_at(self,x,y,z,w,h,d,c=PLATE,b=.0,tex=0,angle=0.):
        self.box((x,y,z),(w,h,d),c,tex,b,angle)

    def brace(self,a,b,r=.024,c=PLATE):
        self.rod(a,b,r,c,8)

    def bezel(self,x,y,z,w,h,d,c,cut=.06):
        # Clipped corners in the vertical plane, e.g. hatchways and monitor cases.
        k=min(cut,w*.4,h*.4)
        u,v=w/2,h/2
        section=[(-u+k,-v),(u-k,-v),(u,-v+k),(u,v-k),(u-k,v),(-u+k,v),(-u,v-k),(-u,-v+k)]
        a,b=[[(x+i,y+j,z+t) for i,j in section] for t in (-d/2,d/2)]
        self.face(a[::-1],c);self.face(b,c)
        for i in range(8):self.face([a[i-1],a[i],b[i],b[i-1]],c,fade=.78)

    def bolt(self,x,y,z,r=.018):
        self.rod((x,y,z),(x,y,z+.011),r,INK,6)
        self.rod((x,y,z+.011),(x,y,z+.015),r*.57,EDGE,6)

    def panel(self,x,y,z,w,h,c=ENAMEL):
        self.bezel(x,y,z,w,h,.045,c,.045)
        for side in [-1,1]:
            for top in [-1,1]:self.bolt(x+side*(w*.5-.064),y+top*(h*.5-.057),z+.023,.012)

    def rail(self,x1,x2,z,y,segments):
        b=self.box_at
        for i in range(segments+1):
            x=x1+(x2-x1)*i/segments
            b(x,y+.44,z,.06,.88,.074,DARK)
            b(x,y+.08,z,.12,.16,.15,PLATE)
            b(x,y+.843,z,.073,.063,.092,GOLD if i%3==0 else EDGE)
        for j in [.31,.585,.9]:self.brace((x1,y+j,z),(x2,y+j,z),.036 if j==.9 else .018,EDGE if j==.9 else DARK)


def architecture():
    m=Set('Shell');b=m.box_at
    b(0,-.17,0,18,.28,14,INK)
    for i in range(-6,7):
        for j in range(-3,5):
            x,z=i*1.28,j*1.28
            b(x,-.028,z,1.265,.051,1.26,'4c5054' if (i+j)%3 else '50545a',.035)
            for dx in [-.55,.55]:
                b(x+dx,.001,z+.55,.04,.005,.04,INK,.008)
            if (i+j)%4==0:b(x,.002,z-.57,.36,.008,.014,EDGE)
    for x in [-2.62,1.76]:
        for dx,w,c in [(0,.068,EDGE),(.052,.022,DARK),(-.12,.021,ENAMEL)]:b(x+dx,.005,1.7,w,.009,6.5,c)
        for j in range(20):b(x-.22,.007,-1.4+j*.323,.108,.009,.032,GOLD if j%4==0 else EDGE,.0,0,-.57)
    for x in [-2.01,1.09]:
        for j in range(4):
            z=.67+j*.97
            b(x,.013,z,.41,.028,.93,DARK,.02)
            b(x,.029,z,.368,.013,.895,'b0b3b2',.01,7)
    # Raised command gallery and broad window cills.
    b(0,.392,-3.01,16,.78,2.68,DARK,.07)
    for i in range(-7,8):
        x=i*1.025
        b(x,.79,-3,1.012,.055,2.59,PLATE,.023)
        b(x,.37,-1.64,1,.64,.11,PLATE,.024)
        m.panel(x,.38,-1.568,.927,.56,'494f54')
        b(x,.662,-1.559,.79,.052,.044,INK)
        if i%3==0:b(x+.2,.667,-1.53,.14,.025,.016,LAMP,0,3)
    b(0,.78,-1.605,16,.093,.147,INK)
    b(0,.812,-1.521,16,.024,.018,EDGE)
    m.rail(-4.1,2.98,-1.66,.815,7);m.rail(5.24,7.8,-1.66,.815,3)
    for i in range(-7,8):
        x=i*1.14
        b(x,1.112,-4.17,1.123,.68,.27,ENAMEL,.046)
        b(x,1.485,-4.13,1.134,.08,.37,EDGE)
        b(x,1.425,-4.01,1.116,.03,.015,GOLD)
        m.panel(x,1.116,-4.01,.992,.487)
    for x in [-7,-4.2,-1.12,1.53,4.88,7.96]:
        for offset,r,c in [(0,.146,EDGE),(.021,.12,WHITE),(.06,.062,ENAMEL)]:
            m.brace((x,1.51,-4.12+offset),(x*1.085,4.12,-4.54+offset),r,c)
        for y in (1.58,3.86):b(x*(1+.09*(y-1.5)/2.5),y,-4.1-(y-1.5)*.17,.412,.26,.355,ENAMEL,.068)
    # Ceiling panels, service ducts, vents and recessed strip lighting.
    b(0,4.21,0,18,.24,14,DARK)
    for i in range(-6,7):
        x=1.34*i
        for j in range(-3,4):
            b(x,4.033,j*1.64,1.319,.12,1.62,'a4a7a8',.065)
            if i%3==0:b(x,3.96,j*1.64,1.085,.045,.8,PLATE,.045,7)
        b(x,3.968,-4.41,1.329,.34,.61,ENAMEL,.06)
        b(x,3.784,-4.21,1.32,.049,.1,WHITE)
        b(x,3.842,-4.061,1.294,.082,.096,DARK)
        for dx in [-.59,.59]:m.bolt(x+dx,3.952,-4.097)
    for x in [-4.72,-.625,3.45]:
        b(x,3.93,-1.41,.636,.285,7.18,EDGE,.11)
        b(x,3.766,-1.41,.431,.067,7.14,INK,.046)
        for z in [-3.66,-1.52,.62]:
            b(x,3.718,z,.135,.033,1.86,LAMP,.02,3)
            for dx in [-.146,.146]:b(x+dx,3.724,z,.02,.024,1.95,EDGE)
        b(x,3.74,-3.93,.69,.72,.688,ENAMEL,.087)
        m.panel(x,3.73,-3.56,.54,.49,EDGE)
    for side in [-1,1]:
        x=7.37*side
        b(x,2.1,0,.33,4.2,12,PLATE)
        for j in range(-3,4):b(x-.2*side,1.97,j*1.46,.12,3.74,1.39,EDGE,.04)
    # Stair stringers and handrails on the right.
    for j in range(6):
        h=.136*(j+1);z=.20-j*.335
        b(4.11,h/2,z,2.14,h,.35,DARK,.018)
        b(4.11,h,z,2.13,.032,.358,PLATE)
        b(4.11,h+.009,z+.173,2.09,.028,.028,EDGE)
        for dx in [-.88,.88]:b(4.11+dx,h+.021,z+.112,.175,.011,.088,GOLD)
    for x in [3.,5.22]:
        m.brace((x,.084,.39),(x,.83,-1.6),.113,EDGE)
        for j in range(3):
            z=.29-j*.96;y=.07+j*.378
            b(x,y+.45,z,.092,.94,.098,DARK,.026)
            b(x,y+.10,z,.19,.25,.21,EDGE,.03)
            b(x,y+.2,z,.203,.056,.223,GOLD,.027)
        m.brace((x,1.01,.31),(x,1.72,-1.66),.047,ENAMEL)
        m.brace((x,.57,.31),(x,1.28,-1.66),.026,DARK)
    # Recessed technical hatches, spine markings, and return lips.
    for x in [-1.98,2.83]:
        for j in range(14):
            b(x,.037,-.86+j*.325,.17,.018,.084,EDGE if j%4 else GOLD,.012,0,.32)
    for x in [-2.64,1.73]:
        for z in [-.87,.14,1.15,2.16,3.17]:
            b(x,.024,z,.197,.04,.26,PLATE,.028)
            b(x,.05,z,.128,.018,.163,INK,.018)
            for k in [-1,1]:b(x+k*.036,.065,z,.021,.012,.093,EDGE)
    return m


def hatch():
    m=Set('Bulkhead');b=m.box_at
    x=-3.79;z=-.71
    b(-5.54,1.96,z-1.08,5.65,3.94,2.04,EDGE,.18)
    for i in range(-3,2):m.panel(x+i*.84,1.93,z-.028,.825,3.71,ENAMEL)
    for width,h,depth,c in [(2.325,3.57,.08,WHITE),(2.217,3.46,.158,PLATE),(2.06,3.31,.243,INK),(1.88,3.18,.269,EDGE),(1.765,3.041,.287,DARK),(1.667,2.967,.303,'a6a7a3')]:
        m.bezel(x,h/2+.027,z+depth,width,h,.099,c,.328)
    for side in [-1,1]:
        a=x+side*.993
        b(a,1.253,z+.321,.141,2.104,.149,ENAMEL,.024)
        b(a,1.254,z+.398,.073,1.61,.019,PLATE)
        b(a,1.32,z+.42,.043,.654,.041,WHITE,.017)
        for y in [.36,.58,2.02,2.19,2.44,2.73]:m.bolt(a,y,z+.402,.021)
        for j in range(7):b(x+side*.651,.45+j*.039,z+.361,.139,.018,.012,DARK)
        b(x+side*.55,1.99,z+.357,.212,.033,.012,GOLD)
    path=[(-.11,.18),(-.11,1.19),(-.47,1.53),(-.47,1.8),(-.78,1.8)]
    for side in [1,-1]:
        for (a,h),(c,k) in zip(path,path[1:]):m.brace((x+a*side,h,z+.358),(x+c*side,k,z+.358),.011,PLATE)
    m.bezel(x,3.112,z+.318,1.38,.272,.32,DARK,.097)
    m.bezel(x,3.12,z+.485,1.221,.17,.044,PLATE,.06)
    b(x,2.952,z+.401,.985,.037,.129,LAMP,.012,3)
    for j in range(3):b(x-.505+j*.093,3.12,z+.515,.064,.08,.02,GOLD)
    b(x+.949,.671,z+.437,.393,1.288,.282,PLATE,.045)
    m.bezel(x+.949,1.33,z+.506,.39,.417,.335,ENAMEL)
    m.bezel(x+.949,1.33,z+.686,.3,.305,.036,INK)
    b(x+.949,1.36,z+.711,.168,.119,.023,GLASS,0,0)
    for j in range(4):b(x+.949,1.32+j*.026,z+.727,.108-j*.012,.009,.01,LIGHT,0,3)
    b(x,.027,z+.49,2.31,.05,.546,DARK,.057)
    for i in range(11):b(x-.78+.156*i,.055,z+.509,.083,.013,.245,GOLD,.012,0,.4)
    return m


def table():
    m=Set('Plotter');b=m.box_at
    # Local origin at the base. The emitter, hologram and label share its transform.
    b(0,.033,0,3.135,.066,2.16,DARK,.397)
    b(0,.075,0,2.987,.042,2.029,EDGE,.35)
    b(0,.132,0,2.944,.079,1.936,INK,.31)
    b(0,.511,0,2.423,.841,1.535,DARK,.27)
    for s in [-1,1]:
        for t in [-1,1]:
            x=1.185*s;z=.714*t
            b(x,.53,z,.307,.827,.355,EDGE,.066)
            b(x,.224,z,.395,.129,.471,PLATE,.065)
            b(x,.852,z,.387,.131,.434,INK,.045)
            b(x,.765,z,.32,.044,.378,GOLD,.037)
            b(x,.44,z+.181*t,.14,.303,.022,DARK)
            m.bolt(x,.566,z+.197*t)
        for j in range(8):b(s*(.566+j*.068),.566,.783,.04,.427,.052,INK)
        b(1.208*s,.55,0,.065,.431,.72,PLATE,.019)
        b(1.244*s,.55,0,.047,.395,.682,'a4a6ac',.017,7)
        b(1.265*s,.259,0,.069,.05,.696,WHITE,.021,3)
    m.bezel(0,.525,.788,.931,.487,.045,INK)
    m.panel(0,.516,.821,.801,.361,DARK)
    b(0,.545,.861,.221,.038,.016,LAMP,0,3)
    outline=[(-1.235,-.949),(-1.51,-.676),(-1.51,.676),(-1.235,.949),(1.235,.949),(1.51,.676),(1.51,-.676),(1.235,-.949)]
    m.loft((0,0,0),[(.83,.881),(.956,1),(1.009,1)],outline,PLATE)
    m.loft((0,0,0),[(.981,1.012),(1.134,1.012),(1.195,.974)],outline,ENAMEL)
    b(0,1.196,0,2.516,.023,1.565,INK,.134)
    b(0,1.212,0,2.428,.022,1.482,EDGE,.097)
    b(0,1.225,0,2.395,.011,1.448,GLASS,.074)
    for s in [-1,1]:
        for j in range(3):
            x=(j-1)*.761
            m.bezel(x,1.056,s*.975,.747,.134,.012,'aeb1ae',.011)
            for k in [-1,1]:m.bolt(x+k*.322,1.056,s*.983,.008)
        b(0,.941,s*.948,2.425,.036,.027,INK)
        for t in [-1,1]:
            b(s*1.23,1.201,t*.729,.22,.016,.034,GOLD)
            b(s*1.307,1.201,t*.677,.035,.016,.128,GOLD)
            b(s*.932,1.237,t*.654,.213,.014,.021,LAMP,0,3)
            b(s*1.378,1.201,t*.41,.142,.016,.245,'898d8e',.012,7)
            for j in range(3):b(s*(1.339+.04*j),1.205,t*.161,.022,.016,.079,LAMP if j==0 else PLATE,0,3 if j==0 else 0)
        for k in range(4):b(s*.338,1.196,.792+k*.037,.129,.017,.014,DARK)
    return m


def display(name):
    m=Set(name);b=m.box_at
    m.bezel(0,0,0,1,.69,.122,DARK,.061)
    m.bezel(0,0,.059,.961,.656,.043,EDGE,.054)
    m.bezel(0,0,.081,.928,.618,.027,INK,.042)
    b(0,0,.098,.872,.542,.015,GLASS)
    for side in [-1,1]:
        b(.468*side,0,.074,.032,.421,.067,PLATE)
        b(.44*side,-.259,.112,.01,.03,.009,LAMP,0,3)
        for y in [-.296,.294]:m.bolt(.411*side,y,.11,.009)
    b(.236,.34,0,.263,.071,.071,PLATE,.01)
    b(.315,-.31,.1,.106,.017,.017,GOLD)
    b(0,0,-.096,.38,.38,.111,INK,.043)
    return m


def consoles():
    m=Set('Stations');b=m.box_at
    for x,z,h in [(2.06,-.63,0),(4.93,-3.22,.817),(6.23,-3.22,.817)]:
        b(x,.055+h,z,1.454,.112,1.034,DARK,.119)
        b(x,.553+h,z,1.253,.923,.924,PLATE,.095)
        m.panel(x,.483+h,z+.472,1.005,.637,EDGE)
        b(x,.968+h,z,1.421,.182,1.103,INK,.109)
        b(x,1.089+h,z+.114,1.489,.175,1.083,ENAMEL,.124)
        b(x,1.19+h,z+.286,1.07,.027,.453,DARK,.042)
        for row in range(4):
            for j in range(13):b(x-.444+j*.074,1.213+h,z+.155+row*.079,.062,.019,.064,EDGE if j%4 else PLATE)
        b(x,1.327+h,z-.21,.218,.35,.241,DARK,.045)
        for i in range(4):b(x-.221+i*.136,.637+h,z+.51,.09,.019,.032,LAMP if i==1 else DARK,0,3 if i==1 else 0)
        for i in range(8):b(x,.296+.026*i+h,z+.51,.491,.012,.028,PLATE)
    for i,(y,d,h,c) in enumerate([(.89,1.65,.16,PLATE),(1.23,1.24,.57,DARK),(1.52,1.03,.072,EDGE),(1.83,.87,.53,PLATE),(2.12,.67,.16,INK)]):m.cyl(.025,y,-2.68,d/2,h,c,12)
    m.brace((-1.06,2.13,-2.68),(1.06,2.13,-2.68),.087,PLATE)
    for i in [-1,0,1]:b(.954*i,2.266,-2.68,.176,.26,.192,INK)
    return m


def skyline():
    m=Set('Foundry');b=m.box_at;r=Random(317)
    for row in range(3):
        z=-17-row*16
        for j in range(-9,10):
            x=j*5.9+r.uniform(-2,2);y=r.uniform(-2.3,1.3)+row*.86
            b(x,y-6,z,5.36,12,4.38,PLATE,.35)
            for k in range(4):
                a=x+r.uniform(-2,2);h=r.uniform(.45,4.95)
                if k%2:
                    m.cyl(a,y+h/2,z,.389,h,EDGE,8);m.cyl(a,y+h,z,.46,.13,DARK,8)
                else:b(a,y+h/2,z,1.019,h,1.117,EDGE,.054)
                m.brace((a,y+h,z),(a,y+h+1.3,z),.046,DARK)
            b(x,y+.24,z+1.75,5.38,.385,.47,DARK)
            for k in range(4):b(x-2+k*1.24,y-1,z+2.28,.9,.45,.23,INK)
    for x,z in [(-10,-21),(7,-24),(21,-29),(-25,-36),(-3,-20),(13,-23)]:
        for side in [-.46,.46]:b(x+side,.0,z,.116,13,.211,DARK)
        for j in range(8):
            y=-1+j
            m.brace((x-.46,y,z),(x+.46,y+.92,z),.056,PLATE)
            b(x,y,z,.98,.072,.17,PLATE)
        b(x,6.12,z,10.5,.21,.472,PLATE)
        m.brace((x-5.22,6.12,z),(x,8.7,z),.041,PLATE)
        m.brace((x+5.22,6.12,z),(x,8.7,z),.041,PLATE)
        b(x,7.1,z,.192,3,.192,DARK)
        b(x+1.12,5.61,z,1.18,1.12,1,EDGE)
    return m


def crane():
    m=Set('Gantry');b=m.box_at
    b(0,0,0,10.6,.35,.539,DARK)
    b(0,.582,0,10.6,.083,.194,EDGE)
    for i in range(21):
        a=i*.5-5.24
        m.brace((a,.047,0),(a+.25,.57,0),.041,DARK)
        m.brace((a+.25,.57,0),(a+.5,.047,0),.041,DARK)
    m.brace((0,.36,0),(0,2.14,0),.079,PLATE)
    for s in [-1,1]:m.brace((0,2.14,0),(s*5.1,.6,0),.031,PLATE)
    b(1.7,-.46,0,1.4,.86,.89,EDGE)
    for dx in [0,.32]:m.brace((-3.6+dx,0,0),(-3.6+dx,-3.4,0),.021,INK)
    b(-3.44,-3.54,0,.548,.29,.36,DARK)
    return m


if __name__=='__main__':
    save('bridge_07.glb',[architecture(),hatch(),table(),consoles(),display('Display'),skyline(),crane()])
