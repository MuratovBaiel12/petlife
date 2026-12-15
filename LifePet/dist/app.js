const $=id=>document.getElementById(id),dlg=document.querySelector('dialog'),ctx=document.querySelector('canvas').getContext('2d')
const paths=['M3 10L12 3L21 10V21H15V14H9V21H3Z','M3 5H21V21H3ZM7 3V7M17 3V7M3 10H21M8 15H10','M3 8H21L20 21H4ZM8 9V6A4 4 0 0 1 16 6V9','M3 20V13H7V20ZM10 20V4H14V20ZM17 20V9H21V20Z','M9 3H15L16 6L19 6L22 11L20 13L20 16L16 20L14 19L12 22L7 20L7 17L4 16L2 11L5 9L5 6L9 6ZM16 12A4 4 0 1 1 8 12A4 4 0 1 1 16 12','M20 13A9 9 0 1 1 11 3A8 8 0 0 0 20 13Z','M4 3V9Q7 14 10 9V3M7 3V21M19 21V3Q13 6 15 14H19','M8 6H16Q21 5 22 17Q22 22 16 16H8Q2 22 2 17Q3 5 8 6ZM6 11H10M8 9V13M15 12H15.3M18 10H18.3','M3 21L4 15L17 2L22 7L9 20ZM14 5L19 10','M14 2L4 14H11L10 22L20 9H13Z','M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12ZM8 12L11 15L17 9','M12 21L3 12C-2 3 9 1 12 7C15 1 26 3 21 12Z','M2 5Q8 3 12 6Q16 3 22 5V20Q16 18 12 21Q8 18 2 20ZM12 6V21','M4 17A8 8 0 1 1 20 17H4ZM2 21H22M12 2V1','M3 18V7H21V18ZM7 18V21M17 18V21M3 13H21M7 16H8M16 16H17']
function icon(i,c='none',w=21){return '<svg width="'+w+'" height="'+w+'" viewBox="0 0 24 24" fill="'+c+'" stroke="currentColor" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"><path d="'+paths[i]+'"/></svg>'}
document.querySelector('nav').innerHTML=['Мой день','Расписание','Магазин','Прогресс'].map((n,i)=>'<button class="'+(i?'':'active')+'" onclick="'+['window.scrollTo(0,0)','schedule()','shop()','progress()'][i]+'">'+icon([0,1,2,3][i])+n+'</button>').join('')
;['gear','sleepBtn','food','game','editBtn'].forEach((id,i)=>$(id).innerHTML=icon(i+4)+['','Сон','Покормить','Поиграть','Изменить'][i])
let s=JSON.parse(localStorage.lifePet||'null')||{name:'Моти',coins:120,v:[85,70,92],xp:0,items:[],wear:[],log:{},plan:[[0,'Сон',0,''],[480,'Утро',1,'08:30 Завтрак'],[600,'Учёба',2,''],[900,'Дорога',3,''],[960,'Домашние дела',4,''],[1140,'Отдых',5,'']]};
const colors=['#bca6f9','#ffda70','#84c8fa','#ffab88','#8edbb2','#ffaac6'],types=['Сон','Утро','Учёба','Дорога','Дом','Отдых'],icons=[5,13,12,14,0,7],esc=t=>String(t).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('"','&quot;'),pad=n=>('0'+n).slice(-2),fmt=m=>pad(Math.floor(m/60))+':'+pad(m%60),day=(d=new Date())=>d.toLocaleDateString('ru'),minutes=d=>d.getHours()*60+d.getMinutes(),end=i=>s.plan[i+1]?.[0]||1440,active=m=>s.plan.findLastIndex(b=>b[0]<=m),log=()=>s.log[day()]??={done:{},food:[]},save=()=>localStorage.lifePet=JSON.stringify(s)
let timer,jump=0,night=false
function msg(t){$('toast').textContent=t;$('toast').hidden=false;clearTimeout(timer);timer=setTimeout(()=>$('toast').hidden=true,2600)}
function modal(title,body){dlg.innerHTML='<div class="row"><h2>'+title+'</h2><button aria-label="Закрыть" onclick="dlg.close()">✕</button></div>'+body;if(!dlg.open)dlg.showModal()}
function btn(t,fn,c='secondary'){return '<button class="'+c+'" onclick="'+fn+'">'+t+'</button>'}
function change(i,n){s.v[i]=Math.max(0,Math.min(100,s.v[i]+n));save();render()}
function render(){
let d=new Date(),m=minutes(d),a=active(m),b=s.plan[a];night=b[2]===0
$('date').innerHTML=icon(1)+' '+d.toLocaleDateString('ru',{weekday:'short',day:'numeric',month:'long'}).replace(/^./,x=>x.toUpperCase())
$('money').innerHTML='<svg width="22" height="22" viewBox="0 0 22 22"><circle cx="11" cy="11" r="10" fill="#ffbd2e" stroke="#643b20" stroke-width="2"/><circle cx="11" cy="11" r="7" fill="none" stroke="#fff184" stroke-width="2"/><path d="M11 6V16" stroke="#ae641f" stroke-width="3"/></svg>'+s.coins
$('namePet').innerHTML=esc(s.name)+'<span class="lvl">Ур. '+(1+Math.floor(s.xp/5))+'</span>'
$('say').textContent=night?'Пора спать… zZ':s.v[0]<45?'Давай отдохнём!':s.v[2]<50?'Может, перекусим?':'Как твои дела? ♡'
$('stats').innerHTML=['Энергия','Дисциплина','Здоровье'].map((n,i)=>{let c=['#ffcd46','#a78afa','#ff828a'][i];return '<div class="stat"><span class="line">'+icon(9+i,c)+' '+n+'</span><div class="bar"><div style="--c:'+c+';--w:'+s.v[i]+'%"></div></div><span>'+s.v[i]+'%</span></div>'}).join('')
let pt=(t,r)=>[180+Math.sin(t*Math.PI/720)*r,180-Math.cos(t*Math.PI/720)*r],svg='<svg viewBox="0 0 360 360">'
for(let i=0;i<96;i++){let [x,y]=pt(i*15,102),[u,v]=pt(i*15,i%4?99:95);svg+='<path d="M'+x+' '+y+'L'+u+' '+v+'" stroke="#78675e" stroke-width="'+(i%4?1:2)+'"/>'}
for(let i=0;i<24;i+=3){let [x,y]=pt(i*60,166);svg+='<text x="'+x+'" y="'+(y+5)+'" text-anchor="middle" font-size="15" font-weight="bold">'+pad(i)+'</text>'}
let rows=s.plan.map(([t,n,k,note],i)=>{let e=end(i),[x,y]=pt((t+e)/2,128),arc=(r,l)=>' A'+r+' '+r+' 0 '+(e-t>720?1:0)+' '+l+' '+pt(l?e:t,r)
svg+='<g style="cursor:pointer" onclick="detail('+i+')"><path d="M'+pt(t,149)+arc(149,1)+' L'+pt(e,107)+arc(107,0)+'Z" stroke="#392c2b" stroke-width="2" fill="'+colors[k]+'"/>'+(e-t>=55?'<g transform="translate('+(x-11)+' '+(y-11)+')">'+icon(icons[k],'none',22).replace('width="22"','width="22"')+'</g>':'')+'</g>'
return '<button class="entry '+(a===i?'current':'')+'" onclick="detail('+i+')"><i class="dot" style="background:'+colors[k]+'"></i><span>'+fmt(t)+' – '+fmt(e)+'</span><b>'+esc(n)+(note?'<br><small class="small">'+esc(note)+'</small>':'')+'</b><small>'+(log().done[t]|| (a===i?'Сейчас':''))+'</small></button>'}).join('')
let [x,y]=pt(m,150)
$('dial').innerHTML=svg+'<circle cx="'+x+'" cy="'+y+'" r="7" fill="#ff684e" stroke="#392c2b" stroke-width="2"/></svg><div class="center"><span class="small">Сейчас</span><div class="time">'+fmt(m)+'</div><b>'+esc(b[1])+'</b><span class="small">до '+fmt(end(a))+'</span></div>'
$('list').innerHTML=rows
}
function detail(i){let [t,n,k,note]=s.plan[i];modal(esc(n),'<p>'+fmt(t)+' – '+fmt(end(i))+' · '+esc(note)+'</p>'+(log().done[t]|| (minutes(new Date())>=t?'<p>Всё получилось?</p>'+btn('Да, +10 🪙','finish('+t+',1)','primary')+' '+btn('Нет','finish('+t+',0)'): ''))+'<hr>'+btn('Изменить блок','edit('+i+')'))}
function finish(t,yes){if(log().done[t])return;log().done[t]=yes?'✓':'Пропуск';s.coins+=10*yes;s.xp+=yes;dlg.close();change(1,yes?8:-5);msg(yes?'План выполнен! +10 монет':'Ничего, попробуем снова ❤️')}
function schedule(){modal('Расписание',$('list').innerHTML+btn('Добавить блок','edit(-1)','primary'))}
function edit(i){if(i==null)return schedule();let [t,n,k,note]=s.plan[i]||[720,'',2,''];modal('Блок дня','<form id="block"><label>Название<input required maxlength="18" id="title" value="'+esc(n)+'"></label><label>Начало<input type="time" required id="start" value="'+fmt(t)+'" '+(i===0?'disabled':'')+'></label><p class="small">Блок длится до начала следующего. День начинается в 00:00.</p><select id="type">'+types.map((x,j)=>'<option '+(j===k?'selected':'')+'>'+x+'</option>').join('')+'</select><label>Метки внутри блока<input maxlength="45" id="note" placeholder="08:30 Завтрак" value="'+esc(note)+'"></label><p id="err"></p><button class="primary">Сохранить</button></form>'+(i>0?btn('Удалить блок','s.plan.splice('+i+',1);updatePlan()'):''));$('block').onsubmit=e=>{e.preventDefault();let v=$('start').valueAsNumber/60000;if(!$('title').value.trim()||s.plan.some((b,j)=>j!==i&&b[0]===v))return $('err').textContent='Укажи название и свободное время';s.plan[i<0?s.plan.length:i]=[v,$('title').value.trim(),$('type').selectedIndex,$('note').value];updatePlan()}}
function updatePlan(){s.plan.sort((a,b)=>a[0]-b[0]);save();render();schedule()}
function feed(){modal('Что ты ел?',['🍔 Фастфуд   −5','🍝 Обычная еда   ±0','🥗 Полезная еда   +8'].map((x,i)=>btn(x,'eat('+i+')','entry')).join('')+'<p>Приёмов пищи сегодня — '+log().food.length+'</p>')}
function eat(i){log().food.push(i);dlg.close();change(2,[-5,0,8][i]);pet('Мур-р! Спасибо!')}
function sleepLog(){modal('Сон','<p>Сколько часов ты спал? Ручная запись заменяет оценку по скрытой вкладке.</p><input type="number" id="hours" min="0" max="24" step=".5" value="'+(log().hours??8)+'">'+btn('Сохранить','recordSleep()','primary'))}
function recordSleep(){if(!$('hours').value||!$('hours').reportValidity())return;log().hours=+$('hours').value;s.v[0]=Math.min(100,Math.round(log().hours*12));change(0,0);dlg.close()}
function settings(){modal('Настройки','Имя питомца<input id="nickname" maxlength="12" value="'+esc(s.name)+'"><p>Расписание повторяется каждый день. Данные остаются в этом браузере. Напоминания появляются на открытой странице.</p>'+btn('Сохранить','s.name=dlg.querySelector(&quot;input&quot;).value.trim()||s.name;save();render();dlg.close()','primary'))}
function progress(){modal('Прогресс','<p>Выполнено блоков за всё время — '+s.xp+'. До нового уровня — '+(5-s.xp%5)+'.</p>'+Object.entries(s.log).reverse().slice(0,7).map(([d,l])=>'<p><b>'+d+'</b><br>Выполнено — '+Object.values(l.done).filter(x=>x==='✓').length+' · Еда — '+l.food.length+'<br>Сон — '+(l.hours??'нет записи')+(l.hours!=null?' ч':'')+'</p>').join(''))}
function shop(){modal('Магазин · '+s.coins+' 🪙',['Красный бантик','Золотая корона','Розовое небо'].map((n,i)=>'<div class="row">'+n+btn(s.items.includes(i)?s.wear.includes(i)?'Снять':'Выбрать':[40,80,100][i]+' 🪙','buy('+i+')')+'</div>').join(''))}
function buy(i){if(!s.items.includes(i)){let cost=[40,80,100][i];if(s.coins<cost)return dlg.insertAdjacentHTML('beforeend','<p>Не хватает монет</p>');s.coins-=cost;s.items.push(i)}if(s.wear.includes(i))s.wear=s.wear.filter(x=>x!==i);else{s.wear=s.wear.filter(x=>i===2||x===2);s.wear.push(i)}save();render();shop()}
function play(){modal('Найди рыбку','<p>Угадай, где спрятана рыбка. Попытка стоит 5 монет. За победу получишь 15.</p>'+(s.coins>=5?[1,2,3].map(i=>btn('📦 '+i,'guess('+i+')')).join(' '):'Нужно ещё немного монет'))}
function guess(i){let n=1+Math.floor(Math.random()*3);s.coins+=n===i?10:-5;save();render();modal(n===i?'Поймал! +15 🪙':'Рыбка в коробке №'+n,btn('Ещё раз','play()'))}
function pet(t){jump=Date.now();$('say').textContent=t||'Мур-р-р! ♥';setTimeout(render,2600)}
function draw(){
let r=(x,y,w,h,c)=>{ctx.fillStyle=c;ctx.fillRect(Math.round(x),Math.round(y),w,h)},seed=38,rand=n=>Math.floor((seed=seed*16807%2147483647)/2147483647*n),time=Date.now(),pink=s.wear.includes(2),dark='#432d34'
r(0,0,200,114,pink?'#ffc4d8':'#8edbff')
for(let i=0;i<6;i++)r(0,18+i*9,200,10,pink?'#ffdfe8':['#9be0ff','#a7e5ff','#b4eaff','#c2eeff','#d0f3ff','#def8ff'][i])
function cloud(x,y){for(let [u,v,w,h] of [[0,9,39,5],[4,5,10,6],[10,2,17,9],[14,0,10,4],[26,6,8,5]])r(x+u,y+v,w,h,'#fffef5');r(x+4,y+14,31,2,'#e6f7ff')}
cloud(13,10);cloud(144,22);cloud(41,40);cloud(182,3);cloud(-9,32)
for(let j=0;j<2;j++)for(let i=0;i<200;i+=3){let y=53+j*11+Math.round(Math.sin(i/13+j*4)*6);r(i,y,3,40,j?'#77cbb3':'#7ecbdc');r(i,y,3,3,j?'#ade6be':'#a5e2ea')}
function foliage(x,y,w,c){for(let i=0;i<w;i+=2){let h=Math.round(Math.sqrt(w*w-i*i)*.84);r(x-i,y-h,2*i+2,h*2,c)}}
for(let x=0;x<215;x+=10){let y=72-rand(6);foliage(x,y,11,'#439b87');foliage(x,y-3,10,'#72c281');foliage(x,y-6,7,'#a1df77')}
r(0,78,200,36,'#b9e779');r(0,78,200,3,'#91d574')
for(let x of [5,194]){r(x-5,32,11,56,'#805343');r(x-3,42,5,45,'#ad7151');r(x-8,85,17,3,'#805343')
for(let j=0;j<16;j++){let u=x+rand(38)-19,v=rand(35)+7;foliage(u,v,16,'#307f69');foliage(u,v-4,15,'#4da45f');foliage(u,v-9,12,'#74c854');foliage(u,v-14,8,'#abe45c')}
for(let j=0;j<50;j++)r(x+rand(56)-28,rand(41),3,2,'#c4ed74')}
for(let i=0;i<180;i++)r(rand(200),81+rand(33),2+rand(5),1,['#90d562','#daf68a','#a2db60'][rand(3)])
for(let i=0;i<34;i++){let x=rand(200),y=84+rand(30);if(x>66&&x<136&&y<103)continue;let c=['#fffef4','#ff91ae','#fff17e'][rand(3)];r(x,y,1,5,'#55a752');r(x-2,y-1,5,3,c);r(x-1,y-2,3,5,c);r(x,y,1,1,'#ff9635')}
r(76,94,49,5,'#81c259');r(81,99,39,1,'#81c259')
let tired=night||s.v[0]<45,dy=Math.round(Math.sin(time/(tired?800:420)))-Math.max(0,Math.round(7*Math.sin(Math.min(1,(time-jump)/600)*Math.PI)))
ctx.save();ctx.translate(100,dy);let white='#fffdf2',shade='#f5ddcc'
function shape(x,y,w,h,c,b=2){r(x+b,y,w-2*b,h,c);r(x,y+b,w,h-2*b,c)}
for(let a=0;a<=2;a+=2)for(let i=0;i<13;i++)shape(13+i+a,87-Math.round(i*i/10)+a,10-a*2,10-a*2,a?white:dark)
shape(-17,68,34,29,dark,5);shape(-15,69,30,26,shade,4);shape(-13,70,26,23,white,4)
for(let x of [-14,3]){shape(x,89,11,9,dark);shape(x+2,89,7,7,white,1)}
for(let f of [-1,1]){ctx.save();ctx.scale(f,1)
for(let i=0;i<8;i++){r(15-i*2,34+i*2,4+i*2,3,dark);if(i)r(17-i*2,36+i*2,i*2,3,white);if(i>2)r(18-i,38+i*2,i-2,2,'#ffacac')}
ctx.restore()}
for(let [w,y,h] of [[13,43,34],[19,48,26],[22,52,19],[24,57,10]]){r(-w,y,w*2,h,dark)}
for(let [w,y,h] of [[12,45,30],[17,48,24],[20,53,17],[22,57,10],[15,47,27],[19,51,21]])r(-w,y,w*2,h,white)
r(-13,72,26,3,shade);r(-9,75,18,2,dark)
for(let x of [-12,8]){if(tired||time%4100<150)r(x,61,5,2,dark);else{r(x,57,4,7,dark);r(x,57,2,2,white)}r(x-2,65,8,3,tired?'#c3a4bd':'#ffa5ac')}
r(-1,63,2,3,dark);r(-4,66,4,2,dark);r(1,66,4,2,dark);r(-5,64,2,3,dark);r(4,64,2,3,dark)
r(-14,77,28,5,dark);r(-13,78,26,3,'#ff745d');shape(-4,78,8,8,dark);shape(-2,80,4,4,'#ffca35',1)
for(let x of [-12,6]){r(x,84,2,5,shade);r(x+4,84,2,5,shade);r(x,89,6,1,dark)}
if(s.wear.includes(0)){for(let x of [5,15]){shape(x,40,10,10,dark);shape(x+2,42,6,6,'#ff5977',1)}shape(12,43,6,6,'#c13852',1)}
if(s.wear.includes(1)){r(-8,35,16,10,dark);r(-6,37,12,6,'#ffd638');for(let x of [-8,-1,5])r(x,32,3,7,'#ffbd18')}
for(let [x,y] of [[-35,49],[34,61],[-29,76],[42,43]]){let k=Math.sin(time/300+x)>0?3:2;r(x-k,y,k*2+1,1,'#fffbe0');r(x,y-k,1,k*2+1,'#fffbe0')}
ctx.restore()
if(night)r(0,0,200,114,'#49359644')
}
render();draw();setInterval(draw,110)
let last=active(minutes(new Date()))
setInterval(()=>{let m=minutes(new Date()),i=active(m);if(i!==last&&s.plan[last]&&end(last)%1440===m&&m&&!dlg.open&&!log().done[s.plan[last][0]])detail(last);last=i;render()},15000)
document.addEventListener('visibilitychange',()=>{if(document.hidden){s.hidden=Date.now();save()}else resume()})
function resume(){if(!s.hidden)return;let slept=0;for(let t=Math.max(s.hidden,Date.now()-86400000);t+60000<=Date.now();t+=60000)if(s.plan[active(minutes(new Date(t)))][2]===0)slept++;delete s.hidden;if(log().hours==null)change(0,slept/6|0);save()}
resume()
setInterval(()=>{if(night&&!document.hidden)change(0,-2)},300000)
