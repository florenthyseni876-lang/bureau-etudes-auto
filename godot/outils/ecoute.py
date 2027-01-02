"""Tableau des sons enregistrés par outils/ecoute.sh : niveaux, spectre, ruptures ; écrit aussi un .wav par situation."""
import numpy as np,sys,glob,os,wave
F=44100
def A(f):
    f2=f*f; r=(12194**2*f2*f2)/((f2+20.6**2)*np.sqrt((f2+107.7**2)*(f2+737.9**2))*(f2+12194**2)+1e-30); return r*10**0.1
def db(x): return 20*np.log10(max(x,1e-6))
d=sys.argv[1]
print("| Situation | crête dB | moyen dB | dB(A) | dB(A) 125 ms max | écrêté | centre Hz | <200 | 200-1k | 1k-2,5k | 2,5-6k | >6k | ruptures |\n|"+"---|"*13)
for p in sorted(glob.glob(d+"/*.f32")):
    x=np.fromfile(p,np.float32).reshape(-1,2); m=x.mean(1)
    nom=os.path.basename(p)[:-4]
    if len(m)<2000: print(nom,"vide"); continue
    X=np.fft.rfft(m); f=np.fft.rfftfreq(len(m),1/F); P=np.abs(X)**2; tot=P.sum()+1e-20
    a=np.fft.irfft(X*A(f),len(m))
    b=[P[(f>=u)&(f<v)].sum()/tot*100 for u,v in((0,200),(200,1000),(1000,2500),(2500,6000),(6000,3e4))]
    PA=P*A(f)**2
    # rupture : saut entre deux échantillons sans commune mesure avec ceux d'alentour (le claquement d'un diesel en est un ; à écouter)
    s=np.abs(np.diff(m)); k=np.ones(441)/441; loc=np.sqrt(np.convolve(s*s,k,'same')); pk=np.flatnonzero((s>0.02)&(s>9*loc+0))
    n=0; last=-F
    for i in pk:
        if i-last>441: n+=1
        last=i
    print("| %s | %.1f | %.1f | %.1f | %.1f | %d | %.0f | %s | %d |"%(nom,db(np.abs(x).max()),db(np.sqrt((m*m).mean())),db(np.sqrt((a*a).mean())),db(np.sqrt(np.convolve(a*a,np.ones(5512)/5512,'valid')[::400].max())),int((np.abs(x)>=0.999).sum()),(f*PA).sum()/(PA.sum()+1e-20)," | ".join("%.0f"%q for q in b),n))
    y=(np.clip(x,-1,1)*32000).astype('<i2'); w=wave.open(p[:-4]+".wav","wb"); w.setnchannels(2);w.setsampwidth(2);w.setframerate(F);w.writeframes(y.tobytes())
