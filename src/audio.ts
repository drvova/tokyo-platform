import url from '../audio/audio.wasm?url'
import { loadOdin } from './odin'

// Bindings for the Odin package in audio/, which decides what there is to hear.
type Procedures={
  audio_start(age:number,reveal:number,collapse:number,duration:number):void
  audio_pause():void
  audio_toggle():number
  audio_step(speed:number,water:number,side:number,onTiles:boolean,age:number):void
  audio_update(x:number,z:number,yaw:number,nose:number,seconds:number,age:number,night:number):void
  audio_recorded(sound:number,seconds:number):void
  audio_loaded(sound:number,seconds:number):void
}
type Bus={context:BaseAudioContext,gain:GainNode,panner?:StereoPannerNode}

export let audio:Procedures

export async function loadAudio() {
  let last=0
  const buses=new Map<number,Bus>()
  const sounds=new Map<number,AudioBuffer>()
  const playing=new Map<number,AudioScheduledSourceNode>()
  const add=<T>(to:Map<number,T>,item:T)=>{to.set(++last,item);return last}
  const speakers=(bus:number)=>buses.get(bus)!.context as AudioContext

  function addBus(context:BaseAudioContext,parent:AudioNode,level:number,pans:boolean) {
    const gain=context.createGain()
    gain.gain.value=level
    const panner=pans?context.createStereoPanner():undefined
    ;(panner?gain.connect(panner):gain).connect(parent)
    return add(buses,{context,gain,panner})
  }
  // Matches `Curve` in audio/device.odin. Returns whether it has any points.
  function follow(param:AudioParam,view:DataView,at:number) {
    for(let i=0;i<4;i++,at+=24) {
      const value=view.getFloat64(at,true),time=view.getFloat64(at+8,true)
      switch(view.getInt32(at+16,true)) {
        case 0:return i>0
        case 1:param.value=value;break
        case 2:param.setValueAtTime(value,time);break
        case 3:param.linearRampToValueAtTime(value,time);break
        case 4:param.exponentialRampToValueAtTime(value,time);break
      }
    }
    return true
  }

  // Page side of audio/device_js.odin, which names buses, sounds and what plays by number.
  const {call,memory,text}=await loadOdin<Procedures>(url,{audio:{
    open_speakers() {
      const context=new AudioContext()
      return addBus(context,context.destination,1,false)
    },
    open_recording(frames:number,rate:number) {
      const context=new OfflineAudioContext(2,frames,rate)
      return addBus(context,context.destination,1,false)
    },
    record(recording:number) {
      const context=buses.get(recording)!.context as OfflineAudioContext
      for(const [number,bus] of buses)if(bus.context===context)buses.delete(number)
      void context.startRendering().then(buffer=>call.audio_recorded(add(sounds,buffer),buffer.duration))
    },
    load_sound(bus:number,at:number,length:number) {
      const name=text(at,length)
      const load=async()=>{
        const response=await fetch(import.meta.env.BASE_URL+name)
        if(!response.ok)throw Error(String(response.status))
        const buffer=await speakers(bus).decodeAudioData(await response.arrayBuffer())
        call.audio_loaded(add(sounds,buffer),buffer.duration)
      }
      load().catch(e=>console.warn(name+' を読み込めません',e))
    },
    new_sound(at:number,count:number,numberOfChannels:number,sampleRate:number) {
      const length=count/numberOfChannels
      const buffer=new AudioBuffer({length,numberOfChannels,sampleRate})
      for(let i=0;i<numberOfChannels;i++)
        buffer.copyToChannel(new Float32Array(memory.buffer,at+i*length*4,length),i)
      return add(sounds,buffer)
    },
    forget_sound:(sound:number)=>{sounds.delete(sound)},

    new_bus(parent:number,level:number,pans:number) {
      const {context,gain}=buses.get(parent)!
      return addBus(context,gain,level,!!pans)
    },
    add_echo(from:number,to:number,room:number,level:number) {
      const {context,gain}=buses.get(from)!
      const hall=context.createConvolver()
      hall.buffer=sounds.get(room)!
      const wet=context.createGain()
      wet.gain.value=level
      gain.connect(hall).connect(wet).connect(buses.get(to)!.gain)
    },
    approach_level(bus:number,target:number,seconds:number) {
      const {context,gain}=buses.get(bus)!
      gain.gain.setTargetAtTime(target,context.currentTime,seconds)
    },
    approach_pan(bus:number,target:number,seconds:number) {
      const {context,panner}=buses.get(bus)!
      panner!.pan.setTargetAtTime(target,context.currentTime,seconds)
    },

    // Matches `Voice` in audio/device.odin.
    play(at:number) {
      const view=new DataView(memory.buffer,at,280)
      const integer=(offset:number)=>view.getInt32(offset,true)
      const real=(offset:number)=>view.getFloat64(offset,true)
      const {context,gain:bus}=buses.get(integer(0))!
      const buffer=sounds.get(integer(4))
      const start=real(16),duration=real(32)
      let source:AudioScheduledSourceNode,end:AudioNode
      let pitch:AudioParam|undefined
      if(buffer){
        const node=source=end=context.createBufferSource()
        node.buffer=buffer
        node.loop=!!integer(12)
        node.playbackRate.value=real(40)
        node.start(start,real(24),duration<Infinity?duration:undefined)
        if(integer(8)){
          const filter=context.createBiquadFilter()
          filter.type=integer(8)===1?'lowpass':'bandpass'
          filter.Q.value=real(144)
          pitch=filter.frequency
          end=end.connect(filter)
        }
      }else{
        const node=source=end=context.createOscillator()
        pitch=node.frequency
        node.start(start)
        if(duration<Infinity)node.stop(start+duration)
      }
      if(pitch){
        follow(pitch,view,48)
        if(real(160)){
          const sway=context.createOscillator(),depth=context.createGain()
          sway.frequency.value=real(152)
          depth.gain.value=real(160)
          sway.connect(depth).connect(pitch)
          sway.start()
        }
      }
      const level=context.createGain()
      if(follow(level.gain,view,168))end=end.connect(level)
      if(view.getUint8(272)){
        const panner=context.createStereoPanner()
        panner.pan.value=real(264)
        end=end.connect(panner)
      }
      end.connect(bus)
      const number=add(playing,source)
      source.onended=()=>playing.delete(number)
      return number
    },
    stop:(playback:number)=>playing.get(playback)?.stop(),

    sample_rate:(bus:number)=>buses.get(bus)!.context.sampleRate,
    clock:(bus:number)=>buses.get(bus)!.context.currentTime,
    is_running:(bus:number)=>Number(buses.get(bus)!.context.state==='running'),
    resume:(bus:number)=>{void speakers(bus).resume()},
    pause:(bus:number)=>{void speakers(bus).suspend()}
  }})
  audio=call
}
