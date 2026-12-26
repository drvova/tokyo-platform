import url from '../sim/sim.wasm?url'

// Bindings for the Odin package in sim/. Fields are live views of its memory.
type Procedures={
  sim_field(shared:number,index:number):number
  sim_moments():number
  sim_add_obstacle(x:number,z:number,w:number,d:number,height:number):number
  sim_travel():void
  sim_advance(dt:number,nose:number,viewerZ:number,streaming:boolean):void
  sim_update(dt:number,time:number):void
  sim_restart():void
  sim_halt():void
  sim_release_heading():void
  sim_look(dx:number,dy:number):void
  sim_next_mode(moving:boolean):void
  sim_wheel(delta:number):void
  sim_orbit(yaw:number,pitch:number):void
  sim_front():void
}

// Matches the order of `Shared` in sim/exports.odin.
const layout={
  timeline:{
    flags:['running','future'],
    numbers:['rail_seconds','seconds','impact_z','age','rate','night','disk']
  },
  steps:{
    flags:[],
    numbers:['cycle','stride','weight','run','turn','pivot','direction','lateral','forward','heading']
  },
  input:{
    flags:['run','crouch'],
    numbers:['strafe','forward','look_x','look_y','fov']
  },
  output:{
    flags:['footfall','stream','first_person'],
    numbers:[
      'x','z','facing','crouch','motion','view_yaw','blend','opacity',
      'camera_x','camera_y','camera_z','camera_pitch','camera_yaw','camera_roll',
      'shake_pitch','shake_yaw','shake_roll','shake_y',
      'foot_x','foot_z','foot_side','foot_speed'
    ]
  }
} as const
type Layout=typeof layout
type View<K extends keyof Layout>=
  Record<Layout[K]['flags'][number],boolean> & Record<Layout[K]['numbers'][number],number>
type Simulation={[K in keyof Layout]:View<K>} & {
  call:Procedures
  moments:{reveal:number,collapse:number,duration:number}
}

export const sim={} as Simulation

export async function loadSim() {
  let memory:WebAssembly.Memory
  const text=(at:number,length:number)=>new TextDecoder().decode(new Uint8Array(memory.buffer,at,length))
  const {instance}=await WebAssembly.instantiateStreaming(fetch(url),{odin_env:{
    // Only a panic in the simulation writes, just before it traps.
    write:(_:number,at:number,length:number)=>console.error(text(at,length)),
    rand_bytes:(at:number,length:number)=>crypto.getRandomValues(new Uint8Array(memory.buffer,at,length))
  }})
  const call=instance.exports as unknown as Procedures & {memory:WebAssembly.Memory,_start():void}
  memory=call.memory
  call._start()
  const words=new Uint32Array(memory.buffer)
  const reals=new Float64Array(memory.buffer)
  const bytes=new Uint8Array(memory.buffer)

  Object.entries(layout).forEach(([group,{flags,numbers}],shared)=>{
    const view={}
    const missing=new Set<string>([...flags,...numbers])
    for(let i=0,field;field=call.sim_field(shared,i);i++){
      const [name,length,at,boolean]=words.subarray(field/4)
      const key=text(name,length)
      if(!missing.has(key) || !!boolean!==(flags as readonly string[]).includes(key))continue
      missing.delete(key)
      Object.defineProperty(view,key,boolean
        ? {get:()=>bytes[at]!==0,set:(v:boolean)=>{bytes[at]=Number(v)}}
        : {get:()=>reals[at/8],set:(v:number)=>{reals[at/8]=v}})
    }
    if(missing.size)throw Error(`sim ${group}: ${[...missing].join(', ')}`)
    Object.assign(sim,{[group]:view})
  })
  const [reveal,collapse,duration]=reals.subarray(call.sim_moments()/8)
  Object.assign(sim,{call,moments:{reveal,collapse,duration}})
}
