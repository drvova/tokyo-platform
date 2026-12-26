import '../render/odin.js'
import '../render/wgpu.js'
import url from '../render/render.wasm?url'
import { scuffMap } from './surface'

// Page side of the Odin package in render/. It draws to the canvas #odin.
type Renderer={
  render_resize(width:number,height:number):void
  render_frame(x:number,y:number,z:number,yaw:number,pitch:number,fov:number,trainNose:number):void
}
type Exports=Renderer & {
  memory:WebAssembly.Memory
  render_alloc(size:number):number
  render_loaded(asset:number,data:number,size:number):void
}
// Defined by the two scripts above, which ship with the Odin compiler.
type OdinRuntime={
  WasmMemoryInterface:new()=>{exports:Exports,loadString(at:number,length:number):string}
  WebGPUInterface:new(memory:unknown)=>{getInterface():object}
  runWasm(url:string,console:null,imports:object,memory:unknown):Promise<void>
}

async function read(name:string) {
  if(name==='scuffs'){
    const canvas=scuffMap().image as HTMLCanvasElement
    return canvas.getContext('2d')!.getImageData(0,0,canvas.width,canvas.height).data
  }
  const response=await fetch(import.meta.env.BASE_URL+name)
  if(!response.ok)throw Error(`${name}: ${response.status}`)
  return new Uint8Array(await response.arrayBuffer())
}

export function loadRenderer():Promise<Renderer> {
  const {odin}=window as unknown as {odin:OdinRuntime}
  const memory=new odin.WasmMemoryInterface()
  const gpu=new odin.WebGPUInterface(memory)
  return new Promise((resolve,reject)=>{
    const load=async(asset:number,name:string)=>{
      const bytes=await read(name)
      const {exports}=memory
      const at=exports.render_alloc(bytes.length)
      new Uint8Array(exports.memory.buffer).set(bytes,at)
      exports.render_loaded(asset,at,bytes.length)
    }
    odin.runWasm(url,null,{wgpu:gpu.getInterface(),page:{
      load:(asset:number,at:number,length:number)=>{load(asset,memory.loadString(at,length)).catch(reject)},
      ready:()=>resolve(memory.exports),
      fail:(at:number,length:number)=>{
        const error=Error(memory.loadString(at,length))
        console.error(error)
        reject(error)
      }
    }},memory).catch(reject)
  })
}
