"""Build the crew quarters in metres: python tools/city/dorm_deck.py (NumPy)."""
from math import pi, sin, cos
from random import Random
import numpy as np
from mesh import save, TAU
from bridge import Set, crane

BLACK, INK, DARK, STEEL = '181a1c', '2c2d30', '4b4c4e', '76777a'
RIM, WHITE, SILVER = 'a6a5a4', 'd0cdc8', 'bbbab7'
BRASS, LIGHT, WARM = 'd19d42', 'f1f2fa', 'ffe3b8'


class Room(Set):
    def left(self, z=0):
        # Furniture is drawn looking at its front, then turned onto the port wall.
        for points, _, _ in self.faces:
            points[:, [0, 2]] = points[:, [2, 0]] * [1, -1] + [-4.34, z]
        return self

    def ring(self,x,y,z,w,h,b,d,c,k=.08,lip=0):
        """Open frame with chamfered corners and a sloping inner reveal."""
        def contour(inset,depth):
            a,t=w/2-inset,h/2-inset
            r=min(k-inset*.35,a*.86,t*.86)
            return [(x+u,y+v,z+depth) for u,v in [(-a+r,-t),(a-r,-t),(a,-t+r),(a,t-r),
                                                  (a-r,t),(-a+r,t),(-a,t-r),(-a,-t+r)]]
        rows=[contour(0,0),contour(0,d),contour(b,d-lip),contour(b,0)]
        for j,(a,t) in enumerate(zip(rows,rows[1:])):
            for i in range(8):
                self.face([a[i-1],a[i],t[i],t[i-1]],c,fade=[.64,1,.55][j])

    def drawer(self,x,y,z,w,h,c=SILVER):
        self.bezel(x,y,z,w-.008,h-.009,.036,c,.022)
        b=self.box_at
        b(x,y+h/2-.034,z+.019,w*.245,.041,.006,INK,.002)
        b(x,y+h/2-.045,z+.027,w*.26,.014,.016,STEEL,.004)
        b(x-w*.25,y-h*.245,z+.02,w*.284,.014,.004,RIM)
        for s in (-1,1): self.bolt(x+s*(w/2-.031),y-h/2+.033,z+.019,.006)

    def handle(self,x,y,z):
        self.bezel(x,y,z,.065,.209,.012,DARK,.019)
        self.bezel(x,y,z+.016,.021,.157,.027,RIM,.009)
        self.box_at(x,y+.055,z+.032,.014,.033,.003,BRASS)

    def book(self,x,y,z,w,h,d,c,angle=0):
        for offset in [.002,h-.002]:
            self.box_at(x,y+offset,z,w,.004,d,c,.005,0,angle)
        self.box_at(x,y+h/2,z,w-.009,h-.004,d-.011,'bdb6a8',.004,0,angle)
        self.box_at(x-w*.49*cos(angle),y+h/2,z+w*.49*sin(angle),.01,h,d,c,.004,0,angle)
        for i in range(4):
            off=.021*i-d*.25
            self.box_at(x+off*sin(angle),y+h+.001,z+off*cos(angle),w*(.27 if i else .65),.001,d*.036,SILVER,.0,0,angle)

    def plant(self,x,y,z,r):
        self.cyl(x,y+.43*r,z,.4*r,.86*r,SILVER,16,end=.53*r)
        self.cyl(x,y+.82*r,z,.54*r,.12*r,RIM,16)
        self.cyl(x,y+.89*r,z,.49*r,.02*r,INK,16)
        for i in range(18):
            a=i*2.4
            rad=np.array([cos(a),0,sin(a)])*r
            side=np.array([sin(a),0,-cos(a)])*r
            up=np.array([0,r,0])
            base=np.array([x,y,z])+.85*up+.11*rad
            spread=.35+.043*i
            length=1.2-.038*i
            mid=base+rad*spread*.55+up*length*.9
            point=base+rad*spread+up*length*(1.24-.036*i)
            for s in (-1,1):
                edge=mid+side*.145*s-up*.09
                for pts in [[base,edge,mid],[mid,edge,point]]:
                    color=['536044','7e845c','4b573e','88926d'][i%4]
                    self.face(pts,color); self.face(pts[::-1],color,fade=.64)

    def mug(self,x,y,z,r):
        self.cyl(x,y+r*1.11,z,.85*r,2.22*r,STEEL,24,end=r)
        self.cyl(x,y+r*2.2,z,r,.06*r,SILVER,24)
        self.cyl(x,y+r*2.235,z,.923*r,.012*r,BLACK,24)
        pts=[(x+r*u,y+r*v,z) for u,v in [(.95,1.91),(1.53,1.86),(1.63,1.62),(1.57,.66),(1.4,.5),(.8,.5)]]
        for a,b in zip(pts,pts[1:]): self.rod(a,b,.078*r,RIM,8)

    def library(self,x,y,z,n):
        for i in range(n):
            w=self.rand.uniform(.022,.056);h=self.rand.uniform(.136,.256)
            c=self.rand.choice([DARK,'8e7e6a',INK,'485561',STEEL,'7b6650'])
            self.box_at(x+w/2,y+h/2,z,w-.002,h,.135,c,.004)
            self.box_at(x+w/2,y+h*.21,z+.068,w*.86,.021,.003,RIM)
            x+=w


def shell():
    m=Room('Cabin'); b=m.box_at
    b(-2.1,-.068,.51,4.6,.1,10,INK)
    for i in range(9):
        z=-3.82+1.065*i
        for x,w,c in [(-3.62,1.42,'888684'),(-2.759,.287,'636365'),(-1.77,1.673,'525358'),(-.44,.97,'747376')]:
            b(x,-.016,z,w-.005,.031,1.058,c,.018)
            for t in (-1,1): b(x+t*(w/2-.034),.001,z+.49,.015,.002,.015,DARK)
        for x in [-2.73,-.85]:
            b(x,.001,z,.107,.003,.898,DARK,.009)
            for j in range(6): b(x,.004,z+.21+j*.036,.082,.002,.013,STEEL,.0,0,-.34)
        b(-3.03,.003,z,.027,.004,1.03,BRASS)
        b(-1.74,.002,z-.25,.35,.003,.08,'606065')
        for j in range(8): b(-1.87+j*.036,.005,z-.25,.019,.001,.048,STEEL)
    for x in [-2.83,-2.61,-2.56,-2.48,-.988,-.93,-.786]: b(x,.003,.26,.011,.004,9.1,RIM)
    for side in (-4.43,.22): b(side,1.36,.46,.164,2.78,9.92,STEEL)
    b(-2.12,2.74,.39,4.51,.18,9.95,STEEL)
    for j in range(10):
        z=j*.963-3.94
        for x in [-3.89,-2.94,-1.99,-1.04,-.09]:
            b(x,2.64,z,.943,.064,.957,RIM,.013)
            for t in (-.425,.425): b(x+t,2.606,z+.429,.016,.006,.016,DARK)
        b(-.21,2.47,z,.672,.27,.956,DARK,.05)
        b(-.24,2.33,z,.55,.043,.873,STEEL,.035)
        b(-.24,2.302,z,.42,.019,.635,STEEL,.028,7)
        b(-.892,2.536,z,.113,.149,.951,STEEL,.016)
        b(-.898,2.465,z,.156,.04,.13,RIM)
        b(.101,1.26,z,.069,2.52,.95,RIM)
        b(.047,.63,z,.05,.92,.896,DARK)
        for i in range(12): b(.01,.27+i*.063,z,.04,.026,.838,STEEL)
    for x in [-3.25,-1.52,-.74]: b(x,2.596,.34,.097,.074,9.57,SILVER)
    for z in [-2.22,1.5]:
        b(-2.132,2.558,z,.552,.102,1.203,STEEL,.027)
        b(-2.132,2.5,z,.466,.038,1.08,DARK,.025)
        for j in range(8): b(-2.132,2.478,z-.433+.124*j,.367,.016,.097,LIGHT,.011,3)
    # Solid wall segments around an actual window opening.
    for x,w in [(-3.67,1.34),(-.484,1.272)]: b(x,1.32,-4.423,w,2.64,.173,SILVER)
    for y,h in [(.501,1.002),(2.35,.62)]: b(-2.06,y,-4.423,1.9,h,.173,SILVER)
    for w,h,depth,c in [(2.15,1.31,.144,RIM),(2.092,1.252,.177,SILVER),(1.932,1.092,.196,DARK),(1.879,1.039,.202,STEEL)]:
        m.ring(-2.06,1.52,-4.458,w,h,.082 if c==SILVER else .032,depth,c,.082,.02)
    for s in (-1,1):
        for y in [1.06,1.96]:m.bolt(-2.06+s, y,-4.28,.009)
    b(-2.06,.861,-4.261,2.056,.041,.146,STEEL)
    b(-2.06,.89,-4.24,1.821,.008,.06,BRASS)
    b(-2.06,2.41,-4.296,4.53,.163,.365,RIM)
    b(-2.06,2.299,-4.25,4.53,.057,.224,SILVER)
    return m


def hatch():
    m=Room('Hatch');b=m.box_at
    m.bezel(0,1.187,0,1.604,2.361,.058,STEEL,.098)
    m.ring(0,1.201,.025,1.566,2.36,.045,.061,BRASS,.13)
    m.ring(0,1.19,.033,1.512,2.341,.148,.067,SILVER,.135)
    m.ring(0,1.066,.021,1.336,2.128,.137,.178,RIM,.221,.075)
    m.ring(0,1.04,.037,1.123,2.073,.07,.132,DARK,.195,.046)
    m.ring(0,1.038,.046,1.046,2.037,.031,.081,BLACK,.18)
    m.bezel(0,1.007,.063,.998,1.964,.068,RIM,.177)
    m.bezel(0,1.481,.098,.893,.937,.035,SILVER,.163)
    m.bezel(0,.658,.096,.521,1.151,.032,SILVER,.052)
    m.bezel(0,2.115,.171,.754,.169,.129,STEEL,.057)
    m.bezel(0,2.115,.239,.634,.123,.022,DARK,.043)
    b(0,2.025,.203,.39,.011,.022,WARM,.002,3)
    for s in (-1,1):
        m.bezel(s*.68,.514,.156,.182,1.021,.213,RIM,.036)
        m.bezel(s*.624,1.06,.175,.161,.255,.123,SILVER,.039)
        b(s*.753,.45,.13,.018,.87,.074,BRASS)
        b(s*.367,.634,.122,.069,.62,.032,STEEL,.014)
        b(s*.359,.636,.144,.047,.559,.019,DARK,.002,7)
        for j in range(6): m.bolt(s*.621,.138+j*.331,.259 if j<3 else .203,.009)
        for j in range(3):b(s*(.075+j*.041),2.24,.105,.027,.043,.018,INK)
        for y in [1.02,1.842]:
            for j in range(3):
                m.rod((s*(.392-j*.032),y,.12),(s*(.348-j*.032),y+.054,.12),.007,STEEL,5)
        for j in range(3):
            b(s*.624,1.106+j*.023,.241,.062,.01,.011,DARK)
        m.rod((s*.266,1.952,.138),(s*.437,1.794,.138),.017,STEEL,6)
        m.rod((s*.263,1.021,.131),(s*.442,1.185,.131),.016,STEEL,6)
        m.bezel(s*.538,.799,.166,.038,.428,.092,BRASS,.016)
    m.bezel(.611,1.43,.207,.225,.232,.102,STEEL,.031)
    m.bezel(.611,1.43,.261,.18,.19,.022,INK,.012)
    return m.left(1.649)


def lockers():
    m=Room('Lockers');b=m.box_at
    b(0,1.076,.16,1.19,2.135,.324,STEEL,.028)
    b(0,.036,.223,1.149,.072,.425,INK)
    for x in [-.582,.582]:b(x,1.103,.227,.035,2.093,.438,SILVER,.009)
    for x in [-.295,.295]:
        m.panel(x,1.69,.442,.581,.897,WHITE)
        m.handle(x-.188,1.551,.465)
        b(x+.12,2.015,.466,.266,.167,.009,SILVER)
        b(x+.15,2.015,.472,.185,.125,.006,WHITE)
        for i in range(5): b(x-.007+i*.033,1.319,.468,.013,.025,.009,STEEL)
    b(0,1.212,.396,1.181,.034,.136,RIM)
    m.panel(.417,.641,.444,.31,1.121,SILVER)
    m.handle(.329,.617,.469)
    m.panel(.106,.966,.44,.303,.45,SILVER)
    m.bezel(.093,.969,.47,.104,.24,.024,DARK,.013)
    for j in range(5): b(.089,1.033-j*.036,.484,.051,.008,.004,LIGHT if not j else STEEL,0,3 if not j else 0)
    for i in range(3):
        m.drawer(-.322,.18+.219*i,.438,.518,.22)
        m.drawer(.094,.181+.218*i,.438,.301,.22)
    b(-.332,.713,.405,.541,.046,.184,RIM)
    b(-.322,.96,.324,.501,.458,.013,INK)
    b(-.329,1.186,.406,.208,.016,.044,WARM,.005,3)
    m.book(-.264,.736,.417,.225,.028,.141,STEEL)
    m.book(-.246,.764,.413,.199,.042,.123,DARK,.083)
    m.plant(-.308,.807,.405,.093)
    m.mug(-.46,.737,.436,.039)
    return m.left(.09)


def beds():
    m=Room('Berths'); b=m.box_at
    for s in (-1,1):
        b(s*1.147,1.253,.475,.117,2.49,.939,RIM,.025)
        b(s*1.148,1.245,.951,.119,2.463,.041,SILVER)
    b(0,1.29,.058,2.183,2.301,.119,STEEL)
    b(0,.145,.49,2.292,.279,.942,DARK,.017)
    for x in [-.552,.552]:m.drawer(x,.146,.968,1.092,.212,RIM)
    for y in [.344,1.361,2.431]:
        b(0,y,.501,2.32,.128,.946,SILVER,.024)
        b(0,y-.054,.948,2.128,.024,.024,STEEL)
        b(0,y+.062,.487,2.226,.027,.861,INK)
    for j in range(2):
        y=.413+j*1.017
        m.panel(-.56,y+.455,.134,.867,.653,RIM)
        m.panel(.472,y+.358,.134,1.124,.462,'878582')
        b(1.068,y+.361,.54,.059,.09,.427,DARK,.013)
        b(1.035,y+.361,.54,.016,.026,.316,WARM,.004,3)
        b(-.192,y+.88,.533,.459,.059,.238,DARK,.015)
        b(-.192,y+.847,.533,.348,.009,.051,LIGHT,.004,3)
        b(0,y+.051,.54,2.118,.1,.784,'696866',.053)
        # Rounded quilt edges, stitched bands and asymmetric head pillow.
        profile=[(-.91,-.36),(-.981,-.317),(-.985,.312),(-.917,.367),(.916,.367),(.98,.319),(.98,-.312),(.917,-.36)]
        m.loft((-.093,y+.085,.539),[(-.06,.964),(-.022,1),(.032,.997),(.064,.942)],profile,'8e8c89',2)
        for k in range(7):
            x=-1.002+.23*k
            b(x,y+.152,.516,.009,.004,.692,STEEL)
            b(x,y+.093,.904,.009,.077,.007,STEEL)
        m.oval((.717,y+.195,.529),(.357,.089,.316),'59585a',16,8,2)
        m.oval((.763,y+.227,.52),(.294,.09,.311),'6a6968',16,8,2)
        m.rod((-1.068,y+.88,.93),(1.074,y+.88,.93),.013,INK,8)
        for i in range(6): b(-1.037+i*.049,y+.854,.93,.017,.044,.045,STEEL)
    m.ring(-.731,1.542,.959,.7,.229,.059,.04,RIM,.043)
    b(-.742,1.483,.985,.671,.08,.045,STEEL)
    for i in range(5): b(-.957+i*.057,1.63,1.002,.034,.026,.007,SILVER)
    for x in [.641,1.029]:
        m.bezel(x,.821,1.026,.068,1.619,.085,STEEL,.028)
        b(x,.746,1.074,.043,1.366,.018,DARK)
        for y in [.144,1.324]:m.bolt(x,y,1.087,.015)
    for j in range(5):
        y=.106+.267*j
        b(.835,y,1.029,.347,.047,.107,STEEL,.009)
        b(.835,y+.011,1.087,.31,.018,.009,BRASS)
    return m.left(-1.785)


def drapes():
    m=Room('Curtains')
    for h in [.413,1.43]:
        rows=[]
        for j in range(17):
            v=j/16; width=.27-.118*np.exp(-((v-.35)/.16)**2)
            row=[]
            for i in range(41):
                a=i/40; wave=sin(10*pi*a+v*.83)
                row.append((-1.047+a*width+.029*sin(v*3.14),h+.015+.84*v+.006*wave,.93+.026*wave))
            rows.append(row)
        for j in range(16):
            for i in range(40):m.face([rows[j][i],rows[j][i+1],rows[j+1][i+1],rows[j+1][i]],'545354' if j!=5 else STEEL,2)
    return m.left(-1.785)


def study():
    m=Room('WritingDesk');b=m.box_at
    b(-2.056,.723,-3.963,2.343,.105,.733,SILVER,.034)
    b(-2.056,.779,-3.943,2.19,.008,.59,'a5a4a1',.019)
    b(-2.056,.654,-3.934,2.201,.041,.587,DARK)
    for x in [-3.012,-1.112]:
        b(x,.34,-3.993,.394,.658,.651,STEEL,.036)
        for i in range(3):m.drawer(x,.132+i*.21,-3.659,.383,.208)
    b(-2.032,.342,-4.284,1.565,.476,.083,STEEL)
    m.cyl(-1.557,.104,-3.869,.092,.208,DARK,10,end=.119)
    m.cyl(-1.557,.209,-3.869,.119,.022,INK,10)
    b(-2.056,.791,-3.905,.789,.012,.411,'76767a',.022)
    b(-1.945,.82,-3.983,.18,.041,.135,DARK,.008)
    m.bezel(-1.945,.914,-3.963,.367,.224,.036,DARK,.013)
    m.bezel(-1.945,.914,-3.939,.335,.207,.016,INK,.009)
    b(-1.956,.801,-3.803,.341,.014,.096,INK,.006)
    for i in range(13):
        for j in range(4):b(-2.108+i*.025,.811,-3.835+.021*j,.02,.006,.017,STEEL)
    m.mug(-1.593,.783,-3.873,.045)
    m.plant(-1.269,.783,-3.947,.135)
    m.book(-2.68,.783,-4.018,.212,.029,.31,DARK,.126)
    m.book(-2.69,.812,-4.016,.187,.042,.28,STEEL,-.044)
    for x,w in [(-.493,.787),(-3.714,.956)]:
        b(x,.38,-4,.98*w,.75,.617,RIM,.024)
        m.panel(x,.369,-3.687,w*.926,.637,SILVER)
        b(x,1.329,-4.297,w,1.236,.055,DARK)
        for sign in [-1,1]: b(x+sign*(w*.5-.014),1.325,-4.077,.031,1.187,.451,STEEL)
        for i in range(4):
            y=.772+i*.355
            b(x,y,-4.066,w,.038,.476,RIM,.008)
            if i<3:
                m.library(x-w/2+.056,y+.02,-3.992,8 if i%2 else 6)
                for j in range(2):
                    b(x+.141,y+.075+j*.113,-4.062,.263,.108,.274,DARK if j else STEEL,.011)
                    b(x+.141,y+.075+j*.113,-3.923,.067,.021,.006,RIM)
        b(x,1.804,-3.867,.349,.017,.049,WARM,.004,3)
        m.bezel(x,1.971,-4.065,w*.936,.251,.461,SILVER,.042)
        b(x,1.975,-3.826,.248,.042,.013,DARK)
        b(x,1.983,-3.818,.113,.016,.007,BRASS)
    m.cyl(-.797,.243,-3.53,.085,.466,'bd9452',14)
    for y in [.033,.432,.467]: m.cyl(-.797,y,-3.53,.091,.031,DARK)
    b(-.797,.503,-3.53,.059,.078,.059,STEEL)
    return m


def chair():
    m=Room('Swivel');b=m.box_at
    for i in range(5):
        a=i*TAU/5; x=.31*cos(a);z=.31*sin(a)
        m.rod((0,.147,0),(x,.069,z),.029,DARK,8,end=.018)
        m.rod((x-.026,.038,z),(x+.026,.038,z),.036,INK,12)
        b(x,.072,z,.033,.053,.044,BLACK)
    m.cyl(0,.235,0,.038,.263,INK)
    m.cyl(0,.335,0,.026,.168,STEEL)
    b(0,.397,0,.444,.065,.412,INK,.076)
    b(0,.446,0,.49,.066,.435,DARK,.063)
    for s in [-1,1]:
        x=s*.244
        m.rod((x*.68,.393,.055),(x,.588,.053),.017,STEEL,8)
        b(x,.605,.036,.062,.031,.275,INK,.024)
        m.rod((x*.672,.398,.14),(x*.872,.883,.296),.024,INK,8)
    m.bezel(0,.728,.235,.459,.486,.086,INK,.071)
    m.bezel(0,.732,.189,.423,.441,.039,DARK,.045)
    m.bezel(0,.725,.284,.381,.403,.021,'3f4144',.049)
    b(0,.843,.298,.234,.025,.01,INK)
    b(0,.546,.307,.225,.109,.051,INK,.012)
    b(0,.462,.262,.078,.201,.044,STEEL)
    return m


def tables():
    m=Room('Bedside');b=m.box_at
    for z in [-2.117,-.012,2.248]:
        b(-.247,.291,z,.611,.573,1.229,STEEL,.047)
        b(-.287,.566,z,.703,.057,1.254,DARK,.057)
        b(-.305,.62,z,.748,.077,1.266,SILVER,.056)
        b(-.305,.661,z,.676,.013,1.14,'828183',.039)
        b(-.646,.352,z,.03,.393,1.173,RIM,.011)
        for dx in [-.58,-.046]:
            for dz in [-.567,.567]: m.cyl(dx,.667,z+dz,.008,.004,DARK,6)
    m.book(-.38,.667,2.485,.207,.043,.299,'36383b',-.314)
    m.book(-.377,.71,2.471,.2,.025,.294,'47474a',-.276)
    m.mug(-.262,.667,2.198,.053)
    m.plant(-.11,.667,2.28,.115)
    return m


def skyline():
    # Window frustum spans x=-.32D ... -.12D at depth D. Layer trusses, stacks and railings.
    m=Room('Foundry'); b=m.box_at; rng=Random(71)
    b(-15,0,-79,106,60,1,SILVER)
    for z in [-52,-41,-32]:
        for j in range(14):
            x=j*1.43-19; y=rng.uniform(.38,2.34)
            b(x,y-3.5,z,1.36,7,2.83,STEEL,.061)
            b(x,y+.11,z,.98,.22,1.49,SILVER)
            for k in range(3):
                a=x+rng.uniform(-.53,.53); h=rng.uniform(.38,1.49)
                m.cyl(a,y+h/2,z+.6,.093,h,DARK,8)
                m.cyl(a,y+h,z+.6,.133,.06,RIM,8)
                m.rod((a,y+h,z+.6),(a,y+h+.47,z+.6),.015,INK,5)
    for x,z in [(-8.51,-23),(-5.313,-31),(-11.92,-36),(-9.52,-29),(-4.41,-27)]:
        for s in [-1,1]:
            b(x+s*.241,2,z,.043,7,.142,STEEL)
            b(x+s*.149,3.63,z-.2,.121,3.86,.197,INK)
        for j in range(16):
            y=.316*j
            b(x,y,z,.601,.028,.172,INK)
            m.rod((x-.24,y,z),(x+.24,y+.316,z),.021,DARK,5)
            if j%4==0: b(x,y,z,.794,.056,.384,STEEL)
        b(x+.13,2.207,z+.1,.34,1.33,.25,RIM)
        m.rod((x-.16,3.33,z),(x-1.64,1.62,z),.063,STEEL,6)
    for j,z in enumerate([-29,-23,-18]):
        y=1.906-j*.537
        for k in range(18):
            x=-12.6+k*.638
            b(x,y,z,.611,.243,.451,RIM if k%3 else DARK,.018)
            b(x,y+.22,z,.033,.26,.041,INK)
            m.rod((x,y+.11,z),(x+.61,y+.344,z),.016,DARK,5)
            if not k%3: b(x,y-1.44,z,.172,2.816,.292,STEEL)
        b(-7,y-.145,z,12,.062,.54,STEEL)
        b(-7,y+.345,z,12,.027,.069,INK)
    return m


if __name__=='__main__':
    save('dorm_deck.glb',[shell(),hatch(),lockers(),beds(),drapes(),study(),chair(),tables(),skyline(),crane()])
