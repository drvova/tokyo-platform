import { Vector3 } from 'three'

// The platform datum is the top of the paving. Surface runoff is separated
// from the flooded right of way by the concrete curb.
export const trackLevel=-.5
export const waterExtinction=new Vector3(.66,.28,.19)
// Whether the water of 2126 reflects what is on the screen, or a mirrored view.
export const waterSSR={value:true}
const {sin,cos,abs,max,min}=Math

// Irregular depressions, with smaller satellite pools along the same cracks.
// Keep a spatial index to query them at heels and plant roots. render/water.odin has
// the same shapes.
const pockets=new Map<number,number[][]>()
function pocket(x:number,z:number,r:number,long:number,lean:number){
  const k=r/long
  for(let j=Math.floor(z-long-.7/k);j<=z+long+.7/k;j++){
    if(!pockets.has(j))pockets.set(j,[])
    pockets.get(j)!.push([x,z,r,k,lean])
  }
}
for(const side of [-1,1]){
  for(let i=-8;i<=8;i++){
    const phase=i*4.41+side*2.5
    const z=i*6.32+sin(phase)*.87+(side<0?1.14:0)
    const x=side*(2.13+.54*sin(phase*1.62))
    if(i===1||i===0)continue
    const r=.75+.26*cos(phase*1.41)
    pocket(x,z,r,1.63+.48*sin(phase),.2*cos(phase))
    pocket(x-.67*side,z+.82,.34,.83,-.31)
    pocket(x+.44*side,z-2.41,.34,.44,.17)
  }
}
pocket(2.08,5.24,1.06,2.14,-.14)
pocket(1.29,6.31,.47,.55,.11)
pocket(2.53,9.17,.61,.68,0)
pocket(1.78,.1,.72,1.17,.23)
pocket(2.64,-.43,.33,.58,.09)
pocket(-2.17,6.44,1.02,1.72,.32)
pocket(-2.76,8.34,.57,.47,.02)
pocket(-1.45,3.55,.38,.51,0)
pocket(-2.53,.15,.91,1.92,-.25)
const empty:number[][]=[]
export function waterMargin(x:number,z:number){
  let shore=-.66
  for(const [cx,cz,r,k,lean] of pockets.get(Math.floor(z))??empty){
    const dx=x-cx-(z-cz)*lean,dz=(z-cz)*k
    shore=max(shore,r-Math.sqrt(dx*dx+dz*dz))
  }
  if(abs(shore)<.56)shore+=.123*sin(z*4.34+x*3.2)+.081*cos(x*11.53-z*6.48)+
    .046*sin(z*13.7+sin(x*17.9)*2.6)+.033*cos(x*29.4+z*24.6)
  return min(shore,3.98-abs(x),53.57-abs(z),max(abs(x)-1.19,z+11.81,-19.93-z))
}
