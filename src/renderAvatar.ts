import type { sim } from './sim'

// Page side of render/avatar.odin, which reads VRM files, moves the avatar and draws
// it. The page decodes the pictures.
export type AvatarExports={
  render_avatar_open(file:number,size:number):number
  render_avatar_picture(index:number):number
  render_avatar_show(pictures:number):void
  render_avatar_move(
    motion:number,opacity:number,isCut:boolean,blend:number,lens:number
  ):void
}
// Where the avatar looks while it follows the webcam, and how far it does so.
export type StreamPose={lens:[number,number,number],blend:number}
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
    exports.render_avatar_move(
      // Matches `Motion` in render/puppet/puppet.odin.
      give(Float64Array.of(
        time,dt,x,y,z,yaw,crouch,
        steps.cycle,steps.stride,steps.weight,steps.run,steps.turn,steps.pivot,
        steps.direction,steps.lateral,steps.forward,steps.heading
      )),
      opacity,isCut,stream?.blend??0,give(Float64Array.from(stream?.lens??[0,0,0]))
    )
  }

  return {loadAvatar,moveAvatar}
}
