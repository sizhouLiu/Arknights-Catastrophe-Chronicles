"""Build the Sector 07 surface and the initial playable district plan."""
from paint import *
import json
from PIL import ImageFilter
maps=OUT.parents[1]/'data/maps'
doc=json.loads((maps/'碎岩盆地.json').read_text())
doc['district']='sector07'
wall=set(map(tuple,doc['walls']))
for x,y,w,d in [(1,30,6,4),(13,31,6,4),(1,40,3,4),(2,49,7,3),(19,50,2,3),(22,31,5,4),
                (22,36,2,2),(30,30,3,3),(31,25,2,3),(35,40,6,3),(39,27,4,3),
                (1,17,5,3),(11,21,2,5),(24,14,6,4),(9,1,11,3),(41,0,5,4),(5,65,6,5),
                (13,57,5,3),(33,58,3,5),(4,54,4,2),(22,3,3,4),(28,55,6,2),(37,6,4,2),
                (35,65,7,4),(16,66,5,4),(26,19,4,2),(59,2,3,4),(52,11,4,3),(9,26,3,2),
                (18,26,4,3),(19,16,2,2),(5,6,3,2),(2,11,2,4),(19,4,3,2)]:
    for a in range(x,x+w):
        for b in range(y,y+d):
            wall.update([(a,b),(95-a,71-b)])
for l in doc['mines']+list(doc['starts'].values()): wall.discard(tuple(l[:2]))
for a,b,c,d in doc['ramps']: wall.difference_update([(a,b),(c,d)])
doc['walls']=sorted(wall)
(maps/'切尔诺伯格·第七区.json').write_text(json.dumps(doc,separators=(',',':'))+'\n')

P=40
W,H=P*96,P*72
base=Image.new('RGB',(W,H),'#898e96')
roads=Image.new('L',(W,H))
draw=ImageDraw.Draw(base)
for y in range(0,H,108):
    for x in range(0,W,147):
        v=random.randrange(112,132)
        draw.rectangle((x+1,y+1,x+146,y+107),(v,v+6,v+15),outline='#646871',width=2)
        draw.line((x+1,y+2,x+145,y+2),'#acafb6',2)
        for i in [5,139]: draw.ellipse((x+i,y+6,x+i+3,y+9),'#585a5d')
xs=[9.8,29.5,47.8,66.5,86.2]
zs=[6,19.8,28.7,41.2,52.2,66]
def street(im,pos,vertical,step):
    L=H if vertical else W
    def xy(a,b): return (int(a+pos*P),b) if vertical else (b,int(a+pos*P))
    def line(a,b,c,e,col,w):
        ImageDraw.Draw(im).line([xy(a,b),xy(c,e)],col,w)
    if step==0:
        for t,col in [(191,'#4a505a'),(185,'#b7bbc0'),(173,'#3c414c'),(165,'#494f5a')]:
            line(0,0,0,L,col,t)
        ImageDraw.Draw(roads).line([xy(0,0),xy(0,L)],255,174)
    else:
        for a in (-1,1):
            line(a*3,0,a*3,L,'#c4b284',2)
            line(a*74,0,a*74,L,'#bab9b0',3)
            for b in range(0,L,92):
                line(a*47,b,a*47,b+40,'#adafae',2)
            for b in range(35,L,208):
                line(a*84,b,a*84,b+24,'#292f36',6)
        for b in (zs if vertical else xs):
            b=int(b*P)
            line(0,b-91,0,b+91,'#484e58',162)
            for a in (-1,1):
                if random.random()<.46: continue
                for i in range(-65,72,16):
                    line(i,b+97*a,i,b+119*a,'#b6b7b5',7)
                line(6*a,b+128*a,72*a,b+128*a,'#d3d5d5',4)
for step in range(2):
    for vertical in [True,False]:
        for pos in (xs if vertical else zs):
            street(base,pos,vertical,step)
for x,y in [(14,38.6),(15,48.7),(25,40),(39,36),(56,36),(65,9),(67,56),(72,43),(37,14),(84,30)]:
    x,y=int(x*P),int(y*P)
    draw.rectangle((x-100,y-50,x+100,y+50),outline='#dbce9f',width=3)
    draw.text((x,y),'07  /  УЗЕЛ',font=font(48),fill='#dddcc8',anchor='mm')
    for i in range(-90,100,19):
        draw.line((x+i,y+56,x+i-12,y+72),'#e2ba68',9)
for x,y in [(6.8,46.4),(14,45.9),(17.2,39.6),(36,32),(46,34),(73,32),(80,25)]:
    for i in range(8):
        draw.line((x*P-42+i*17,y*P-35,x*P-42+i*17,y*P+28),'#e0dfcc',2)
for _ in range(1450):
    x,y=random.randrange(W),random.randrange(H)
    a=random.random()*6.28
    for i in range(random.randrange(3,13)):
        a+=random.uniform(-.9,.9)
        nx,ny=x+np.sin(a)*9,y+np.cos(a)*9
        draw.line((x,y,nx,ny),'#3b414c',random.choice([1,1,2]))
        x,y=nx,ny
rut=Image.new('L',(W,H))
rd=ImageDraw.Draw(rut)
for axis in [0,1]:
    for u in [xs,zs][axis]:
        for i in (-56,-21,21,56):
            for j in (-12,12):
                pts=[]
                for k in range(0,max(W,H)+49,40):
                    a=int(u*P+i+j+5*np.sin(k*.018))
                    pts.append((a,k) if axis==0 else (k,a))
                rd.line(pts,182,5)
for _ in range(120):
    x,y=random.randint(0,W),random.randint(0,H)
    for j in (0,27):
        rd.arc((x-155-j,y-155-j,x+155+j,y+155+j),120,246,151,6)
shade=Image.new('L',(W,H))
for x,y in wall:
    ImageDraw.Draw(shade).rectangle((x*P,y*P,(x+1)*P,(y+1)*P),255)
ambient=np.array(shade.filter(ImageFilter.GaussianBlur(21)),dtype='f')*.27
ambient+=np.array(shade.filter(ImageFilter.GaussianBlur(6)),dtype='f')*.32
road=np.asarray(roads.filter(ImageFilter.GaussianBlur(8)),dtype='f')/255
tracks=np.asarray(rut.filter(ImageFilter.GaussianBlur(1)),dtype='f')/255
dust=.27*noise(W,H,93)+.13*noise(W,H,37)+.154*noise(W,H,13)+.091*noise(W,H,5)+.055*noise(W,H,1)
marks=np.array(base,dtype='f').mean(axis=-1)
paint=np.clip((marks-145)/82,0,1)*np.clip(.48+dust*1.4,0,1)
# Broken curbs and fan-shaped blast marks surround old impact centers.
rubble=np.clip(.65-road*.72+dust+ambient*.017,0,1)
soot=np.zeros_like(dust)
for px,py in [(6,39),(13,44),(18,36),(43,35),(58,26),(78,29),(21,31),(69,53),(24,48),(38,39),(9,57),(51,35),(83,22)]+[(random.randint(3,93),random.randint(3,69)) for _ in range(85)]:
    r=random.randint(42,118)
    x,y=px*P,py*P
    dy,dx=np.mgrid[-r:r,-r:r]
    dist=(dx**2+dy**2)**.5/r
    mask=np.maximum(0,1-dist+dust[y-r:y+r,x-r:x+r]*.29)
    soot[y-r:y+r,x-r:x+r]+=mask
    rubble[y-r:y+r,x-r:x+r]+=mask*.722
field=174+np.clip((marks-120)*.29,-25,0)-ambient*1.18+10*dust-tracks*45-105*soot
rgb(np.stack([255*rubble,255*paint,field],2)).save(OUT/'sector07.jpg',quality=95,subsampling=0)
