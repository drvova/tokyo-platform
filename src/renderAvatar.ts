import type { sim } from './sim'
import type { Face, Hand, Pose } from './tracking.worker'
import type { Capture } from './webcam'

// Page side of render/avatar.odin, which reads VRM files, moves the avatar and draws
// it. The page decodes the pictures and tracks the webcam.
export type AvatarExports={
  render_avatar_open(file:number,size:number):number
  render_avatar_picture(index:number):number
  render_avatar_show(pictures:number):void
  render_avatar_move(
    motion:number,opacity:number,isCut:boolean,
    blend:number,lens:number,face:number,body:number,hands:number,handCount:number
  ):void
}
// What the webcam sees, and where the avatar looks. `blend` is how far it is followed.
export type StreamPose={capture:Capture,lens:[number,number,number],blend:number}
export type AvatarMotion={
  time:number
  dt:number
  position:{x:number,y:number,z:number} // On the ground.
  yaw:number
  crouch:number
  steps:Readonly<typeof sim.steps>
  opacity:number
  isCut:boolean // Whether the avatar has jumped here, rather than walked.
  stream?:StreamPose
}

// Matches `Face` in render/puppet/puppet.odin.
function faceNumbers({pitch,yaw,roll,opening,scores}:Face,neutral={pitch:0,yaw:0,roll:0}) {
  return Float64Array.of(
    pitch-neutral.pitch,yaw-neutral.yaw,roll-neutral.roll,opening,
    scores.eyeBlinkLeft,scores.eyeBlinkRight,scores.jawOpen,
    scores.mouthSmileLeft,scores.mouthSmileRight,scores.mouthPucker,scores.mouthFunnel
  )
}

// Matches `Body` in render/puppet/puppet.odin.
function bodyNumbers(pose:Pose) {
  return Float64Array.from(pose.flatMap(({x,y,z,visibility,screen})=>[x,y,z,visibility,screen.x,screen.y]))
}

// Matches `Hand` in render/puppet/hands.odin.
const handSize=67
function handNumbers(hands:Hand[]) {
  const reals=new Float64Array(hands.length*handSize)
  const integers=new Uint32Array(reals.buffer)
  hands.forEach(({left,score,x,y,points},i)=>{
    integers[i*handSize*2]=Number(left)
    reals.set([score,x,y,...points.flatMap(p=>[p.x,p.y,p.z])],i*handSize+1)
  })
  return reals
}

export function avatarHandler(
  exports:AvatarExports & {memory:WebAssembly.Memory},
  give:(data:Uint8Array|Int32Array|Float64Array)=>number,
  loadCstring:(at:number)=>string,
  picture:(image:ImageBitmap,srgb:boolean,mipmapped:boolean)=>number
) {
  let request=0

  async function loadAvatar(file:ArrayBuffer) {
    const id=++request
    const problem=exports.render_avatar_open(give(new Uint8Array(file)),file.byteLength)
    if(problem)throw Error(loadCstring(problem))
    const pictures:{image:Promise<ImageBitmap>,srgb:boolean,mipmapped:boolean}[]=[]
    for(;;){
      const at=exports.render_avatar_picture(pictures.length)
      if(!at)break
      // Matches `Picture` in render/vrm/model.odin.
      const view=new DataView(exports.memory.buffer,at)
      const encoded=new Uint8Array(exports.memory.buffer,view.getUint32(0,true),view.getUint32(4,true)).slice()
      pictures.push({
        image:createImageBitmap(new Blob([encoded]),{premultiplyAlpha:'none',colorSpaceConversion:'none'}),
        srgb:!!view.getUint8(8),mipmapped:!!view.getUint8(9)
      })
    }
    const images=await Promise.all(pictures.map(({image})=>image))
    // Another file has been opened in the meantime.
    if(id===request){
      const ids=images.map((image,i)=>picture(image,pictures[i].srgb,pictures[i].mipmapped))
      exports.render_avatar_show(give(Int32Array.from(ids)))
    }
    for(const image of images)image.close()
  }

  function moveAvatar({time,dt,position:{x,y,z},yaw,crouch,steps,opacity,isCut,stream}:AvatarMotion) {
    const {face,pose,hands,neutral}=stream?.capture??{}
    exports.render_avatar_move(
      // Matches `Motion` in render/puppet/puppet.odin.
      give(Float64Array.of(
        time,dt,x,y,z,yaw,crouch,
        steps.cycle,steps.stride,steps.weight,steps.run,steps.turn,steps.pivot,
        steps.direction,steps.lateral,steps.forward,steps.heading
      )),
      opacity,isCut,stream?.blend??0,give(Float64Array.from(stream?.lens??[0,0,0])),
      face?give(faceNumbers(face,neutral)):0,
      pose?give(bodyNumbers(pose)):0,
      hands?give(handNumbers(hands)):0,hands?.length??0
    )
  }

  return {loadAvatar,moveAvatar}
}
