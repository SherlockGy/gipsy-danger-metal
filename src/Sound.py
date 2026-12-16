# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "scipy"]
# ///
"""海上出击的立体声拟音和混音。配乐取自输入音频的连续结尾，画面数据由同一套角色和摄影机导出。"""
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage, signal
from scipy.io import wavfile


source, tracking, destination = map(Path, sys.argv[1:4])
prefix = "[sound 出击终混][frame=744]"
if destination.exists():
    raise FileExistsError(destination)

# 母带全段连续，起点放在原结尾前一小节。开头先听见船，第一记配乐重拍切到海上远景。
rate, song = wavfile.read(source)
if song.ndim != 2 or song.shape[1] != 2 or song.dtype != np.int16:
    raise ValueError(prefix+" 需用原始完整配乐的立体声 16 位解码文件")
origin = 239.5
fs = 48000
fps, duration, clap = 24, 56, 744
impact, count = clap/fps, duration*fs
tail = song[round(origin*rate):].astype(np.float64)/32768.
gcd = int(np.gcd(fs, rate))
tail = signal.resample_poly(tail, fs//gcd, rate//gcd, axis=0, window=("kaiser", 10.2))
if len(tail)>count or len(tail)<count-.18*fs:
    raise ValueError(prefix+" 请检查源音乐版本和尾部时长，保留完整余响")
music = np.zeros((count,2))
music[:len(tail)] = tail
del song, tail
stage = np.genfromtxt(tracking, delimiter=",", names=True, encoding="utf-8")
if len(stage)!=duration*96+1 or abs(stage["t"][-1]-duration)>1e-6:
    raise ValueError(prefix+" 声源时轴与画面不符")

rng = np.random.default_rng(232137)
tau = 2*np.pi
t = np.arange(count)/fs
# 低频合成尽量兼容单声道，风雨、近处的高频水珠和空间反射保持较宽的声像。
air = np.zeros_like(music)
hull = np.zeros_like(music)
machines = np.zeros_like(music)
flight = np.zeros_like(music)
kinetic = np.zeros_like(music)
submerged = np.zeros_like(music)
room = np.zeros_like(music)
outdoor = np.zeros_like(music)


def time(sec):
    return np.arange(round(fs*sec))/fs


def rise(x, a, b):
    p = np.clip((x-a)/(b-a), 0., 1.)
    return p*p*(3.-2.*p)


def bell(x, c, w):
    return np.exp(-((x-c)/w)**2)


def rms(x):
    return np.sqrt(np.mean(x*x)+1.e-20)


def db(x):
    return 20*np.log10(rms(x))


def noise(n, low, high):
    # 预卷一小段再截去起振区，低频包络不会在触发时出现滤波器突变。
    pad = max(23, round(fs*1.8/low))
    filt = signal.butter(3, (low,high), fs=fs, btype="bandpass", output="sos")
    y = signal.sosfilt(filt,rng.standard_normal(n+pad))[pad:]
    return y/rms(y)


def flutter(n, rate):
    m = int(n*rate/fs)+2
    return np.interp(np.linspace(0,m-1,n),np.arange(m),rng.random(m))


def track(key, when, detail=0.):
    a = stage[key]
    if detail>0:
        a=ndimage.gaussian_filter1d(a,96*detail)
    return np.interp(when,stage["t"],a)


def stereo(key, when, spread=.97):
    return np.clip(track(key+"Az",when,.048)*spread,-.92,.92)


def send(bus,start,snd,pan=0.,hall=0.,echo=0.):
    j = round(start*fs)
    if j<0:
        raise ValueError(prefix+" 声音起点超出时间线")
    n = min(count-j,len(snd))
    if n<=0:
        return
    angle = (1.+(pan if np.isscalar(pan) else pan[:n]))*(np.pi/4.)
    for c,weight in enumerate([np.cos(angle),np.sin(angle)]):
        channel = snd[:n]*weight
        bus[j:j+n,c] += channel
        if hall:
            room[j:j+n,c] += channel*hall
        if echo:
            outdoor[j:j+n,c] += channel*echo


def section(x,a,b,c,d):
    return rise(x,a,b)*(1.-rise(x,c,d))


def attack(x, a, releasing):
    return rise(x,0,a)*np.exp(-x*releasing)


def integrate(f):
    return tau/fs*np.cumsum(f)


# 阵风先于雨带。低频共用一部分压力场，高频和水滴每侧独立生成。
gust = (.73+.21*np.sin(t*.96)+.34*flutter(count,1.66)+.16*flutter(count,5.7))
exposed = track("rain",t,.047)
trough = 1.-.72*bell(t,impact-.155,.226)
storm = (.19+.83*exposed)*trough*(.94+.26*bell(t,7.9,1.31)+.41*bell(t,20.41,1.061)+.23*bell(t,33.2,2.1))
wind = noise(count,37,122)*.018
for side in (-1.,1.):
    bottom = noise(count,51,193)*.014 + noise(count,183,700)*.008
    salt = noise(count,710,3890)*.0046 + noise(count,2600,12470)*.0025
    salt *= (.42+1.16*flutter(count,7.6))*(.291+.86*exposed)
    send(air,0,((wind+bottom)*gust+salt)*storm,side*.966)
    # 多层雨击。大小与谐振峰成反比，立刻铺展，破碎后只留短促的高频。
    for _ in range(4860):
        a = rng.uniform(.01,duration-.084)
        q = int(a*fs)
        if exposed[q]<.011:
            continue
        x = time(rng.uniform(.008,.057))
        f = rng.uniform(1140,6160)
        env = np.exp(-x*(64+f*.047))*rise(x,0,.00026)
        strength = rng.uniform(.0008,.0079)*storm[q]*(1.+1.31*bell(a,6.9,1.3))
        splash = np.sin(tau*f*x*(1.+1.31*x))+.71*rng.normal(size=len(x))
        send(air,a,splash*env*strength,side*rng.uniform(.08,.98))


def wave(a,power,pan,speed=1.,bus=air):
    # 一个浪头由低频压强、拍击声和略滞后的白水组成。
    x = time(4.87/speed)
    u = x*speed
    trough = attack(u,.149,1.79)
    first = attack(u,.342,1.37)
    tail = attack(u,.741,.961)
    pressure = noise(len(x),31,112)*.043+noise(len(x),71,238)*.027
    water = noise(len(x),166,1379)*(.411+flutter(len(x),11.7))
    foam = noise(len(x),1057,7861)*(.426+flutter(len(x),24.51))
    send(bus,a,(pressure*trough+.033*water*first+.018*foam*tail)*power,pan,echo=.21)
    spray = noise(len(x),268,4587)*flutter(len(x),23.5)
    send(bus,a+.051/speed,spray*.023*tail*power,-.61*pan,echo=.14)


for a,power,pos,speed in [
    (.004,.83,-.67,1.13),(.65,.56,.59,1.34),(2.21,.91,.08,1.17),(2.93,1.31,-.65,1.18),
    (3.19,.71,.49,.92),(4.645,.81,.76,1.32),(5.77,1.28,.51,1.13),(6.21,.65,-.811,1.26),
    (7.12,1.35,.31,.86),(7.84,1.84,-.41,1.06),(8.11,1.51,.216,1.62),
    (19.886,.71,.68,.79),(21.79,1.047,-.17,1.41),(22.26,.871,.19,1.46),
    (23.471,1.63,-.59,1.24),(23.91,1.69,.537,1.19),(24.36,1.91,.31,1.43),
    (29.38,.54,-.71,1.33),(31.976,.96,-.34,1.19),(33.444,.69,.57,1.11),
    (35.219,1.6,-.78,1.29),(35.63,.99,.591,1.56),(36.156,1.62,-.04,1.14),
    (38.176,1.21,.61,1.38),(39.625,.91,-.33,1.34),(42.89,.611,.16,.76),
    (44.331,.826,-.74,1.046),(46.666,.691,.617,1.43),(48.817,.891,-.51,1.01),
    (49.641,1.259,.73,.93),(51.232,1.43,-.55,1.22),(51.611,1.371,.11,.81),
    (51.929,.91,.66,.89),(53.87,.611,-.016,1.112)]:
    wave(a,power,pos,speed)


# 几组云闪合成一次远近分层的滚雷。留传播延迟，短促的白闪不逐帧制造爆音。
def thunder(a,power,pan):
    x = time(6.147)
    y = noise(len(x),24,83)*attack(x,.14,.891)*(.41+1.18*flutter(len(x),7.91))
    y += .584*noise(len(x),63,296)*attack(x,.044,1.876)
    y += .342*noise(len(x),177,1111)*attack(x,.013,11.38)
    send(air,a,power*y,pan,echo=.56)
    for _ in range(4):
        delay = rng.uniform(.064,.76)
        trail = noise(len(x),37,147)*attack(x,.063,rng.uniform(1.41,3.09))
        send(air,a+delay,trail*power*rng.uniform(.166,.469),pan*rng.uniform(-1.,.83),echo=.34)


for f,delay,level,pan in [(31,.457,.044,.311),(72,.273,.079,-.27),(157,.42,.039,.53),(188,.206,.048,.646),
                          (480,.169,.071,-.47),(508,.37,.051,.18),(549,.141,.069,.359),(588,.164,.076,-.18),
                          (768,.192,.101,-.397),(810,.246,.088,.551),(866,.36,.041,.19),(988,.383,.069,.47),
                          (1096,.531,.067,-.321),(1240,.366,.039,.208)]:
    thunder(f/fps+delay,level,pan)


# 激励钢材时，薄板的高频比承力框架消失得快。为大、小尺度保留不同的弯曲模态。
def steel(bus,a,level,pan,scale=1.,decay=1.,inside=0.,clank=.61):
    x = time(2.36*decay+.44)
    base = [49.61,73.39,111.7,174.31,263.41,354.91,482.3,658.91,883.61,1114.1,1564.73,2374.17,3011.38]
    y = np.zeros(len(x))
    snap = 1.-np.exp(-x*147.)
    for j,f in enumerate(base):
        phase = tau*(f*scale*x*rng.uniform(.985,1.015)+(.14+.043*j)*snap)+rng.uniform(-1.6,1.6)
        weight = .47/(1.+.2*j)*rng.uniform(.54,1.06)
        coupling = .83+clank*.35 if j<3 else .29+clank*.91
        y += np.sin(phase)*np.exp(-x*(3.38+.76*j+.105*j*j)/decay)*weight*coupling
    y += .62*noise(len(x),69,462)*np.exp(-x*17.71)
    y += clank*.62*noise(len(x),931,6180)*np.exp(-x*79.)
    y += .38*noise(len(x),29,85)*np.exp(-x*6.51)
    sub = np.sin(tau*(35.8*x+.97*(1.-np.exp(-x*56.71))))*np.exp(-x*6.83)
    send(bus,a,y*level*rise(x,0,.0029),pan,hall=inside,echo=.44*(1.-inside))
    send(bus,a,.661*sub*level*rise(x,0,.004),pan*.28,hall=.31*inside)


def stress(bus,a,length,level,pan,inside=0.,pitch=1.):
    x = time(length)
    u = x/length
    creep = flutter(len(x),5.04)
    friction = flutter(len(x),36.9)
    drag = np.sin(np.pi*u)**.76*(.4+.61*creep)
    hz = pitch*(48.86+3.14*creep-7.04*u)*(1.+.023*friction)
    angle = integrate(hz)
    strained = np.zeros(len(x))
    for j,k in enumerate([1.,1.416,2.21,3.903,5.41,6.974,9.37]):
        strained += np.sin(angle*k+.27*creep+.047*j*friction)/(1.+j*.43)
    scratch = noise(len(x),162,889)*np.maximum(0.,friction-.196)
    hiss = noise(len(x),1340,3760)*flutter(len(x),10.3)
    y = .582*strained+.611*scratch+.152*hiss
    send(bus,a,y*level*drag,pan,hall=inside,echo=.36*(1.-inside))


def valve(bus,a,level,pan,length,inside=0.):
    x = time(length)
    u = x/length
    hiss = noise(len(x),1030,6510)*.48+noise(len(x),284,933)*.62
    y = hiss*(.791+.44*flutter(len(x),47.3))*attack(u,.053,4.31)*(1.-rise(u,.81,1.))
    send(bus,a,y*level,pan,hall=inside,echo=.31*(1.-inside))


# 桅灯继电器和船笛只在出事前发声。最后一个脉冲随电源被水压断，不在尾声给出回应。
def foghorn(a,length,level,key,pan):
    x = time(length+1.93)
    u = section(x,.012,.224,length-.16,length+.147)
    p = np.exp(-np.maximum(x-length,0.)*3.7)*rise(x,0,.19)
    fluct = flutter(len(x),6.4)
    y = np.zeros(len(x))
    for j,mult in enumerate([1.,1.492,2.012]):
        drift = .979+.027*rise(x,0,.22)-.057*rise(x,length-.056,length+.366)
        drift += .0032*np.sin(8.14*x+.837*j)+.0043*fluct
        phase = integrate(key*mult*drift)
        y += (.73*np.sin(phase)+.247*np.sin(phase*2.011)+.107*np.sin(phase*3.019))/(1.+1.86*j)
    steam = noise(len(x),164,1129)*u
    tone = np.tanh(y*1.239)*((.84+.279*fluct)*u+.26*p)+.114*steam
    send(hull,a,tone*level,pan,echo=.89)
    send(hull,a+.271,y*.127*p*level,-pan,echo=.43)


x = time(8.49)
light = track("signal",x,.007)
vary = flutter(len(x),12.34)
radio = integrate(587.4+vary*3.61)
sos = np.sin(radio)+.316*np.sin(2.014*radio)+.116*np.sin(3.11*radio)
sos = sos*.0197*light*(1.-.446*rise(x,3.19,5.07))
send(hull,0,sos,stereo("boat",x),echo=.41)
for f in np.flatnonzero(np.abs(np.diff(light>.41))):
    v = time(.043)
    click = noise(len(v),783,3008)*attack(v,.001,136.)
    send(hull,f/fs,click*.012,.14,echo=.36)
foghorn(.671,1.551,.067,146.1,-.287)
foghorn(5.78,1.61,.047,145.8,.16)
for a,level,pan,scale in [(1.283,.029,-.31,1.98),(1.49,.019,.17,2.1),(2.947,.047,.077,.713),
                          (4.91,.046,-.56,1.17),(5.27,.031,.22,1.61),(5.844,.052,.637,.84),
                          (7.528,.086,.43,.783),(7.641,.045,.66,2.011),(8.23,.107,-.13,.651)]:
    steel(hull,a,level,pan,scale,.567,.126)
for a,length,level,pan in [(.41,1.48,.034,-.426),(2.084,2.14,.04,.19),(4.64,2.184,.029,-.13),
                           (5.98,2.466,.059,.213),(7.333,1.171,.046,-.327)]:
    stress(hull,a,length,level,pan,.073,1.71)
# 船架的两道张索受风激振，放大船身横摇时听到的摩擦。
for side in (-1.,1.):
    rope = 312.+side*64.61+51.*flutter(len(x),2.77)
    whine = np.sin(integrate(rope))+.38*np.sin(integrate(rope*2.1))
    send(hull,.023,whine*.00389*flutter(len(x),8.12)**2*bell(x,6.81,1.6),side*.711,echo=.41)


# 船台从地板传过来的是低频滚压，回程段则是能听清单块履带的高频。链节节拍由模型的一整圈长度计算。
a = 8.381
x = time(18.97)
z = x+a
phase = track("phase",z)
depth = track("water",z)
engine = section(z,8.45,8.714,24.517,27.217)*(.97-.32*rise(z,14.47,14.927)-.19*rise(z,19.48,20.231))
speed = 33.57+1.81*np.sin(z*.61)+4.17*rise(z,10.14,13.391)+.54*flutter(len(x),1.6)
piston = integrate(speed)
y = .58*np.sin(piston)+.37*np.sin(2.013*piston)+.194*np.sin(4.116*piston)
y += .75*noise(len(x),41,133)+.31*noise(len(x),143,389)
send(machines,a,y*.039*engine,-.126,hall=.43)
for i,key in enumerate(("fore","aft")):
    pan = stereo(key,z,1.09)
    dist = track(key+"Dist",z,.134)
    closeness = np.minimum(1.17,(29./dist)**.816)
    growl = noise(len(x),46,91)+.64*noise(len(x),91,352)+.23*noise(len(x),359,1333)
    passage = (.77+.237*np.sin(tau*(phase+.337*i)))
    send(machines,a,.031*growl*engine*passage*closeness,pan,hall=.491)
    # 短促金属击与慢衰减的横梁共振分别由链尾和另一列滚轮激发。
    for idx in np.flatnonzero(np.diff(np.floor(phase-.127*i))>0):
        tt = z[idx]
        if tt>25.56:
            break
        for k,delay in enumerate([.0,.037]):
            sh = time(.421)
            factor = 1. if not k else .42
            lock = noise(len(sh),157,684)*attack(sh,.0019,38.71)
            metal = noise(len(sh),1109,4714)*attack(sh,.0013,84.)
            rumble = np.sin(tau*(sh*(91.61-15.09*k)+.211*(1.-np.exp(-sh*312.))))
            cast = rumble*attack(sh,.003,12.7)
            l = rng.uniform(.039,.081)*engine[idx]*factor*closeness[idx]
            send(machines,tt+delay,(lock*.92+metal*.546+cast*.591)*l,pan[idx]*.93,hall=.714)
for a,level,pan,scale in [(8.581,.132,-.15,.61),(8.686,.077,.34,.812),(9.73,.046,-.071,.886),
                          (12.17,.141,-.24,.721),(12.363,.061,.417,1.84),(14.769,.064,.24,1.09),
                          (16.37,.077,-.169,.749),(19.714,.134,.31,.637),(23.517,.087,-.177,.64)]:
    steel(machines,a,level,pan,scale,1.13,.714 if a<20 else .117)
for a,length,level,pan in [(8.57,2.36,.026,.356),(11.36,1.451,.033,-.191),
                           (14.714,1.953,.042,-.53),(16.366,3.65,.037,.396),(18.494,1.517,.026,-.583),
                           (23.116,1.934,.044,.43)]:
    stress(machines,a,length,level,pan,.583,.892)
valve(machines,12.241,.032,.29,1.46,.54)
valve(machines,15.823,.031,-.61,1.071,.37)
valve(machines,18.81,.026,.34,1.447,.4)
# 双门一开，门外早到的风声接住过闸切镜，机库内的残响再慢半拍消失。
openness = track("gate",z,.144)
motion = np.clip(np.gradient(openness)*fs/4.67,0.,1.)
for side in (-1.,1.):
    chain = (noise(len(x),61,137)+.234*noise(len(x),206,711))*motion
    send(machines,8.381,chain*.029,side*.57,hall=.537)
    squall = noise(len(x),184,1321)*.021+noise(len(x),1107,6643)*.009
    send(machines,8.381,squall*section(z,17.797,19.99,20.179,21.629),side*.861,hall=.164,echo=.284)


# 镜头两边各一架直升机。五片主桨、转速和动画一致。换镜时相对速度在各自的镜头内求导，防止虚假的音高尖峰。
for j,key in enumerate(["helicR","helicL"]):
    a = 19.31
    x = time(duration-a)
    z = a+x
    dist = track(key+"Dist",z,.11)
    velocity = np.zeros(len(stage))
    for take in range(6,15):
        pick = stage["take"]==take
        derivative = np.gradient(stage[key+"Dist"][pick])*96.
        velocity[pick] = np.clip(derivative,-49.,49.)
    radial = np.interp(z,stage["t"],ndimage.gaussian_filter1d(velocity,9.11))
    doppler = 343./(343.+radial)
    rotor = integrate(31.411/tau*doppler*(.994+.012*flutter(len(x),2.17)))
    blade = rotor*5.+.471*j
    force = (.5+.5*np.sin(blade+.067*np.sin(rotor)))**7
    slap = (.126+force*1.237)*(1.+.061*np.sin(rotor+1.14))
    y = slap*(noise(len(x),42,139)+.631*noise(len(x),127,371)+.21*noise(len(x),391,1526))
    y += .313*np.sin(blade*3.+.627*np.cos(rotor))+.176*np.sin(blade*4.)+.091*np.sin(blade*7.)
    y += .257*noise(len(x),51,136)+.086*noise(len(x),1571,6139)
    close = np.minimum(1.37,(72./dist)**1.23)
    front = section(z,19.36,20.06,22.07,24.743)
    rear = section(z,28.54,29.75,34.991,36.31)
    circle = section(z,39.61,42.239,50.913,54.3)
    env = (.087*front+.051*rear+.066*circle)*close
    pos = stereo(key,z,1.25)
    send(flight,a,y*env,pos,echo=.506)
    wash = .141*noise(len(x),321,811)*(.37+flutter(len(x),7.93))+.124*noise(len(x),778,3841)
    send(flight,a,wash*env,-.29*pos,echo=.23)


# 摄影机切入水面，气泡成群破碎。低频水压先到，两间舱室之间有一次平滑的声场交换。
for side in (-1.,1.):
    x = time(3.013)
    rush = .061*noise(len(x),26,97)+.024*noise(len(x),121,411)+.009*noise(len(x),411,1107)
    send(submerged,24.498,rush*section(x,.019,.317,2.531,2.946),side*.72)
    for _ in range(293):
        a = rng.uniform(24.726,27.308)
        p = time(.138)
        hz = rng.uniform(119.,1537.)*(1.+.19*(a-25.5))
        bubble = np.sin(tau*hz*p*(1.+1.374*p))*attack(p,.0021,26.+hz*.091)
        level = rng.uniform(.0021,.019)*(.371+.693*bell(a,25.99,.76))
        send(submerged,a,bubble*level,side*rng.uniform(.02,.86))
    wave(24.64,.941,side*.37,1.331,submerged)
steel(submerged,25.604,.041,-.21,.461,1.392,0,.23)
steel(submerged,26.426,.047,.291,.691,1.017,0,.23)


# 反应炉。主风道低频由负载控制，十三片转子的周期性遮挡只调制气流。
for a,length,level,key in [(10.311,13.78,.044,0),(26.863,12.31,.074,1),(39.04,16.71,.048,2)]:
    x = time(length)
    z = x+a
    dist = track("coreDist",z,.111)
    pan = stereo("core",z,.836)
    pressure = np.minimum(1.38,(36./dist)**.717)
    throb = track("shock",z,.049)
    if key==0:
        power = 1.21*rise(x,.71,5.437)+.103*rise(x,6.1,8.91)
    elif key==1:
        power = .744+rise(x,.1,2.941)*.611-.276*rise(x,4.11,5.21)+.276*bell(x,7.54,.641)
    else:
        power = .936+.456*rise(x,4.16,8.86)-.273*rise(x,10.16,11.76)
    speed = (27.811+16.04*power+1.14*flutter(len(x),3.11)+1.79*throb)
    phase = integrate(speed)
    motor = .367*np.sin(phase)+.227*np.sin(2.011*phase)+.143*np.sin(5.024*phase)
    motor += .116*np.sin(7.96*phase+.371*np.sin(1.621*phase))
    fans = .34*noise(len(x),66,186)+.296*noise(len(x),167,512)+.087*noise(len(x),607,3164)
    fins = .839+.186*np.sin(13.*.632*z)
    breathe = section(x,0,1.391 if key!=1 else .457,length-3.061,length)
    amp = level*pressure*breathe*(1.-.37*bell(z,impact-.166,.237))
    send(machines,a,(motor+fans*fins)*amp,pan,hall=.346 if key==0 else 0.,echo=.241)
steel(machines,27.302,.133,.116,.746,1.46)
steel(machines,27.83,.091,-.131,.841,1.19)
valve(machines,27.36,.074,.39,1.467)
stress(machines,27.614,1.931,.047,-.27,.0,.841)


def servo(a,length,level,key,inside=0.,latch=True):
    x = time(length)
    u = x/length
    z = x+a
    pan = stereo(key,z,1.14)
    speed = np.sin(np.pi*u)**.86
    q = (.69+.499*flutter(len(x),6.17))
    motor = integrate((36.+49.3*speed)*(1.+.011*np.sin(x*13.6)+.034*q))
    pump = .28*np.sin(1.97*motor)+.13*np.sin(4.031*motor+.127*np.sin(motor*7.))
    weight = .61*noise(len(x),56,167)+.286*noise(len(x),261,517)
    slip = noise(len(x),607,2641)*.309*bell(u,.71,.29)
    send(kinetic,a,(pump+weight+slip)*speed*q*level,pan,hall=inside,echo=.371*(1.-inside))
    if latch:
        steel(kinetic,a+length-.05,level*1.23,pan[-1],1.236,.59,inside)
        steel(kinetic,a+length+.033,level*.623,pan[-1],1.769,.384,inside)


for a,length,level,key in [(14.811,1.139,.027,"right"),(16.679,1.521,.038,"helmet"),
                          (18.61,1.241,.029,"helmet"),(21.719,1.21,.026,"left"),
                          (27.551,1.94,.033,"left"),(28.161,1.876,.052,"right"),
                          (34.044,1.546,.048,"right"),(34.42,1.714,.031,"left"),
                          (39.78,1.579,.037,"helmet"),(41.367,1.531,.032,"right"),
                          (44.911,1.731,.031,"left"),(47.613,1.746,.047,"right")]:
    servo(a,length,level,key,.41 if a<19 else .0)
# 合掌前，右臂从左侧越过镜头。握持期间只给液压锁、指节和手掌后挫的声音。
servo(29.411,1.561,.067,"right",latch=False)
servo(29.959,1.033,.056,"left",latch=False)
x = time(1.061)
palm = stereo("right",x+impact-1.061,1.79)
airflow = .086*noise(len(x),51,226)+.036*noise(len(x),249,913)+.014*noise(len(x),1137,5711)
send(kinetic,impact-1.061,airflow*rise(x,.14,.966)**1.69*(1.-rise(x,.936,1.061)),palm,echo=.341)
stress(kinetic,29.691,1.326,.046,-.236,0.,1.31)
# 主撞击固定落在快门中心。低频承力、上层铆接件和掌面水膜的脉冲错开到达。
pos = stereo("right",impact,.847)
steel(kinetic,impact,.286,pos,.83,1.173,0.,1.17)
steel(kinetic,impact+.037,.141,pos+.089,1.66,.86,0.,.78)
steel(kinetic,impact+.114,.086,-.117,.693,1.091,0.,.53)
steel(kinetic,impact+.342,.068,.21,1.131,.764)
x = time(1.67)
sub = np.sin(tau*(30.3*x+1.34*(1.-np.exp(-x*31.1))))
send(kinetic,impact+.004,sub*.193*attack(x,.014,4.399),.03,echo=.536)
for side in (-1.,1.):
    jet = (.061*noise(len(x),139,557)+.038*noise(len(x),1374,7562))*attack(x,.022,5.73)
    send(kinetic,impact+.016,jet,side*.69,echo=.636)
wave(impact+.023,1.11,.369,1.896,kinetic)
# 四指依序压紧，液压缸承重。退让时先解锁，大关节随后分开。
for i,f in enumerate([748.14,749.82,751.741,754.02]):
    steel(kinetic,f/fps,.053-i*.005,.296-i*.066,1.846-.17*i,.431,0.,.91)
stress(kinetic,31.09,1.287,.048,.183,0.,.881)
valve(kinetic,31.367,.031,.31,1.018)
stress(kinetic,32.549,1.339,.029,-.094,0.,1.049)
steel(kinetic,814.73/fps,.074,.294,1.437,.653)
steel(kinetic,818.81/fps,.051,.213,1.611,.41)
valve(kinetic,34.111,.047,-.14,1.528)
wave(34.409,.593,.217,1.731,kinetic)


# 用姿态曲线校验八次足底承重。拍水和触底是两个不同瞬间，先是大腿推开水，再有脚、髋、肩的反力。
landings = np.array([36.50042,39.17742,41.39263,43.61512,46.30436,49.09036,51.87636,54.66236])
peaks = signal.find_peaks(stage["load"],height=.68,distance=146)[0]
check = stage["t"][peaks]-.135
if len(check)!=len(landings) or np.max(abs(check-landings))>.012:
    raise ValueError(prefix+" 支撑相和拟音时间有偏差")
for j,a in enumerate(landings):
    leg = "R" if j%2==0 else "L"
    pan = stereo("knee"+leg,a,1.23)
    amp = [.139,.112,.092,.073,.117,.141,.089,.037][j]
    steel(kinetic,a,amp,pan,.616+rng.uniform(-.031,.04),.933,0.,.374)
    steel(kinetic,a+.116,.49*amp,pan*.72,1.167,.667,0.,.713)
    steel(kinetic,a+.21,.311*amp,pan*.57,1.616,.497)
    x = time(1.734)
    low = noise(len(x),28,93)*attack(x,.043,2.88)
    send(kinetic,a+.019,low*amp*.686,pan*.38,echo=.317)
    amp2 = [1.393,1.097,.736,.678,.716,.73,.461,.333][j]
    wave(a-.306,amp2,pan,1.13,kinetic)
    servo(a-1.471,1.417,amp*.377,"knee"+leg,latch=False)
# 最后一记铜管落下，镜头贴近臂甲掠过，再把声场交还风浪。最后的气笛只存在于原配乐中。
x = time(2.18)
z = 48.006+x
pan = stereo("right",z,1.63)
sweep = .049*noise(len(x),46,144)+.024*noise(len(x),153,611)+.018*noise(len(x),717,5231)
send(kinetic,48.006,sweep*bell(z,49.091,.354),pan,echo=.341)
stress(kinetic,48.341,1.913,.039,.213,0.,.871)
stress(kinetic,50.617,2.078,.016,-.176,0.,.731)



# 钢爪触及装甲时的硬质瞬态。先敲到一点，再压上大面，板材边缘和锁销有不同的起振延迟。
def plate(a,level,pan,ratio,decay,inside=0.):
    x = time(.997*decay+.514)
    b = np.zeros(len(x))
    for j,f in enumerate((143.17,231.87,382.13,541.71,719.42,896.07,1247.36,1651.3,2049.39,3147.39,3926.13)):
        pitch = f*ratio*rng.uniform(.971,1.027)
        freq = tau*(pitch*x+(.163+.019*j)*(1.-np.exp(-x*197.)))
        env = attack(x,.0013,(3.94+j*.617+.084*j*j)/decay)
        b += .311*env*(np.sin(freq)+.51*np.sin(1.007*freq+.63))/(1.+.08*j)
    edge = noise(len(x),686,4117)*attack(x,.0014,48.1/decay)
    graze = noise(len(x),171,1842)*attack(x,.0036,21.47/decay)
    grit = noise(len(x),331,3812)*attack(x,.0237,11./decay)*flutter(len(x),112.9)**2
    wave = .67*b+.653*edge+.469*graze+.679*grit
    send(kinetic,a,wave*level,pan,hall=inside,echo=.741*(1.-inside))


for a,level,pan in [(8.615,.079,-.31),(12.234,.121,-.126),(15.611,.061,.491),
                     (16.398,.036,-.351),(18.943,.053,.381),(19.774,.069,.573)]:
    plate(a,level,pan,.761,.791,.61)
plate(27.341,.086,.313,.816,.821)
plate(impact+.003,.217,.23,.741,1.171)
plate(impact+.047,.171,.314,1.316,1.041)
plate(impact+.151,.086,-.26,.941,.74)
plate(impact+.414,.069,.163,1.571,.861)
for i,frame in enumerate((748.14,749.82,751.741,754.02,815.17,819.41)):
    plate(frame/fps,.063 if i<4 else .086,.292-i*.047,.931+.136*i,.471)
for i,a in enumerate(landings):
    side = stereo("kneeR" if i%2==0 else "kneeL",a)
    plate(a+.073,[.092,.086,.081,.064,.093,.106,.047,.014][i],side,.596,.681)
# 动作负荷引起油泵与轴套摩擦，刹停前形成一段短促下滑的粗糙音色。
for a,length,level,pos in [(12.061,.491,.061,-.285),(16.431,.91,.039,.414),(18.657,.886,.047,-.098),
                           (27.521,1.194,.081,.141),(29.917,1.054,.097,-.167),(31.054,.506,.113,.31),
                           (33.911,.444,.066,.27),(34.411,.931,.061,-.101),(40.317,.614,.059,-.23),
                           (46.076,.491,.041,.293),(48.719,.941,.061,-.411)]:
    x = time(length)
    u = x/length
    ramp = (.541+.557*flutter(len(x),21.1))*np.sin(np.pi*u)**.66
    bend = integrate((239.-116.*u+61.*np.sin(u*3.131))*(.97+.071*flutter(len(x),32.6)))
    metal = np.sin(bend)+.551*np.sin(1.717*bend)+.264*np.sin(3.913*bend+.491*np.sin(bend))
    teeth = (.5+.5*np.sin(1.716*bend))**2*noise(len(x),178,3189)
    send(kinetic,a,level*ramp*(.363*metal+.617*teeth),pos,hall=.32 if a<20 else 0,echo=.381)


# 分辨得出空间方向的高频摩擦和咬合层。连杆运动声随动作一起转调，
# 末端依次撞上行程止挡、锁销和壳体，避免用同一段采样重复敲击。
def actuator(a,length,keys,level,pan,inside=.0):
    x = time(length)
    u = x/length
    k = np.linspace(0.,1.,len(keys))
    pitch = np.interp(u,k,keys)
    pitch *= (.981+.023*flutter(len(x),43.41)+.012*flutter(len(x),176.41))
    phase = integrate(pitch)
    pulse = (.381+.619*flutter(len(x),47.9))
    rough = noise(len(x),160,1927)
    belt = np.zeros(len(x))
    for j,f in enumerate((1.,1.63,2.08,2.78,3.761,4.901,6.741,9.532,12.16)):
        tension = phase*f+.531*np.sin(.376*phase+.7*j)+.23*rough
        belt += np.sin(tension+float(j)*1.747)/(1.+.113*j)
    sideband = (.5+.5*np.sin(phase*.277))**6
    free = noise(len(x),372,4171)*sideband + .241*rough
    signal = .286*belt*pulse+.47*free+.227*np.sin(phase*.499)
    pressure = section(u,.0,.24,.91,1.)*(.526+.474*np.sin(np.pi*u))
    send(kinetic,a,signal*level*pressure,pan,hall=inside,echo=.461*(1.-inside))


def lock(a,level,pan,ratio,decay,inside=.0):
    # 锁销和框架并不同时停止。连续多次轻撞给随后较高的金属共鸣提供激励。
    x = time(.57+1.4*decay)
    ir = np.zeros(len(x))
    for j,k in enumerate((313.69,411.47,577.61,714.38,963.11,1296.8,1521.31,1936.57,2301.9,3076.3,4211.1,5119.6)):
        phase = tau*(k*ratio*rng.uniform(.993,1.007)*x+.073*(1.-np.exp(-341.*x)))
        hit = .17+.61*bell(j,6.,2.6)
        sustain = np.exp(-x*(9.51+1.51*j-11.61*bell(j,6.,1.83))/decay)
        ir += np.sin(phase)*sustain*hit*(.71+.29*np.cos(phase*.008))
    tooth = noise(len(x),891,5738)*attack(x,.0009,73.69)
    shell = noise(len(x),307,1981)*attack(x,.0024,29.74)
    y = (.274*ir*rise(x,0,.001)+.83*tooth+.66*shell)
    send(kinetic,a,level*y,pan,hall=inside,echo=.533*(1.-inside))


for a,length,keys,level,pan,h in [
        (10.414,1.511,[138.,191.,242.,221.,177.],.037,.32,.34),
        (11.767,.416,[344.,291.,198.,114.],.074,-.18,.641),
        (14.567,.697,[126.,188.,226.,139.],.091,-.373,.616),
        (16.39,.811,[227.,256.,171.,96.],.071,.23,.519),
        (18.654,1.03,[177.,227.,213.,152.],.069,-.31,.57),
        (23.83,.791,[213.,276.,154.,92.],.061,.41,.15),
        (27.391,1.439,[96.,127.,219.,311.,287.],.063,-.06,.0),
        (29.521,.836,[227.,294.,326.,216.,124.],.137,-.33,.0),
        (30.319,.621,[183.,211.,244.,168.,103.],.111,.32,.0),
        (31.327,.577,[137.,229.,394.,297.,212.],.114,.309,.0),
        (33.998,.621,[361.,287.,191.,134.],.118,.24,.0),
        (40.044,.823,[131.,241.,168.],.071,-.37,.0),
        (44.678,.721,[102.,147.,116.],.048,.231,.0),
        (48.641,.714,[149.,211.,127.],.076,-.42,.0)]:
    actuator(a,length,keys,level,pan,h)
for a,level,pan,ratio,decay,h in [
        (8.629,.071,-.17,.83,.47,.61),(12.18,.171,-.23,.561,1.31,.83),
        (12.291,.067,.16,1.078,.561,.71),(14.926,.102,-.327,.946,.763,.636),
        (16.511,.121,.17,.871,.913,.527),(19.683,.141,.48,.611,.763,.71),
        (23.629,.113,-.02,.633,.628,.0),(24.436,.134,.131,.976,.657,.0),
        (27.436,.143,-.27,.647,.973,.0),(29.77,.116,-.441,.661,.653,.0),
        (30.225,.139,-.17,.927,.826,.0),(30.377,.082,.111,.866,.631,.0),
        (31.021,.141,.327,.814,.487,.0),(31.521,.142,.364,.647,.641,.0),
        (31.644,.113,.319,1.074,.731,.0),(31.748,.091,.27,.846,.93,.0),
        (31.817,.227,.296,.913,1.371,.0),(31.88,.091,.326,1.164,.471,.0),
        (34.096,.16,.277,.713,.529,.0),(34.244,.193,.31,.916,.766,.0),
        (34.372,.091,.11,1.17,.736,.0),(36.583,.083,-.491,.571,.661,.0),
        (39.344,.097,.28,.713,.638,.0),(41.457,.111,-.271,.63,.74,.0),
        (46.467,.124,.17,.617,.716,.0),(49.216,.124,-.411,.661,.71,.0)]:
    lock(a,level,pan,ratio,decay,h)
# 过闸瞬间穿过悬停旋翼外缘，转子声从缝口进入。入水前最后一瞬，前景被浪扑满。
for a,level,pan,inside in [(14.81,.091,-.29,.713),(16.426,.066,.21,.61),
                            (19.847,.147,-.147,.51),(21.194,.127,.19,.11),(22.693,.091,.467,.14),
                            (24.378,.174,-.09,.0),(27.314,.14,.18,.0),(31.037,.119,.221,.0),
                            (32.153,.131,-.481,.0),(34.143,.097,.471,.0),(36.289,.091,-.321,.0)]:
    x = time(2.14)
    crash = .431*noise(len(x),213,1038)+.317*noise(len(x),1267,5468)
    burst = .716*noise(len(x),41,169)+.411*noise(len(x),173,546)
    impulse = crash*attack(x,.034,6.83)+burst*attack(x,.034,3.37)
    send(kinetic,a,impulse*level,pan,hall=inside,echo=.61*(1.-inside))
# 海底入水声沿左右分裂，保留少量穿过近场空气的泡沫嘶鸣。
for side in (-1.,1.):
    x = time(.647)
    splash = .066*noise(len(x),623,2486)+.073*noise(len(x),254,714)
    send(air,24.544+side*.041,splash*attack(x,.014,6.13),side*.754,echo=.357)
    p = time(1.671)
    stream = .016*noise(len(p),241,786)*flutter(len(p),33.13)
    send(submerged,25.43,stream*section(p,.0,.31,1.11,1.657),side*.79)

# 早期反射和扩散混响只作用在拟音总线上。室内是钢屋架，室外是远处的浪壁和码头。
def space(bus,seconds,hi,lo,taps,decay,level):
    fog = np.zeros_like(bus)
    x = time(seconds)
    for c,sgn in enumerate((-1,1)):
        ir = noise(len(x),lo,hi)*np.exp(-decay*x)*rise(x,.067,.142)
        ir /= np.linalg.norm(ir)
        for dt,gain in taps:
            ir[round((dt+sgn*rng.uniform(.001,.007))*fs)] += gain
        early = .81*bus[:,c]+.277*bus[:,1-c]
        fog[:,c] += level*signal.fftconvolve(early,ir)[:count]
    return fog


def lowpass(bus,hz):
    return signal.sosfilt(signal.butter(4,hz,fs=fs,output="sos"),bus,axis=0)


def highpass(bus,hz):
    return signal.sosfilt(signal.butter(2,hz,fs=fs,btype="highpass",output="sos"),bus,axis=0)


# 撞浪切进船台，雨声骤然收窄，另一空间里的钢轨已经提前进入。
hall = space(room,3.53,3680,121,[(.043,.67),(.117,.451),(.169,.291)],2.29,.661)
mist = space(outdoor,3.83,2140,64,[(.124,.42),(.361,.21)],1.689,.341)
end_boat = (1.-rise(t,8.492,8.664))[:,None]
air *= (1.-.711*rise(t,8.486,8.627)*(1.-rise(t,18.911,19.967)))[:,None]
world = air*.934+hull*end_boat*1.13+machines*1.043+flight*1.39+kinetic*1.14+hall+mist
depth = track("water",t,.037)[:,None]
pressure = .619*lowpass(world,516)+.864*lowpass(submerged,1361)
world = highpass((1.-depth)*world+depth*pressure,23.)
# 低频折回中置，保留近场水珠和左右旋翼的方向。
difference = (world[:,0]-world[:,1])*.5
mono_low = signal.sosfiltfilt(signal.butter(2,88.,fs=fs,output="sos"),difference)
world[:,0] -= mono_low*.846
world[:,1] += mono_low*.846
perception = (1.-.461*bell(t,impact-.149,.097))*(1.-.217*bell(t,48.231,.214))
recede = (1.-.341*rise(t,49.68,51.381))*(1.-rise(t,52.041,55.917))
world *= (.891*perception*rise(t,.004,.364)*recede)[:,None]
# 主题只做入口和局部电平避让。原曲最后一记铜管及真实余响整段直通，到源文件的最后一个样本。
entrance = .048*rise(t,.1,1.1)+.952*rise(t,.813,2.779)
gain = .341*entrance
gain *= 1.-.169*bell(t,8.58,.354)-.094*bell(t,12.18,.23)-.084*bell(t,19.94,.324)
gain *= 1.-.173*section(t,24.61,24.91,26.74,27.46)-.149*bell(t,27.421,.43)
gain *= 1.-.315*bell(t,impact+.034,.327)-.144*bell(t,36.52,.484)
gain *= 1.-.16*bell(t,16.59,.411)-.12*bell(t,21.31,.63)-.096*bell(t,31.789,.361)
gain *= 1.-.11*bell(t,34.271,.271)-.067*bell(t,40.414,.53)
gain[t>=47.9] = .341
music *= gain[:,None]
combined = music+world

# 双声道联动的前视限幅，只降低异常瞬态。保留音符原来的衰减，不把环境声抬起来。
envelope = np.max(np.abs(combined),axis=1)
peak = ndimage.maximum_filter1d(envelope,size=1057,origin=-283)
limit = np.minimum(1.,.77/np.maximum(1e-9,peak))
release = np.zeros(count)
k = np.exp(-1./(.064*fs))
for i in range(1,count):
    release[i] = max(1.-limit[i],k*release[i-1])
limiter = 1.-ndimage.uniform_filter1d(release,219)
master = combined*limiter[:,None]
if not np.all(np.isfinite(master)) or np.max(np.abs(master))>=.999:
    raise ValueError(prefix+" 电平异常，拒绝导出")
print(prefix,f"联动限幅最大减益 {-20*np.log10(limiter.min()):.2f} dB，作用时间 {np.mean(limiter<.98)*duration:.3f} 秒")
for a,b in [(0,3),(3,8.58),(8.58,14.79),(14.79,19.83),(19.83,24.74),(24.74,27.29),
            (27.29,30.81),(30.81,31.48),(31.48,35.29),(35.29,39.87),(39.87,43.04),
            (43.04,48.38),(48.38,50.34),(50.34,52.72),(52.72,54.96),(54.96,56.)]:
    def meter(y):
        return round(db(y[round(a*fs):round(b*fs)]),1)
    print(prefix,f"{a} 至 {b} 秒，配乐 {meter(music)}、拟音 {meter(world)}、总线 {meter(master)} dBFS")


def write24(name,data):
    # 加三角分布抖动的 24 位定点输出。只写入新文件，保留尾部的绝对静音。
    import wave
    if name.exists():
        raise FileExistsError(name)
    noise24 = (rng.random(data.shape)-rng.random(data.shape))*(np.abs(data)>0.)
    signed = np.rint(data*8388607.+noise24).astype("<i4")
    if np.max(np.abs(signed))>8388607:
        raise ValueError(prefix+" 分轨峰值超出 24 位")
    with wave.open(str(name),"wb") as dst:
        dst.setnchannels(2)
        dst.setsampwidth(3)
        dst.setframerate(fs)
        dst.writeframes(signed.view(np.uint8).reshape(-1,4)[:,:3].tobytes())


write24(destination,master)
if len(sys.argv)>4:
    # 同一限幅曲线作用于两条分轨，线性叠加可还原主混音。
    parts = Path(sys.argv[4])
    parts.mkdir(parents=True,exist_ok=True)
    write24(parts/"音乐.wav",music*limiter[:,None])
    write24(parts/"环境与机械.wav",world*limiter[:,None])
print(prefix,"完成 56 秒连续节目，48 千赫兹立体声")
