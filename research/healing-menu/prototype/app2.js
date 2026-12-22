const IMG={{ICONS}},UI={{UI}},FX={{FX}},FIG={{FIG}},HUD={{BODY}};
for(const k in UI)document.documentElement.style.setProperty('--i-'+k,`url(${UI[k]})`);
const $=s=>document.querySelector(s),$$=s=>[...document.querySelectorAll(s)],ic=k=>`<span class="ic" style="--m:var(--i-${k})"></span>`;
// name, count, first aid [head,torso,arm,leg], post-heal, effects as [rate, seconds]; def = protection rate, w = extra kg, n = inventory tooltip rows
const I={
ai:["Аптечка первой помощи",3,[5,5,2,2],0,{"hp":[0.003,33.4],"rad":[0.00065,33.4],"d":{"thirst":1.0},"n":[["time","Время действия","+34 секунд",0],["heart","Восст. здоровья","+3 %",0],["rad","Радиация","−16 мЗв/сек",0],["water","Вода","−2 %",1]]}],
mil:["Армейская аптечка",2,[7,7,3,3],0,{"hp":[0.005,33.4],"bleed":[0.005,33.4],"st":[0.004,33.4],"d":{"thirst":1.0},"n":[["time","Время действия","+34 секунд",0],["heart","Восст. здоровья","+5 %",0],["water","Вода","−2 %",1],["bolt","Выносливость","+400 мкг адрен",0],["drop","Заживление ран","+750 мл/мин",0]]}],
sci:["Научная аптечка",1,[9,9,4,4],0,{"hp":[0.005,33.4],"rad":[0.002,33.4],"bleed":[0.005,33.4],"def":{"rad":0.0007,"psy":0.01},"dur":33.4,"d":{"thirst":1.0},"n":[["time","Время действия","+34 секунд",0],["heart","Восст. здоровья","+5 %",0],["rad","Радиация","−47 мЗв/сек",0],["water","Вода","−2 %",1],["drop","Заживление ран","+750 мл/мин",0],["rad","Радиозащита","+10 %",0],["psy","Пси-защита","+3 %",0]]}],
surv:["Набор выживания",1,[0,11,3,3],[5,5,3,3],{"hp":[0.006,45.0],"rad":[0.005,45.0],"bleed":[0.1,45.0],"d":{"food":34.6,"thirst":1.0},"n":[["time","Время действия","+45 секунд",0],["heart","Восст. здоровья","+6 %",0],["rad","Радиация","−117 мЗв/сек",0],["food","Насыщение","+35 %",0],["water","Вода","−2 %",1],["drop","Заживление ран","+15000 мл/мин",0]]}],
stim:["Самопальный стимпак",2,[5,5,3,3],0,{"hp":[0.007,12.0],"d":{"thirst":1.0,"sleep":0.88},"n":[["time","Время действия","+12 секунд",0],["heart","Восст. здоровья","+7 %",0],["water","Вода","−2 %",1],["bed","Сонливость","−2 %",1]]}],
army:["Военный стимпак",1,[5,7,3,3],[2,2,1,1],{"hp":[0.01,15.0],"d":{"thirst":1.0,"sleep":1.08},"n":[["time","Время действия","+15 секунд",0],["heart","Восст. здоровья","+10 %",0],["water","Вода","−2 %",1],["bed","Сонливость","−2 %",1]]}],
stimS:["Научный стимпак",1,[6,9,4,4],[4,4,1,1],{"hp":[0.01,15.0],"rad":[0.003,15.0],"d":{"thirst":1.0,"sleep":1.4},"n":[["time","Время действия","+15 секунд",0],["heart","Восст. здоровья","+10 %",0],["rad","Радиация","−70 мЗв/сек",0],["water","Вода","−2 %",1],["bed","Сонливость","−2 %",1]]}],
morph:["Ампула морфина",2,[8,5,4,4],0,{"def":{"phys":0.12},"dur":300.0,"d":{"hp":15.0},"n":[["time","Время действия","+300 секунд",0],["heart","Здоровье сразу","+15 %",0],["vest","Защита от урона","+12 %",0]]}],
sal:["Ампула салициловой кислоты",1,[2,2,2,2],0,{"def":{"phys":0.08},"dur":300.0,"d":{"hp":10.0},"n":[["time","Время действия","+300 секунд",0],["heart","Здоровье сразу","+10 %",0],["vest","Защита от урона","+8 %",0]]}],
anal:["Диклофенак натрия",2,[4,4,2,2],0,{"def":{"phys":0.04},"dur":300.0,"d":{"hp":5.0},"n":[["time","Время действия","+300 секунд",0],["heart","Здоровье сразу","+5 %",0],["vest","Защита от урона","+4 %",0]]}],
adren:["Эпинефрин",1,[10,10,5,5],0,{"st":[0.00629,2184.0],"w":11.147,"dur":2184.0,"d":{"hp":-1.2,"food":31.8,"thirst":2.0,"sleep":-40.0,"dizz":-100.0},"n":[["time","Время действия","+2184 секунд",0],["food","Насыщение","+32 %",0],["water","Вода","−3 %",1],["bed","Сонливость","+46 %",0],["bolt","Выносливость","+629 мкг адрен",0],["kg","Грузоподъёмность","+11,2 кг",0],["heart","Здоровье сразу","−1,2 %",1],["dizz","Головокружение","−100 %",0]]}],
aqua:["Ибупрофен",1,0,[0,0,4,4],{"hp":[0.0004,36.0],"d":{"food":-12.5,"thirst":2.0,"sleep":1.0,"dizz":10.2},"n":[["time","Время действия","+36 секунд",0],["heart","Восст. здоровья","+1 %",0],["food","Насыщение","−13 %",1],["water","Вода","−3 %",1],["bed","Сонливость","−2 %",1],["dizz","Головокружение","+11 %",1]]}],
tet:["Фентанил",1,0,[3,3,3,3],{"hp":[0.000102,434.0],"d":{"hp":-0.9,"food":-12.5,"thirst":1.0,"sleep":1.8,"dizz":10.2},"n":[["time","Время действия","+434 секунд",0],["heart","Восст. здоровья","+1 %",0],["food","Насыщение","−13 %",1],["water","Вода","−2 %",1],["bed","Сонливость","−3 %",1],["heart","Здоровье сразу","−0,9 %",1],["dizz","Головокружение","+11 %",1]]}],
band:["Бинт",3,[0,3,3,3],0,{"bleed":[0.004,25.0],"d":{"food":-2.9,"sleep":0.24,"dizz":1.8},"n":[["time","Время действия","+25 секунд",0],["food","Насыщение","−3 %",1],["bed","Сонливость","−1 %",1],["drop","Заживление ран","+600 мл/мин",0],["dizz","Головокружение","+2 %",1]]}],
tourn:["Медицинский жгут",1,[0,5,5,5],0,{"bleed":[0.05,10.0],"d":{"food":-9.4,"sleep":0.344,"dizz":0.8},"n":[["time","Время действия","+10 секунд",0],["food","Насыщение","−10 %",1],["bed","Сонливость","−1 %",1],["drop","Заживление ран","+7500 мл/мин",0],["dizz","Головокружение","+1 %",1]]}],
chlor:["Хлортетрациклин",3,0,[0,0,1,0],{"def":{"rad":0.00035,"chem":0.009},"dur":899.0,"d":{"dizz":3.2},"n":[["time","Время действия","+899 секунд",0],["rad","Радиозащита","+5 %",0],["bio","Химзащита","+12 %",0],["dizz","Головокружение","+4 %",1]]}],
anti:["Антидот",2,0,[3,3,0,0],{"def":{"chem":0.0038},"dur":296.0,"d":{"food":-5.5,"thirst":2.0,"sleep":1.06},"n":[["time","Время действия","+296 секунд",0],["food","Насыщение","−6 %",1],["water","Вода","−3 %",1],["bed","Сонливость","−2 %",1],["bio","Химзащита","+5 %",0]]}],
sulfa:["Сульфадиметоксин",2,0,[0,0,0,1],{"def":{"rad":0.0005,"chem":0.0025},"dur":899.0,"d":{"hp":-1.55,"food":-5.2,"dizz":3.2},"n":[["time","Время действия","+899 секунд",0],["food","Насыщение","−6 %",1],["rad","Радиозащита","+8 %",0],["bio","Химзащита","+4 %",0],["heart","Здоровье сразу","−1,6 %",1],["dizz","Головокружение","+4 %",1]]}],
coag:["Барвинок",1,0,[0,4,0,0],{"bleed":[0.00042,136.0],"d":{"food":-16.6,"thirst":2.0,"sleep":0.24},"n":[["time","Время действия","+136 секунд",0],["food","Насыщение","−17 %",1],["water","Вода","−3 %",1],["bed","Сонливость","−1 %",1],["drop","Заживление ран","+63 мл/мин",0]]}],
anab:["Анабиотик",1,0,[11,11,11,11],{"full":1,"d":{"thirst":2.0},"n":[["water","Вода","−3 %",1],["psy","Пси-здоровье","полностью",0]]}],
cyst:["Цистамин",2,0,0,{"def":{"rad":0.0018},"dur":400.0,"d":{"food":-3.5,"sleep":0.84},"n":[["time","Время действия","+400 секунд",0],["food","Насыщение","−4 %",1],["bed","Сонливость","−1 %",1],["rad","Радиозащита","+26 %",0]]}],
prot:["Радиопротектор",1,0,0,{"def":{"rad":0.001},"dur":500.0,"d":{"food":-3.5,"thirst":1.0,"sleep":1.38},"n":[["time","Время действия","+500 секунд",0],["food","Насыщение","−4 %",1],["water","Вода","−2 %",1],["bed","Сонливость","−2 %",1],["rad","Радиозащита","+15 %",0]]}],
block:["Пси-блокада",2,0,0,{"def":{"psy":0.075},"dur":1248.0,"d":{"food":-12.4,"thirst":2.0,"sleep":0.92,"dizz":57.5},"n":[["time","Время действия","+1248 секунд",0],["food","Насыщение","−13 %",1],["water","Вода","−3 %",1],["bed","Сонливость","−2 %",1],["psy","Пси-защита","+19 %",0],["dizz","Головокружение","+58 %",1]]}],
clean:["Противорадиационный препарат",2,0,0,{"rad":[0.008,10.0],"d":{"hp":-2.0,"food":-34.4,"thirst":2.0,"sleep":2.48},"n":[["time","Время действия","+10 секунд",0],["rad","Радиация","−186 мЗв/сек",0],["food","Насыщение","−35 %",1],["water","Вода","−3 %",1],["bed","Сонливость","−3 %",1],["heart","Здоровье сразу","−2 %",1]]}],
kal:["Йодистый калий",1,0,0,{"rad":[0.0012,120.0],"d":{"hp":-2.0,"food":-34.4,"sleep":4.48},"n":[["time","Время действия","+120 секунд",0],["rad","Радиация","−28 мЗв/сек",0],["food","Насыщение","−35 %",1],["bed","Сонливость","−6 %",1],["heart","Здоровье сразу","−2 %",1]]}],
sausage:["Упаковка старого мяса",1,0,0,{"d":{"hp":-1.2,"food":32.5,"thirst":4.0,"sleep":0.1152},"n":[["food","Насыщение","+33 %",0],["water","Вода","−5 %",1],["bed","Сонливость","−1 %",1],["heart","Здоровье сразу","−1,2 %",1]]}],
meat:["Мясо кровососа",1,0,0,{"st":[0.0015,3800.0],"def":{"rad":0.0012},"dur":3800.0,"d":{"food":45.4,"sleep":0.52},"n":[["time","Время действия","+3800 секунд",0],["food","Насыщение","+46 %",0],["bed","Сонливость","−1 %",1],["bolt","Выносливость","+150 мкг адрен",0],["rad","Радиозащита","+18 %",0]]}],
bread:["Свежий хлеб",2,0,0,{"d":{"food":10.9,"thirst":1.6,"sleep":1.14},"n":[["food","Насыщение","+11 %",0],["water","Вода","−2 %",1],["bed","Сонливость","−2 %",1]]}],
can:["Рыбные консервы",1,0,0,{"d":{"food":11.4,"thirst":4.0,"sleep":0.33},"n":[["food","Насыщение","+12 %",0],["water","Вода","−5 %",1],["bed","Сонливость","−1 %",1]]}],
tea:["Чай Бороды",1,0,0,{"rad":[0.00128,38.0],"d":{"thirst":-40.0,"sleep":-2.1,"dizz":-27.4},"n":[["time","Время действия","+38 секунд",0],["rad","Радиация","−30 мЗв/сек",0],["water","Вода","+50 %",0],["bed","Сонливость","+3 %",0],["dizz","Головокружение","−28 %",0]]}],
mineral:["Минеральная вода",2,0,0,{"rad":[0.00066,34.0],"d":{"thirst":-30.0,"dizz":-16.0},"n":[["time","Время действия","+34 секунд",0],["rad","Радиация","−16 мЗв/сек",0],["water","Вода","+38 %",0],["dizz","Головокружение","−16 %",0]]}],
water:["Газированная вода",3,0,0,{"rad":[0.00042,32.0],"d":{"thirst":-28.9,"dizz":-14.0},"n":[["time","Время действия","+32 секунд",0],["rad","Радиация","−10 мЗв/сек",0],["water","Вода","+37 %",0],["dizz","Головокружение","−14 %",0]]}],
flask:["Очищенная вода",2,0,0,{"rad":[0.00028,31.0],"d":{"thirst":-25.0,"dizz":-7.9},"n":[["time","Время действия","+31 секунд",0],["rad","Радиация","−7 мЗв/сек",0],["water","Вода","+32 %",0],["dizz","Головокружение","−8 %",0]]}],
energy:["Крепкий энергетик (250 мл.)",2,0,0,{"rad":[5e-05,280.0],"st":[0.0028,280.0],"w":1.554,"dur":280.0,"d":{"food":11.3,"thirst":-22.2,"sleep":-9.0,"dizz":-28.0},"n":[["time","Время действия","+280 секунд",0],["rad","Радиация","−2 мЗв/сек",0],["food","Насыщение","+12 %",0],["water","Вода","+28 %",0],["bed","Сонливость","+11 %",0],["bolt","Выносливость","+280 мкг адрен",0],["kg","Грузоподъёмность","+1,6 кг",0],["dizz","Головокружение","−28 %",0]]}],
gluc:["Большая инъекция глюкозы",1,0,0,{"st":[0.0018,120.0],"d":{"hp":-0.9,"food":39.6,"thirst":1.0,"sleep":5.56,"dizz":-38.0},"n":[["time","Время действия","+120 секунд",0],["food","Насыщение","+40 %",0],["water","Вода","−2 %",1],["bed","Сонливость","−7 %",1],["bolt","Выносливость","+180 мкг адрен",0],["heart","Здоровье сразу","−0,9 %",1],["dizz","Головокружение","−38 %",0]]}],
caff:["Таблетки кофеина",3,0,0,{"st":[0.0008,266.0],"w":0.724,"dur":266.0,"d":{"food":1.4,"thirst":2.0,"sleep":-4.4,"dizz":-17.0},"n":[["time","Время действия","+266 секунд",0],["food","Насыщение","+2 %",0],["water","Вода","−3 %",1],["bed","Сонливость","+6 %",0],["bolt","Выносливость","+80 мкг адрен",0],["kg","Грузоподъёмность","+0,8 кг",0],["dizz","Головокружение","−17 %",0]]}],
glucS:["Малая инъекция глюкозы",2,0,0,{"st":[0.0008,120.0],"d":{"hp":-0.9,"food":17.3,"thirst":1.0,"sleep":3.38,"dizz":-10.8},"n":[["time","Время действия","+120 секунд",0],["food","Насыщение","+18 %",0],["water","Вода","−2 %",1],["bed","Сонливость","−4 %",1],["bolt","Выносливость","+80 мкг адрен",0],["heart","Здоровье сразу","−0,9 %",1],["dizz","Головокружение","−11 %",0]]}],
herc:["Геркулес",1,0,0,{"st":[0.0028,548.0],"w":3.067,"dur":548.0,"d":{"food":23.9,"sleep":-1.0,"dizz":-44.0},"n":[["time","Время действия","+548 секунд",0],["food","Насыщение","+24 %",0],["bed","Сонливость","+2 %",0],["bolt","Выносливость","+280 мкг адрен",0],["kg","Грузоподъёмность","+3,1 кг",0],["dizz","Головокружение","−44 %",0]]}],
coke:["Кокаин",1,[3,3,0,0],0,{"st":[0.00442,1644.0],"w":6.329,"dur":1644.0,"d":{"hp":-5.7,"food":21.2,"thirst":2.0,"sleep":-28.0,"dizz":-53.0},"n":[["time","Время действия","+1644 секунд",0],["food","Насыщение","+22 %",0],["water","Вода","−3 %",1],["bed","Сонливость","+32 %",0],["bolt","Выносливость","+442 мкг адрен",0],["kg","Грузоподъёмность","+6,4 кг",0],["heart","Здоровье сразу","−5,7 %",1],["dizz","Головокружение","−53 %",0]]}],
reb:["Наркотический анальгетик «Возрождение»",1,[11,11,5,5],[8,8,5,5],{"hp":[0.0376,8.5],"rad":[0.0244,8.5],"d":{"food":46.2,"sleep":-1.06,"dizz":53.4},"n":[["time","Время действия","+9 секунд",0],["heart","Восст. здоровья","+38 %",0],["rad","Радиация","−567 мЗв/сек",0],["food","Насыщение","+47 %",0],["bed","Сонливость","+2 %",0],["dizz","Головокружение","+54 %",1]]}],
yad:["Йадулин",1,0,[4,4,2,2],{"hp":[0.0002,262.6],"d":{"food":-10.0,"sleep":2.64,"dizz":45.0},"n":[["time","Время действия","+263 секунд",0],["heart","Восст. здоровья","+1 %",0],["food","Насыщение","−10 %",1],["bed","Сонливость","−4 %",1],["dizz","Головокружение","+45 %",1]]}],
eta:["Этаперазин",1,0,0,{"def":{"psy":0.041},"dur":143.0,"d":{"dizz":-3.2},"n":[["time","Время действия","+143 секунд",0],["psy","Пси-защита","+11 %",0],["dizz","Головокружение","−4 %",0]]}],
pills:["Снотворное",1,0,0,{"def":{"psy":0.025},"dur":1248.0,"d":{"thirst":2.0,"sleep":53.36},"n":[["time","Время действия","+1248 секунд",0],["water","Вода","−3 %",1],["bed","Сонливость","−61 %",1],["psy","Пси-защита","+7 %",0]]}],
joint:["Косяк конопли",1,0,0,{"def":{"psy":0.02},"dur":420.0,"d":{"hp":-0.4,"food":-7.4,"thirst":1.5,"sleep":3.4,"dizz":-3.3},"n":[["time","Время действия","+420 секунд",0],["food","Насыщение","−8 %",1],["water","Вода","−2 %",1],["bed","Сонливость","−4 %",1],["psy","Пси-защита","+5 %",0],["heart","Здоровье сразу","−0,4 %",1],["dizz","Головокружение","−4 %",0]]}],
mari:["Марихуана",1,0,0,{"def":{"psy":0.03},"dur":652.0,"d":{"hp":-0.4,"food":-29.4,"thirst":1.5,"sleep":24.2,"dizz":-9.2},"n":[["time","Время действия","+652 секунд",0],["food","Насыщение","−30 %",1],["water","Вода","−2 %",1],["bed","Сонливость","−28 %",1],["psy","Пси-защита","+8 %",0],["heart","Здоровье сразу","−0,4 %",1],["dizz","Головокружение","−10 %",0]]}],
chim:["Мясо химеры",1,0,0,{"st":[0.005,4000.0],"w":12.05,"dur":4000.0,"d":{"food":99.0,"sleep":0.72},"n":[["time","Время действия","+4000 секунд",0],["food","Насыщение","+99 %",0],["bed","Сонливость","−1 %",1],["bolt","Выносливость","+500 мкг адрен",0],["kg","Грузоподъёмность","+12,1 кг",0]]}],
beer:["Украинское пиво (500 мл.)",1,0,0,{"rad":[0.00062,30.0],"d":{"food":24.7,"thirst":-15.0,"sleep":0.96,"dizz":3.2},"n":[["time","Время действия","+30 секунд",0],["rad","Радиация","−15 мЗв/сек",0],["food","Насыщение","+25 %",0],["water","Вода","+19 %",0],["bed","Сонливость","−2 %",1],["dizz","Головокружение","+4 %",1]]}],
vod1:["Водка «Nemiroff»",1,0,0,{"rad":[0.00088,35.0],"d":{"hp":-1.8,"food":2.2,"thirst":2.5,"sleep":2.34,"dizz":19.5},"n":[["time","Время действия","+35 секунд",0],["rad","Радиация","−21 мЗв/сек",0],["food","Насыщение","+3 %",0],["water","Вода","−4 %",1],["bed","Сонливость","−3 %",1],["heart","Здоровье сразу","−1,8 %",1],["dizz","Головокружение","+20 %",1]]}],
vod2:["Водка «Путинка»",2,0,0,{"rad":[0.00126,37.0],"d":{"hp":-1.8,"food":4.2,"thirst":3.0,"sleep":3.3,"dizz":16.8},"n":[["time","Время действия","+37 секунд",0],["rad","Радиация","−30 мЗв/сек",0],["food","Насыщение","+5 %",0],["water","Вода","−4 %",1],["bed","Сонливость","−4 %",1],["heart","Здоровье сразу","−1,8 %",1],["dizz","Головокружение","+17 %",1]]}],
vod3:["Водка «Столичная»",1,0,0,{"rad":[0.0031,35.0],"d":{"hp":-1.8,"food":2.8,"thirst":3.5,"sleep":4.08,"dizz":17.9},"n":[["time","Время действия","+35 секунд",0],["rad","Радиация","−72 мЗв/сек",0],["food","Насыщение","+3 %",0],["water","Вода","−5 %",1],["bed","Сонливость","−5 %",1],["heart","Здоровье сразу","−1,8 %",1],["dizz","Головокружение","+18 %",1]]}],
metal:["Фляжка с водкой",1,0,0,{"def":{"rad":0.0004,"psy":0.0115},"dur":1800.0,"d":{"hp":-1.8,"food":1.8,"thirst":3.0,"sleep":13.0,"dizz":19.6},"n":[["time","Время действия","+1800 секунд",0],["food","Насыщение","+2 %",0],["water","Вода","−4 %",1],["bed","Сонливость","−15 %",1],["rad","Радиозащита","+6 %",0],["psy","Пси-защита","+3 %",0],["heart","Здоровье сразу","−1,8 %",1],["dizz","Головокружение","+20 %",1]]}],
crow:["«Клюв»",1,0,0,{"rad":[0.00088,174.0],"d":{"food":20.0,"thirst":-15.4,"sleep":-7.92,"dizz":-50.0},"n":[["time","Время действия","+174 секунд",0],["rad","Радиация","−21 мЗв/сек",0],["food","Насыщение","+20 %",0],["water","Вода","+20 %",0],["bed","Сонливость","+10 %",0],["dizz","Головокружение","−50 %",0]]}],
cub:["Кубинские сигары",1,0,0,{"rad":[0.00092,81.0],"d":{"hp":-0.5,"food":3.2,"thirst":1.5,"sleep":-0.54,"dizz":-6.6},"n":[["time","Время действия","+81 секунд",0],["rad","Радиация","−22 мЗв/сек",0],["food","Насыщение","+4 %",0],["water","Вода","−2 %",1],["bed","Сонливость","+1 %",0],["heart","Здоровье сразу","−0,5 %",1],["dizz","Головокружение","−7 %",0]]}],
cig1:["Советские сигареты",1,0,0,{"rad":[0.00058,89.0],"d":{"hp":-0.6,"food":3.1,"thirst":1.5,"sleep":-0.98,"dizz":-5.85},"n":[["time","Время действия","+89 секунд",0],["rad","Радиация","−14 мЗв/сек",0],["food","Насыщение","+4 %",0],["water","Вода","−2 %",1],["bed","Сонливость","+2 %",0],["heart","Здоровье сразу","−0,6 %",1],["dizz","Головокружение","−6 %",0]]}],
cig2:["Советские сигареты",1,0,0,{"rad":[0.00082,78.0],"d":{"hp":-0.5,"food":2.6,"thirst":1.5,"sleep":-1.2,"dizz":-6.6},"n":[["time","Время действия","+78 секунд",0],["rad","Радиация","−20 мЗв/сек",0],["food","Насыщение","+3 %",0],["water","Вода","−2 %",1],["bed","Сонливость","+2 %",0],["heart","Здоровье сразу","−0,5 %",1],["dizz","Головокружение","−7 %",0]]}],
marl:["Сигареты «Marlboro»",3,0,0,{"rad":[0.00062,78.0],"d":{"hp":-0.7,"food":2.9,"thirst":1.5,"sleep":-0.72,"dizz":-5.2},"n":[["time","Время действия","+78 секунд",0],["rad","Радиация","−15 мЗв/сек",0],["food","Насыщение","+3 %",0],["water","Вода","−2 %",1],["bed","Сонливость","+1 %",0],["heart","Здоровье сразу","−0,7 %",1],["dizz","Головокружение","−6 %",0]]}],
luck:["Сигареты «Lucky Strike»",1,0,0,{"rad":[0.00064,81.0],"d":{"hp":-0.1,"food":1.4,"thirst":1.5,"sleep":-0.64,"dizz":-2.2},"n":[["time","Время действия","+81 секунд",0],["rad","Радиация","−15 мЗв/сек",0],["food","Насыщение","+2 %",0],["water","Вода","−2 %",1],["bed","Сонливость","+1 %",0],["heart","Здоровье сразу","−0,1 %",1],["dizz","Головокружение","−3 %",0]]}],
petr:["Сигареты «Пётр I»",2,0,0,{"rad":[0.00024,72.0],"d":{"hp":-0.9,"food":3.2,"thirst":1.5,"sleep":-0.76,"dizz":-3.6},"n":[["time","Время действия","+72 секунд",0],["rad","Радиация","−6 мЗв/сек",0],["food","Насыщение","+4 %",0],["water","Вода","−2 %",1],["bed","Сонливость","+1 %",0],["heart","Здоровье сразу","−0,9 %",1],["dizz","Головокружение","−4 %",0]]}],
leaf:["Табачные листы",1,0,0,{"rad":[0.00144,23.0],"d":{"hp":-0.4,"food":7.2,"thirst":1.5,"sleep":-2.12,"dizz":-8.76},"n":[["time","Время действия","+23 секунд",0],["rad","Радиация","−34 мЗв/сек",0],["food","Насыщение","+8 %",0],["water","Вода","−2 %",1],["bed","Сонливость","+3 %",0],["heart","Здоровье сразу","−0,4 %",1],["dizz","Головокружение","−9 %",0]]}],
tob:["Российский табак",1,0,0,{"rad":[0.00122,30.0],"d":{"hp":-0.9,"food":5.8,"thirst":1.5,"sleep":-1.54,"dizz":-7.65},"n":[["time","Время действия","+30 секунд",0],["rad","Радиация","−29 мЗв/сек",0],["food","Насыщение","+6 %",0],["water","Вода","−2 %",1],["bed","Сонливость","+2 %",0],["heart","Здоровье сразу","−0,9 %",1],["dizz","Головокружение","−8 %",0]]}],
mint:["Мятные конфеты «Altoids»",2,0,0,{"rad":[0.00024,14.0],"d":{"food":0.5,"thirst":0.2,"sleep":-0.28,"dizz":-5.0},"n":[["time","Время действия","+14 секунд",0],["rad","Радиация","−6 мЗв/сек",0],["food","Насыщение","+1 %",0],["water","Вода","−1 %",1],["bed","Сонливость","+1 %",0],["dizz","Головокружение","−5 %",0]]}],
beans:["Тушёная фасоль",1,0,0,{"d":{"food":21.7,"thirst":2.0,"sleep":0.336},"n":[["food","Насыщение","+22 %",0],["water","Вода","−3 %",1],["bed","Сонливость","−1 %",1]]}],
old:["Старый хлеб",1,0,0,{"d":{"food":9.8,"thirst":2.0,"sleep":0.1122},"n":[["food","Насыщение","+10 %",0],["water","Вода","−3 %",1],["bed","Сонливость","−1 %",1]]}],
chili:["Бобы «Чили»",1,0,0,{"d":{"food":16.1,"thirst":1.6,"sleep":0.066},"n":[["food","Насыщение","+17 %",0],["water","Вода","−2 %",1],["bed","Сонливость","−1 %",1]]}],
choc:["Шоколад «Российский»",1,0,0,{"st":[0.01,60.0],"d":{"food":0.55,"thirst":0.6,"sleep":0.084},"n":[["time","Время действия","+60 секунд",0],["food","Насыщение","+1 %",0],["water","Вода","−1 %",1],["bed","Сонливость","−1 %",1],["bolt","Выносливость","+1000 мкг адрен",0]]}],
chocp:["Шоколад «Российский» (половинка)",1,0,0,{"st":[0.01,60.0],"d":{"food":5.5,"thirst":0.6,"sleep":0.042},"n":[["time","Время действия","+60 секунд",0],["food","Насыщение","+6 %",0],["water","Вода","−1 %",1],["bed","Сонливость","−1 %",1],["bolt","Выносливость","+1000 мкг адрен",0]]}],
corn:["Консервированная кукуруза",1,0,0,{"d":{"food":12.4,"sleep":0.192},"n":[["food","Насыщение","+13 %",0],["bed","Сонливость","−1 %",1]]}],
mre:["Сухой паёк",1,0,0,{"d":{"food":46.6,"thirst":5.8,"sleep":0.138},"n":[["food","Насыщение","+47 %",0],["water","Вода","−8 %",1],["bed","Сонливость","−1 %",1]]}],
nuts:["Ореховая смесь",2,0,0,{"d":{"food":8.7,"thirst":0.4,"sleep":0.078},"n":[["food","Насыщение","+9 %",0],["water","Вода","−1 %",1],["bed","Сонливость","−1 %",1]]}],
bar:["Протеиновый батончик",1,0,0,{"st":[0.0028,280.0],"d":{"food":10.1,"thirst":0.8,"sleep":0.126},"n":[["time","Время действия","+280 секунд",0],["food","Насыщение","+11 %",0],["water","Вода","−1 %",1],["bed","Сонливость","−1 %",1],["bolt","Выносливость","+280 мкг адрен",0]]}],
rais:["Изюм",1,0,0,{"d":{"food":2.4,"thirst":0.4,"sleep":0.03},"n":[["food","Насыщение","+3 %",0],["water","Вода","−1 %",1],["bed","Сонливость","−1 %",1]]}],
ru:["Российский рацион питания ИРП-Б",1,0,0,{"d":{"food":52.3,"thirst":6.4,"sleep":0.56},"n":[["food","Насыщение","+53 %",0],["water","Вода","−8 %",1],["bed","Сонливость","−1 %",1]]}],
ukr:["Украинский рацион питания",1,0,0,{"d":{"food":53.1,"thirst":6.8,"sleep":0.39},"n":[["food","Насыщение","+54 %",0],["water","Вода","−9 %",1],["bed","Сонливость","−1 %",1]]}],
salm:["Копчёный лосось",1,0,0,{"d":{"food":10.0,"thirst":3.2,"sleep":0.036},"n":[["food","Насыщение","+10 %",0],["water","Вода","−4 %",1],["bed","Сонливость","−1 %",1]]}],
saus:["Копчёная колбаса",1,0,0,{"d":{"food":22.3,"thirst":3.6,"sleep":0.216},"n":[["food","Насыщение","+23 %",0],["water","Вода","−5 %",1],["bed","Сонливость","−1 %",1]]}],
tom:["Консервированные томаты",1,0,0,{"d":{"food":14.1,"thirst":1.0,"sleep":0.072},"n":[["food","Насыщение","+15 %",0],["water","Вода","−2 %",1],["bed","Сонливость","−1 %",1]]}],
tush:["Тушёнка из говядины",2,0,0,{"d":{"food":29.2,"thirst":2.0,"sleep":0.33},"n":[["food","Насыщение","+30 %",0],["water","Вода","−3 %",1],["bed","Сонливость","−1 %",1]]}]};
const K=Object.keys(I),Z=['Голова','Торс','Пр. рука','Лев. рука','Пр. нога','Лев. нога'],MAX=[11,11,5,5,5,5],G=[0,1,2,2,3,3];
const TABS=[['heart','Лечение'],['rad','Эффекты'],['food','Питание'],['pill','Баффы']];
const NAME={hp:'Здоровье',st:'Выносливость',food:'Сытость',thirst:'Вода',psy:'Пси-здоровье',sleep:'Сонливость',dizz:'Головокружение',rad:'Радиация',bleed:'Кровотечение'};
const ICO={hp:'heart',st:'bolt',food:'food',thirst:'water',psy:'psy',sleep:'bed',dizz:'dizz',w:'kg',rad:'rad',bleed:'drop',chem:'bio',phys:'vest'};
// everything you eat, drink or rest off is drawn as what is left, so taking it always fills the bar; only harmful effects shrink
const BADUP={thirst:1,sleep:1,dizz:1,rad:1,bleed:1},INV={thirst:1,sleep:1},DEF={rad:'радиация',psy:'пси',chem:'химия',phys:'физ. урон'};
const cl=(v,m=100)=>Math.max(0,Math.min(m,v)),pct=a=>a?a[0]*a[1]*100:0;
// protection as the inventory counts it: suit plus the strongest active item, a full bar is 100 %; SUIT is a sample suit
const SUIT={phys:.45,rad:.3,psy:.15,chem:.35},PER={phys:1,rad:142.857,psy:2.475,chem:12.5};
// change of one vital from one dose, in points of 100
const gain=(k,i)=>{const e=I[k][4],d=e.d?.[i]||0;return i==='psy'?(e.full?100:Math.min(100,(e.def?.psy||0)*1029)):(i==='hp'||i==='st')?pct(e[i])+d:(i==='rad'||i==='bleed')?-pct(e[i])+d:d};
const worth={};for(const i of['hp','st','food','thirst','psy','rad','bleed','sleep','dizz'])worth[i]=k=>BADUP[i]?-gain(k,i):gain(k,i);
worth.w=k=>I[k][4].w||0;for(const d in DEF)worth['def_'+d]=k=>I[k][4].def?.[d]||0;
const points=(k,n,z)=>{const a=I[k][n];return!a?0:z>=0?a[G[z]]:a[0]+a[1]+2*a[2]+2*a[3]};
const best=f=>K.filter(k=>f(k)>0).sort((a,b)=>f(b)-f(a)||gain(b,'hp')-gain(a,'hp'));   // strongest first
let S,stock,draft,jobs,open=false,tab,zone,hov,last,busy,mute=false,gen=0,uid=0,sig='';
function reset(){gen++;S={hp:44,st:67,food:61,thirst:42,psy:63,sleep:46,dizz:35,rad:38,bleed:24,l:[[11,0],[7,1],[1,0],[1,1],[5,0],[2,1]],prot:{},def:{},kg:0};
 stock=Object.fromEntries(K.map(k=>[k,I[k][1]]));draft=[];jobs=[];tab=0;zone=-1;hov=null;last=0;busy=false;draw()}
// first aid adds temporary points up to the maximum, then post-heal turns temporary into permanent
function limb([b,t],k,z){const a=I[k],add=Math.min(MAX[z]-b-t,points(k,2,z)),fix=Math.min(t+add,points(k,3,z));return{p:[b+fix,t+add-fix],add,fix}}
function take(s,k){const e=I[k][4];s.l=s.l.map((p,z)=>limb(p,k,z).p);
 for(const i in worth)if(i in NAME)s[i]=cl(s[i]+gain(k,i));
 const on=(d,t)=>s.prot[d]=Math.max(s.prot[d]||0,t);for(const d in e.def||{}){on(d,e.dur);s.def[d]=Math.max(s.def[d]||0,e.def[d]*PER[d])}if(e.w){s.kg=Math.max(s.kg,e.w);on('w',e.dur)}
 for(const d of['hp','bleed','rad','st'])if(e[d])on('r_'+d,e[d][1]);return s}
const copy=s=>({...s,l:s.l.map(a=>[...a]),prot:{...s.prot},def:{...s.def}});
const planned=x=>{const s=copy(S);for(const j of jobs)take(s,j.k);for(const d of draft)take(s,d.k);if(x)take(s,x);return s};
const left=k=>stock[k]-jobs.filter(j=>j.k===k).length-draft.filter(j=>j.k===k).length;

/* fixed drawing: built once, afterwards only --v values move */
const R=[[4,44],[220,44],[4,130],[220,130],[4,244],[220,244]],BW=76,C=['--hurt','--amber','--bone'];
const fill=k=>`<i class="g loss" data-loss="${k}"></i><i class="g" data-v="${k}"></i>`,bar=k=>`<div class="bar${k.startsWith('def_')?' def':''}">${fill(k)}${k.startsWith('def_')?`<i style="--v:${SUIT[k.slice(4)]}"></i>`:''}</div>`;
// the exoskeleton figure is for the time an exoskeleton is worn (outfit with repair_type = outfit_exo)
let VN=0;
const still=()=>{document.body.classList.add('still');requestAnimationFrame(()=>requestAnimationFrame(()=>document.body.classList.remove('still')))};
function build(){
 $('#head').innerHTML=`<div class="plate a" data-hp title="Здоровье">${ic('heart')}<div class="ruler">${fill('hp')}</div></div><div class="plate b" title="Выносливость">${ic('bolt')}<div class="ruler">${fill('st')}</div></div>`;
 $('#low').innerHTML=`<div class="vit">${['food','thirst','psy','sleep'].map(k=>`<div class="v" title="${NAME[k]}">${ic(ICO[k])}${bar(k)}</div>`).join('')}</div><button id="go" class="tab"></button>`;
 const V=FIG[VN],SC=V.fit[0],T=`translate(${150-V.w*SC/2} ${V.fit[1]}) scale(${SC})`;
 let o=`<defs><mask id="mk" style="mask-type:alpha" maskUnits="userSpaceOnUse" x="0" y="0" width="${V.w}" height="${V.h}"><image href="${V.mask}" width="${V.w}" height="${V.h}"/></mask><image id="sh" href="${V.shade}" width="${V.w}" height="${V.h}"/>`+V.p.map((d,z)=>`<clipPath id="c${z}"><path clip-rule="evenodd" d="${d}"/></clipPath>`).join('')+'</defs>';
 for(const z of[1,4,5,2,3,0]){const [x,y]=R[z],b=V.bb[z],r=(c,v)=>`<rect x="${b[0]}" y="${b[1]}" width="${b[2]-b[0]}" height="${b[3]-b[1]}" fill="var(${c})"${v?` class="g gy" data-l="${v}${z}"`:''}/>`,q=(c,v)=>`<rect x="${x}" y="${y}" width="${BW}" height="6" fill="var(${c})"${v?` class="g gx" data-l="${v}${z}"`:''}/>`;
  o+=`<g class="z" data-z="${z}" tabindex="0" role="button" aria-label="${Z[z]}"><rect x="${x-4}" y="${y-22}" width="84" height="36" fill="transparent"/><g transform="${T}"><path d="${V.p[z]}" fill="transparent" stroke="transparent" stroke-width="16"/><path class="edge" d="${V.p[z]}"/><g mask="url(#mk)"><g clip-path="url(#c${z})">${r(C[0])}${r(C[1],'t')}${r(C[2],'b')}<use href="#sh"/></g></g></g><text x="${x}" y="${y-6}">${Z[z]}</text><rect x="${x-1}" y="${y-1}" width="${BW+2}" height="8" fill="#0a0b0a"/>${q(C[0])}${q(C[1],'t')}${q(C[2],'b')}</g>`}
 $('#man').innerHTML=o;
 // the game's own HUD figure stays as it is
 const L=['H','T','RA','LA','RL','LL'];o='<svg viewBox="0 0 180 178"><defs>'+HUD.p.map((d,z)=>`<clipPath id="h${z}"><path d="${d}"/></clipPath>`).join('')+'</defs>';
 for(let i=0;i<18;i++)o+=`<rect x="${20+i*7.8}" y="2" width="4.4" height="8" data-psy="${i/18}"/>`;
 o+='<g transform="translate(47 14) scale(.52)">'+HUD.p.map((d,z)=>{const b=HUD.bb[z],r=(c,v)=>`<rect x="${b[0]}" y="${b[1]}" width="${b[2]-b[0]}" height="${b[3]-b[1]}" fill="var(${c})"${v?` class="g gy" data-h="${v}${z}"`:''}/>`;return`<g clip-path="url(#h${z})">${r(C[0])}${r(C[1],'t')}${r(C[2],'b')}</g>`}).join('')+'</g>';
 for(let z=0;z<6;z++){const r=z%2,x=r?126:20,y=[34,82,128][z>>1],q=(c,v)=>`<rect x="${x}" y="${y}" width="40" height="3.4" fill="var(${c})"${v?` class="g gx" data-h="${v}${z}"`:''}/>`;o+=q(C[0])+q(C[1],'t')+q(C[2],'b')+`<text x="${r?169:16}" y="${y+5}" text-anchor="${r?'start':'end'}" font-size="10" fill="#a7a49b">${L[z]}</text>`}
 $('#hud').innerHTML=o+'<rect x="20" y="172" width="146" height="2.6" fill="#33312d"/><rect class="g gx" data-hst x="20" y="172" width="146" height="2.6" fill="#e4dfd6"/></svg>'}
const set=(e,v)=>e.style.setProperty('--v',v.toFixed(4));
function limbs(a,s){$$(`[data-${a}]`).forEach(e=>{const [m,z]=e.dataset[a],[b,t]=s.l[z];set(e,(m==='b'?b:b+t)/MAX[z])})}
const LOAD=46.8,BASE=50,kg=v=>(Math.round(v*10)/10+'').replace('.',',');
const shown=(s,k)=>k.startsWith('def_')?cl(SUIT[k.slice(4)]+(s.def[k.slice(4)]||0),1):(INV[k]?100-s[k]:s[k])/100;
// the red layer lies under the bone one: what the hovered item would take away stays red as the bar draws back
function values(h){const p=planned(),s=h?planned(h):p;
 $$('[data-v]').forEach(e=>{const k=e.dataset.v,red=e.previousElementSibling,a=shown(p,k),up=BADUP[k]&&!INV[k];let b=shown(s,k);
  const min=(e.closest('.ruler')?5:2.5)/e.parentNode.clientWidth,bad=up?b>a+.0059:b<a-.0059;if(bad)b=up?Math.min(1,Math.max(b,a+min)):Math.max(0,Math.min(b,a-min));   // a tiny loss still shows
  red.classList.toggle('on',bad);set(red,bad?Math.max(a,b):Math.min(a,b));set(e,bad&&up?a:b)});const c=$('[data-kg]');if(c){const a=BASE+p.kg,b=BASE+s.kg;c.innerHTML=`${kg(LOAD)} / ${kg(a)}${b>a?` <b>→ ${kg(b)}</b>`:''} кг`}limbs('l',s)}
const SEE=[['Radiation','bad',s=>s.rad>25],['Hunger','bad',s=>s.food<40],['Thirst','bad',s=>s.thirst>40],['Sleep','bad',s=>s.sleep>50],['Overweight','bad',s=>LOAD>BASE+s.kg],...[['Healing','r_hp'],['BleedRes','r_bleed'],['RadRes','r_rad'],['Carryweight','w'],['StaminaRegen','r_st'],['Rad','rad'],['Psy','psy'],['Chem','chem'],['FireWound','phys']].map(([n,k])=>[n,'',s=>s.prot[k]>0])];
function hud(){$('#fx').innerHTML=SEE.filter(x=>x[2](S)).map(([n,c])=>`<i class="${c}" style="background-image:url(${FX[n]})"></i>`).join('');limbs('h',S);set($('[data-hst]'),S.st/100);$$('[data-psy]').forEach(e=>e.setAttribute('fill',e.dataset.psy<S.psy/100?'#e4dfd6':'#3a3733'))}

/* item lists */
const cell=(k,on=true)=>`<button class="it ${on?'':'idle'}" data-k="${k}" aria-label="${I[k][0]}"><img src="${IMG[k]}" alt="">${left(k)>1?`<small>${left(k)}</small>`:''}</button>`;
const grid=(ks,on)=>`<div class="grid">${ks.filter(k=>left(k)>0).map(k=>cell(k,!on||on(k))).join('')||'<span class="none">пусто</span>'}</div>`;
// up to seven items stand in one line, more go into two, strongest on the left;
// arrows move the lines by one column, because a mouse has no sideways wheel
const WIDE=7,OFF={},lines=n=>n>WIDE?2:1,over=s=>{const n=rowItems(s).filter(k=>left(k)>0).length;return Math.max(0,Math.ceil(n/lines(n))-WIDE)};
function strip(s){const ks=rowItems(s).filter(k=>left(k)>0),m=over(s),o=OFF[s]=Math.min(OFF[s]||0,m),ar=(d,off,n)=>`<button class="ar ${off?'off':''}" data-ar="${d}" aria-label="${n}"></button>`;
 return`<div class="strip ${m?'more':''}" data-s="${s}">${ar(-1,!o,'Предыдущий')}<div class="view"><div class="belt" style="--o:${o};--l:${lines(ks.length)}">${ks.map(k=>cell(k)).join('')||'<span class="none">пусто</span>'}</div></div>${ar(1,o>=m,'Следующий')}</div>`}
function step(b){const t=b.closest('.strip'),s=t.dataset.s,m=over(s),o=OFF[s]=Math.max(0,Math.min(m,(OFF[s]||0)+ +b.dataset.ar));t.querySelector('.belt').style.setProperty('--o',o);t.firstElementChild.classList.toggle('off',!o);t.lastElementChild.classList.toggle('off',o>=m)}
function lists(p){const hurt=zone<0?[]:[zone].filter(z=>S.l[z][0]<MAX[z]),o=[];
 const any=n=>k=>hurt.some(z=>limb(p.l[z],k,z)[n]>0),pick=n=>best(k=>hurt.some(z=>points(k,n,z)>0)?points(k,n,zone):0);
 if(zone<0)o.push(['Общее здоровье',best(worth.hp),'--red',()=>p.hp<100],['Кровотечение',best(worth.bleed),'--red',()=>p.bleed>0]);
 else o.push(['Временно',pick(2),'--amber',any('add')],['Закрепить',pick(3),'--bone',any('fix')]);
 return o}
const ROWS=[0,[['rad'],['psy'],['bleed'],['dizz']],[['food','Еда'],['thirst','Вода'],['st'],['sleep']],[['w','Переносимый вес'],['def_phys','Защита от урона'],['def_rad','Радиозащита'],['def_psy','Пси-защита'],['def_chem','Химзащита']]];
const rowItems=s=>best(worth[s]);   // everything that improves the value, whatever else it does
function rows(){return ROWS[tab].map(([s,n])=>`<div class="row"><div class="st"><div>${ic(ICO[s.replace('def_','')])}${n||(s==='psy'?'Пси':NAME[s])}</div>${s==='w'?'<div class="kg" data-kg></div>':bar(s)}</div>${strip(s)}</div>`).join('')}
function wire(){const w=$('#wire');if(tab||!(zone>=0)){w.innerHTML='';sig='';return}
 const k=+getComputedStyle(document.documentElement).getPropertyValue('--k'),o=$('#frame').getBoundingClientRect(),hs=$$('.grp h3').map(h=>{const r=h.getBoundingClientRect();return[(r.left-o.left)/k,(r.bottom-o.top)/k]});
 const [x,y]=R[zone],r=zone%2,out=78+x+BW+1,by=14+y+3,X=378;
 w.innerHTML=hs.map(([hx,hy],i)=>`<path stroke="${i?'var(--bone)':'var(--amber)'}" d="M${out} ${by-1.5+i*3}${r?'':`H${out+(i?5:9)}V${i?6:10}`}H${X+i*3}V${hy-.5}H${hx+1}"/>`).join('');
 if(sig===zone)w.querySelectorAll('path').forEach(e=>e.style.animation='none');sig=zone}
function draw(){tip();hud();run();if(!open)return;const p=planned();
 $('#tabs').innerHTML=TABS.map(([i,n],t)=>`<button data-t="${t}" class="tab ${t===tab?'on':''}">${ic(i)}${n}</button>`).join('');
 const q=$('#queue'),y=q.scrollTop;q.innerHTML=draft.map(d=>`<div class="q ${d.id===last?'new':''}" data-q="${d.k}"><img src="${IMG[d.k]}" alt="${I[d.k][0]}"><button data-x="${d.id}" aria-label="Убрать ${I[d.k][0]}"></button></div>`).join('')+'<div class="q"></div>'.repeat(Math.max(6-draft.length,0));q.scrollTop=last?1e4:y;last=0;
 for(const e of['#body','#man','#store','#wire'])$(e).style.display=tab?'none':'';$('#rows').hidden=!tab;
 const box=tab?$('#rows'):$('#store'),key=tab+'/'+zone,same=box.dataset.key===key,tops=[box,...box.querySelectorAll('.grid')].map(e=>e.scrollTop);
 if(tab&&same)box.querySelectorAll('.row').forEach((r,i)=>r.lastElementChild.outerHTML=strip(ROWS[tab][i][0]));
 else box.innerHTML=tab?rows():lists(p).map(([n,ks,c,on])=>`<div class="grp" style="--c:var(${c})"><h3>${n}</h3>${grid(ks,on)}</div>`).join('');
 box.dataset.key=key;if(same)[box,...box.querySelectorAll('.grid')].forEach((e,i)=>e.scrollTop=tops[i]||0);
 $$('.z').forEach(e=>e.setAttribute('class','z '+(zone===+e.dataset.z?'sel':zone>=0?'off':'')));
 $('#go').classList.toggle('on',!!draft.length);$('#go').innerHTML=draft.length?`Принять<small>${draft.length}</small>`:'Закрыть';values();wire()}
function tip(el,k){const t=$('#tip');if(!el){t.hidden=true;return}
 const [n,,a,f,e]=I[k],r=e.n.map(([i,l,v,bad])=>`<p class="${bad?'bad':i==='time'?'time':''}"><span class="t">${ic(i)}</span><b>${l}</b><em>${v}</em></p>`);
 const parts=(v,l,c)=>v?`<div class="parts" style="--c:var(${c})">${l}<u>${['Голова','Торс','Руки','Ноги'].map((z,i)=>`<span class="${zone>=0&&G[zone]===i?'me':''}">${z}<i style="--w:${v[i]/[11,11,5,5][i]*100}%"></i><em>${v[i]?'+'+v[i]:'—'}</em></span>`).join('')}</u></div>`:'';
 t.innerHTML=`<h4>${n}</h4>${r.join('')}${parts(a,'Временно','--amber')}${parts(f,'Закрепляет','--bone')}`;t.hidden=false;
 const s=+getComputedStyle(document.documentElement).getPropertyValue('--k'),b=el.getBoundingClientRect();
 t.style.left='616px';t.style.bottom=Math.max(10,Math.min((innerHeight-b.bottom)/s-10,innerHeight/s*.55-t.offsetHeight))+'px';
 if((616+280)*s>innerWidth){t.style.left='8px';t.style.bottom=Math.max(0,Math.min($('#win').offsetHeight+56,innerHeight/s-t.offsetHeight-4))+'px'}}
function show(){if(open)return;document.documentElement.style.setProperty('--winh',$('#win').offsetHeight+'px');open=true;draft=[];for(const s in OFF)delete OFF[s];tab=0;zone=-1;hov=null;document.body.classList.add('open');draw();if(!matchMedia('(prefers-reduced-motion:reduce)').matches)$('#man').animate([{transform:'translate(-96px,218px) scale(.37)'},{transform:'none'}],{duration:260,easing:'cubic-bezier(.2,.7,.2,1)'})}
function hide(){if(!open)return;open=false;hov=null;draft.forEach(d=>jobs.push(d));draft=[];document.body.classList.remove('open');tip();hud();run();setTimeout(next,220)}
const TIME=k=>I[k][4].d?.thirst<0?1900:1600;
function run(){const r=$('#run'),s=jobs.map(j=>j.id)+'|'+busy;if(r.dataset.s!==s){r.dataset.s=s;r.innerHTML=jobs.slice(0,3).map((j,i)=>`<div class="rs ${busy&&!i?'now':''}" style="--t:${TIME(j.k)}ms"><img src="${IMG[j.k]}" alt=""></div>`).join('')+(jobs.length>3?`<span>+${jobs.length-3}</span>`:'')}}
function next(){if(busy||!jobs.length)return;busy=true;run();const g=gen,j=jobs[0];setTimeout(()=>{if(g!==gen)return;jobs.shift();stock[j.k]--;take(S,j.k);busy=false;const h=hov;draw();if(open&&h){hov=h;values(h)}if(jobs.length)setTimeout(next,120)},TIME(j.k))}
const act={KeyE(){VN=1-VN;$('[data-d=KeyE]').classList.toggle('on',!!VN);still();build();draw()},F8:()=>open?hide():show(),Escape:hide,KeyR:()=>{reset();open||show()},KeyN:()=>document.body.classList.toggle('night'),
 KeyT(){S.l.forEach(p=>p[1]=Math.max(0,p[1]-1));for(const d in S.prot)if((S.prot[d]-=60)<=0){delete S.prot[d];delete S.def[d]}if(!S.prot.w)S.kg=0;draw()},
 KeyH(){const h=[3,5,1][Math.random()*3|0],p=S.l[h];p[1]?p[1]--:p[0]=Math.max(h===1?1:0,p[0]-1);S.hp=cl(S.hp-9,100)||1;S.bleed=cl(S.bleed+6);const e=$('#hurt');e.className='';void e.offsetWidth;e.className='on';draw()}};
addEventListener('keydown',e=>{if(e.metaKey||e.ctrlKey||e.altKey||e.repeat)return;const z=e.target.closest?.('.z');if(z&&(e.code==='Enter'||e.code==='Space')){e.preventDefault();pick(+z.dataset.z);return}if(act[e.code]){e.preventDefault();act[e.code]()}});
function pick(z){zone=zone===z?-1:z;hov=null;draw()}
let held;const drop=()=>clearTimeout(held);
addEventListener('pointerdown',e=>{const b=e.target.closest?.('.ar');if(!b||e.button)return;const go=w=>{step(b);held=setTimeout(go,w,110)};drop();go(380)});
for(const n of['pointerup','pointercancel','blur'])addEventListener(n,drop);
addEventListener('click',e=>{const t=e.target,q=s=>t.closest(s);let x;
 if(x=q('.ar')){if(!e.detail)step(x);return}   // the mouse has already moved it on press, this is the keyboard
 if(x=q('[data-d]')){x.blur();act[x.dataset.d]()}
 else if(q('#hud'))show();
 else if(x=q('[data-x]')){draft=draft.filter(d=>d.id!=x.dataset.x);draw()}
 else if(x=q('.it')){const k=x.dataset.k;if(left(k)<1)return;draft.push({k,id:last=++uid});hov=null;mute=true;draw()}
 else if(x=q('[data-t]')){tab=+x.dataset.t;zone=-1;hov=null;draw()}
 else if(x=q('.z'))pick(+x.dataset.z);
 else if(q('[data-hp]')){tab=0;zone=-1;hov=null;draw()}
 else if(q('#man')&&zone!==-1)pick(zone);
 else if(q('#go'))hide()});
// after a click the forecast of the next dose waits until the mouse really moves
const enter=e=>{if(!open||mute)return;const x=e.target.closest?.('.it'),q=e.target.closest?.('.q[data-q]');
 if(x){if(hov!==x.dataset.k||$('#tip').hidden){hov=x.dataset.k;values(hov);tip(x,hov)}}else{if(hov){hov=null;values()}q?tip(q,q.dataset.q):tip()}};
addEventListener('mousemove',e=>{if(mute&&(e.movementX||e.movementY))mute=false;enter(e)});addEventListener('focusin',enter);document.documentElement.addEventListener('mouseleave',()=>{if(open&&hov){hov=null;values()}tip()});
function fit(){document.documentElement.style.setProperty('--k',Math.max(Math.min(innerWidth/1280,innerHeight/800),Math.min(1,innerWidth/618,(innerHeight-52)/562)).toFixed(3))}
build();addEventListener('resize',()=>{fit();draw()});fit();reset();if(location.hash!=='#hud')show();still();
