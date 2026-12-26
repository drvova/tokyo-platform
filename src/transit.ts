import { Vector4 } from 'three'
import { renderGroup, uniform } from 'three/tsl'
import { nose, trainSpeed } from './daylight'
import { loadSim, sim } from './sim'

// The timetable itself is sim/timeline.odin. This publishes it to the shaders.
// Seconds after the crossing. Like the rest of sim, these need load() first.
export let reveal:number,collapse:number,duration:number

export const transit={
  async load(){
    await loadSim();
    ({reveal,collapse,duration}=sim.moments)
  },
  age:uniform(0),
  // Uniform shared by the station, sky, particles and lens.
  // x: seconds from crossing, y: loss of daylight, z: disk size, w: crossing Z.
  field:uniform(new Vector4(-1,0,0,0)).setGroup(renderGroup),
  velocity:uniform(trainSpeed),
  get running(){return sim.timeline.running},
  set running(value){sim.timeline.running=value},
  get railSeconds(){return sim.timeline.rail_seconds},
  set railSeconds(value){sim.timeline.rail_seconds=value},
  get seconds(){return sim.timeline.seconds},
  get future(){return sim.timeline.future},
  travel(){sim.call.sim_travel()},
  advance(dt:number,z:number,streaming:boolean) {
    const {timeline}=sim
    // Starting in 2126 and the capture scripts set the age directly.
    timeline.age=this.age.value
    sim.call.sim_advance(dt,nose.value,z,streaming)
    this.age.value=timeline.age
    this.velocity.value=trainSpeed*timeline.rate
    this.field.value.set(timeline.seconds,timeline.night,timeline.disk,timeline.impact_z)
  }
}
