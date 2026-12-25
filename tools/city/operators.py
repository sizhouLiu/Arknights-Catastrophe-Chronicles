"""Original tactical crew. Coordinates are in world units, forward is -Z."""
from mesh import *
members=[]
roles=[
    ('Scout','ffd150','ddd7ce','66554b'),
    ('Guard','fb8248','b75c4a','4a3040'),
    ('Shield','65bcff','b6cfdf','475572'),
    ('Rifle','63e3ed','6f829a','26344b'),
    ('Arts','c699ef','ab98ce','5e4d7d'),
    ('Medic','58ebae','efe9e3','93909b'),
    ('Tech','f479bb','524355','201b2c'),
    ('Raider','f44738','524348','211c25')]
for role,accent,hair,shade in roles:
    foe=role=='Raider'
    body=Model(role);members.append(body)
    B,R,C,O=body.box,body.rod,body.cyl,body.oval
    coat='cedbe0' if role in ['Medic','Rifle'] else '273448'
    skin='f7d2bc' if not foe else dark
    def collar(y,r,h,c,ratio):
        C(0,y,0,r,h,c,10,3,r*ratio)
    # Segmented shell, radio, harness, hip pouches and asymmetric coat tails.
    collar(.907,.224,.262,dark,.84)
    collar(1.145,.181,.429,coat,1.39)
    collar(1.354,.212,.105,steel,.77)
    collar(1.382,.237,.131,accent,.79)
    collar(.953,.218,.112,black,1)
    for s in (-1,1):
        B((s*.124,.966,-.19),(.149,.143,.094),steel,0,.022)
        B((s*.124,1,-.246),(.115,.028,.024),rim)
        R((s*.158,1.332,-.169),(s*.158,1.03,-.16),.038,black,7)
        B((s*.24,.857,.015),(.104,.167,.219),dark,0,.015)
        B((s*.249,.836,-.096),(.082,.047,.04),accent)
        for k in range(3):
            x=s*(.13+.052*k)
            length=.32 if role in ('Tech','Guard','Scout') else .529
            R((x*.763,.984,.104+k*.014),(x*1.43,.921-length+.059*k,.296-.088*k),.097,coat,6,3,.121)
            B((x*1.432,.928-length+.059*k,.29-.088*k),(.156,.047,.152),accent if k==2 else steel,3,.024)
    B((0,1.159,.23),(.351,.456,.207),dark,0,.052)
    B((0,1.189,.324),(.294,.343,.066),steel,0,.028)
    B((0,1.218,.363),(.247,.067,.023),accent)
    if role=='Medic':
        body.sign((0,1.192,.377),.269,.282,13)
        for x in (-.229,.229): C(x,1.144,.222,.066,.327,white)
    # Head with layered tapered locks, brow, headset and graphic eyes.
    O((0,1.659,-.028),(.286,.294,.274),skin,24,15)
    O((0,1.774,.049),(.326,.293,.312),hair,24,14)
    for s in (-1,1):
        if role in ('Arts','Medic','Rifle'):
            R((s*.176,1.816,.204),(s*.272,1.153,.424),.151,hair,8,3,.036)
        for j in range(4):
            a=s*(1.2+j*.37)
            R((sin(a)*.245,1.839,-cos(a)*.226+.033),(sin(a)*.322,1.424-.073*sin(j*2),-cos(a)*.328+.039),.106,hair if j%2 else shade,7,3,.012)
        R((s*.268,1.689,.013),(s*.359,1.689,.013),.121,dark)
        R((s*.358,1.689,.013),(s*.374,1.689,.013),.082,accent)
        if role in ('Tech','Scout','Arts'):
            R((s*.173,1.956,.058),(s*.257,2.248,.126),.105,shade,5,3,.005)
            R((s*.173,1.967,-.013),(s*.249,2.18,.044),.041,accent,4,3,.005)
        if not foe:
            O((s*.106,1.648,-.279),(.057,.072,.02),'fffcf3',8)
            O((s*.104,1.652,-.298),(.036,.062,.012),shade,8)
            O((s*.107,1.635,-.31),(.027,.024,.008),accent,8)
            O((s*.094,1.675,-.312),(.013,.015,.007),white,6)
            R((s*.056,1.708,-.302),(s*.164,1.71,-.273),.015,black,5)
    for i in range(-3,4):
        z=-.255+i*i*.009
        R((i*.061,1.911,z+.074),(i*.082-.049,1.738+.068*sin(i*1.69),z-.057),.092,hair,7,3,.004)
    if foe or role=='Shield':
        O((0,1.831,.036),(.347,.288,.355),dark)
        B((0,1.746,-.249),(.533,.106,.256),steel,0,.077)
        B((0,1.653,-.287),(.408,.098,.091),accent,3,.043)
        B((0,1.557,-.265),(.335,.126,.099),dark,0,.037)
    else:
        R((-.033,1.536,-.27),(.033,1.536,-.27),.009,'9f5457',5)
        if role=='Medic':
            B((0,1.996,-.109),(.369,.163,.298),white,3,.068)
            body.sign((0,1.999,-.262),.164,.149,13,False,pi)
        elif role=='Rifle':
            B((0,1.932,-.227),(.465,.086,.349),dark,0,.058)
            B((0,1.984,-.258),(.327,.027,.112),accent)
    # Shoulder pauldrons and bent arms.
    for s in (-1,1):
        elbow=(s*.374,1.022,-.109)
        grip=(s*.354,1.124,-.369)
        R((s*.207,1.272,0),elbow,.112,coat,8,3,.101)
        R(elbow,grip,.102,dark,8,0,.076)
        O(grip,(.086,.094,.092),black,8)
        O((s*.284,1.293,.002),(.159,.133,.157),accent,9)
        B((s*.338,1.244,-.092),(.162,.092,.154),steel,0,.029)
    if role=='Shield':
        B((0,1,-.462),(.967,1.269,.163),black,0,.051)
        for x in (-.38,.38): B((x,1,-.553),(.187,1.21,.114),steel,0,.048)
        B((0,1.37,-.569),(.724,.11,.058),accent)
        B((0,.831,-.556),(.327,.593,.055),rim,12)
    elif role in ('Rifle','Tech','Raider'):
        l=1.12 if role=='Rifle' else .7
        B((.353,1.142,-.412),(.195,.234,.717),dark,0,.036)
        B((.353,1.238,-.47),(.158,.081,.574),accent)
        R((.353,1.151,-.562),(.353,1.151,-.562-l),.054,steel)
        R((.353,1.151,-.474-l),(.353,1.151,-.695-l),.082,black)
        R((.353,1.342,-.287),(.353,1.342,-.662),.074,black)
        R((.353,1.342,-.658),(.353,1.342,-.688),.056,accent)
    else:
        tip=1.929 if role!='Guard' else 1.517
        R((.269,.185,-.232),(.431,tip,-.451),.036,dark,8)
        if role in ('Medic','Arts'):
            for s in (-1,1):
                R((.429,tip-.157,-.451),(.438+s*.162,tip,-.451),.028,rim)
                R((.429,tip+.202,-.451),(.438+s*.162,tip,-.451),.028,rim)
            R((.429,tip-.102,-.451),(.429,tip+.12,-.451),.096,accent,4,3,.007)
        else:
            R((.431,tip-.172,-.451),(.581,tip+.481,-.574),.102,rim,4,0,.008)
            R((.431,tip-.202,-.451),(.432,tip-.134,-.451),.085,accent)
# Hip-local leg geometry is instanced twice with opposite walking phases.
leg=Model('Boot')
leg.rod((0,0,0),(0,-.384,-.052),.118,dark,8,3,.102)
leg.rod((0,-.355,-.052),(0,-.737,0),.11,steel,8,0,.085)
leg.box((0,-.418,-.13),(.185,.171,.128),dark,0,.022)
leg.box((0,-.707,-.056),(.234,.206,.373),black,0,.057)
leg.box((0,-.792,-.052),(.239,.054,.381),steel,0,.049)
leg.cyl(0,-.551,-.031,.11,.053,rim)
save('crew.glb',members+[leg])
