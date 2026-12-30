"""Build bay 02. Rigid robot links are local +X, length 1.54/1.34 m."""
from math import cos, sin, pi
from bridge import Set, save, skyline, crane, display, INK, DARK, PLATE, EDGE, ENAMEL, WHITE, GOLD, LAMP
from armory import crate

OCHRE = 'c9973a'


def room():
    m = Set('Bay')
    b = m.box_at
    b(0,-.105,0,18,.16,17,INK)
    for x in range(-6,7):
        for j in range(-5,6):
            b(x*1.21,-.035,j*1.21,1.194,.065,1.197,'4a4e52',.056)
            for dx in (-.51,.51): b(x*1.21+dx,0,j*1.21+.51,.063,.003,.039,INK)
        b(x*1.21,4.937,0,1.197,.17,15,PLATE,.045)
        b(x*1.21,4.82,-1,.932,.059,3.22,EDGE,.065,7)
    for x in (-3.4,-1.3,1.16,3.62,5.1):
        b(x,4.669,-.61,.456,.228,11.4,DARK,.059)
        b(x,4.548,-.61,.59,.096,11.4,EDGE,.059)
        for j in (-3,0,3):
            b(x,4.449,j,.377,.143,1.98,INK,.096)
            for k in (-.094,0,.094): b(x+k,4.357,j,.067,.041,1.733,LAMP,.027,3)
    for j in (-4.3,-1.36,2.82):
        b(0,4.327,j,14.13,.295,.351,PLATE)
        b(0,4.169,j,14.12,.055,.41,EDGE)
        for i in range(-6,7):
            b(i,4.331,j+.185,.951,.149,.061,DARK)
            b(i+.307,4.33,j+.23,.312,.056,.023,INK)
    for x in (-1.13,2.75):
        for dx in (-.038,.038):b(x+dx,.005,1.47,.035,.01,3.753,OCHRE)
        for j in range(14):b(x+.12,.008,-.231+j*.25,.074,.015,.109,ENAMEL,.01,0,.37)
    for z in (-.41,3.34):b(.81,.005,z,3.947,.012,.075,OCHRE)
    # Ceiling feed assembly and welding cable looms.
    for x in [-.81,2.45]:
        b(x,4.107,-.29,.527,.344,.624,DARK,.054)
        b(x,3.917,-.29,.482,.061,.568,OCHRE,.027)
        for dx in [-.161,.161]:
            m.brace((x+dx,3.95,-.29),(x+dx,3.484,-.29),.043,PLATE)
        for j in range(3):
            m.cyl(x,3.68-.114*j,-.29,.115,.112,DARK if j!=1 else EDGE,12)
        m.cyl(x,3.245,-.29,.035,.347,INK,8)
        for z in [-.46,-.32,-.18]:
            last=(x-1.48,4.305,z)
            for i in range(1,19):
                t=i/18;pt=(x-1.48+1.35*t,4.305-.38*t-.59*sin(pi*t),z)
                m.brace(last,pt,.021,INK);last=pt
    # Elevated service walk, side steps and open windows.
    b(0,.349,-3.47,15.5,.7,3.95,PLATE,.085)
    for j in range(-7,8):
        x=1.04*j
        b(x,.719,-3.458,1.022,.036,3.919,EDGE,.036)
        m.panel(x,.351,-1.477,.992,.568,EDGE)
        b(x,.473,-1.419,.838,.144,.049,DARK,.019,7)
        b(x,.204,-1.419,.87,.035,.039,INK)
        b(x,1.058,-5.231,1.028,.708,.25,ENAMEL)
        b(x,1.445,-5.17,1.04,.084,.392,EDGE)
    for x in (-6.58,-4.83,-1.311,3.85,6.69):
        b(x,2.72,-5.14,.298,2.74,.41,PLATE,.051)
        m.brace((x,3.38,-5.04),(x+.52,4.29,-5.04),.151,EDGE)
    b(0,4.10,-5.15,16,.58,.757,ENAMEL)
    m.rail(-3.48,3.001,-1.617,.742,7)
    m.rail(-6.58,-5.438,-1.617,.742,2)
    for x in (-4.47,4.08):
        for i in range(5):
            y=.141+i*.146;z=-.017-i*.327
            b(x,y/2,z,1.93,y,.34,DARK)
            b(x,y,z,1.95,.034,.341,PLATE)
            b(x,y+.025,z+.145,1.944,.04,.04,EDGE)
            for side in (-1,1):b(x+side*.775,y+.048,z+.147,.18,.011,.044,GOLD)
        for side in (-1,1):m.brace((x+side*.973,0,.272),(x+side*.973,.79,-1.51),.116,EDGE)
    for x in (-6.18,-1.33,5.75):
        b(x,2.62,-3.21,1.012,3.89,.97,PLATE,.19)
        for z in (1.04,2.59,3.82):b(x,z,-3.21,1.171,.133,1.135,DARK,.15)
        for z in (1.76,3.22):m.panel(x,z,-2.699,.883,1.032,ENAMEL)
        for i in range(6):b(x,1.496+i*.074,-2.655,.544,.033,.06,INK)
    for side in [-1,1]:
        x=side*6.42
        b(x,2.51,1.6,.35,5.1,10.55,PLATE)
        for j in range(-2,6):b(x-side*.23,2.17,j*1.25,.211,4.33,1.222,EDGE,.056)
    return m


def hatch():
    m=Set('Door');b=m.box_at
    b(0,1.75,-.412,3.61,3.88,.64,EDGE,.133)
    for i in range(-2,3):m.panel(i*.703,1.75,-.078,.691,3.58,ENAMEL)
    for w,h,d,c in [(2.58,3.27,.01,PLATE),(2.41,3.13,.065,INK),(2.23,3.02,.12,EDGE),(2.12,2.911,.163,DARK),(1.84,2.73,.19,'b4b4b1')]:
        m.bezel(0,h*.5,d,w,h,.09,c,.37)
    for side in [-1,1]:
        b(side*1.211,1.37,.144,.146,2.05,.256,ENAMEL,.022)
        b(side*1.208,1.56,.279,.082,.761,.04,PLATE)
        for i in range(5):b(side*1.227,.653+i*.097,.319,.215,.046,.223,INK)
        b(side*.82,1.67,.238,.048,1.012,.022,OCHRE)
        b(side*.513,1.012,.242,.615,.024,.021,OCHRE)
        for j in range(7):m.bolt(.999*side,.62+j*.262,.228)
    b(0,.545,.239,.015,1.08,.026,DARK)
    m.bezel(0,3.01,.24,1.422,.325,.358,DARK,.105)
    b(0,2.833,.247,1.121,.035,.146,LAMP,.012,3)
    b(1.195,1.546,.298,.105,.482,.116,LAMP,0,3)
    return m


def platform():
    m=Set('Workcell');b=m.box_at
    for y,w,h,d,c in [(.088,3.04,.177,2.48,INK),(.225,2.935,.167,2.373,PLATE),(.52,2.87,.431,2.311,EDGE),(.66,2.883,.107,2.321,OCHRE),(.788,2.947,.196,2.388,EDGE),(.914,2.981,.075,2.394,INK),(.998,2.923,.104,2.367,PLATE),(1.122,2.43,.144,1.922,DARK),(1.226,2.687,.096,2.124,EDGE)]:
        b(0,y,0,w,h,d,c,.205)
    for side in (-1,1):
        for i in range(-1,2):
            m.panel(i*.767,.56,side*1.197,.742,.547,PLATE)
            b(i*.767,.775,side*1.23,.55,.044,.036,INK)
            b(i*.767,.288,side*1.231,.658,.04,.035,OCHRE)
        for z in (-.72,.72):
            b(side*1.457,.533,z,.18,.797,.317,DARK,.04)
            b(side*1.498,.589,z,.188,.601,.214,EDGE,.034)
            b(side*1.599,.518,z,.028,.192,.083,LAMP,0,3)
        for i in range(9):b(side*1.464,.441,-.47+i*.116,.042,.321,.066,INK)
        b(side*1.26,1.286,0,.144,.073,1.74,INK,.031)
        for z in (-.824,.824):
            b(side*.649,1.322,z,1.172,.121,.097,INK,.025)
            for k in [-1,1]:b(side*.649+k*.441,1.401,z,.203,.123,.186,OCHRE,.025)
        b(side*.601,1.301,0,1.083,.079,1.48,INK,.064)
        b(side*.601,1.368,0,1.015,.08,1.405,PLATE,.061,1)
        for j in (-1,1):b(side*.601+j*.472,1.425,0,.032,.027,1.248,OCHRE)
        for j in range(7):m.cyl(side*1.25,1.332,-.61+j*.207,.028,.04,EDGE,6)
    for i in range(-2,3):
        b(-.32,1.419,i*.183,.86,.049,.121,EDGE,.026)
        b(-.43,1.455,i*.183,.512,.031,.058,DARK,.012)
    for i in range(7):
        b(-.7+i*.22,1.09,1.021,.207,.079,.191,DARK,.012)
        b(-.7+i*.22,1.142,1.03,.117,.022,.144,PLATE)
    m.cyl(.642,1.419,0,.39,.033,INK,20)
    m.cyl(.642,1.442,0,.312,.025,EDGE,20)
    m.cyl(.642,1.472,0,.25,.048,PLATE,20)
    m.cyl(.642,1.519,0,.117,.048,DARK,12)
    for i in [-1,1]:b(.512*i,1.031,1.043,.104,.183,.133,OCHRE,.016)
    m.brace((-.514,1.079,1.043),(.514,1.079,1.043),.038,EDGE)
    return m


def base():
    m=Set('Column');b=m.box_at
    for y,r,h,c in [(0.14,.64,.28,INK),(.33,.56,.12,PLATE),(.47,.465,.17,OCHRE),(.83,.401,.58,EDGE),(1.12,.456,.12,INK),(1.28,.321,.268,PLATE)]:m.cyl(0,y,0,r,h,c,12)
    b(0,1.81,0,.53,1.1,.51,PLATE,.081)
    for dx in [-.24,.24]:b(dx,1.83,0,.142,1.07,.49,EDGE,.038)
    b(0,1.83,.263,.24,.745,.039,INK,.02,7)
    return m


def arm(name,length):
    m=Set(name);b=m.box_at
    b(length*.5,0,0,length,.297,.424,DARK,.064)
    b(length*.51,.033,0,length*.68,.334,.458,'adafae',.078)
    for dx,r,w,c in [(0,.328,.57,INK),(.012,.269,.64,PLATE),(.019,.211,.691,EDGE),(.026,.174,.72,OCHRE),(.033,.106,.76,INK)]:
        m.rod((dx,0,-w/2),(dx,0,w/2),r,c,12)
    for side in (-1,1):
        b(length*.54,.112,side*.237,length*.541,.043,.027,OCHRE)
        for i in range(5):b(length*(.663+.032*i),.111,side*.253,.019,.052,.017,INK,0,0,.49)
        m.brace((.066,-.128,side*.271),(length-.141,-.128,side*.271),.036,INK)
        m.brace((.336,-.128,side*.271),(length-.07,-.128,side*.271),.021,EDGE)
        for i in range(8):m.rod((.17*cos(i*pi/4),.17*sin(i*pi/4),side*.36),(.17*cos(i*pi/4),.17*sin(i*pi/4),side*.378),.017,DARK,6)
    for t in [.031,.081,.129]:m.brace((.09,.229,t),(length-.085,.229,t),.021,INK)
    for a in [.32,length-.32]:b(a,.006,.0,.064,.484,.584,PLATE,.031)
    return m


def tool():
    m=Set('Torch');b=m.box_at
    m.rod((0,0,-.269),(0,0,.269),.193,DARK,12)
    m.rod((0,0,-.284),(0,0,.284),.139,EDGE,12)
    b(0,-.174,0,.339,.22,.313,OCHRE,.061)
    for y,r,h,c in [(-.292,.177,.12,PLATE),(-.37,.123,.066,DARK),(-.45,.089,.126,EDGE),(-.521,.076,.051,INK),(-.585,.055,.08,OCHRE)]:m.cyl(0,y,0,r,h,c,10)
    for x in [-.081,.081]:m.brace((x,-.38,.05),(x*.49,-.59,.049),.018,INK)
    return m


def terminal():
    m=Set('Terminal');b=m.box_at
    b(0,.104,0,1.132,.208,.85,INK,.046)
    b(0,.688,0,.911,1.103,.676,PLATE,.073)
    b(0,.78,.312,.777,.41,.127,'a4a6a6',.027,7)
    b(0,1.205,0,1.16,.197,.91,EDGE,.098)
    b(0,1.308,.16,.987,.02,.47,INK,.03)
    for i in range(13):
        for j in range(5):b(-.422+.07*i,1.337,.035+j*.071,.056,.031,.049,PLATE if i<10 else OCHRE)
    b(0,1.462,-.251,.163,.454,.21,INK,.048)
    return m


if __name__=='__main__':
    save('fabrication_02.glb',[room(),hatch(),platform(),base(),arm('Upper',1.54),arm('Forearm',1.34),tool(),terminal(),display('Scope'),skyline(),crane(),crate()])
