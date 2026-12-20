import * as T from 'three';
import { box, group, label, mesh, panel, rod, canvasTex } from './art.mjs';

export const eye = new T.Vector3(-.38,1.235,-1.4);
const shell=0x29333e, black=0x161e28, trim=0xa4b4bb, leather=0x3e4d58, linen=0xd6d3c9;
const loader = new T.TextureLoader();

function rider(parent,x,y,z,width,height,normal,panic,turn=0) {
  const person=group(parent,x,y,z);
  person.rotation.y=turn;
  const textures=[normal,panic].map(file=>{
    const map = loader.load(`/assets/image/${file}.png`);
    map.colorSpace=T.SRGBColorSpace;
    return map;
  });
  const material=new T.MeshBasicMaterial({map:textures[0],side:T.DoubleSide,alphaTest:.35});
  const portrait=panel(person,0,0,0,width,height,material);
  if(turn!==Math.PI) portrait.layers.set(1);
  return (fright,delta)=>{
    material.map=textures[+fright];
    portrait.position.y=delta*.016;
    portrait.rotation.z=delta*.035;
  };
}

function driverArm(column,s) {
  const pivot=group(column);
  const hand=group(pivot,s*.189,0,0);
  const skin=0xf6b787, shadow=0xd88b64, cuff=0x154c55;
  function oval(x,y,z,w,h,d,color) {
    const part=mesh(hand,new T.SphereGeometry(1,18,12),color,x*s,y,z);
    part.scale.set(w,h,d);
    return part;
  }
  oval(.012,-.002,.024,.042,.054,.029,skin);
  for(let i=0;i<4;i++){
    const y=.034-i*.021;
    oval(.031,y,.006,.02,.012,.029,skin).rotation.y=.36*s;
    oval(.018,y,-.019,.024,.011,.012,shadow).rotation.y=-s*.32;
  }
  oval(-.015,.014,.037,.019,.04,.014,skin).rotation.z=s*.76;
  oval(-.039,.037,.04,.012,.017,.011,skin).rotation.z=s*.63;
  oval(-.042,.04,.049,.008,.01,.002,0xffd3b2).rotation.z=s*.63;
  const sleeve=group(column);
  const elbow=new T.Vector3(s*.283,-.39,.298);
  const wrist=new T.Vector3(), up=new T.Vector3(0,1,0);
  rod(sleeve,[0,-.021,0],[0,.139,0],.033,skin,.046,20);
  const jacket=rod(sleeve,[0,0,0],[0,1,0],.053,0x21818a,.073,20);
  rod(sleeve,[0,.072,0],[0,.108,0],.052,cuff,.048,20);
  rod(sleeve,[0,.078,0],[0,.082,0],.051,0x93d7cc,.051,20);
  pivot.traverse(o=>o.layers.set(1));
  sleeve.traverse(o=>o.layers.set(1));
  return steer=>{
    // A limited reach at each side allows the rim to slide through the hands at full lock.
    pivot.rotation.z=s*.365-.49*steer;
    wrist.set(s*.211,-.023,.037).applyQuaternion(pivot.quaternion);
    sleeve.position.copy(wrist);
    wrist.subVectors(elbow,wrist);
    const length=wrist.length();
    sleeve.quaternion.setFromUnitVectors(up,wrist.normalize());
    jacket.scale.y=length-.103;
    jacket.position.y=.103+jacket.scale.y/2;
  };
}

function wheel(g) {
  const column=group(g,-.38,.92,-1.925);
  column.rotation.x=-.39;
  const w=group(column);
  const ring=(r,t,mat,z=0)=>mesh(w,new T.TorusGeometry(r,t,16,88),mat,0,0,z);
  ring(.189,.022,black);
  ring(.188,.0208,leather,.0023);
  ring(.171,.0013,0x8a9398,.012);
  const stitching=new T.MeshBasicMaterial({color:0xd0b997});
  for(let i=0;i<72;i++){
    const a=i*Math.PI/36;
    const m=box(w,.175*Math.sin(a),.175*Math.cos(a),.018,.005,.0009,.0009,stitching);
    m.rotation.z=-a;
  }
  for(const s of [-1,1]){
    box(w,.113*s,-.018,.001,.145,.065,.033,black,.015).rotation.z=s*.18;
    box(w,.116*s,-.042,.017,.105,.008,.012,trim,.004).rotation.z=s*.23;
    for(let i=0;i<3;i++) box(w,s*(.107+.015*i),-.012,.021,.012,.017,.006,leather,.002);
    box(w,.046*s,-.115,.001,.029,.127,.024,trim,.007).rotation.z=s*.205;
    box(w,.046*s,-.113,.008,.025,.125,.022,black,.006).rotation.z=s*.205;
    rod(g,[-.38,.923,-2.04],[-.38+s*.246,.979,-2.05],.009,black);
    rod(g,[-.38+s*.181,.965,-2.05],[-.38+s*.253,.98,-2.05],.016,shell);
  }
  box(w,0,-.012,.021,.202,.144,.069,shell,.047);
  box(w,0,-.01,.026,.19,.132,.069,leather,.044);
  ring(.032,.0035,trim,.062);
  for(const s of [-1,1]) box(w,s*.011,.001,.064,.007,.037,.003,trim,.001).rotation.z=s*.6;
  panel(w,0,-.046,.061,.05,.008,label('AIRBAG','#414c55','#939ea4',6));
  box(w,0,.189,.022,.017,.038,.004,0xffbf37,.002);
  const arms=[driverArm(column,-1),driverArm(column,1)];
  return { rim:w, turn(steer){
    w.rotation.z=-steer*Math.PI*2.8;
    for(const arm of arms) arm(steer);
  }};
}

function instruments(g) {
  const cluster=group(g,-.38,.98,-2.175);
  cluster.rotation.x=-.21;
  box(cluster,0,0,0,.54,.202,.24,black,.076);
  box(cluster,0,-.015,.117,.471,.158,.015,0x09151d,.034);
  const hands=[];
  for(const s of [-1,1]){
    const tex=canvasTex(320,320,(c)=>{
      c.translate(160,160);
      c.fillStyle='#10232d'; c.beginPath(); c.arc(0,0,156,0,Math.PI*2); c.fill();
      c.strokeStyle='#c0d6da'; c.lineWidth=5; c.stroke();
      for(let i=0;i<=50;i++){
        const a=(.77+i*.029)*Math.PI;
        const r=i%5?133:119;
        c.strokeStyle=i>40?'#fa603e':'#e8fafc'; c.lineWidth=i%5?2:5;
        c.beginPath(); c.moveTo(Math.cos(a)*r,Math.sin(a)*r);
        c.lineTo(Math.cos(a)*145,Math.sin(a)*145); c.stroke();
        if(!(i%5)){
          c.font='bold 23px Arial'; c.textAlign='center'; c.fillStyle='#effaff';
          c.fillText(i/5*(s>0?20:1),99*Math.cos(a),99*Math.sin(a)+8);
        }
      }
      c.font='19px Arial'; c.fillStyle='#bcd8e0';
      c.fillText(s>0?'km/h':'×1000',0,63);
    });
    panel(cluster,.134*s,-.01,.128,.154,.154,new T.MeshBasicMaterial({map:tex,transparent:true}));
    const pivot=group(cluster,.134*s,-.01,.131);
    box(pivot,0,.03,0,.0035,.066,.002,new T.MeshBasicMaterial({color:0xff5e35}));
    rod(pivot,[0,0,0],[0,0,.003],.008,trim);
    hands.push(pivot);
  }
  const digital=panel(cluster,0,0,.128,.099,.06,label('R','#102933','#9dfbf4',2,100));
  const gears=[digital.material,label('D','#102933','#9dfbf4',2,100)];
  return state=>{
    digital.material=gears[+(state.gear===1)];
    hands[0].rotation.z=1.92-Math.abs(state.speed)*.26;
    hands[1].rotation.z=2.25-Math.abs(state.speed)*.09;
  };
}

function mirror(parent,id,x,y,z,width,height,origin,vector,fov,angle) {
  const housing=group(parent,x,y,z);
  housing.rotation.y=angle;
  const center=id==='middle';
  const round=center?.019:.044;
  box(housing,0,0,-.022,width+.028,height+.026,.045,black,round);
  box(housing,0,0,.0001,width+.009,height+.008,.008,0x60707b,.0039);
  const target=new T.WebGLRenderTarget(center?768:512,center?244:320,{
    colorSpace:T.SRGBColorSpace, samples:2
  });
  const geo=new T.PlaneGeometry(width,height);
  const uv=geo.attributes.uv;
  for(let i=0;i<uv.count;i++) uv.setX(i,1-uv.getX(i));
  const mat = new T.MeshBasicMaterial({map:target.texture, fog:false});
  const surface=mesh(housing,geo,mat,0,0,.005);
  const camera=new T.PerspectiveCamera(fov,width/height,.045,105);
  camera.position.set(...origin);
  camera.lookAt(new T.Vector3(...origin).add(new T.Vector3(...vector)));
  parent.add(camera);
  const dir=housing.position.clone().sub(eye);
  return {id, target, camera, surface, housing,
    yaw:Math.atan2(-dir.x,-dir.z), pitch:Math.atan2(dir.y,Math.hypot(dir.x,dir.z)),
    span:width/dir.length(), aspect:width/height};
}

export function cabin(scene) {
  const g=group(scene);
  const roof=group(g);
  box(roof,0,1.586,-.87,1.74,.085,2.6,linen,.042);
  box(roof,0,1.547,-2.057,1.58,.055,.19,linen,.025);
  box(roof,0,.475,-1,1.72,.26,3.5,black);
  for(const s of [-1,1]){
    box(roof,.446*s,1.512,-1.95,.585,.036,.19,0xbcbeb9,.017);
    rod(roof,[.82*s,.86,-2.555],[.755*s,1.542,-2.055],.069,black,.064);
    rod(roof,[.792*s,.86,-2.53],[.731*s,1.538,-2.035],.056,linen,.052);
    box(roof,s*.805,1.496,-.82,.106,.119,2.59,linen,.046);
    box(roof,s*.812,.651,-.97,.095,.514,2.97,shell,.04);
    box(roof,s*.801,.888,-.96,.09,.065,2.96,black,.026);
    box(roof,s*.78,.79,-.918,.04,.022,2.76,trim,.009);
    box(roof,s*.818,1.155,-1.01,.08,.701,.145,black,.018);
    box(roof,s*.815,1.156,.326,.19,.696,.316,linen,.04);
    box(roof,s*.782,.729,-1.72,.071,.05,.334,black,.02);
    box(roof,s*.764,.742,-1.72,.05,.037,.178,trim,.017);
    // White door skins and red school stripe visible in the wing mirrors.
    box(g,s*.839,.604,-.98,.062,.56,3.35,0xf3f3eb,.03);
    box(g,s*.87,.606,-.98,.006,.104,3.2,0xe84934);
    for(const z of [-1.28,-.19]) box(g,s*.884,.796,z,.027,.03,.169,0xc0cbcd,.012);
    rod(g,[s*.83,.315,0],[s*.882,.315,0],.315,black);
    box(g,s*.433,.82,-.007,.46,.498,.138,leather,.06);
    box(g,s*.433,1.122,.021,.276,.227,.117,shell,.054);
    const px=s<0?-.405:.36;
    const shirt=s<0?0xc6434c:0x4871a0;
    const body=group(g,px,0,-.085);
    box(body,0,.837,0,.266,.35,.152,shirt,.065);
    for(const dir of [-1,1]){
      rod(body,[.111*dir,.969,-.01],[.159*dir,.731,-.073],.059,shirt,.046);
      rod(body,[.159*dir,.731,-.073],[.052*dir,.699,-.244],.045,0xf7c09a,.035);
      box(body,.079*dir,.652,-.218,.139,.143,.424,0x303b53,.059);
    }
    box(body,0,.811,-.088,.041,.394,.017,0x263039,.006).rotation.z=-s*.65;
    box(body,-s*.112,.669,-.099,.058,.054,.027,0x57616c,.006);
  }
  box(g,0,.537,-.233,1.575,.172,.525,leather,.068);
  box(g,0,.771,.009,.487,.473,.139,leather,.044);
  box(g,0,.654,.568,1.69,.408,.174,shell,.042);
  box(g,0,.86,.64,1.7,.099,.56,shell,.04);
  box(g,0,.908,-2.86,1.71,.086,1.19,0xe7ebea,.041).rotation.x=-.07;
  box(g,0,.741,-2.339,1.68,.438,.553,shell,.087);
  box(g,0,.955,-2.334,1.65,.098,.531,leather,.048);
  box(g,0,.868,-2.06,1.62,.026,.034,trim,.009);
  for(const s of [-1,1]) {
    rod(g,[s*.76,.97,-2.57],[s*.09,.98,-2.594],.01,black);
    rod(g,[s*.65,.975,-2.59],[s*.33,.98,-2.591],.015,black);
  }
  for(const x of [-.684,-.103,.103,.686]) {
    box(g,x,.912,-2.05,.155,.089,.041,black,.018);
    for(let i=-2;i<=2;i++) box(g,x,.912+i*.013,-2.029,.133,.005,.006,leather);
  }
  box(g,0,.755,-2.028,.348,.215,.095,black,.023);
  panel(g,0,.767,-1.978,.302,.118,label('FM   98.6','#132429','#82e5dc',3,63));
  panel(g,.435,.917,-2.052,.312,.079,label('教 练 车  026','#f4c446','#302829',4,67));
  for(const x of [-.125,.125]) rod(g,[x,.658,-2.01],[x,.658,-1.96],.031,trim);
  box(g,.444,.853,-1.043,.493,.726,.166,leather,.08);
  box(g,.47,1.297,-1.043,.282,.243,.141,shell,.057);
  box(g,.428,.584,-1.389,.52,.195,.62,shell,.07);
  box(g,.46,.806,-1.365,.334,.361,.344,0x85634b,.119);
  box(g,.249,.811,-1.357,.129,.385,.132,0xede3d9,.062).rotation.x=-.21;
  box(g,.217,.815,-1.433,.023,.367,.047,black,.006).rotation.x=-.68;
  rod(g,[.225,.687,-1.32],[.248,.718,-1.605],.064,0xe2af8b,.049);
  rod(g,[.26,.69,-1.36],[.26,.7,-1.84],.079,0x344253);
  rod(g,[.51,.69,-1.36],[.51,.7,-1.84],.079,0x344253);
  const coach=rider(g,.274,1.171,-1.372,.473,.48,'students/grandpa_normal','students/grandpa_panic',-1.45);
  const aunt=rider(g,-.405,1.163,-.166,.39,.399,'auntie/face_happy','auntie/face_panic',Math.PI);
  const nerd=rider(g,.36,1.168,-.166,.379,.395,'students/nerd_normal','students/nerd_panic',Math.PI);
  const steering=wheel(g), gauges=instruments(g);
  const mirrors=[
    mirror(g,'left',-1.016,1.054,-2.075,.276,.162,[-1.01,1.065,-2.076],[-.223,-.408,1],35,.68),
    mirror(g,'right',1.016,1.054,-2.075,.276,.162,[1.01,1.065,-2.076],[.223,-.408,1],35,-1.02),
    mirror(g,'middle',-.026,1.37,-2.113,.337,.107,[-.026,1.37,-2.103],[.014,-.087,1],17.5,-.422)
  ];
  for (const s of [-1,1]) rod(g,[.82*s,.931,-2.165],[1.035*s,.975,-2.102],.021,black);
  rod(g,[0,1.48,-2.15],[-.026,1.382,-2.135],.013,black);
  return {g,mirrors,steering:steering.rim,update(state,clock){
    g.position.set(state.x,0,state.z);
    g.rotation.y=state.yaw;
    const wiggle=Math.sin(clock*2.6)*.25+Math.sin(clock*14)*state.speed*.08;
    const fright=state.alert>0 || state.result?.pass===false;
    coach(fright,wiggle+(fright?Math.sin(clock*20):0));
    aunt(fright,wiggle-state.steer*1.7);
    nerd(fright,-wiggle+state.steer);
    gauges(state);
    steering.turn(state.steer);
  }};
}
