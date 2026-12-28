# builds the item table from the merged Anomaly + GAMMA configs (cons.json)
import json,math,re
C=json.load(open('/tmp/work/cons.json'))
M=dict(ai='medkit',mil='medkit_army',sci='medkit_scientic',surv='survival_kit',stim='stimpack',army='stimpack_army',stimS='stimpack_scientic',morph='morphine',sal='salicidic_acid',anal='analgetic',adren='adrenalin',aqua='akvatab',tet='tetanus',band='bandage',tourn='jgut',chlor='antibio_chlor',anti='drug_antidot',sulfa='antibio_sulfad',coag='drug_coagulant',anab='drug_anabiotic',cyst='antirad_cystamine',prot='drug_radioprotector',block='drug_psy_blockade',clean='antirad',kal='antirad_kalium',sausage='kolbasa',meat='meat_bloodsucker_a',bread='bread',can='conserva',tea='tea',mineral='mineral_water',water='water_drink',flask='flask',energy='energy_drink',gluc='glucose',caff='caffeine',glucS='glucose_s',
 herc='drug_booster',coke='cocaine',reb='rebirth',yad='yadylin',eta='antiemetic',pills='drug_sleepingpills',joint='joint',mari='marijuana',chim='meat_chimera_a')
NEW=dict(herc=('Геркулес',1,0,0),coke=('Кокаин',1,[3,3,0,0],0),reb=('Возрождение',1,[11,11,5,5],[8,8,5,5]),yad=('Йадулин',1,0,[4,4,2,2]),eta=('Этаперазин',1,0,0),pills=('Снотворное',1,0,0),joint=('Косяк конопли',1,0,0),mari=('Марихуана',1,0,0),chim=('Мясо химеры',1,0,0))
r2=lambda v:float(f'{v:.6g}')
old={}
for l in open('/tmp/work/app2.js').read().split('\n'):
    m=re.match(r"(\w+):\['([^']+)',(\d+),(\[[\d,]+\]|0),(\[[\d,]+\]|0),",l)
    if m:old[m[1]]=(m[2],int(m[3]),json.loads(m[4]),json.loads(m[5]))
def up(v,dec=0):
    f=10**dec;v=round(v*f,6);v=(math.ceil(v) if v>=0 else math.floor(v))/f;return int(v) if v==int(v) else v
def row(k):
    c=C.get(M[k],{});g=lambda n:c.get(n,0);t=g('boost_time');e={};d={};n=[]
    for a,b in(('hp','health'),('rad','radiation'),('bleed','bleeding'),('st','power')):
        if g(f'boost_{b}_restore'):e[a]=[g(f'boost_{b}_restore'),t]
    df={a:r2(g(b)) for a,b in(('rad','boost_radiation_protection'),('psy','boost_telepat_protection'),('chem','boost_chemburn_protection'),('phys','boost_wound_immunity')) if g(b)}
    if df:e['def']=df
    if g('boost_max_weight'):e['w']=g('boost_max_weight')
    if df or 'w' in e:e['dur']=t
    if k=='anab':e['full']=1
    for a,b,q in(('hp','health',100),('food','satiety',100),('thirst','thirstiness',10),('sleep','sleepiness',20),('dizz','alcohol',100)):
        if g('eat_'+b):d[a]=r2(g('eat_'+b)*q)
    if d:e['d']=d
    # the same rows, units and rounding as the GAMMA inventory tooltip (ish_item_stats.script, index order)
    def add(i,l,v,u,bad=None,dec=0,inv=False):
        if not v:return
        v=up(v,dec);bad=v<0 if bad is None else bad;s=('−' if v>0 else '+') if inv else('+' if v>0 else '−');n.append([i,l,f'{s}{str(abs(v)).replace(".",",")} {u}',int(bad)])
    add('time','Время действия',t,'секунд')
    add('heart','Восст. здоровья',g('boost_health_restore')*1000,'%');add('rad','Радиация',g('boost_radiation_restore')*23204,'мЗв/сек',inv=True)
    add('food','Насыщение',g('eat_satiety')*100,'%');add('water','Вода',g('eat_thirstiness')*-12.5,'%');add('bed','Сонливость',g('eat_sleepiness')*-100*2000/8750,'%')
    add('bolt','Выносливость',g('boost_power_restore')*1e5,'мкг адрен');add('drop','Заживление ран',g('boost_bleeding_restore')*150000,'мл/мин')
    add('rad','Радиозащита',g('boost_radiation_protection')*14285.7,'%');add('psy','Пси-защита',g('boost_telepat_protection')*1.5*165,'%');add('bio','Химзащита',g('boost_chemburn_protection')*1250,'%')
    add('kg','Грузоподъёмность',g('boost_max_weight'),'кг',dec=1)
    # not in the game tooltip, but the item does it
    if k=='anab':n.append(['psy','Пси-здоровье','полностью',0])
    add('heart','Здоровье сразу',g('eat_health')*100,'%',dec=1);add('vest','Защита от урона',g('boost_wound_immunity')*100,'%');add('dizz','Головокружение',g('eat_alcohol')*100,'%',bad=g('eat_alcohol')>0)
    e['n']=n;a=old.get(k) or NEW[k];j=lambda x:json.dumps(x,ensure_ascii=False,separators=(',',':'))
    return f"{k}:[{j(a[0])},{a[1]},{j(a[2])},{j(a[3])},{j(e)}]"
def table():return 'const I={\n'+',\n'.join(row(k) for k in M)+'};'
if __name__=='__main__':print(table())
