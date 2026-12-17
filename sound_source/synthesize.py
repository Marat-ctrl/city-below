"""Generate the original City Below sound bank. No external samples.
Run with NumPy, scipy and soundfile. Loop spectra use whole bins to avoid clicks.
"""
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt
import soundfile as sf

OUT = Path(__file__).resolve().parents[1] / 'assets' / 'audio' / 'line_1'
OUT.mkdir(exist_ok=True, parents=True)
rng = np.random.default_rng(411)
RATE = 44100
tau = np.pi*2


def time(seconds):
    return np.arange(round(seconds*RATE))/RATE


def sin(hz,t):
    return np.sin(tau*hz*t)


def band(t,hz,width,order=2):
    # Gaussian noise through a smooth bandpass, cyclic at the buffer boundaries.
    f = np.fft.rfftfreq(len(t), 1/RATE)
    spectrum = (1+((f-hz)/width)**2)**(-order/2)
    spectrum *= 1-np.exp(-(f/38)**4)
    signal = np.fft.irfft(spectrum*(rng.normal(size=len(f))+1j*rng.normal(size=len(f))), n=len(t))
    return signal/np.std(signal)


def edge(t, attack, decay):
    return (1-np.exp(-np.maximum(t,0)/attack))*np.exp(-np.maximum(t,0)/decay)


def save(name,mix,loop=False,stereo=.0):
    if stereo:
        # Keep low frequencies centred. Decorrelate the high-frequency reflections.
        top = sosfilt(butter(2,340,fs=RATE,btype='high',output='sos'),np.tile(mix,2))[len(mix):]
        side = (np.roll(top,327)-np.roll(top,841)+np.roll(top,706))*stereo
        mix = np.stack((mix-side,mix+side),axis=-1)
    if not loop:
        mix[:44] *= np.linspace(0,1,44).reshape(mix[:44].shape[:1]+(1,)*(mix.ndim-1))
        mix[-420:] *= np.linspace(1,0,420).reshape((420,)+(1,)*(mix.ndim-1))
    mix = np.tanh(.246*mix/np.std(mix))*.86
    sf.write(OUT/(name+'.ogg'),mix,RATE,format='OGG',subtype='VORBIS')


def knock(t,offset,body=102,metal=545):
    u=t-offset
    return (sin(body,u)+.62*sin(body*1.72,u)+.24*sin(metal,u))*edge(u,.001,.052) + \
        .36*band(t,1700,1260)*edge(u,.0006,.015)+.22*band(t,185,58)*edge(u,.002,.112)


def loops():
    t=time(8)
    fan = .57*band(t,114,64)+.25*band(t,470,220)+.063*band(t,2850,1400)
    grid = .24*sin(60,t)+.12*sin(180,t)+.11*sin(360.25,t)
    save('platform',fan*(1+.09*sin(.375,t))+grid+.077*band(t,1100,220),True,.23)
    save('fan',band(t,97,32)*.35+sin(120,t)*.22+sin(241,t)*.068+
         .17*band(t,610,434)+.14*band(t,320,49)*(1+.17*sin(15,t)),True,.12)
    save('bore',.63*band(t,82,52)+.37*band(t,238,140)+.14*band(t,1050,470)+
         .072*band(t,2700,1450),True,.3)
    # A distant vehicle passing beyond the plaza, and a pair of sparrow calls.
    t=time(16)
    wind = band(t,190,126)*.52+band(t,845,740)*.21+band(t,3450,2400)*.10
    outdoor = wind*(.79+.14*sin(.125,t)+.094*sin(.3125,t))
    for start in [3.8,11.1]:
        u=t-start
        outdoor += np.exp(-.4*u*u)*(.61*band(t,644,505)+.22*band(t,2420,650)+
                                  .15*sin(138-2.6*u,u)+.36*band(t,127,13))
    for start in [2.26,2.52,8.35,8.54,8.71,13.4]:
        u = t-start
        outdoor += .084*sin(rng.uniform(2650,3410)+4700*u+43*sin(48,u),u)*np.exp(-670*u**2)
    save('plaza',outdoor,True,.25)
    t=time(6)
    grit = band(t,142,58)*.68+band(t,356,158)*.27+band(t,1280,627)*.14+band(t,2690,740)*.061
    save('roll',grit*(1+.14*sin(3.5,t)+.08*sin(16,t)+.12*band(t,7,5)*.4)+.48*band(t,74,25),True,.22)
    # DC motor gear mesh, sidebands, flux ripple and bearing noise.
    phase = tau*51*t + .08*sin(3.5,t) + .16*sin(1,t)
    motor = sum(weight*np.sin(phase*order) for order,weight in
                [(1,.48),(2,.72),(3,.24),(5,.21),(6,.23),(11,.14),(12,.09),(24,.039)])
    save('traction',motor*(.98+.11*sin(17,t))+.64*band(t,118,38)+
         .21*band(t,571,220)+.115*band(t,1405,89),True,.09)
    whine = band(t,1935,12)*.15+band(t,784,10)*.24+band(t,2723,34)*.12
    save('flange',(.31*band(t,610,520)+whine*(1+.55*sin(.5,t)+.19*sin(7,t))+
         .19*band(t,1540,750)),True,.14)
    save('brake',band(t,270,115)*.4+band(t,1105,680)*.22+band(t,4170,1560)*.10+
         .074*band(t,2370,27)+.14*band(t,550,9)*(1+.28*sin(3,t)),True,.18)


def events():
    t=time(.49)
    save('joint',knock(t,.003,81,920)+.52*knock(t,.032,129,730)+.16*knock(t,.11,98,401))
    for i in range(3):
        save('step'+str(i),.48*knock(t,.005,88+i*9,350)+.25*knock(t,.114+i*.007,133,416)+
             .58*band(t,1680,1010)*edge(t,.016,.027)+.15*band(t,5100,1550)*edge(t-.073,.02,.036))
    t=time(1.38)
    save('release',band(t,1090,845)*edge(t,.022,.28)+.53*band(t,4900,2060)*edge(t,.03,.146)+
         .7*knock(t,.023)+.47*band(t,390,129)*edge(t-.129,.07,.29),False,.2)
    # A short two-note close warning, then the drive and rubber meeting the jamb.
    for close in (True,False):
        env = np.clip(np.minimum((t-.05)*6,(1.02-t)*7),0,1)
        slide = env*(.14*band(t,137,55)+.12*band(t,410,171)+.038*band(t,1963,1120)+
                     .087*sin(281,t+.007*sin(.94,t)))
        slide += .16*knock(t,.017)+knock(t,1.011,80,540)+.46*knock(t,1.049,98,790)
        slide += .24*band(t,1570,825)*edge(t-.065,.031,.18)
        if close:
            for start,f in [(.002,987.77),(.325,783.99)]:
                u=t-start
                slide += .55*edge(u,.005,.241)*(sin(f,u)+.18*sin(f*2.013,u)+.067*sin(f*3.04,u))
        save('close' if close else 'open',slide,False,.09)
    t=time(.97)
    save('cab',.63*knock(t,.004,166,2081)+knock(t,.631,100,1312)+.32*knock(t,.69,189,822)+
         .058*band(t,640,73)*np.sin(np.clip(t/.65,0,1)*np.pi)**2)


if __name__ == '__main__':
    loops()
    events()
