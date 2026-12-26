import '../render/odin.js'
import '../render/wgpu.js'
import url from '../render/render.wasm?url'
import { DoubleSide, InstancedMesh, Matrix4, type Mesh, type MeshStandardMaterial } from 'three'
import { scuffMap } from './surface'

// Page side of the Odin package in render/. It draws to the canvas #odin.
export type Renderer={
  render_resize(width:number,height:number):void
  render_frame(x:number,y:number,z:number,yaw:number,pitch:number,fov:number,trainNose:number):void
  // Draws the static shadow map once. Later changes to the meshes have no effect.
  castShadows(meshes:Mesh[]):void
}
type Exports=Omit<Renderer,'castShadows'> & {
  memory:WebAssembly.Memory
  render_alloc(size:number):number
  render_cast(positions:number,vertices:number,indices:number,count:number,instances:number,copies:number,twoSided:boolean):void
  render_cut_out(uvs:number,rgba:number,width:number,height:number,cutoff:number):void
  render_shadows():void
  render_loaded(asset:number,data:number,size:number):void
}
// Defined by the two scripts above, which ship with the Odin compiler.
type OdinRuntime={
  WasmMemoryInterface:new()=>{exports:Exports,loadString(at:number,length:number):string}
  WebGPUInterface:new(memory:unknown)=>{getInterface():object}
  runWasm(url:string,console:null,imports:object,memory:unknown):Promise<void>
}

function canvasPixels(canvas:HTMLCanvasElement) {
  return canvas.getContext('2d')!.getImageData(0,0,canvas.width,canvas.height).data
}

async function read(name:string) {
  if(name==='scuffs')return canvasPixels(scuffMap().image as HTMLCanvasElement)
  const response=await fetch(import.meta.env.BASE_URL+name)
  if(!response.ok)throw Error(`${name}: ${response.status}`)
  return new Uint8Array(await response.arrayBuffer())
}

// Odin frees what it is handed.
function give(exports:Exports,data:Uint8Array|Uint8ClampedArray|Uint32Array|Float32Array) {
  const at=exports.render_alloc(data.byteLength)
  new Uint8Array(exports.memory.buffer).set(new Uint8Array(data.buffer,data.byteOffset,data.byteLength),at)
  return at
}

function castShadows(exports:Exports,meshes:Mesh[]) {
  for(const mesh of meshes){
    const {position,uv}=mesh.geometry.attributes
    const index=mesh.geometry.index!
    const copies=mesh instanceof InstancedMesh?mesh.count:1
    const instances=new Float32Array(copies*16)
    const matrix=new Matrix4()
    for(let i=0;i<copies;i++){
      if(mesh instanceof InstancedMesh)mesh.getMatrixAt(i,matrix)
      matrix.premultiply(mesh.matrixWorld).toArray(instances,i*16)
    }
    const material=mesh.material as MeshStandardMaterial
    exports.render_cast(
      give(exports,position.array as Float32Array),position.count,
      give(exports,Uint32Array.from(index.array)),index.count,
      give(exports,instances),copies,material.side===DoubleSide
    )
    if(material.alphaTest){
      const canvas=material.map!.image as HTMLCanvasElement
      exports.render_cut_out(
        give(exports,uv.array as Float32Array),give(exports,canvasPixels(canvas)),
        canvas.width,canvas.height,material.alphaTest
      )
    }
  }
  exports.render_shadows()
}

export function loadRenderer():Promise<Renderer> {
  const {odin}=window as unknown as {odin:OdinRuntime}
  const memory=new odin.WasmMemoryInterface()
  const gpu=new odin.WebGPUInterface(memory)
  return new Promise((resolve,reject)=>{
    const load=async(asset:number,name:string)=>{
      const bytes=await read(name)
      memory.exports.render_loaded(asset,give(memory.exports,bytes),bytes.length)
    }
    odin.runWasm(url,null,{wgpu:gpu.getInterface(),page:{
      load:(asset:number,at:number,length:number)=>{load(asset,memory.loadString(at,length)).catch(reject)},
      ready:()=>resolve({...memory.exports,castShadows:meshes=>castShadows(memory.exports,meshes)}),
      fail:(at:number,length:number)=>{
        const error=Error(memory.loadString(at,length))
        console.error(error)
        reject(error)
      }
    }},memory).catch(reject)
  })
}
