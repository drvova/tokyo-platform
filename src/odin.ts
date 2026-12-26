// Loads an Odin package that needs nothing of the browser but `imports`.
export async function loadOdin<Procedures>(url:string,imports:WebAssembly.Imports={}) {
  let memory:WebAssembly.Memory
  const text=(at:number,length:number)=>new TextDecoder().decode(new Uint8Array(memory.buffer,at,length))
  const {instance}=await WebAssembly.instantiateStreaming(fetch(url),{...imports,odin_env:{
    // Only a panic writes, just before it traps.
    write:(_:number,at:number,length:number)=>console.error(text(at,length)),
    rand_bytes:(at:number,length:number)=>crypto.getRandomValues(new Uint8Array(memory.buffer,at,length))
  }})
  const call=instance.exports as unknown as Procedures & {memory:WebAssembly.Memory,_start():void}
  memory=call.memory
  call._start()
  return {call,memory,text}
}
