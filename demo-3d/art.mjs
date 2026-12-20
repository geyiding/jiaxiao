import * as T from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { lines } from './drive.mjs';

const mats = new Map();
export function paint(color) {
  if (color.isMaterial) return color;
  if (!mats.has(color)) mats.set(color, new T.MeshLambertMaterial({color}));
  return mats.get(color);
}
export function group(parent,x=0,y=0,z=0) {
  const g = new T.Group();
  parent.add(g);
  g.position.set(x,y,z);
  return g;
}
export function mesh(parent,geo,material,x,y,z) {
  const m = new T.Mesh(geo,paint(material));
  parent.add(m);
  m.position.set(x,y,z);
  return m;
}
export function box(g,x,y,z,w,h,d,color,r=0) {
  return mesh(g,r ? new RoundedBoxGeometry(w,h,d,2,r) : new T.BoxGeometry(w,h,d),color,x,y,z);
}
export function rod(g,a,b,r,color,r2=r,n=12) {
  const p = new T.Vector3(...a), q = new T.Vector3(...b);
  const m = mesh(g,new T.CylinderGeometry(r2,r,p.distanceTo(q),n),color,0,0,0);
  m.position.lerpVectors(p,q,.5);
  m.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),q.sub(p).normalize());
  return m;
}
export function canvasTex(w,h,draw) {
  const c = document.createElement('canvas');
  c.width=w; c.height=h;
  draw(c.getContext('2d'),w,h);
  const t = new T.CanvasTexture(c);
  t.colorSpace = T.SRGBColorSpace;
  t.anisotropy=4;
  return t;
}
export function label(text,bg,fg='#fff',ratio=4,size=86) {
  const map = canvasTex(128*ratio,128,(c,w,h)=>{
    c.fillStyle=bg; c.fillRect(0,0,w,h);
    c.fillStyle=fg; c.textAlign='center'; c.textBaseline='middle';
    c.font=`900 ${size}px "Microsoft YaHei", sans-serif`;
    c.fillText(text,w/2,h*.53,w*.95);
  });
  return new T.MeshBasicMaterial({map});
}
export function panel(g,x,y,z,w,h,mat,angle=0) {
  const m=mesh(g,new T.PlaneGeometry(w,h),mat,x,y,z);
  m.rotation.y=angle;
  return m;
}

// Freeze the scenery by material so each extra mirror costs tens, not thousands, of draws.
function bake(g) {
  const batches = new Map();
  g.updateMatrixWorld(true);
  g.traverse(obj=>{
    if (!obj.isMesh) return;
    const geo = obj.geometry.index ? obj.geometry.toNonIndexed() : obj.geometry.clone();
    geo.applyMatrix4(obj.matrixWorld);
    if (!batches.has(obj.material)) batches.set(obj.material,[]);
    batches.get(obj.material).push(geo);
    obj.geometry.dispose();
  });
  g.clear();
  for (const [mat,geos] of batches) {
    const obj=mesh(g,mergeGeometries(geos),mat,0,0,0);
    obj.receiveShadow=true;
    obj.castShadow=!mat.isMeshBasicMaterial;
    geos.forEach(geo=>geo.dispose());
  }
}

export function yard(scene) {
  let seed = 117;
  function rand() {
    seed=(Math.imul(seed,1664525)+1013904223)>>>0;
    return seed/4294967296;
  }
  scene.background = new T.Color(0x9bd5f5);
  scene.fog = new T.FogExp2(0xc6e1eb,.013);
  const sky = mesh(scene,new T.SphereGeometry(170,48,24),new T.ShaderMaterial({
    side:T.BackSide,depthWrite:false,
    vertexShader:`varying vec3 v; void main(){v=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
    fragmentShader:`varying vec3 v; void main(){
      float a=clamp(normalize(v).y*1.8,0.,1.);
      gl_FragColor=vec4(mix(vec3(.77,.91,.98),vec3(.11,.49,.88),pow(a,.58)),1.);
      #include <colorspace_fragment>
    }`
  }),0,0,0);
  sky.renderOrder=-1;
  scene.add(new T.HemisphereLight(0xfff9f2,0xc6ccdf,1.78));
  const sun=new T.DirectionalLight(0xfff0cf,2.05);
  sun.position.set(-17,27,14);
  sun.castShadow=true;
  Object.assign(sun.shadow.camera,{left:-32,right:32,bottom:-32,top:32,near:1,far:85});
  sun.shadow.mapSize.set(2048,2048);
  sun.shadow.bias=-.00028;
  sun.shadow.normalBias=.022;
  scene.add(sun);
  const g=group(scene);
  const asphalt=canvasTex(768,768,(c,w,h)=>{
    const img=c.createImageData(w,h);
    for(let i=0;i<img.data.length;i+=4){
      const n=116+(rand()-.5)*26;
      img.data.set([n,n+4,n+10,255],i);
    }
    c.putImageData(img,0,0);
    for(let j=0;j<2600;j++){
      c.fillStyle=rand()>.5?'#3f465218':'#dae5ec13';
      c.fillRect(rand()*w,rand()*h,rand()*4,rand()*2);
    }
    c.strokeStyle='#43445138'; c.lineWidth=2;
    c.strokeRect(0,0,w,h);
  });
  asphalt.wrapS=asphalt.wrapT=T.RepeatWrapping;
  asphalt.repeat.set(18,18);
  const floor=panel(scene,0,0,0,90,90,new T.MeshLambertMaterial({map:asphalt}));
  floor.rotation.x=-Math.PI/2; floor.receiveShadow=true;
  const yellow=0xffcd37, white=0xf9f8ed, ink=0x263848, red=0xd84136, glass=0x48778e;
  for (const [x,z,w,d] of lines) box(g,x,.006,z,w,.009,d,yellow);
  for(let x=-1.2;x<1.3;x+=.46) box(g,x,.006,0,.23,.008,.07,white);
  const bld=group(g,0,0,-31);
  box(bld,0,3.5,0,22,7,6,0xf5eedc);
  box(bld,0,.42,3.04,22,.84,.1,0x96a9ae);
  for(let i=-5;i<=5;i++) {
    for(const y of [1.83,5.04]){
      const x=i*1.92;
      box(bld,x,y,3.06,1.58,1.94,.14,white);
      box(bld,x,y,3.15,1.43,1.79,.06,glass);
      box(bld,x,y+.52,3.19,1.43,.045,.05,white);
      box(bld,x,y,3.2,.045,1.79,.04,white);
      box(bld,x,y-.98,3.18,1.75,.09,.32,0xb6bfbd);
    }
  }
  for(const y of [3.22,6.77]){
    box(bld,0,y,3.23,22.48,.26,.78,white);
    box(bld,0,y+.14,3.6,22.48,.12,.1,0x2b8192);
  }
  for(const s of [-1,1]) {
    box(bld,s*3.94,3.46,3.29,.57,6.96,.75,0xede6d4);
    box(bld,s*.78,1.39,3.25,1.51,2.8,.14,ink);
    box(bld,s*.78,1.56,3.33,1.39,2.37,.08,glass);
    box(bld,s*.1,1.21,3.43,.046,.65,.08,white);
    box(bld,s*10,3.52,3.18,.4,7,.51,white);
  }
  box(bld,0,3.23,3.91,8.7,.46,2.84,0x1c7189);
  panel(bld,0,3.23,5.34,3.45,.42,label('学 员 服 务 中 心','#1c7189','#fff',8));
  for(let i=0;i<4;i++) {
    const x=(i-1.5)*2.57;
    box(bld,x,7.8,3.12,2.13,2.13,.17,white);
    panel(bld,x,7.8,3.22,2.05,2.05,label('向阳驾校'[i],'#f9f8ee','#dd382b',1,114));
  }
  const canopySign=label('科目二训练场','#1376a6','#fff',6);
  const carSign=label('教练','#ffcb2d','#171f29',2);
  const plate=label('A·0268学','#ffcc38','#241f18',4,94);
  function sedan(x,z,angle) {
    const a=group(g,x,0,z);
    a.rotation.y=angle;
    box(a,0,.58,0,1.78,.73,4.35,white,.16);
    box(a,0,.63,0,1.8,.17,4.26,red,.03);
    box(a,0,1.1,-.16,1.57,.77,2.56,0x364f60,.24);
    box(a,0,1.5,-.23,1.48,.11,2.1,white,.05);
    box(a,0,1.69,0,.67,.3,.35,yellow,.04);
    panel(a,0,1.69,.18,.55,.26,carSign);
    for(const s of [-1,1]){
      box(a,.77*s,1.16,-.22,.07,.65,.14,white);
      for(const t of [-1,1]){
        rod(a,[.76*s,.32,t*1.36],[.923*s,.32,t*1.36],.32,0x202639);
        rod(a,[.91*s,.32,t*1.36],[.93*s,.32,t*1.36],.177,0xbfcad0);
        box(a,.62*s,.762,t*2.151,.45,.165,.06,t===1?0xfffaf3:red,.028);
      }
    }
    box(a,0,.61,2.18,.84,.29,.04,ink);
    panel(a,0,.49,2.211,.44,.131,plate);
  }
  sedan(-6.1,-15.9,.48);
  sedan(8.4,-14.3,-.54);
  sedan(4.2,13.2,Math.PI);
  sedan(-3,14.8,3.6);
  for(const s of [-1,1]){
    const shed=group(g,17*s,0,-4);
    shed.rotation.y=-s*Math.PI/2;
    for(let i=-2;i<=2;i++){
      rod(shed,[i*4,0,1.5],[i*4,3.16,1.5],.075,white);
      rod(shed,[i*4,0,-2],[i*4,3.5,-2],.075,white);
      rod(shed,[i*4,2.42,1.5],[i*4,3.2,.6],.047,white);
    }
    box(shed,0,3.35,0,17.4,.18,5.6,0x278ec2).rotation.x=.1;
    box(shed,0,2.98,2.73,17.4,.44,.21,0x1479ac);
    panel(shed,0,2.98,2.85,3.2,.43,canopySign);
    for(let i=-2;i<=2;i++) sedan(16.8*s,i*3.32-4,-s*Math.PI/2);
    for(let i=-3;i<=3;i++){
      if (!i) continue;
      box(g,i*2.9,.005,3,.095,.008,6,white);
    }
    for(let j=0;j<12;j++){
      box(g,(j+.5)*s,.12,-12.35,.998,.24,.34,j%2?yellow:ink);
      box(g,(j+.5)*s,.12,8.2,.998,.24,.34,j%2?yellow:ink);
    }
    box(g,6*s,.085,-12.95,12,.17,.92,0x87b94d);
    box(g,6*s,.085,8.74,12,.17,.8,0x87b94d);
  }
  function cone(x,z){
    box(g,x,.041,z,.45,.082,.45,0x333745,.021);
    for(let j=0;j<5;j++) rod(g,[x,.08+j*.133,z],[x,.08+(j+1)*.133,z],
      .174-j*.026,j%2?white:0xf76325,.148-j*.026);
  }
  for(const s of [-1,1]){
    for(const z of [-10.95,-7,-3,1,4]) cone(10.98*s,z);
    for(const x of [1.65,3.7,5.75,7.8]) cone(s*x,-11.03);
    for(const z of [.48,5.1]) cone(s*1.81,z);
    const x=s*1.53;
    rod(g,[x,0,5.98],[x,1.37,5.98],.05,white);
    for(let j=0;j<4;j++) rod(g,[x,.16+j*.32,5.98],[x,.32+j*.32,5.98],.051,red);
    rod(g,[s*2.75,0,-11.67],[s*2.75,2.63,-11.67],.048,0x8999a0);
  }
  const limit=canvasTex(256,256,c=>{
    c.fillStyle='#fff'; c.strokeStyle='#e23b2b'; c.lineWidth=24;
    c.beginPath(); c.arc(128,128,115,0,Math.PI*2); c.fill(); c.stroke();
    c.fillStyle='#162733'; c.textAlign='center'; c.font='bold 131px Arial'; c.fillText('10',128,174);
  });
  panel(g,-2.75,2.45,-11.58,.86,.86,new T.MeshBasicMaterial({map:limit,alphaTest:.5}));
  panel(g,2.75,2.4,-11.59,1.57,.83,label('倒车入库','#086aa0','#fff',2,55));
  box(g,2.75,2.4,-11.63,1.64,.91,.06,white);
  for(let i=-3;i<=3;i++) {
    box(g,i*3.2,.012,-8.14,1.5,.01,.11,white);
  }
  for(const s of [-1,1]){
    const a=group(g,s*4.8,0,-5);
    a.rotation.y=s*1.57;
    box(a,0,.012,0,.18,.009,2.18,white);
    for(const t of [-1,1]) box(a,t*.19,.013,-.88,.13,.01,.9,white).rotation.y=t*.56;
    for(let i=0;i<2;i++){
      const x=s*(6+i*6.3), z=-12.9;
      rod(g,[x,0,z],[x,7,z],.098,0x768b95,.067);
      rod(g,[x,6.8,z],[x-.92*s,7.21,z],.052,0x768b95);
      box(g,x-1.2*s,7.22,z,.69,.16,.42,ink,.065);
      box(g,x-1.2*s,7.14,z,.59,.025,.29,white);
    }
  }
  const foliage=[0x35825d,0x519d53,0x74b54c,0x91c956];
  function tree(x,z,k){
    rod(g,[x,0,z],[x,3.2*k,z],.2*k,0x785b46,.115*k);
    rod(g,[x,.03,z],[x,1.25,z],.21*k,white,.169*k);
    for(let j=0;j<8;j++) {
      const a=j*2.4;
      const y=3.1+j*.29;
      const d=(1.05-j*.11)*k;
      mesh(g,new T.DodecahedronGeometry((1.3+rand()*.61)*k,1),foliage[Math.floor(j/2)],
        x+d*Math.sin(a),y*k,z+d*Math.cos(a)).scale.y=.88;
    }
  }
  for(let j=-3;j<=3;j++){
    if(j) tree(j*5.8,-13.1, .74+rand()*.19);
    tree(j*4.6,10,.66+rand()*.35);
  }
  for(let j=0;j<28;j++){
    const a=j*2.4;
    const k=36+rand()*20;
    const x=k*Math.sin(a), z=k*Math.cos(a),h=10+rand()*17;
    box(g,x,h/2,z,7,h,8,j%2 ? 0xb8cbda : 0xe2ded0);
    for(let y=2;y<h;y+=2.4) box(g,x,y,z,7.14,1,8.12,0x85a1b8);
    box(g,x,h+.15,z,7.4,.41,8.3,white);
    tree(Math.sin(a)*25,Math.cos(a)*25,.8+rand()*.53);
    if (j%2) {
      for(let i=0;i<5;i++) {
        const m=mesh(g,new T.IcosahedronGeometry(3+rand()*5,1),0xfffefe,
          Math.sin(a)*64+i*4,17+rand()*8,Math.cos(a)*64);
        m.scale.set(1.5,.53,1.4);
      }
    }
  }
  bake(g);
}
