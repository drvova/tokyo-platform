import { loadSim, sim } from './sim'

export const trainSpeed=14.85 // Meters per second.

// The timetable itself is sim/timeline.odin, which needs load() first.
export const transit={
  load:loadSim,
  // From 0 in 2026 to 1 in 2126. Starting in 2126 sets it directly.
  get age(){return sim.timeline.age},
  set age(value){sim.timeline.age=value},
  get running(){return sim.timeline.running},
  set running(value){sim.timeline.running=value},
  get railSeconds(){return sim.timeline.rail_seconds},
  set railSeconds(value){sim.timeline.rail_seconds=value},
  get seconds(){return sim.timeline.seconds},
  get future(){return sim.timeline.future},
  // Loss of daylight during an eclipse.
  get night(){return sim.timeline.night},
  // Speed of the train relative to its timetable.
  get rate(){return sim.timeline.rate},
  // Where the front of the train is along the platform.
  get nose(){return (sim.timeline.rail_seconds+7)%58*trainSpeed-180},
  travel(){sim.call.sim_travel()},
  advance(dt:number,z:number,streaming:boolean) {
    sim.call.sim_advance(dt,this.nose,z,streaming)
  }
}
