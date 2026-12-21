"""Offline scenery bake. Run from the repository root with Pillow, numpy and Microsoft YaHei."""
from pathlib import Path
from random import Random
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path("assets/image")
rng = Random(101)
noise = np.random.default_rng(101)


def grain(w, h, size):
    a = noise.standard_normal((max(2,h//size), max(2,w//size))).astype("f")
    return np.asarray(Image.fromarray(a).resize((w,h), Image.Resampling.BICUBIC))


def rgb(array):
    return Image.fromarray(np.clip(array,0,255).astype("uint8"))


def shade(color, factor):
    return tuple(min(255,int(c*factor)) for c in color)


def label(x,y,text,size,color,stroke=0):
    font = ImageFont.truetype("C:/Windows/Fonts/msyhbd.ttc",size)
    draw.text((x,y),text,font=font,anchor="mm",fill=color,stroke_width=stroke)


def gradient(x,y,w,h,top,bottom):
    for i in range(h):
        draw.line((x,y+i,x+w-1,y+i),tuple(round(a+(b-a)*i/h) for a,b in zip(top,bottom)))


def rect(x,y,w,h,color):
    draw.rectangle((x,y,x+w-1,y+h-1),color)


# One opaque sheet for the administration building, the perimeter and the parking lot.
atlas = Image.new("RGB",(1024,1024),"#9caeb8")
draw = ImageDraw.Draw(atlas)
gradient(0,0,1024,344,(255,246,226),(201,195,177))
for x in range(0,1024,32):
    rect(x,0,1,344,"#c5bfaf")
for y in range(0,344,16):
    rect(0,y,1024,1,"#cec8b6")
for y in [27,188]:
    for i in range(11):
        x=13+92*i
        rect(x-3,y-3,83,118,"#928d80")
        rect(x,y,79,112,"#f9f6ed")
        boost=rng.uniform(.82,1.12)
        gradient(x+3,y+3,73,105,shade((41,65,86),boost),shade((122,175,193),boost))
        for j in range(18):
            px=x+3+4*j
            height=int(19+11*math.sin(px*.09)+rng.random()*10)
            rect(px,y+108-height,4,height,shade((45,81,86),rng.uniform(.85,1.10)))
        if i%4!=1:
            w=rng.randint(6,27)
            for j in range(w):
                rect(x+4+j,y+4,1,103,shade((190,196,188),.73+.21*math.cos(j*.81)))
        for dx in [2,26,50,74]:
            rect(x+dx,y+2,3,109,"#d9e5de")
            rect(x+dx+3,y+3,1,106,"#4b5a5d")
        rect(x+2,y+29,75,4,"#dce5df")
        rect(x-5,y+111,89,5,"#fffff8")
        gradient(x-4,y+116,88,8,(99,96,87),(206,204,189))
for y in [0,152]:
    rect(0,y,1024,11,"#36546a")
    rect(0,y+1,1024,3,"#84acbc")
    gradient(0,y+11,1024,15,(117,115,104),(220,214,196))
rect(0,318,1024,26,"#64757a")
for x in [93,307,699,909]:
    rect(x,16,6,302,"#969890")
    rect(x,16,3,302,"#ffffee")
for x in [92,829]:
    rect(x,125,55,27,"#53636b")
    rect(x-3,120,54,29,"#f4f5ea")
    draw.ellipse((x+1,122,x+25,146),fill="#687582")
    for dx in range(30,47,3):
        rect(x+dx,125,2,17,"#9caaaa")
# Recessed lobby with a transom, sliding doors and reflective safety strips.
rect(414,174,196,170,"#263744")
gradient(426,188,172,153,(24,40,47),(74,118,128))
for x in [426,461,510,560,595]:
    rect(x,188,4,155,"#abc3c8")
    rect(x+4,188,2,155,"#1e313e")
for y in [211,335]:
    rect(426,y,173,4,"#acc4c7")
rect(426,264,173,9,"#eb432b")
for x in [500,521]:
    rect(x,253,3,32,"#fff8de")
for x in [381,620]:
    rect(x,215,24,88,"#bd3122")
    for i,c in enumerate("欢迎学员"):
        label(x+12,225+20*i,c,16,"#fff6db")

# Skyline includes the courtyard fence. Roof heights are varied along its length.
gradient(0,352,1024,288,(95,178,229),(229,240,235))
for k in range(30):
    x,y=rng.randrange(1024),rng.randrange(360,447)
    for j in range(4):
        a=x+rng.randrange(-40,41)
        draw.ellipse((a,y-rng.randrange(12),a+60,y+6),fill="#dceaf2")
for x in range(-20,1024,74):
    y=rng.randrange(389,477)
    color=rng.choice([(199,206,202),(183,196,201),(205,212,213)])
    rect(x,y,75,600-y,color)
    rect(x+12,y-6,25,6,color)
    rect(x+53,y,22,600-y,shade(color,.82))
    for v in range(y+6,570,14):
        for u in [4,13,24,33,43,59]:
            rect(x+u,v,6,8,shade((120,148,162),rng.uniform(.87,1.28)))
        rect(x,v+10,54,2,shade(color,1.08))
for x in range(0,1024,4):
    h=25+int(14*math.sin(x*.06))+rng.randrange(14)
    rect(x,593-h,4,h,shade((78,116,97),rng.uniform(.88,1.14)))
rect(0,590,1024,50,"#d8d8ca")
rect(0,590,1024,4,"#56676c")
rect(0,594,1024,4,"#afb4ad")
rect(0,627,1024,13,"#69797d")
for x in range(0,1024,64):
    rect(x,586,8,54,"#fbf7e7")
    rect(x+8,589,4,51,"#9daba5")
    rect(x-2,585,13,4,"#526672")
rect(0,648,512,104,"#173d57")
rect(0,649,512,4,"#7093a6")
rect(0,745,512,4,"#f4b038")
for i,c in enumerate("向阳驾校"):
    label(79+i*118,699,c,78,"#061c29",2)
    label(77+i*118,695,c,78,"#fffcf3",2)
for i,text in enumerate(["科目二   倒车入库","学员候考区"]):
    x=520+i*254
    rect(x,648,246,72,"#165785")
    draw.rectangle((x+3,651,x+242,715),outline="#fffbed",width=2)
    label(x+123,682,text,25,"white")
gradient(0,768,512,64,(103,153,48),(23,56,42))
for j in range(6300):
    x,y=rng.randrange(512),rng.randrange(768,832)
    draw.ellipse((x,y,x+4,y+2),shade((85,135,51),rng.uniform(.58,1.51)*(1-(y-768)/106)))
# Front elevation of parked training cars.
gradient(520,736,248,160,(239,240,231),(146,158,167))
gradient(523,740,242,68,(35,55,68),(100,142,156))
for x in [558,680]:
    draw.rounded_rectangle((x,768,x+45,802),radius=9,fill="#374952")
rect(520,804,248,10,"#233844")
gradient(520,814,248,31,(217,225,222),(255,255,248))
rect(520,845,248,22,"#26333d")
for x in [526,702]:
    rect(x,845,60,16,"#f8f9ec")
    rect(x+6,848,17,11,"#ffd586")
for y in [847,852,857]:
    rect(589,y,108,2,"#91a5aa")
rect(534,875,220,12,"#202e37")
rect(610,863,69,24,"#ffcb30")
label(645,873,"A·082学",15,"#2d241b")
rect(784,736,232,60,"#f6be1f")
label(900,764,"教  练  车",39,"#191e28")
rect(784,809,232,74,"#d63826")
label(900,844,"安全第一",42,"#fff6db")
gradient(0,848,504,168,(87,136,167),(22,53,69))
for x in range(0,504,63):
    rect(x,848,6,168,"#d7e6e8")
    rect(x+6,848,4,168,"#2e3e42")
rect(0,940,504,7,"#f7fcf6")
rect(0,978,504,7,"#f94c32")
rgb(np.asarray(atlas)+grain(1024,1024,1)[:,:,None]*2.2).save(OUT/"yard.jpg",quality=93,subsampling=0)

# Tree cutouts use two different silhouettes, fine branches and clusters of sunlit leaves.
trees=Image.new("RGBA",(1024,512))
draw=ImageDraw.Draw(trees)
for k in range(2):
    center=206+414*k
    clusters=[]
    for j in range(82):
        angle=rng.random()*math.tau
        r=rng.random()**.53
        dx=math.cos(angle)*r*(149-24*k)
        dy=math.sin(angle)*r*124
        x,y=center+dx,181+dy+abs(dx)*.12
        draw.line([(center,370),(center+dx*.19,300),(center+dx*.7,y+38),(x,y)],"#4e4333",rng.randint(2,6))
        clusters.append((x,y,rng.randrange(24,49)))
    for x,y,r in sorted(clusters,key=lambda p:-p[1]):
        base=(64+12*k,107+7*k,42-7*k)
        sunlight=rng.uniform(.77,1.18)*(1.37-y/515)
        for j in range(130):
            a=rng.random()*math.tau
            d=rng.random()**.5
            ox,oy=math.cos(a)*d,math.sin(a)*d
            px,py=x+ox*r,y+oy*r
            light=(.93-.32*oy-.13*ox)*sunlight
            draw.ellipse((px-6,py-4,px+6,py+5),shade(base,light))
            for _ in range(3):
                u,v=px+rng.uniform(-6,6),py+rng.uniform(-6,6)
                draw.ellipse((u,v,u+3,v+2),shade(base,light*rng.uniform(.66,1.68)))
for x,y,text in [(926,100,"10"),(926,300,"停")]:
    if text=="10":
        draw.ellipse((x-92,y-92,x+92,y+92),"#df2519")
        draw.ellipse((x-73,y-73,x+73,y+73),"#fffcf2")
        label(x,y-6,text,91,"#12191f",2)
    else:
        for radius,color in [(98,"#cf241b"),(93,"white"),(89,"#d7251e")]:
            draw.regular_polygon((x,y,radius),8,fill=color)
        label(x,y-5,text,104,"white",1)
trees.quantize(255,method=Image.Quantize.FASTOCTREE).convert("RGBA").save(OUT/"leaves.png",optimize=True)

# Top-down bake. A 40 m square centered on the training lot, +Z points up.
n=1024
z,x=np.mgrid[20:-20:complex(n),-20:20:complex(n)].astype("f")
surface=sum(grain(n,n,size)*scale for size,scale in [(1,10),(3,4),(9,3),(32,4),(90,5)])
for s in [-1,1]:
    for j in range(13):
        offset=rng.uniform(-.26,.26)
        tire=rng.choice([-.72,.72])+offset
        dist=np.hypot(x-s*3.82,z-.65)-(3.82+tire)
        dist=np.where(s*x>3.82,z-4.47-tire,np.where(z<.65,s*x+tire,dist))
        surface-=np.exp(-(dist/.105)**2)*rng.uniform(1,3)
    for j in range(6):
        surface-=np.exp(-((x-s*.73-rng.uniform(-.2,.2))/.11)**2)*2
for y in [-7.4,12.35]:
    surface-=30*np.exp(-((z-y)/.35)**2)
for y in [-6.35,11.84]:
    surface-=11*np.exp(-((z-y)/.03)**2)
shadow=Image.new("L",(n,n))
draw=ImageDraw.Draw(shadow)
def oval(cx,cz,w,h,value):
    u,v=(20+cx)*25.6,(20-cz)*25.6
    draw.ellipse((u-w*25.6,v-h*25.6,u+w*25.6,v+h*25.6),value)
for s in [-1,1]:
    for cx,cz in [(17,j*5) for j in range(-3,4)]+[(j*4.2+2.4,13.2) for j in range(1,4)]+[(4.54,14.5)]+[(j*5-2,-8.7) for j in range(1,4)]:
        for i in range(110):
            a=rng.random()*math.tau
            r=rng.random()**.5
            oval(s*cx+1.5+2.5*r*math.cos(a),cz-2.45+1.7*r*math.sin(a),.41,.25,rng.randrange(65,110))
        oval(s*cx,cz,.44,.34,130)
    for j in range(5):
        oval(s*(5.2+3.2*j),-13,1.42,2.55,145)
    sx=14.34*s
    draw.polygon([((20+sx+u)*25.6,(20-v)*25.6) for u,v in
                  [(-1.26,-.65),(2.2,-.65),(2.2,8.08),(-1.26,8.08)]],94)
    for j in range(3):
        oval(sx,2.02+j*2.78,.42,1.36,151)
    for dx in [-1.44,1.44]:
        for j in range(4):
            oval(sx+dx,.62+j*2.78,.16,.15,144)
occlusion=np.asarray(shadow.filter(ImageFilter.GaussianBlur(1.2)))/255
road=(np.array([126,128,130])+surface[:,:,None])*(1-occlusion[:,:,None]*[1,.9,.72])
rgb(road).save(OUT/"training-ground.jpg",quality=89)
