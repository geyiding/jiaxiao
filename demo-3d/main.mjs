import * as T from 'three';
import { yard } from './art.mjs';
import { cabin, eye } from './cabin.mjs';
import { clamp, corners, lessons, lines, Practice } from './drive.mjs';

const $ = selector => document.querySelector(selector);
const $$ = selector => [...document.querySelectorAll(selector)];
const canvas=$('#road'), menu=$('#menu');
lucide.createIcons();
let renderer;
try {
  renderer=new T.WebGLRenderer({canvas,antialias:true,alpha:false});
} catch (error) {
  $('#error').hidden=false;
  throw error;
}
renderer.shadowMap.enabled=true;
renderer.shadowMap.type=T.PCFSoftShadowMap;
renderer.shadowMap.autoUpdate=false;
renderer.shadowMap.needsUpdate=true;
const scene=new T.Scene();
yard(scene);
const seat=cabin(scene);
const camera=new T.PerspectiveCamera(63,1,.024,190);
seat.g.add(camera);
camera.position.copy(eye);
camera.layers.enable(1);
camera.rotation.order='YXZ';
let state=new Practice(), mode='front', drag=null, dirty=true, lastMirror=-1, lastFrame=0;
let yaw=0, pitch=-.145, fov=63, targetYaw=0,targetPitch=-.145,targetFov=63;
const keys=new Set(), touches=new Map(), samples=new Map();
for(const m of seat.mirrors) {
  m.home=m.camera.quaternion.clone();
  m.x=0;m.y=0;
  try {
    const [x,y]=JSON.parse(localStorage.getItem(`xy3d.${m.id}`)||'[0,0]');
    if(Number.isFinite(x) && Number.isFinite(y)) adjustMirror(m,x,y);
  } catch { /* Invalid mirror presets use the factory angles. */ }
}
function adjustMirror(m,x,y) {
  const range=m.id==='middle'?.09:.21;
  m.x=clamp(x,-range,range);
  m.y=clamp(y,-range,range);
  m.camera.quaternion.copy(m.home);
  m.camera.rotateY(m.x);
  const delta=camera.position.y-eye.y;
  m.camera.rotateX(m.y-Math.atan2(delta,m.housing.position.distanceTo(eye)));
  dirty=true;
}
function setSeat(height) {
  camera.position.y=eye.y+height*.045;
  for(const m of seat.mirrors) {
    const dir=m.housing.position.clone().sub(camera.position);
    m.pitch=Math.atan2(dir.y,Math.hypot(dir.x,dir.z));
    m.span=m.surface.geometry.parameters.width/dir.length();
    adjustMirror(m,m.x,m.y);
  }
  for(const button of $$('[data-height]'))
    button.setAttribute('aria-pressed',String(+button.dataset.height===height));
  look(mode==='free'?'front':mode,true);
}
for(const button of $$('[data-height]')) button.onclick=()=>{
  setSeat(+button.dataset.height);
  save('seat',button.dataset.height);
};
function horn(){
  if(state.honk()) sound('horn');
}
$('#horn').onclick=horn;
$('#align').onclick=()=>{
  const m=seat.mirrors.find(m=>m.id===mode);
  if(m) {adjustMirror(m,0,0);save(mode,'[0,0]');sound('click');}
};
let muted=false, unlocked=false, best={}, seatHeight=0;
try {
  muted=localStorage.getItem('xy3d.mute')==='1';
  $('#guidance').checked=localStorage.getItem('xy3d.guidance')!=='0';
  seatHeight=Number(localStorage.getItem('xy3d.seat'));
  const stored=JSON.parse(localStorage.getItem('xy3d.records')||'{}');
  if (stored && typeof stored==='object' && !Array.isArray(stored)) best=stored;
} catch { /* Private mode can disable browser storage. */ }
function save(key,value) {
  try { localStorage.setItem(`xy3d.${key}`,value); } catch { /* Keep the session playable. */ }
}
$('#guidance').onchange=()=>save('guidance',$('#guidance').checked?'1':'0');
function sound(id,volume=.38) {
  if (muted || !unlocked) return;
  if (!samples.has(id)) samples.set(id,new Audio(`/assets/audio/sfx_${id}.wav`));
  const audio=samples.get(id);
  audio.volume=volume; audio.currentTime=0;
  audio.play().catch(()=>{});
}
function soundIcon() {
  const btn=$('#sound');
  btn.title=muted?'开启音效':'静音';
  btn.setAttribute('aria-label',btn.title);
  btn.innerHTML=`<i data-lucide="${muted?'volume-x':'volume-2'}"></i>`;
  lucide.createIcons();
}
soundIcon();
$('#sound').onclick=()=>{
  muted=!muted;
  if(muted) samples.forEach(s=>s.pause());
  save('mute',muted?'1':'0');
  soundIcon();
  sound('click');
};
window.addEventListener('pointerdown',()=>{unlocked=true;},{capture:true});
function look(id,instant=false) {
  mode=id;
  const mirror=seat.mirrors.find(m=>m.id===id);
  $('#align').hidden=!mirror;
  const vertical=camera.aspect < .85;
  const normalFov=vertical?93:clamp(130/camera.aspect,59,81);
  if(mirror){
    targetYaw=mirror.yaw;
    const compact=!vertical && innerHeight<=510;
    const span=mirror.span/Math.min(camera.aspect*.78,mirror.aspect*(compact?.45:.53));
    targetFov=2*Math.atan(span/2)*180/Math.PI;
    targetPitch=mirror.pitch-(vertical ? .14 : compact ? .077 : .032)*span;
  } else {
    targetYaw=id==='coach'?-1.557:id==='rear'?-2.876:0;
    targetPitch=id==='coach'?(vertical?-.26:-.125):id==='rear'?(vertical?-.31:-.105):vertical?-.212:-.12;
    targetFov=id==='coach'?(vertical?82:54):id==='rear'?(vertical?103:56):normalFov;
    if(id==='coach' && !instant) {
      if(state.speed) state.say('教练','看路！我脸上没画库线！',true);
      else state.say('教练','看我干吗？我又不是后视镜。');
    }
    if(id==='rear' && !instant) state.say('王阿姨','看我干啥？我也刚报的名。');
  }
  if(instant) {yaw=targetYaw;pitch=targetPitch;fov=targetFov;}
  $$('#views button').forEach(b=>b.classList.toggle('active',b.dataset.look===id));
  dirty=true;
}
function resize() {
  camera.aspect=innerWidth/innerHeight;
  renderer.setPixelRatio(Math.min(devicePixelRatio,1.65));
  renderer.setSize(innerWidth,innerHeight,false);
  look(mode==='free'?'front':mode,true);
}
resize();
setSeat([-1,0,1].includes(seatHeight)?seatHeight:0);
window.addEventListener('resize',resize);
$$('[data-look]').forEach(btn=>btn.onclick=()=>{
  look(mode===btn.dataset.look?'front':btn.dataset.look);
  sound('click',.2);
});
canvas.onpointerdown=e=>{
  canvas.setPointerCapture(e.pointerId);
  const m=seat.mirrors.find(m=>m.id===mode);
  drag={x:e.clientX,y:e.clientY,yaw,pitch,id:e.pointerId,m,mx:m?.x,my:m?.y};
};
canvas.onpointermove=e=>{
  if(!drag || drag.id!==e.pointerId) return;
  const dx=e.clientX-drag.x, dy=e.clientY-drag.y;
  if(Math.hypot(dx,dy)<5) return;
  if(drag.m) {
    if (state.speed!==0) return;
    adjustMirror(drag.m,drag.mx+dx*.0013,drag.my+dy*.0013);
    return;
  }
  if(mode!=='free'){
    look('front'); mode='free';
    $$('#views button').forEach(b=>b.classList.remove('active'));
  }
  targetYaw=clamp(drag.yaw+dx*.005,-3.19,1.42);
  targetPitch=clamp(drag.pitch-dy*.004,-.65,.26);
};
canvas.onpointerup=e=>{
  if(!drag || drag.id!==e.pointerId) return;
  if(Math.hypot(e.clientX-drag.x,e.clientY-drag.y)<5){
    const ray=new T.Raycaster();
    ray.setFromCamera({x:e.clientX/innerWidth*2-1,y:1-e.clientY/innerHeight*2},camera);
    const mirror=seat.mirrors.find(m=>ray.intersectObject(m.surface).length);
    if(mode==='front' && ray.intersectObject(seat.steering).length) horn();
    else look(mirror && mode!==mirror.id?mirror.id:'front');
  } else if(drag.m) save(drag.m.id,JSON.stringify([drag.m.x,drag.m.y]));
  drag=null;
};
canvas.onpointercancel=()=>{drag=null;};
function held(k) {return keys.has(k)||[...touches.values()].includes(k);}
function press(key) {
  if(key==='s' && Math.abs(state.speed)>.75) sound('brake',.26);
  if(key==='w') sound('gas',.2);
}
function releaseAll() {
  keys.clear(); touches.clear(); drag=null;
  $$('[data-key]').forEach(el=>el.classList.remove('pressed'));
}
$$('[data-key]').forEach(btn=>{
  btn.onpointerdown=e=>{
    if(menu.open) return;
    btn.setPointerCapture(e.pointerId);
    touches.set(e.pointerId,btn.dataset.key);
    press(btn.dataset.key);
  };
  btn.onlostpointercapture=btn.onpointerup=btn.onpointercancel=e=>touches.delete(e.pointerId);
});
$$('[data-gear]').forEach(btn=>btn.onclick=()=>{
  state.shift(+btn.dataset.gear);
  sound('click');
});
const binding={ArrowLeft:'a',ArrowRight:'d',ArrowUp:'w',ArrowDown:'s',' ':'s'};
function keyOf(e){return binding[e.key]||e.key.toLowerCase();}
window.addEventListener('keydown',e=>{
  if (e.altKey||e.ctrlKey||e.metaKey||menu.open) return;
  unlocked=true;
  const key=keyOf(e);
  if(['a','s','d','w'].includes(key)){
    e.preventDefault();
    if(!e.repeat) press(key);
    keys.add(key);
    return;
  }
  if(e.repeat) return;
  const views={'1':'left','2':'middle','3':'right','4':'coach','5':'rear','0':'front'};
  if(views[key]) look(mode===views[key]?'front':views[key]);
  if(key==='r') restart();
  if(key==='h') horn();
  if(key==='f') state.shift(-state.gear);
  if(key==='escape') showMenu('pause');
});
window.addEventListener('keyup',e=>keys.delete(keyOf(e)));
window.addEventListener('blur',()=>{
  releaseAll();
  if(!menu.open && state.speed!==0) showMenu('pause');
});
document.addEventListener('visibilitychange',()=>{
  if(document.hidden && !menu.open) showMenu('pause');
});
function restart(index=state.lesson) {
  menu.close();
  releaseAll();
  state=new Practice(index);
  $('#topic').textContent=lessons[index];
  $('#number').textContent=`0${index+1}`;
  look('front',true);
  sound('handbrake',.27);
}
$('#reset').onclick=()=>restart();
$('#pause').onclick=()=>showMenu('pause');
$('#lessons').onclick=()=>showMenu('courses');
$('#again').onclick=()=>restart();
$('#close').onclick=()=>menu.close();
menu.oncancel=e=>{if(state.result)e.preventDefault();};
const courseButtons=lessons.map((name,i)=>{
  const btn=document.createElement('button');
  btn.onclick=()=>restart(i);
  $('#courses').append(btn);
  return btn;
});
function showMenu(kind) {
  releaseAll();
  samples.forEach(s=>s.pause());
  const end=kind==='result', courses=kind==='courses';
  $('#title').textContent=end?state.result.title:courses?'科目二练习':'暂停练习';
  $('#courses').hidden=!courses;
  $('#coachSetting').hidden=end;
  $('#heightSetting').hidden=end;
  $('#recap').hidden=!end;
  $('#close').hidden=end;
  $('.row').hidden=courses;
  $('#again').hidden=end && !state.result.pass;
  const go=$('#proceed');
  go.textContent=end ? (state.result.pass ? state.lesson===2?'再练一轮':'下一项' : '再试一次') : '继续练车';
  go.onclick=()=>end ? restart(state.result.pass?(state.lesson+1)%3:state.lesson) : menu.close();
  if(courses) courseButtons.forEach((btn,i)=>{
    const done=Number.isFinite(best[i]);
    btn.textContent=`0${i+1}　${lessons[i]}　${done?`最佳偏移 ${best[i]} cm`:'待练习'}`;
    btn.classList.toggle('selected',state.lesson===i);
  });
  if(end) {
    const offset=Math.round(Math.abs(state.info.left-state.info.right)*50);
    if(state.result.pass){
      best[state.lesson]=Math.min(offset,Number.isFinite(best[state.lesson])?best[state.lesson]:Infinity);
      save('records',JSON.stringify(best));
    }
    $('#reason').textContent=state.result.reason;
    const metrics=state.result.pass?
      [`偏移 ${offset} cm`,`车尾余量 ${Math.round(state.info.depth*100)} cm`]:
      [`行驶 ${state.distance.toFixed(1)} m`];
    metrics.push(`换挡 ${state.shifts} 次`);
    $('#metric').replaceChildren(...metrics.map(text=>{
      const item=document.createElement('span');
      item.textContent=text;
      return item;
    }));
    recap();
    sound(state.result.pass?'pass':'fail');
  }
  menu.showModal();
}
function recap() {
  const ctx=$('#map').getContext('2d');
  ctx.setTransform(1,0,0,1,0,0);
  ctx.fillStyle='#334754'; ctx.fillRect(0,0,616,336);
  ctx.setTransform(18,0,0,18,308,211);
  for(const [x,z,w,h,name] of lines){
    ctx.fillStyle=state.info.hit===name?'#ff695b':'#ffcf43';
    ctx.fillRect(x-w/2,z-h/2,w,h);
  }
  ctx.strokeStyle='#a1f1db';ctx.lineWidth=.12;
  ctx.beginPath();
  for(const p of state.path) ctx.lineTo(p.x,p.z);
  ctx.stroke();
  for(const [point,color] of [[state.path[0],'#c8dcea66'],[state,state.result.pass?'#78e6c5':'#ff9074']]){
    ctx.fillStyle=color; ctx.beginPath();
    for(const [x,z] of corners(point)) ctx.lineTo(x,z);
    ctx.closePath();ctx.fill();
    ctx.save();ctx.translate(point.x,point.z);ctx.rotate(-point.yaw);
    ctx.fillStyle='#334754';ctx.fillRect(-.65,-2.4,1.3,.65);
    ctx.restore();
  }
}

const facePaths={'教练':'students/grandpa_normal','王阿姨':'auntie/face_hum','学霸':'students/nerd_normal'};
const panicPaths={'教练':'students/grandpa_panic','王阿姨':'auntie/face_panic','学霸':'students/nerd_panic'};
const dataButtons=$$('[data-key]'), gearButtons=$$('[data-gear]');
function hud() {
  for(const b of dataButtons) b.classList.toggle('pressed',held(b.dataset.key));
  for(const b of gearButtons) b.classList.toggle('active',+b.dataset.gear===state.gear);
  $('#align').disabled=state.speed!==0;
  const speech=$('#guidance').checked ? state.advice() :
    state.message?.until>state.time ? state.message : null;
  $('#speech').hidden=!speech;
  const speed=(Math.abs(state.speed)*3.6).toFixed(1);
  if($('#speed b').textContent!==speed) $('#speed b').textContent=speed;
  if(!speech) return;
  const {who,text}=speech;
  const path=`/assets/image/${(state.alert>0?panicPaths:facePaths)[who]}.png`;
  if($('#portrait').getAttribute('src')!==path) $('#portrait').src=path;
  if($('#quote').textContent!==text){
    $('#speaker').textContent=who==='教练'?'张教练':who;
    $('#quote').textContent=text;
  }
}
function frame(ms) {
  requestAnimationFrame(frame);
  const dt=Math.min(.1,(ms-lastFrame)/1000);
  lastFrame=ms;
  if(menu.open && !dirty) return;
  if(!menu.open) state.step(dt,{gas:held('w'),brake:held('s'),turn:+held('d')-held('a')});
  hud();
  const t=1-Math.exp(-dt*13);
  yaw+=(targetYaw-yaw)*t; pitch+=(targetPitch-pitch)*t; fov+=(targetFov-fov)*t;
  camera.rotation.set(pitch,yaw,0,'YXZ');
  camera.fov=fov;
  camera.updateProjectionMatrix();
  seat.update(state,ms/1000);
  seat.g.updateMatrixWorld(true);
  if(dirty || ms-lastMirror>= (state.speed===0 ? 100 : 30)){
    // Suppress the three surfaces during the reflection pass, never the passengers.
    for(const m of seat.mirrors) m.housing.visible=false;
    for(const m of seat.mirrors) {
      renderer.setRenderTarget(m.target);
      renderer.render(scene,m.camera);
    }
    for(const m of seat.mirrors) m.housing.visible=true;
    renderer.setRenderTarget(null);
    lastMirror=ms;
    dirty=false;
  }
  renderer.render(scene,camera);
  if(state.result && !menu.open) showMenu('result');
}
requestAnimationFrame(frame);
