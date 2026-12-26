import '../render/odin.js'
import '../render/wgpu.js'
import url from '../render/render.wasm?url'
import { forceNoBC, isMobile } from './device'
import { decayMap, scuffMap } from './patina'
import { avatarHandler, type AvatarExports, type AvatarMotion } from './renderAvatar'
import { canvasPixels, pictureHandler } from './renderPictures'
import { loadPhotos } from './posterArt'
import { yieldPage } from './startup'
import { StartupError } from './ui'

// The largest texture or canvas that every WebGPU device has.
export const maxSize=8192

// Page side of the Odin package in render/. It draws to the page's only canvas.
export type Renderer={
  render_resize(width:number,height:number):void
  // Draws the frame `time` seconds after the start, on top of the ones before it.
  render_frame(
    x:number,y:number,z:number,yaw:number,pitch:number,roll:number,fov:number,
    time:number,walking:number, // Speed on foot.
    trainNose:number,trainSpeed:number,
    age:number, // From 0 in 2026 to 1 in 2126.
    dustTime:number // `time` for the dust of 2026, which slows down with the train.
  ):void
  // Builds everything there is to see. `onProgress` hears the share that is done.
  build(trainNose:number,onProgress:(built:number)=>void):Promise<void>
  // What the walker cannot pass, once it is built. `w` and `d` are half of its width and
  // depth.
  obstacles:readonly {x:number,z:number,w:number,d:number,height:number}[]
  // Whether the water of 2126 reflects the station drawn again from below, rather than
  // what is on the screen.
  render_mirrors(enabled:boolean):void
  // Ripples the puddles of 2126 around a foot that lands at `time`. Returns how wet it
  // gets, up to one.
  render_footstep(x:number,z:number,time:number):number
  // Outside an eclipse `seconds` is negative.
  render_eclipse(seconds:number,night:number,disk:number,crossingZ:number):void
  // Whether to keep `gpuMs` of the stats up to date.
  render_time(enabled:boolean):void
  // What the last frame took. `gpuMs` is zero where the GPU cannot tell.
  stats():{draws:number,triangles:number,gpuMs:number}
  // Waits until the GPU has done everything asked of it so far.
  settle():Promise<void>
  // Replaces the avatar with the one in a VRM file. Rejects a file that Odin cannot
  // read, and keeps the avatar there was.
  loadAvatar(file:ArrayBuffer):Promise<void>
  // Moves the avatar for the next frame, if there is one.
  moveAvatar(motion:AvatarMotion):void
}
type Exports=Omit<Renderer,'build'|'obstacles'|'loadAvatar'|'moveAvatar'|'stats'|'settle'> & AvatarExports & {
  memory:WebAssembly.Memory
  render_alloc(size:number):number
  render_stats():number
  render_settle():void
  render_build(trainNose:number):number
  render_picture(width:number,height:number,srgb:boolean,mipmapped:boolean):number
  render_loaded(asset:number,data:number,size:number):void
}
// Defined by the two scripts above, which ship with the Odin compiler.
type OdinRuntime={
  WasmMemoryInterface:new()=>{exports:Exports,loadString(at:number,length:number):string,loadCstring(at:number):string}
  WebGPUInterface:new(memory:unknown)=>{
    getInterface():object
    queues:{get(at:number):{copyExternalImageToTexture(source:object,target:object,size:number[]):void}}
    textures:{get(at:number):unknown}
  }
  runWasm(url:string,console:null,imports:object,memory:unknown):Promise<void>
}

async function read(name:string) {
  if(name==='scuffs')return canvasPixels(scuffMap())
  if(name==='erosion')return await decayMap()
  const response=await fetch(import.meta.env.BASE_URL+name)
  if(!response.ok)throw Error(`${name}: ${response.status}`)
  return new Uint8Array(await response.arrayBuffer())
}

// Odin frees what it is handed.
function give(exports:Exports,data:Uint8Array|Uint8ClampedArray|Int32Array|Uint32Array|Float32Array|Float64Array) {
  const at=exports.render_alloc(data.byteLength)
  new Uint8Array(exports.memory.buffer).set(new Uint8Array(data.buffer,data.byteOffset,data.byteLength),at)
  return at
}

// `onProgress` hears the share of Odin's files that have arrived. `onLost` hears when the
// GPU goes away, which can also leave this promise waiting.
export function loadRenderer(onProgress:(loaded:number)=>void,onLost:(error:StartupError)=>void):Promise<Renderer> {
  if(!('gpu' in navigator))return Promise.reject(new StartupError('webgpu'))
  const {odin}=window as unknown as {odin:OdinRuntime}
  const memory=new odin.WasmMemoryInterface()
  const gpu=new odin.WebGPUInterface(memory)
  const assets=new Map<string,number>()
  const {canvases,imports:pictures}=pictureHandler(memory)
  const obstacles:{x:number,z:number,w:number,d:number,height:number}[]=[]
  // What `render_picture` copies.
  let copied:ImageBitmap

  async function build(trainNose:number,onProgress:(built:number)=>void) {
    await loadPhotos()
    for(let built=0;built<1;){
      built=memory.exports.render_build(trainNose)
      onProgress(built)
      await yieldPage()
    }
    // The GPU has its copies.
    canvases.length=0
  }

  let settled=()=>{}
  const settle=()=>new Promise<void>(resolve=>{
    settled=resolve
    memory.exports.render_settle()
  })
  // Matches `Stats` in render/stats.odin.
  const stats=()=>{
    const view=new DataView(memory.exports.memory.buffer,memory.exports.render_stats())
    return {draws:view.getUint32(0,true),triangles:view.getUint32(4,true),gpuMs:view.getFloat32(8,true)}
  }

  return new Promise((resolve,reject)=>{
    let arrived=0
    const load=async(asset:number,name:string)=>{
      const bytes=await read(name)
      onProgress(++arrived/assets.size)
      memory.exports.render_loaded(asset,give(memory.exports,bytes),bytes.length)
    }
    odin.runWasm(url,null,{wgpu:gpu.getInterface(),page:{
      // Matches `Limits` in render/render.odin.
      limits:()=>Number(isMobile) | Number(forceNoBC)<<1,
      load:(asset:number,at:number,length:number)=>{
        const name=memory.loadString(at,length)
        assets.set(name,asset)
        load(asset,name).catch(reject)
      },
      ...pictures,
      block:(x:number,z:number,w:number,d:number,height:number)=>{
        obstacles.push({x,z,w,d,height})
      },
      copy_image:(queue:number,texture:number,number:number)=>{
        // Texture coordinates start at the bottom of a canvas, but at the top of an avatar's
        // picture.
        const flipY=number>=0
        const source=flipY?canvases[number]:copied
        gpu.queues.get(queue).copyExternalImageToTexture(
          {source,flipY},{texture:gpu.textures.get(texture)},[source.width,source.height]
        )
      },
      ready:()=>resolve({
        ...memory.exports,
        build,obstacles,stats,settle,
        ...avatarHandler(
          memory.exports,data=>give(memory.exports,data),at=>memory.loadCstring(at),
          (image,srgb,mipmapped)=>{
            copied=image
            return memory.exports.render_picture(image.width,image.height,srgb,mipmapped)
          }
        )
      }),
      settled:()=>settled(),
      // `failure` matches `Failure` in render/render.odin.
      fail:(failure:number,at:number,length:number)=>{
        const cause=Error(memory.loadString(at,length))
        console.error(cause)
        if(failure===1)onLost(new StartupError('lost',cause))
        reject(failure===0?new StartupError('webgpu',cause):cause)
      }
    }},memory).catch(reject)
  })
}
