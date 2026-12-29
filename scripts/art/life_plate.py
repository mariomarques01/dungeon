"""The heart of each half, cut from the approved layout, and the arena that receives it.

Usage: life_plate.py layout.png arena.webp   (repository root; once, on the arena
with the wall between the torches). The layout is the 941 x 1672 mock-up of the match.
"""
import sys
import cv2,numpy as np
im=cv2.imread(sys.argv[1]); X0,X1,Y0,Y1=275,667,78,256
c=cv2.resize(im[Y0:Y1,X0:X1],None,fx=2,fy=2,interpolation=cv2.INTER_LANCZOS4)
H,W=c.shape[:2]; P=lambda pts:np.int32([[(x-X0)*2,(y-Y0)*2] for x,y in pts])
b,g,r=[c[...,i].astype(int) for i in range(3)]
gold=((g>62)&(r-b>45)&(r>105)).astype(np.uint8)
mask=np.full((H,W),cv2.GC_PR_BGD,np.uint8); mask[gold>0]=cv2.GC_PR_FGD
solid=np.zeros((H,W),np.uint8)
cv2.fillPoly(solid,[P([(288,151),(654,151),(654,208),(288,208)])],1)
heart=[(471,137),(488,126),(508,126),(524,142),(526,163),(516,187),(495,210),(471,232),(447,210),(426,187),(415,163),(418,142),(434,126),(454,126)]
cv2.fillPoly(solid,[P(heart)],1)
mask[solid>0]=cv2.GC_FGD
# away from the ornament: certain background
far=np.zeros((H,W),np.uint8)
cv2.fillPoly(far,[P([(275,78),(350,78),(350,128),(355,144),(298,144),(275,144)])],1)
cv2.fillPoly(far,[P([(667,78),(590,78),(590,128),(587,144),(644,144),(667,144)])],1)
cv2.fillPoly(far,[P([(350,78),(446,78),(440,114),(350,128)])],1);cv2.fillPoly(far,[P([(590,78),(496,78),(502,114),(590,128)])],1)
cv2.fillPoly(far,[P([(275,216),(352,216),(420,232),(440,256),(275,256)])],1);cv2.fillPoly(far,[P([(667,216),(592,216),(524,232),(502,256),(667,256)])],1)
mask[(far>0)&(solid==0)]=cv2.GC_BGD
cv2.grabCut(c,mask,None,np.zeros((1,65)),np.zeros((1,65)),6,cv2.GC_INIT_WITH_MASK)
m=((mask==1)|(mask==3)).astype(np.uint8)
n,l,st,_=cv2.connectedComponentsWithStats(m); m=(l==1+np.argmax(st[1:,4])).astype(np.uint8)
# straight ends
m[:,:(288-X0)*2]&=0; m[:,(655-X0)*2:]&=0
cap=np.zeros((H,W),np.uint8)
def capsule(a,x0,y0,x1,y1,v):
    x0,x1=(x0-X0)*2,(x1-X0)*2;y0,y1=(y0-Y0)*2,(y1-Y0)*2;R=int((y1-y0)/2);cy=int((y0+y1)/2)
    cv2.rectangle(a,(int(x0+R),int(y0)),(int(x1-R),int(y1)),v,-1);cv2.circle(a,(int(x0+R),cy),R,v,-1);cv2.circle(a,(int(x1-R),cy),R,v,-1)
capsule(cap,280,163,662,194,1); m|=cap
# number out of the heart
num=np.zeros((H,W),np.uint8); box=P([(446,158),(496,193)])[0:2]
x0,y0=box[0];x1,y1=box[1]
sub=c[y0:y1,x0:x1].astype(int); num[y0:y1,x0:x1]=((sub[...,1]>95)&(sub[...,0]>95)).astype(np.uint8)
num=cv2.dilate(num,np.ones((13,13)))
clean=cv2.inpaint(c,num,7,cv2.INPAINT_TELEA)
sm=cv2.GaussianBlur(clean,(0,0),5); w=cv2.GaussianBlur(num.astype(np.float32),(0,0),2)[...,None]
clean=(clean*(1-w)+sm*w)
# open window
win=np.zeros((H,W),np.uint8); capsule(win,285,167,657,192,1)
hm=np.zeros((H,W),np.uint8); cv2.fillPoly(hm,[P(heart)],1)
win[cv2.dilate(hm,np.ones((3,3)))>0]=0
a=cv2.GaussianBlur(m.astype(np.float32),(0,0),1.0); a*=1-cv2.GaussianBlur(win.astype(np.float32),(0,0),.8)
o=np.dstack([np.clip(clean,0,255),a*255]).astype(np.uint8)
o=o.astype(np.float32);H,W=o.shape[:2]
# rails end in a slant that meets the rounded end of the bar
cut=np.zeros((H,W),np.uint8)
for f in (lambda x:x,lambda x:W-1-x):
    for pts in ([(0,120),(66,120),(48,146),(24,169),(0,169)],[(0,285),(66,285),(50,258),(24,234),(0,234)]):
        cv2.fillPoly(cut,[np.int32([[f(x),y] for x,y in pts])],1)
a=o[...,3]/255*(1-cv2.GaussianBlur(cut.astype(np.float32),(0,0),.8))
body=cv2.GaussianBlur(np.roll(a,7,0),(0,0),7)*.6
win=np.zeros((H,W),np.float32);cv2.rectangle(win,(20,178),(W-20,228),1,-1)
body*=1-win
t=a+body*(1-a);rgb=o[...,:3]*(a/np.maximum(t,1e-3))[...,None]
cv2.imwrite('godot/tavern_assets/royal/life_plate.webp',np.dstack([rgb,t*255]).clip(0,255).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,95])
im=cv2.imread(sys.argv[2]).astype(np.float32);out=im.copy()
def put(x0,x1,y0,y1,src,soft):
    global out
    m=np.zeros(im.shape[:2],np.float32);m[y0:y1,x0:x1]=1;m=cv2.GaussianBlur(m,(0,0),soft)[...,None]
    n=out.copy();pad=int(soft*3);X0,X1,Y0,Y1=x0-pad,x1+pad,y0-pad,y1+pad
    rows=np.array([src(y) for y in range(Y0,Y1)]);n[Y0:Y1,X0:X1]=im[rows][:,X0:X1]
    out=out*(1-m)+n*m
# red cloth up to the beam, purple cloth above it
def mirror(lo,hi):
    span=hi-lo
    def f(y):
        k=(y-hi)%(2*span);return hi-1-k if k<span else lo+k-span
    return f
put(334,752,166,214,lambda y:216+abs(y-216),3)
put(362,724,82,166,mirror(8,40),3)
put(340,746,152,166,mirror(8,40),2)
put(362,728,1004,1048,lambda y:max(940,1000-abs(y-1000)),3)
cv2.imwrite(sys.argv[2],out.clip(0,255).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,95])
