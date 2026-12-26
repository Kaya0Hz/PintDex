"""Lift the purple splash off the notes paper: a patch of clean paper to cover it, and the ink alone."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, binary_dilation, label
ROOT=Path(__file__).resolve().parents[2]/'assets/back-card'
f=ROOT/'paper-background-lined1.png'
a=np.asarray(Image.open(f).convert('RGBA')).astype(float)/255; p=a[...,:3]; h,w=p.shape[:2]
ink=(p[...,0]+p[...,2])/2-p[...,1]                       # purple has far less green than paper or the blue rules
yy,xx=np.mgrid[:h,:w]; region=(yy>205)&(xx>285)
raw=np.where(region&(a[...,3]>.1),np.clip((ink-.045)/.15,0,1),0)
mask=binary_dilation(raw>.02,iterations=4)
# clean paper: the same rows from the clear middle of the page, matched to the paper's shading here
shift=np.where(xx<400,130,np.where(xx<500,230,330)); src=p[yy,xx-shift]; sa=a[...,3][yy,xx-shift]>.9; ok=(~mask)&(a[...,3]>.9)&(xx>230)
def low(im,m,s=22): return gf(im*m[...,None],(s,s,0))/np.maximum(gf(m.astype(float),s),1e-3)[...,None]
target=low(p,ok); clean=np.clip(np.where(sa[...,None],src*target/np.maximum(low(src,sa),.05),target),0,1)
# how much ink sits on each pixel, and its own light and dark
K=np.median(p[raw>.95],axis=0); d=clean-K; al=np.clip(((clean-p)*d).sum(2)/(d*d).sum(2)*1.05,0,1)*np.clip(raw*6,0,1)*mask
own=(p-clean*(1-al[...,None]))/np.maximum(al,.15)[...,None]; shade=np.clip(own.mean(2)/K.mean(),.6,1.5); shade=np.where(al>.35,shade,1)
base=np.array([0x80,0x33,0xA8])/255
sp=np.dstack([np.clip(base*shade[...,None]*.95,0,1),al*np.minimum(a[...,3],1)])
soft=np.clip(gf(mask.astype(float),1.2)*1.6,0,1)*a[...,3]
def save(rgb,alpha,name):
    alpha=np.where(alpha<.01,0,alpha); rgb=np.where(alpha[...,None]>0,rgb,0)
    Image.fromarray((np.dstack([rgb,alpha])*255).round().astype('uint8'),'RGBA').save(ROOT/name,optimize=True)
save(clean,soft,'notes-splash-cover.png'); save(sp[...,:3],sp[...,3],'notes-splash.png')
