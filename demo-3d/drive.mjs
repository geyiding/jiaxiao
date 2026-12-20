import { Box, Transform, Vec2, testOverlap } from 'planck';

export const lessons = ['直退入库', '右倒入库', '左倒入库'];
export const car = { half: .87, front: 3.46, tail: .94, axle: 2.61, lock: .599 };
export const bay = { half: 1.35, end: 5.5, paint: .1 };
export const radius = car.axle / Math.tan(car.lock);
export const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const approach = (x, goal, step) => x + clamp(goal - x, -step, step);
export const lines = [
  [-bay.half, bay.end/2, bay.paint, bay.end, '左库线'],
  [ bay.half, bay.end/2, bay.paint, bay.end, '右库线'],
  [0, bay.end, 2*bay.half + bay.paint, bay.paint, '库底线'],
  [-5.95, 0, 9.2, bay.paint, '左库角外沿'],
  [ 5.95, 0, 9.2, bay.paint, '右库角外沿'],
  [0, -10.5, 21, bay.paint, '前方边线'],
  ...[-1,1].map(s => [s*10.5, -5.25, bay.paint, 10.5, s<0?'场地左边线':'场地右边线'])
];
const body = new Box(car.half, (car.front + car.tail)/2, new Vec2(0, (car.tail - car.front)/2));
const borders = lines.map(([x,z,w,d,name]) => ({
  shape: new Box(w/2, d/2), pose: new Transform(new Vec2(x,z), 0), name
}));

// Rear axle origin, local forward -Z. Planck's XY plane represents world XZ.
export function corners({x,z,yaw}) {
  const s = Math.sin(yaw), c = Math.cos(yaw);
  return [[-car.half,-car.front],[car.half,-car.front],[car.half,car.tail],[-car.half,car.tail]]
    .map(([a,b]) => [x + a*c + b*s, z - a*s + b*c]);
}

export function inspect(state) {
  const points = corners(state);
  const pose = new Transform(new Vec2(state.x,state.z), -state.yaw);
  const hit = borders.find(b => testOverlap(body,0,b.shape,0,pose,b.pose))?.name;
  const left = bay.half - bay.paint/2 + Math.min(...points.map(p => p[0]));
  const right = bay.half - bay.paint/2 - Math.max(...points.map(p => p[0]));
  const depth = bay.end - bay.paint/2 - Math.max(...points.map(p => p[1]));
  const nose = Math.min(...points.map(p => p[1]));
  const inside = !hit && left > 0 && right > 0 && depth > 0 && nose >= 0;
  return { hit, inside, left, right, depth, nose };
}

export class Practice {
  constructor(lesson = 0) {
    this.lesson = lesson;
    this.side = [0,1,-1][lesson];
    this.x = this.side ? this.side * (radius + 1.65) : .11;
    this.z = this.side ? -radius - .65 : -3.25;
    this.yaw = -this.side * Math.PI/2;
    this.speed = this.steer = this.hold = this.time = this.shifts = this.distance = 0;
    this.gear = -1;
    this.events = new Set();
    this.path = [this.point()];
    this.info = inspect(this);
    this.result = null;
    this.alert = 0;
    this.message = null;
    this.honks = 0;
    this.hornTime = -1;
  }
  honk() {
    if(this.time-this.hornTime<.7 || this.result) return false;
    this.hornTime=this.time;
    const jokes=[['教练','库又不会让路，按啥喇叭？'],['王阿姨','别催，我已经坐你车上了。'],
      ['学霸','科目二还有抢答题？'],['教练','再按一下，给你报个唢呐班。']];
    this.say(...jokes[this.honks++%jokes.length],true);
    return true;
  }
  point() { return {x:this.x, z:this.z, yaw:this.yaw}; }
  shift(gear) {
    if (this.result || gear === this.gear) return;
    if (this.speed !== 0) return this.say('教练','车还没停，想把变速箱捐了？',true);
    this.gear = gear;
    this.shifts++;
    this.say('教练',gear === 1 ? '往前顺一把，不丢人。' : '这回慢点，咱不赶飞机。');
  }
  say(who,text,panic = false) {
    if (panic) this.alert = 1.8;
    this.message = {who,text,until:this.time + (panic ? 2.5 : 2)};
  }
  once(id,who,text,panic) {
    if (this.events.has(id)) return;
    this.events.add(id);
    this.say(who,text,panic);
  }
  advice() {
    const {inside, left, right, nose} = this.info;
    const angle = this.yaw * 180 / Math.PI;
    if (inside) return {who:'教练',text:'全进来了，刹住，别动！'};
    const turnNow = Math.abs(angle) > 4+Math.abs(this.speed)*3.5;
    const approachTurn = this.side && Math.abs(angle) > 65;
    const early = approachTurn && this.side*this.x > radius + .35 + Math.abs(this.speed)*.24;
    const reverse = this.gear < 0 && this.speed !== 0;
    const turning = {who:'教练',text:angle < 0 ? '往右打，盯右镜的库角！' : '往左打，盯左镜的库角！'};
    const straighten = {who:'教练',text:'回正！两边的线得平行。'};
    // A quip must not hide a manoeuvre cue, even if the player keeps honking.
    if (reverse && approachTurn && !early && Math.abs(this.steer)<.85) return turning;
    if (reverse && !turnNow && Math.abs(this.steer)>.25) return straighten;
    if (reverse && nose > -1.45) return {who:'教练',text:'车头快进线了，备刹车。'};
    if (this.message?.until > this.time) return this.message;
    if (this.gear > 0) return {who:'教练',text:'往前调正，停稳再挂倒挡。'};
    if (early) return {who:'教练',text:'先直退，等我喊打方向。'};
    if (turnNow) return turning;
    if (Math.abs(this.steer) > .25) return straighten;
    if (Math.min(left,right) < .09 && this.z > -.9)
      return {who:'教练',text:`${left < right ? '左' : '右'}边太窄，往前修一把。`};
    if (nose > -1.45) return {who:'教练',text:'车头快进线了，备刹车。'};
    return {who:'教练',text: this.distance < .2 ? '倒挡挂好了，轻给油，往后退。' : '看两边镜子，保持平行。'};
  }
  step(dt, input) {
    // Bound both elapsed time and contact sampling distance after a slow frame.
    let remaining = clamp(dt, 0, .1);
    while (remaining > 0 && !this.result) {
      const h = Math.min(remaining, 1/120);
      this.integrate(h, input);
      remaining -= h;
    }
  }
  integrate(h, {turn = 0, gas = false, brake = false}) {
    this.time += h;
    this.alert = Math.max(0,this.alert-h);
    this.steer = approach(this.steer, clamp(turn,-1,1), h*(turn ? 2.3 : 3.6));
    if (brake && Math.abs(this.speed) > 1.35)
      this.once('brake','王阿姨','这脚刹车，把我腰治直了！',true);
    this.speed = approach(this.speed, !brake && gas ? this.gear * 1.62 : 0,
      h*(brake ? 5.4 : gas ? 1.18 : 1.65));
    const ds = this.speed*h;
    const da = -ds * Math.tan(this.steer * car.lock) / car.axle;
    this.x -= ds * Math.sin(this.yaw + da/2);
    this.z -= ds * Math.cos(this.yaw + da/2);
    this.yaw = Math.atan2(Math.sin(this.yaw+da),Math.cos(this.yaw+da));
    this.distance += Math.abs(ds);
    const last = this.path.at(-1);
    if (Math.hypot(this.x-last.x,this.z-last.z) > .095) this.path.push(this.point());
    this.info = inspect(this);
    if (this.side && this.distance < 2.8 && this.steer*this.side < -.6)
      this.once('wrong','教练',this.side===1?'你那是另一边的右！':'你那是另一边的左！',true);
    if (!this.side && this.distance > 1 && this.z < -.8)
      this.once('first','学霸','我科一满分，现在也想下车。');
    if (this.side && Math.abs(this.yaw) < 1 && Math.abs(this.yaw) > .6)
      this.once('corner','王阿姨','我跟着你，身子都拐过去了。');
    this.hold = this.info.inside && this.speed === 0 ? this.hold+h : 0;
    if (this.info.hit || this.hold >= .65) {
      this.path.push(this.point());
      this.speed = 0;
      const pass = !this.info.hit;
      this.result = {pass, title:pass ? '稳稳入库' : '压线了',
        reason: pass ? (this.shifts ? '能救回来，也是本事。' : '一把进！后排都坐直了。')
          : `${this.info.hit}碰线，${this.info.hit === '库底线' ? '下次早点刹。' : '留意车角的余量。'}`};
    }
  }
}
