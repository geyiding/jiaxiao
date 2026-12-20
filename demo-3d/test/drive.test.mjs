import test from 'node:test';
import assert from 'node:assert/strict';
import { Practice, inspect, radius } from '../drive.mjs';

for(const lesson of [0,1,2]) {
  test(`lesson ${lesson} can finish by steering and braking`,()=>{
    const g=new Practice(lesson);
    for(let i=0;i<800 && !g.result;i++){
      const turn=g.side*g.x<radius+.35 && Math.abs(g.yaw)>.06 ? g.side : 0;
      g.step(.025,{gas:g.z<3.8,brake:g.z>=3.8,turn});
    }
    assert.equal(g.result?.pass,true);
    assert(g.info.depth>.25 && g.info.left>.2 && g.info.right>.2);
    const pose=g.point();
    g.step(.1,{gas:true});
    assert.deepEqual(g.point(),pose);
  });
}
test('track full footprint at the entrance, sides, back and angled corner',()=>{
  const pose=(x,z,yaw=0)=>inspect({x,z,yaw});
  assert(!pose(0,3.2).inside);
  assert(pose(0,4).inside);
  assert.equal(pose(.45,4).hit,'右库线');
  assert.equal(pose(-.45,4).hit,'左库线');
  assert.equal(pose(0,4.52).hit,'库底线');
  assert.equal(pose(.22,4,-.1).hit,'右库线');
  assert.equal(pose(-9.61,-4).hit,'场地左边线');
  assert.equal(pose(9.61,-4).hit,'场地右边线');
});
test('no shifting in motion; brakes override gas; gear changes only at rest',()=>{
  const g=new Practice();
  g.step(5,{gas:true});
  assert(g.distance<.02);
  g.shift(1);
  assert.equal(g.gear,-1);
  assert(g.alert>0);
  g.step(.1,{gas:true,brake:true});
  assert.equal(g.speed,0);
  g.shift(1);
  g.step(.1,{gas:true});
  assert(g.speed>0 && g.shifts===1);
});
test('too far back fails even after passing the correct depth',()=>{
  const g=new Practice();
  for(let i=0;i<150;i++) g.step(.1,{gas:true});
  assert.equal(g.result.pass,false);
  assert.equal(g.info.hit,'库底线');
});

test('both turns remain playable with human reaction delay and horn interruptions',()=>{
  for(const lesson of [1,2]) for(const delay of [0,.15,.25,.4]){
    const g=new Practice(lesson);
    let start=Infinity,release=Infinity,stop=Infinity;
    for(let i=0;i<1000 && !g.result;i++){
      g.honk();
      const cue=g.advice().text;
      if(cue.includes(lesson===1?'往右打':'往左打')) start=Math.min(start,g.time+delay);
      if(cue.includes('回正')) release=Math.min(release,g.time+delay);
      if(cue.includes('全进')) stop=Math.min(stop,g.time+delay);
      g.step(.016,{gas:true,turn:g.time>=start && g.time<release?g.side:0,brake:g.time>=stop});
    }
    assert.equal(g.result?.pass,true,`lesson ${lesson}, delay ${delay}`);
  }
});
