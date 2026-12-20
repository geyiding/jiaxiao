import { chromium } from 'playwright-core';
import { PNG } from 'pngjs';
import { mkdir } from 'node:fs/promises';
import assert from 'node:assert/strict';

const browser=await chromium.launch({
  executablePath:process.env.CHROME_PATH||'C:/Program Files/Google/Chrome/Application/chrome.exe',
  headless:true,args:['--enable-unsafe-swiftshader','--disable-background-timer-throttling']
});
const errors=[];
await mkdir('evidence',{recursive:true});
try {
  const page=await browser.newPage({viewport:{width:1280,height:720},hasTouch:true});
  page.on('pageerror',e=>{console.error(e);errors.push(e.message);});
  page.on('response',r=>{if(r.status()>=400) errors.push(`${r.status()} ${r.url()}`);});
  page.on('console',m=>{if(m.type()==='error')console.error(m.text());});
  await page.goto(process.env.URL||'http://127.0.0.1:4173/');
  const tick=async(n=8)=>page.evaluate(async frames=>{
    for(let j=0;j<frames;j++) await new Promise(requestAnimationFrame);
  },n);
  async function checkCanvas(name) {
    const colors=await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>{
      const gl=document.querySelector('#road').getContext('webgl2');
      const pixels=new Uint8Array(256*192*4);
      gl.readPixels(Math.floor(gl.drawingBufferWidth/2)-128,Math.floor(gl.drawingBufferHeight/2)-96,
        256,192,gl.RGBA,gl.UNSIGNED_BYTE,pixels);
      resolve(new Set(new Uint32Array(pixels.buffer)).size);
    })));
    console.log(name,'WebGL colors',colors);
    assert(colors>30,`blank canvas ${name}`);
  }
  async function shot(name){
    await tick(3);
    const bytes=await page.screenshot({path:`evidence/${name}.png`});
    const img=PNG.sync.read(bytes);
    const colors=new Set();
    for(let i=0;i<img.data.length;i+=256)colors.add(img.data.readUInt32LE(i));
    console.log(name,colors.size);
    assert(colors.size>150,`blank ${name}`);
    const clips=await page.evaluate(()=>[...document.querySelectorAll('button,#quote,#speaker,p')].filter(el=>{
      const r=el.getBoundingClientRect();
      return r.width && (r.x<0||r.y<0||r.right>innerWidth+1||r.bottom>innerHeight+1||
        el.scrollWidth>el.clientWidth+1||el.scrollHeight>el.clientHeight+1);
    }).map(e=>e.outerHTML));
    assert.deepEqual(clips,[]);
    assert(await page.locator('#menu').evaluate(m=>!m.open || m.scrollHeight<=m.clientHeight+1),
      `clipped dialog ${name}`);
    return img;
  }
  async function view(id){
    await page.click(`[data-look="${id}"]`);
    await tick(13);
    await page.waitForTimeout(330);
  }
  await tick();
  assert.deepEqual(errors,[]);
  await checkCanvas('desktop');
  await shot('front');
  await page.keyboard.down('d');
  await tick(12);
  await shot('steer-right');
  await page.keyboard.up('d');
  await page.click('#reset');
  for(const id of ['left','middle','right','coach','rear']){
    await view(id);
    await shot(id);
  }
  await view('front');
  const changes=[];
  for(const id of ['left','middle','right']){
    await page.click('#reset');
    await view(id);
    const a=await shot(`still-${id}`);
    await page.keyboard.down('w');
    await page.waitForFunction(()=>parseFloat(document.querySelector('#speed b').textContent)>5);
    await page.keyboard.up('w');
    await page.waitForFunction(()=>document.querySelector('#speed b').textContent==='0.0');
    const b=await shot(`moved-${id}`);
    let count=0;
    for(let y=260;y<460;y++) for(let x=390;x<890;x++){
      const k=(y*a.width+x)*4;
      if(Math.abs(a.data[k]-b.data[k])>14) count++;
    }
    changes.push(count);
    assert(count>1000);
  }
  console.log('mirror changed pixels / 100000',changes);
  await page.click('#reset');
  await page.keyboard.down('w');
  await page.waitForSelector('dialog[open]');
  await page.keyboard.up('w');
  assert.equal(await page.textContent('#title'),'压线了');
  await shot('fail');
  await page.click('#proceed');
  await view('right');
  await page.keyboard.down('w');
  await page.waitForFunction(()=>document.querySelector('#quote').textContent.includes('备刹车'));
  await shot('bay-right');
  await page.waitForFunction(()=>document.querySelector('#quote').textContent.includes('全进'));
  await page.keyboard.up('w');
  await page.keyboard.down('s');
  await page.waitForSelector('dialog[open]');
  await page.keyboard.up('s');
  await shot('pass');
  assert.equal(await page.textContent('#title'),'稳稳入库');
  await page.click('#proceed');
  await shot('right-start');
  assert.equal(await page.textContent('#topic'),'右倒入库');
  for(const [key,side] of [['d','右'],['a','左']]) {
    const cue=word=>page.waitForFunction(word=>document.querySelector('#quote').textContent.includes(word),word,
      {timeout:15000});
    await page.keyboard.down('w');
    await cue(`往${side}打`);
    await page.waitForTimeout(165);
    await page.keyboard.down(key);
    await cue('回正');
    await page.waitForTimeout(165);
    await page.keyboard.up(key);
    await cue('全进');
    await page.keyboard.down('s');
    await page.keyboard.up('w');
    await page.waitForSelector('dialog[open]');
    await page.keyboard.up('s');
    await shot(`turn-${key}`);
    assert.equal(await page.textContent('#title'),'稳稳入库');
    await page.click('#proceed');
  }
  assert.equal(await page.textContent('#topic'),'直退入库');
  await page.reload();
  await tick(5);
  await page.click('#horn');
  await tick(2);
  assert.match(await page.textContent('#quote'),/喇叭/);
  await shot('horn');
  await page.click('#sound');
  await view('left');
  await page.mouse.move(550,330);
  await page.mouse.down();
  await page.mouse.move(612,392,{steps:5});
  await page.mouse.up();
  await shot('adjusted');
  const stored=await page.evaluate(()=>localStorage.getItem('xy3d.left'));
  assert(JSON.parse(stored)[0]>.07);
  await page.reload();
  await tick();
  assert.equal(await page.getAttribute('#sound','title'),'开启音效');
  assert.equal(await page.evaluate(()=>localStorage.getItem('xy3d.left')),stored);
  await view('left');
  await shot('restored');
  await page.click('#align');
  assert.equal(await page.evaluate(()=>localStorage.getItem('xy3d.left')),'[0,0]');
  await view('front');
  await page.keyboard.down('w');
  await page.waitForFunction(()=>parseFloat(document.querySelector('#speed b').textContent)>1);
  await page.evaluate(()=>window.dispatchEvent(new Event('blur')));
  await page.keyboard.up('w');
  await page.waitForSelector('dialog[open]');
  const speed=await page.textContent('#speed b');
  await tick();
  assert.equal(await page.textContent('#speed b'),speed);
  await page.click('#proceed');
  await page.waitForFunction(()=>document.querySelector('#speed b').textContent==='0.0');
  await page.click('#reset');
  await page.click('#pause');
  await page.click('[data-height="1"]');
  await page.click('#proceed');
  await shot('high-seat');
  await page.reload();
  await tick();
  assert.equal(await page.getAttribute('[data-height="1"]','aria-pressed'),'true');
  await page.click('#pause');
  await page.click('[data-height="-1"]');
  await page.click('#proceed');
  await shot('low-seat');
  await page.click('#pause');
  await page.click('[data-height="0"]');
  await page.uncheck('#guidance');
  await page.click('#proceed');
  await page.waitForSelector('#speech',{state:'hidden'});
  await shot('independent');
  await page.click('#lessons');
  await page.check('#guidance');
  await page.click('#close');
  await page.waitForSelector('#speech');
  for(const [width,height] of [[390,844],[360,667],[844,390]]) {
    await page.setViewportSize({width,height});
    await checkCanvas(`width-${width}`);
    await shot(`front-${width}`);
    await view('middle');
    await shot(`middle-${width}`);
    await view('front');
    await page.tap('#lessons');
    await shot(`lesson-${width}`);
    await page.tap('#courses button:first-child');
    if(width===844) continue;
    await view('right');
    await shot(`right-${width}`);
    await view('coach');
    await shot(`coach-${width}`);
    await view('rear');
    await shot(`rear-${width}`);
    await view('front');
    const client=await page.context().newCDPSession(page);
    const touch=async(type,points)=>client.send('Input.dispatchTouchEvent',{type,touchPoints:points});
    const point=async(key,id)=>{
      const b=await page.locator(`[data-key="${key}"]`).boundingBox();
      return {x:b.x+b.width/2,y:b.y+b.height/2,id};
    };
    await touch('touchStart',[await point('w',1),await point('a',2)]);
    await page.waitForFunction(()=>document.querySelectorAll('.pressed').length===2 &&
      parseFloat(document.querySelector('#speed b').textContent)>1);
    await touch('touchEnd',[]);
    await page.waitForFunction(()=>!document.querySelector('.pressed') &&
      document.querySelector('#speed b').textContent==='0.0');
    await page.tap('#reset');
    await page.keyboard.down('w');
    await page.waitForSelector('dialog[open]');
    await page.keyboard.up('w');
    await shot(`fail-${width}`);
    await page.tap('#proceed');
    await page.keyboard.down('w');
    await page.waitForFunction(()=>document.querySelector('#quote').textContent.includes('全进'));
    await page.keyboard.up('w');
    await page.keyboard.down('s');
    await page.waitForSelector('dialog[open]');
    await page.keyboard.up('s');
    assert.equal(await page.textContent('#title'),'稳稳入库');
    await shot(`pass-${width}`);
    await page.tap('#again');
    await client.detach();
  }
  await page.tap('#reset');
  await page.keyboard.down('w');
  await page.waitForFunction(()=>document.querySelector('#quote').textContent.includes('全进'));
  await page.keyboard.up('w');
  await page.keyboard.down('s');
  await page.waitForSelector('dialog[open]');
  await page.keyboard.up('s');
  assert.equal(await page.textContent('#title'),'稳稳入库');
  for(const [width,height] of [[844,390],[667,375],[640,360],[568,320]]){
    await page.setViewportSize({width,height});
    await shot(`pass-${width}`);
  }
  await page.tap('#proceed');
  assert.equal(await page.textContent('#topic'),'右倒入库');
  await page.tap('#lessons');
  await shot('lesson-568');
  await page.tap('#courses button:first-child');
  await page.keyboard.down('w');
  await page.waitForSelector('dialog[open]');
  await page.keyboard.up('w');
  await shot('fail-568');
  await page.tap('#proceed');
  assert.equal(await page.locator('dialog').isVisible(),false);
  assert.deepEqual(errors,[]);
} finally {await browser.close();}
