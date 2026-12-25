"""Shared UV atlas. Run from the repository root with Pillow, NumPy and SciPy."""
from mesh import OUT
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import gaussian_filter
import os,random
rng=np.random.default_rng(731)
random.seed(731)
def noise(w,h,p,q=None):
    a=rng.standard_normal((max(2,int(h/(q or p))),max(2,int(w/p))),dtype='f')
    return np.asarray(Image.fromarray(a).resize((w,h),Image.Resampling.BICUBIC))
def font(size):
    return ImageFont.truetype(os.environ.get('ACC_FONT','/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf'),size)
def rgb(a):
    return Image.fromarray(np.clip(a,0,255).astype('uint8'))
def atlas():
    maps=[Image.new('RGB',(2048,2048)) for _ in range(3)]
    for i in range(16):
        sheet=Image.new('RGB',(512,512),'#eaedef')
        d=ImageDraw.Draw(sheet)
        def label(pos,s,n,col='#e8e7e1'):
            d.text(pos,s,font=font(n),fill=col,anchor='mm')
        if i==4: # deck
            d.rectangle((0,0,512,512),'#434c59')
            for y in range(0,512,64):
                for x in range(0,512,85):
                    d.rectangle((x+1,y+1,x+84,y+63),'#68717c',outline='#909598',width=1)
                    for j in (5,78): d.ellipse((x+j,y+4,x+j+2,y+7),'#1e2631')
            for x in (37,471): d.line((x,0,x,512),'#e2ddd2',4)
            for x in (55,450):
                for j in range(24,512,44): d.rectangle((x,j,x+4,j+20),'#ffb638')
            d.ellipse((157,157,355,355),outline='#d5d4d1',width=7)
            label((256,242),'H',141)
            label((256,409),'R I   /   0 7',39)
        elif i==5:
            d.rectangle((0,0,512,512),'#292e32')
            for x in range(-300,600,100):
                d.polygon(((x,512),(x+51,512),(x+255,0),(x+204,0)),'#e8ab36')
        elif i==6:
            d.rectangle((0,0,512,512),'#343942')
            d.rectangle((22,30,30,482),'#ffc14e')
            label((262,180),'R I   0 7',249)
            label((263,355),'RHODES  ISLAND',79)
            d.rectangle((72,425,453,454),'#acb5bc')
        elif i==7:
            d.rectangle((0,0,512,512),'#2f3841')
            for y in range(23,501,22):
                d.rectangle((20,y,492,y+9),'#121c26')
                d.line((22,y+10,490,y+10),'#717880',3)
            for x in (20,252,489): d.rectangle((x-4,17,x+4,495),'#535f6a')
        elif i==8:
            d.rectangle((0,0,512,512),'#88332a')
            for x in (35,475): d.line((x,0,x,512),'#deaf7a',7)
            label((256,280),'07',420)
            label((256,66),'СЕКТОР',57)
        elif i==9:
            d.rectangle((0,0,512,512),'#141b24')
            for y in range(4):
                for x in range(7):
                    a,b=74*x,128*y
                    d.rectangle((a+4,b+4,a+70,b+122),random.choice(['#485667','#7d8694','#364252','#232e3c','#293342','#d49a60']))
                    d.rectangle((a+4,b+5,a+70,b+11),'#9197a1')
                    d.rectangle((a+4,b+38,a+70,b+43),'#171f26')
        elif i==10:
            d.rectangle((0,0,512,512),'#272f3c')
            label((256,193),'ТРАНЗИТ',133)
            d.rectangle((45,295,467,302),'#db8c44')
            label((256,380),'ПЛАТФОРМА    07',61)
        elif i==11:
            d.rectangle((0,0,512,512),'#626c76')
            for x in range(20,500,32): d.rectangle((x,30,x+14,482),'#242f3b')
            for y in (21,240,482): d.rectangle((12,y,492,y+8),'#abb2b8')
        elif i==12:
            d.rectangle((0,0,512,512),'#4d5664')
            for y in (5,255):
                for x in (5,255):
                    d.rectangle((x+9,y+10,x+244,y+245),'#939fa9',outline='#bec6c8',width=5)
                    for j in (28,218):
                        for k in (28,218): d.ellipse((x+j,y+k,x+j+7,y+k+7),'#3b4146')
        elif i==13:
            d.rectangle((0,0,512,512),'#e6e6da')
            d.rectangle((69,192,443,323),'#c43b2a')
            d.rectangle((192,69,323,443),'#c43b2a')
        elif i==14:
            d.rectangle((0,0,512,512),'#24313e')
            for y in range(22,495,42):
                d.rectangle((16,y,496,y+19),'#617080')
                d.line((16,y,496,y),'#96a3ac',5)
        elif i==15:
            d.rectangle((0,0,512,512),'#b55032')
            label((256,225),'ПРОМ',190)
            label((256,399),'07    /    ВХОД',73)
        broad=noise(512,512,72)
        grain=noise(512,512,1)
        stain=noise(512,512,10)+noise(512,512,3,80)
        wear=grain*5+stain*5+broad*7
        y,x=np.indices((512,512))
        edge=np.minimum.reduce([x,y,511-x,511-y])
        if i==1:
            wear=grain*11+broad*16+stain*10
            wear[(x%254<3)|(y%254<3)]-=60
        if i==2: wear=grain*6+broad*15+stain*6
        if i==3: wear=grain*1.8+broad*3
        if i!=3:
            for _ in range(52):
                a,b=random.randrange(512),random.randrange(512)
                d.line((a,b,a+random.randrange(-27,31),b+random.randrange(25)),'#899098',1)
        color=np.array(sheet,dtype='f')+wear[:,:,None]
        color-=np.maximum(0,18-edge)[:,:,None]*1.8
        metal=[140,0,0,10,108,90,88,175,18,160,65,144,145,32,110,40][i]
        rough=209-metal*.45+wear*.68
        normal_height=gaussian_filter(color.mean(2),.85)
        dy,dx=np.gradient(normal_height)
        ao=243+np.minimum(wear,0)*.55
        for im,data in zip(maps,[color,np.stack([ao,rough,0*rough+metal],2),np.stack([128-dx*1.2,128+dy*1.2,0*dy+252],2)]):
            im.paste(rgb(data),(512*(i%4),512*(i//4)))
    for im,n in zip(maps,['paint','orm','normal']): im.save(OUT/(n+'.png'))
if __name__=='__main__': atlas()
