"""Fractured precast blocks, reinforcement, dead street trees and crystal intrusions."""
from mesh import *
random.seed(117)
U=random.uniform
pick=random.choice
parts=[]
def kit(name):
    global M,B,R,C
    M=Model(name);parts.append(M)
    B,R,C=M.box,M.rod,M.cyl
ash=['938877','827669','685e56','534d4b','4c4846','b3a697','776758']
iron='4a3930'
def rock(p,w,h,d,col):
    pts=[]
    for i in range(6):
        a=(i+U(-.22,.22))*TAU/6
        pts.append([w*cos(a),-d*sin(a)])
    M.loft(p,[(0,1),(h*.71,.84),(h,.54)],pts,col,1,U(0,6))
def spill(x,y,z,r,n):
    for i in range(n):
        a=U(0,TAU)
        l=U(0,1)
        h=U(.053,.35)*(1.13-l*.8)
        q=x+cos(a)*r*l
        t=z+sin(a)*r*l*.52
        rock((q,y+max(0,.23-l*.32),t),h*1.27,h,h*.86,pick(ash))
    for i in range(8):
        a=U(-1.2,1.2)
        B((x+U(-r,r),y+U(.067,.21),z+U(-.15,.18)),(U(.158,.96),U(.1,.24),U(.112,.287)),pick(ash),1,.032,a)
def shard(base,tip,w,hot):
    a=np.array(base)
    b=np.array(tip)
    dir=unit(b-a)
    u=unit(np.cross(dir,[0,0,1]))
    v=np.cross(dir,u)
    turn=U(0,1)
    sides=[cos(turn+i*TAU/5)*u+sin(turn+i*TAU/5)*v for i in range(5)]
    crown=[a+(b-a)*U(.51,.86)+s*w*.78 for s in sides]
    root=[a+s*w for s in sides]
    for i in range(5):
        c=pick(['251e24','28242a','44363a','302930','17171b'])
        if hot and i in [0,2,3]: c=pick(['b93819','e5491b','6f231c'])
        M.face([root[i-1],root[i],crown[i],crown[i-1]],c)
        M.face([crown[i-1],crown[i],b],c)
        if random.random()<.56:
            d='ff5416' if hot else 'bc3118'
            R(root[i],crown[i],w*.027,d,4)
def outbreak(p,k):
    a=np.array(p)
    for i in range(18):
        t=U(-1.19,1.24)
        z=U(.01,.63)
        l=k*U(.86,1.25)*(1.35 if i==0 else .73 if i<5 else .36 if i<11 else .19)
        root=a+np.array([U(-.77,.77),U(-.28,.18),U(-.372,.38)])
        tip=root+l*np.array([sin(t)*.72,cos(t),z*.61])
        shard(root,tip,l*U(.076,.182),i in [1,4,6,9,12,13])
    for i in range(20):
        x=U(-1.22,1.22)
        R(a+[x*.5,.01,.04],a+[x,U(.045,.59),U(.01,.87)],U(.025,.146),pick([dark,'201e21',iron]),5,1,.016)

kit('Fracture')
spill(0,0,0,1.565,51)
outbreak((0,0,0),3.46)
kit('Collapse')
spill(0,0,0,1.889,44)
for i in range(6):
    R((0,.156,0),(U(-1.7,1.7),U(.134,.68),U(-.33,.33)),.024,iron,6)

kit('Rift')
# Surviving spine, empty flats and sectioned facade. Each bay loses a different floor.
B((0,.215,0),(8,.41,5.91),con,1)
B((0,4.114,-1.7),(7.83,8.226,2.22),'786f66',1)
for s in (-1,1):
    for i in range(7):
        x=(i-3)*1.096
        B((x,4.106,-2.846),(.216,8.281,.178),pick(ash),1)
        B((x,4.245,-2.878),(.766,7.503,.126),dark,9)
    B((s*3.813,3.75,0),(.187,7.51,5.57),con,1)
    for i in range(4):
        B((s*3.934,4.234,-2.026+i*1.356),(.099,6.17,.885),dark,9)
for i in range(7):
    x=(i-3)*1.107
    levels=[5,5,5,3,1,2,4][i]
    B((x,levels*.789,-.36),(1.094,levels*1.581,.178),pick(['342f2e','433c39']),1)
    for j in range(levels):
        y=.267+j*1.587
        c=pick(['989187','aca395','b2aaa0','857d70'])
        B((x,y,1.141),(1.128,.178,3.59),c,1)
        B((x,y+.167,2.79),(1.11,.347,.24),c,1)
        B((x-.492,y+.789,2.779),(.239,1.586,.355),c,1)
        B((x,y+.424,2.84),(1.146,.087,.387),rim,1)
        if (i+j)%4:
            B((x+.062,y+.946,2.632),(.851,1.078,.066),pick(['22232a','39373a','32373b']),3)
            for h in [.721,1.196]: B((x+.076,y+h,2.705),(.861,.04,.041),steel)
            B((x+.123,y+.991,2.712),(.052,1.11,.078),steel)
        else:
            R((x-.42,y+.422,2.751),(x+.226,y+1.376,2.693),.029,iron,5)
        if i<3 and j in [1,3]:
            B((x,y+.237,3.012),(1.132,.129,.677),c,1)
            for q in range(7): C(x-.41+q*.14,y+.531,3.274,.019,.539,iron,4)
            B((x,y+.811,3.274),(1.113,.051,.052),iron)
    y=.267+levels*1.587
    B((x,y,1.082),(1.124,.286,3.679),pick(ash),1)
    if i<3:
        B((x,y+.23,.057),(1.138,.228,5.909),con,1)
        B((x,y+.387,2.732),(1.161,.176,.683),rim,1)
    else:
        for j in range(9):
            R((x+U(-.54,.52),y,2.766),(x+U(-.66,.52),y+U(-.341,.96),U(2.81,3.421)),.023,iron,5)
        spill(x,y+.13,2.08,.633,13)
for j in range(5):
    y=.52+j*1.587
    B((0,y,-2.887),(7.838,.227,.174),con,1)
    # Torn-off floor slabs with snapped rods.
    for x in (.63,1.71,2.81):
        z=U(.12,1.358)
        B((x,y,z*.5-.574),(1.127,.183,z+.131),pick(ash),1,.03,U(-.12,.12))
        for i in range(4):
            R((x-.421+.27*i,y,z-.652),(x-.394+.27*i,y+U(-.102,.364),z+U(-.36,.387)),.023,iron,5)
for z in (-2.7,-1.013):
    for x in (-3.728,-2.28,1.49):
        C(x,8.655,z,.07,1.391,iron,6)
B((-.992,8.514,-2.704),(5.708,.342,.261),con,1)
outbreak((1.03,3.267,1.728),5.84)
outbreak((-.995,6.725,2.727),2.744)
spill(.898,.211,2.712,2.164,67)
kit('Tree')
def branch(a,angle,tilt,r,length,depth):
    b=a+np.array([cos(angle)*sin(tilt),cos(tilt),sin(angle)*sin(tilt)])*length
    R(a,b,r,'47382d',6,1,r*.671)
    if depth:
        for i in range(2 if depth<4 else 3):
            branch(b,angle+U(-2.3,2.3),tilt*.63+U(.035,.882),r*.65,length*U(.53,.894),depth-1)
branch(np.array([0.,0.,0.]),0,.063,.134,1.52,5)
kit('ArcLight')
for y,r,h in [(.23,.153,.46),(1.857,.057,3.647),(3.627,.091,.144)]: C(0,y,0,r,h,iron,8)
R((0,3.573,0),(.77,3.786,0),.041,iron,6)
R((0,3.272,0),(.58,3.726,0),.031,iron,6)
B((.832,3.749,0),(.476,.134,.224),dark,0,.078)
B((.832,3.664,0),(.417,.051,.164),lamp,0,.039)
kit('Cable')
for j in range(2):
    def pt(t): return (-.5+t,-(1+j*.211)*sin(pi*t)*.513,j*.17)
    for i in range(10): R(pt(i*.1),pt((i+1)*.1),.0064,black,4)
kit('Grit')
for i in range(80):
    a=U(0,TAU)
    l=U(0,1)
    h=U(.027,.169)*(1.1-l*.67)
    rock((cos(a)*l*2.38,.003,sin(a)*l*1.58),h*1.47,h,h*.79,pick(ash))
for i in range(9):
    B((U(-2,2),.018,U(-1,1)),(U(.13,.43),.036,U(.05,.21)),pick(ash),1,.032,U(0,3))
kit('Kerb')
for i in range(12):
    B((i*.66-3.63,.097,0),(.647,.209,.348),pick(ash),1,.029)
    B((i*.66-3.63,.082,-.635),(.649,.174,.909),pick(ash),1,.01)
kit('Pylon')
for y in (.16,.34,2.39,2.531,4.81):
    C(0,y,0,.136,.097,steel,8)
C(0,2.45,0,.089,4.938,dark,8)
B((0,4.85,0),(1.408,.093,.17),dark)
for x in (-.54,-.28,.276,.54):
    C(x,4.967,0,.071,.147,con,8)
B((0,1.84,.182),(.493,.689,.234),steel,0,.029)
M.sign((0,1.84,.307),.37,.51,5)
save('ruins.glb',parts)
