// Runs a program written in Odin, and lets it use whatever the browser has. A program has
// no other way to reach it than JavaScript. This half of web/web.odin knows nothing about
// the site.

const decoder=new TextDecoder(),encoder=new TextEncoder()

// `imports` are for libraries that bring their own JavaScript. `started` gets what the
// program exports, before it runs. `failed` hears when it cannot load, or stops on an error.
export async function start(url,{imports={},started,failed}={}) {
  let exports,broken=false,depth=0,last=0
  // What Odin holds, by number. Nothing is at zero. Positive ones last until Odin returns,
  // and negative ones until it drops them. Their numbers are not used again.
  const passing=[undefined,globalThis],kept=new Map()
  const get=number=>number<0?kept.get(number):passing[number]
  const give=value=>value==null?0:passing.push(value)-1

  const text=(at,length)=>decoder.decode(new Uint8Array(exports.memory.buffer,at,length))
  // Names are constants of the program, so there is only ever one at an address.
  const names=new Map()
  function name(at,length) {
    let found=names.get(at)
    if(found===undefined)names.set(at,found=text(at,length))
    return found
  }

  // Matches `Argument` in web/web.odin. Memory is copied.
  function read(at) {
    const {buffer}=exports.memory,view=new DataView(buffer,at,16)
    const first=()=>view.getUint32(0,true),length=()=>view.getUint32(4,true)
    switch(view.getUint8(8)) {
      case 1:return view.getFloat64(0,true)
      case 2:return view.getUint8(0)!==0
      case 3:return text(first(),length())
      case 4:return get(view.getInt32(0,true))
      case 5:return new Uint8Array(buffer,first(),length()).slice()
      case 6:return new Float32Array(buffer,first(),length()).slice()
      case 7:return new Float64Array(buffer,first(),length()).slice()
    }
  }
  const list=(at,count)=>Array.from({length:count},(_,i)=>read(at+i*16))
  const call=(value,at,length,from,count)=>get(value)[name(at,length)](...list(from,count))

  // The browser can call Odin while Odin calls it, as when a focus moves.
  function enter(run) {
    if(broken)return
    if(!depth)passing.length=2
    const {length}=passing
    depth++
    try{run()}
    catch(error){
      // Odin cannot go on after a panic, unlike after an error of the browser.
      broken=error instanceof WebAssembly.RuntimeError
      console.error(error)
      failed?.(error)
    }finally{
      passing.length=length
      if(!--depth&&!broken)exports.web_rest()
    }
  }
  const answer=(procedure,data)=>value=>enter(()=>exports.web_answer(procedure,data,give(value)))

  const bytes=value=>ArrayBuffer.isView(value)
    ?new Uint8Array(value.buffer,value.byteOffset,value.byteLength)
    :new Uint8Array(value)

  const web={
    web_get:(value,at,length)=>give(get(value)[name(at,length)]),
    web_get_number:(value,at,length)=>Number(get(value)[name(at,length)]),
    web_get_bool:(value,at,length)=>!!get(value)[name(at,length)],
    web_set:(value,at,length,argument)=>{get(value)[name(at,length)]=read(argument)},
    web_at:(value,index)=>give(get(value)[index]),
    web_number:value=>Number(get(value)),

    web_call:(...call_)=>{call(...call_)},
    web_ask:(...call_)=>give(call(...call_)),
    web_ask_number:(...call_)=>Number(call(...call_)),
    web_ask_bool:(...call_)=>!!call(...call_),
    web_attempt(value,at,length,from,count,result) {
      let outcome,ok=true
      try{outcome=call(value,at,length,from,count)}
      catch(error){outcome=error;ok=false}
      new DataView(exports.memory.buffer).setInt32(result,give(outcome),true)
      return ok
    },
    web_construct:(at,length,from,count)=>give(new globalThis[name(at,length)](...list(from,count))),

    web_keep(value) {
      kept.set(--last,get(value))
      return last
    },
    web_drop:value=>{kept.delete(value)},

    web_text_room:value=>value?String(get(value)).length*3:0,
    web_read_text:(value,at,room)=>
      encoder.encodeInto(String(get(value)),new Uint8Array(exports.memory.buffer,at,room)).written,
    web_byte_count:value=>get(value).byteLength,
    web_read_bytes:(value,at)=>new Uint8Array(exports.memory.buffer).set(bytes(get(value)),at),

    web_listener:(procedure,data)=>give(answer(procedure,data)),
    web_then:(promise,data,done,failed)=>{get(promise).then(answer(done,data),answer(failed,data))}
  }
  // What Odin itself needs.
  const odin_env={
    sin:Math.sin,cos:Math.cos,pow:Math.pow,exp:Math.exp,
    write:(_,at,length)=>console.error(text(at,length)),
    rand_bytes:(at,length)=>crypto.getRandomValues(new Uint8Array(exports.memory.buffer,at,length))
  }

  try{
    const {instance}=await WebAssembly.instantiateStreaming(fetch(url),{odin_env,...imports,web})
    exports=instance.exports
    started?.(exports)
  }catch(error){
    console.error(error)
    failed?.(error)
    return
  }
  enter(exports._start)
}
