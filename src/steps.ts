import { MathUtils } from 'three'
import type { Object3D } from 'three'
import type { sim } from './sim'

const {clamp,smoothstep}=MathUtils
const {sin,cos,abs}=Math

// Stride of the player, advanced by sim/steps.odin.
export type StepCycle=Readonly<typeof sim.steps>

// Cache the sole's contact point before applying the heel/toe roll. During
// a turn the planted foot stays in station coordinates until it pushes off.
export class FootPlant {
  private worldX=0
  private worldZ=0
  private heading=0
  private grounded=false
  private locked=false
  x=0
  z=0
  yaw=0

  update(root:Object3D,scale:number,x:number,z:number,yaw:number,swing:number,steps:StepCycle){
    if(!steps.weight && !steps.turn){
      this.locked=false
      this.x=this.z=this.yaw=0
    }
    if(swing>0){
      // Release the last correction gradually as the foot lifts.
      this.grounded=this.locked=false
      return 1-smoothstep(swing,0,.52)
    }
    const angle=root.rotation.y
    const s=sin(angle),c=cos(angle)
    const {x:px,z:pz}=root.position
    if(this.grounded && (abs(steps.turn)>.055 || abs(steps.heading)>.03))this.locked=true
    this.grounded=true
    if(!this.locked){
      this.worldX=px+scale*(x*c+z*s)
      this.worldZ=pz+scale*(z*c-x*s)
      this.heading=angle+yaw
      this.x=this.z=this.yaw=0
      return 0
    }
    const dx=this.worldX-px,dz=this.worldZ-pz
    // Limit reach when rapidly reversing input and let the sole pivot
    // rather than twisting the knee through the entire change of heading.
    const limit=.28/scale
    this.x=clamp((dx*c-dz*s)/scale-x,-limit,limit)
    this.z=clamp((dz*c+dx*s)/scale-z,-limit,limit)
    this.yaw=.4*Math.tanh((this.heading-angle-yaw)/.4)
    return 1
  }
}
