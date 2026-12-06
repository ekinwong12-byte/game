import {Motor} from './engine.js';
class DragMotor extends AudioWorkletProcessor {
  constructor(options){super();this.motor=new Motor(sampleRate,options.processorOptions?.profile);
    this.port.onmessage=({data})=>{if(data.event)this.motor.event(data.event,data.strength);else this.motor.update(data)};}
  process(_,outputs){const channel=outputs[0][0];for(let i=0;i<channel.length;i++)channel[i]=this.motor.sample();return true;}
}
registerProcessor('drag-motor',DragMotor);
