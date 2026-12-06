// Deterministic mono powertrain synthesizer shared by WAV generation and Web Audio.
import {voices} from './voices.js';

// Damped band-pass sections approximate exhaust and intake resonances.
class Resonance {
  constructor(rate,hz,q){
    const w=2*Math.PI*hz/rate, alpha=Math.sin(w)/(2*q);
    this.b=alpha/(1+alpha); this.a=2*Math.cos(w)/(1+alpha);
    this.c=(1-alpha)/(1+alpha); this.x1=this.x2=this.y1=this.y2=0;
  }
  run(x){
    const y=this.b*(x-this.x2)+this.a*this.y1-this.c*this.y2;
    this.x2=this.x1;this.x1=x;this.y2=this.y1;this.y1=y;return y;
  }
}
export const profiles = {
  triple: [3, 0.93, 800], four: [4, 1, 850], boxer: [4, 0.86, 800],
  five: [5, 1.02, 850], six: [6, 1.14, 800], v6: [6, 0.90, 780],
  rotary: [2, 1.43, 950]
};
export class Motor {
  constructor(rate, profile='four') {
    this.rate=rate; this.voice=voices[profile]||{family:profile,litres:1.6,redline:7000,boostBar:0,exhaustHz:150,intakeHz:900};
    this.profile=profiles[this.voice.family]||profiles.four;
    const v=this.voice;
    this.tail=new Resonance(rate,v.exhaustHz,1.8);
    this.collector=new Resonance(rate,v.exhaustHz*2.67,1.15);
    this.intake=new Resonance(rate,v.intakeHz,2.1);
    this.response=35+v.redline/420-v.litres*4;
    this.spoolRate=10-v.litres; this.unequal=this.voice.family==='boxer' && /gc8|legacy/.test(profile);
    this.bass=.75+.16*v.litres; this.stepCam=/honda-.*(type-r|s2000|sir|nsx|euro-r)|mivec|fto|altezza/.test(profile);
    this.prevInput=0; this.ac=0;
    this.phase=0; this.spoolPhase=0; this.whine=0; this.seed=73561;
    this.rpm=this.profile[2]; this.load=0; this.boost=0; this.road=0;
    this.noiseLow=0; this.smooth=0; this.pipeA=0; this.pipeB=0; this.release=0;
    this.shift=0; this.launch=0; this.beep=0; this.beepHz=600; this.time=0;
    this.inputs={rpm:this.rpm,throttle:0,boostBar:0,speedKmh:0,slip:0};
  }
  update(state) {
    const previous=this.inputs;
    const next={...previous,...state};
    if(previous.throttle-next.throttle>.42 && previous.boostBar>.18)
      this.event('lift', Math.min(1,previous.boostBar));
    this.inputs=next;
  }
  event(type, strength=1) {
    if(type==='lift') this.release=Math.max(this.release,strength);
    if(type==='shift'){this.shift=.12;if(this.boost>.18)this.release=Math.min(.95,this.boost);}
    if(type==='launch') this.launch=.16;
    if(type==='amber'||type==='green'){this.beep=.12;this.beepHz=type==='green'?1040:590;}
  }
  sample() {
    const dt=1/this.rate, s=this.inputs, tau=Math.PI*2;
    this.time+=dt; this.seed=(Math.imul(this.seed,1664525)+1013904223)>>>0;
    const noise=this.seed/2147483648-1;
    this.noiseLow+=.14*(noise-this.noiseLow);
    this.rpm+=(Math.max(0,Math.min(13000,s.rpm))-this.rpm)*Math.min(1,dt*this.response);
    this.load+=(Math.max(0,Math.min(1,s.throttle))-this.load)*Math.min(1,dt*40);
    this.boost+=(Math.max(0,Math.min(3,s.boostBar))-this.boost)*Math.min(1,dt*this.spoolRate);
    this.road+=(Math.max(0,s.speedKmh)/260-this.road)*Math.min(1,dt*10);
    const wobble=.005*Math.sin(tau*5.7*this.time)*(1-this.load);
    const rev=this.rpm/60; this.phase=(this.phase+rev*dt*(1+wobble)/2)%1;
    const cut=this.shift>.055?.30:1, load=this.load*cut;
    let pulse=0;
    const [count,tone]=this.profile;
    for(let j=0;j<count;j++){
      const skew=this.unequal?(j%2)*.047:this.profile===profiles.v6?(j%2)*.019:0;
      const cycles=this.profile===profiles.rotary?2:1;
      const p=(this.phase*cycles-j/count-skew+2)%1*count;
      pulse+=(1+.035*Math.sin(8*j))*Math.exp(-p*(4.4+load*1.8))*Math.sin(p*(8.1+this.voice.intakeHz*.0018));
    }
    const valveLift=this.stepCam?1+.65*Math.min(1,Math.max(0,(this.rpm/this.voice.redline-.65)*8)):1;
    const input=pulse*(.52+.79*load)+this.noiseLow*.055*load;
    this.pipeA+=Math.min(.91,dt*(1450+rev*6)*tone)*(input-this.pipeA);
    this.pipeB+=Math.min(.90,dt*870*tone)*(this.pipeA-this.pipeB);
    this.spoolPhase=(this.spoolPhase+(850+this.boost*(2600+this.voice.intakeHz)+this.rpm*.06)*dt)%1;
    this.whine=(this.whine+(90+rev*4.6)*dt)%1;
    const turbo=Math.min(1,this.boost)*(.044*Math.sin(tau*this.spoolPhase)+.05*this.noiseLow);
    const dump=this.release*(noise-this.noiseLow)*(.20+.06*Math.sin(this.time*(68+this.voice.exhaustHz*.2)));
    this.release*=Math.exp(-dt*9);
    const shiftHit=this.shift>.095?this.noiseLow*.40:0;
    this.shift=Math.max(0,this.shift-dt);this.launch=Math.max(0,this.launch-dt);
    const slip=Math.min(1,Math.max(0,s.slip)+this.launch*2);
    const tyre=slip*(.08*Math.sin(tau*(1260*this.time+.52*Math.sin(this.time*71)))+.2*this.noiseLow);
    const beep=this.beep>0?.14*Math.min(1,this.beep*80,(.12-this.beep)*100)*Math.sin(tau*this.beepHz*this.time):0;
    this.beep=Math.max(0,this.beep-dt);
    const exhaust=this.tail.run(input)*this.bass+this.collector.run(input)*(.35+.28*load);
    const intake=this.intake.run(pulse+.33*this.noiseLow)*load*valveLift;
    const mix=this.pipeA*.68+this.pipeB*.35+exhaust*.85+intake*.58;
    this.ac=.997*this.ac+mix-this.prevInput;this.prevInput=mix;
    return Math.tanh(1.65*(this.ac+turbo+dump+shiftHit+tyre+beep+
      this.road*(.14*this.noiseLow+.025*Math.sin(tau*this.whine))))*.86;
  }
}
