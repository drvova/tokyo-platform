import * as T from 'three'
import { obstacles } from './parts'
import { Soundscape } from './audio'
import { waterMargin, splash } from './waterline'
import { transit } from './transit'
import { sim } from './sim'
import type { stationUI } from './ui'
import type { createAvatar } from './avatar'

const {clamp}=T.MathUtils
const isMovementKey=(code:string)=>/^Key[WASD]$/.test(code)
const isRunKey=(code:string)=>code==='ShiftLeft'||code==='ShiftRight'

export function walker(canvas:HTMLCanvasElement, camera:T.PerspectiveCamera, ui:ReturnType<typeof stationUI>,avatar?:ReturnType<typeof createAvatar>) {
  const {call,input,output,steps}=sim
  for(const {x,z,w,d,height} of obstacles){
    if(!call.sim_add_obstacle(x,z,w,d,height))throw Error('Too many obstacles')
  }
  const cam=avatar?.cam
  const player=avatar?.root??new T.Object3D()
  const keys=new Set<string>()
  const audio=new Soundscape()
  const help=(show:boolean)=>document.body.classList.toggle('help',show)
  let dragging=false, crouchToggle=false
  let lookPointerId:number|null=null, lookX=0, lookY=0
  let stickPointerId:number|null=null, stickX=0, stickY=0
  const stick=document.getElementById('stick')
  const stickKnob=document.getElementById('stickKnob')
  const btnCrouch=document.getElementById('btnCrouch')
  const btnMute=document.getElementById('btnMute')
  const btnRestart=document.getElementById('btnRestart')
  function resetStick(){
    stickPointerId=null
    stickX=0; stickY=0
    stick?.classList.remove('active')
    if(stickKnob)stickKnob.style.transform=''
  }
  function updateStick(clientX:number,clientY:number){
    if(!stick||!stickKnob)return
    const rect=stick.getBoundingClientRect()
    const radius=rect.width*.34
    const dx=clientX-(rect.left+rect.width*.5)
    const dy=clientY-(rect.top+rect.height*.5)
    const dist=Math.hypot(dx,dy)
    const clamped=Math.min(dist,radius)
    const nx=dist>0?dx/dist:0, ny=dist>0?dy/dist:0
    const mag=clamped/radius
    stickKnob.style.transform=`translate(${(nx*clamped).toFixed(1)}px,${(ny*clamped).toFixed(1)}px)`
    if(mag<.08){stickX=0;stickY=0}
    else{
      const scaled=(mag-.08)/.92
      stickX=nx*scaled
      stickY=-ny*scaled
    }
  }
  const locked=()=>document.pointerLockElement===canvas
  function begin(){
    transit.running=true
    audio.start()
    if(!output.stream)help(false)
  }
  function resetPointer(){
    dragging=false
    if(lookPointerId!==null && canvas.hasPointerCapture(lookPointerId))canvas.releasePointerCapture(lookPointerId)
    lookPointerId=null
    resetStick()
  }
  function clear(){
    resetPointer()
    keys.clear()
    call.sim_halt()
  }
  function restart(){
    call.sim_restart()
    transit.age.value=sim.timeline.age
    avatar?.restart()
    crouchToggle=false
    btnCrouch?.setAttribute('aria-pressed','false')
    ui.resetCrossing()
    begin()
    clear()
  }
  function nextMode(){
    if(!cam)return
    // Run keys and movement carry over. Other held keys, the stick and
    // drags don't, except between FPS and TPS.
    const enteringTPS=output.first_person
    if(!enteringTPS){
      resetPointer()
      for(const code of keys)if(!isMovementKey(code) && !isRunKey(code))keys.delete(code)
    }
    call.sim_next_mode([...keys].some(isMovementKey))
    document.body.classList.toggle('fps',output.first_person)
    document.body.classList.toggle('streaming',output.stream)
    help(!locked() || output.stream)
    if(enteringTPS)return
    if(output.stream){
      if(locked())document.exitPointerLock()
      void cam.start()
    }else cam.stop()
  }
  document.getElementById('mode')!.onclick=nextMode
  window.addEventListener('pagehide',()=>{if(output.stream)nextMode()})
  document.addEventListener('pointerlockchange',()=>{
    if(output.stream || locked())resetPointer()
    else clear()
    if(output.stream && locked())document.exitPointerLock()
    help(!locked())
  })
  window.addEventListener('blur',()=>{clear();audio.pause()})
  window.addEventListener('focus',()=>{if(transit.running)audio.start()})
  canvas.addEventListener('pointerdown',event=>{
    if(!document.body.classList.contains('ready'))return
    if(output.stream || event.pointerType==='touch'){
      if(output.stream){
        if(event.pointerType!=='mouse'||event.button!==0)return
        canvas.focus()
      }else begin()
      if(lookPointerId===null){
        lookPointerId=event.pointerId
        lookX=event.clientX
        lookY=event.clientY
        try { canvas.setPointerCapture(event.pointerId) } catch { /* ignore */ }
      }
      return
    }
    if(event.button!==0)return
    dragging=true
    begin()
    canvas.focus()
    if(!locked()) {
      // Drag and arrow-key look remain usable in embedded browser windows.
      try {void canvas.requestPointerLock?.()?.catch(()=>{})} catch { /* drag */ }
    }
  })
  canvas.addEventListener('pointermove',event=>{
    if(event.pointerId===lookPointerId){
      const dx=event.clientX-lookX, dy=event.clientY-lookY
      lookX=event.clientX; lookY=event.clientY
      if(output.stream){
        const sensitivity=Math.PI/canvas.clientHeight
        call.sim_orbit(dx*sensitivity,dy*sensitivity)
      }else call.sim_look(dx*1.45,dy*1.45)
    }
  })
  const endLook=(event:PointerEvent)=>{
    if(event.pointerId===lookPointerId)lookPointerId=null
  }
  canvas.addEventListener('wheel',e=>{
    e.preventDefault()
    call.sim_wheel(e.deltaY)
  },{passive:false})
  canvas.addEventListener('pointerup',endLook)
  canvas.addEventListener('pointercancel',endLook)
  canvas.addEventListener('lostpointercapture',endLook)
  canvas.addEventListener('dblclick',()=>{if(output.stream)call.sim_front()})
  // iOS Safari reliably unlocks AudioContext on touchend as well as pointerdown.
  canvas.addEventListener('touchend',()=>{if(transit.running)audio.start()},{passive:true})

  if(stick){
    stick.addEventListener('pointerdown',event=>{
      if(!document.body.classList.contains('ready') || stickPointerId!==null)return
      event.stopPropagation()
      begin()
      stickPointerId=event.pointerId
      stick.classList.add('active')
      try { stick.setPointerCapture(event.pointerId) } catch { /* ignore */ }
      updateStick(event.clientX,event.clientY)
    })
    stick.addEventListener('pointermove',event=>{
      if(event.pointerId!==stickPointerId)return
      event.stopPropagation()
      updateStick(event.clientX,event.clientY)
    })
    const endStick=(event:PointerEvent)=>{
      if(event.pointerId===stickPointerId)resetStick()
    }
    stick.addEventListener('pointerup',endStick)
    stick.addEventListener('pointercancel',endStick)
  }

  window.addEventListener('pointerup',()=>{dragging=false})
  window.addEventListener('mousemove',e=>{
    if(!output.stream && (locked()||dragging))call.sim_look(e.movementX,e.movementY)
  })
  function cross(){
    ui.acknowledgeTravel()
    if(!output.stream)begin()
    transit.travel()
    canvas.focus()
  }
  document.querySelectorAll('#cross,#mobileCross,#returnHint').forEach(button=>button.addEventListener('click',cross))
  btnCrouch?.addEventListener('click',()=>{
    begin()
    crouchToggle=!crouchToggle
    btnCrouch.setAttribute('aria-pressed',String(crouchToggle))
  })
  btnMute?.addEventListener('click',()=>{
    begin()
    const muted=audio.toggle()
    btnMute.setAttribute('aria-pressed',String(muted))
  })
  btnRestart?.addEventListener('click',restart)
  window.addEventListener('keydown',e=>{
    if(e.metaKey||e.ctrlKey||e.altKey||e.repeat||!document.body.classList.contains('ready'))return
    if(e.target instanceof HTMLSelectElement && e.code.startsWith('Arrow'))return
    if(e.code==='KeyF'){ui.toggleReflections();return}
    if(e.code==='KeyH'){document.body.classList.toggle('help'); return}
    if(e.code==='KeyM'){const muted=audio.toggle();btnMute?.setAttribute('aria-pressed',String(muted));return}
    if(e.code==='KeyP'){ui.togglePerf();return}
    if(e.code==='KeyT'){e.preventDefault();cross();return}
    if(e.code==='Escape'){clear();help(true);return}
    if(e.code==='KeyV'){nextMode();return}
    const streaming=output.stream
    if(streaming && e.code==='KeyN'){cam?.recenter();return}
    if(!streaming && e.code==='KeyR'){restart();return}
    const lookOrCrouch=!streaming && /^(KeyC|Arrow(Up|Down|Left|Right))$/.test(e.code)
    if(!isMovementKey(e.code) && !isRunKey(e.code) && !lookOrCrouch)return
    e.preventDefault()
    if(isMovementKey(e.code))call.sim_release_heading()
    keys.add(e.code)
    begin()
  })
  window.addEventListener('keyup',e=>{
    if(keys.delete(e.code) && isMovementKey(e.code))call.sim_release_heading()
  })
  const down=(code:string)=>Number(keys.has(code))
  function update(dt:number,t:number){
    input.look_x=down('ArrowRight')-down('ArrowLeft')
    input.look_y=down('ArrowDown')-down('ArrowUp')
    input.strafe=down('KeyD')-down('KeyA')+stickX
    input.forward=down('KeyW')-down('KeyS')+stickY
    input.run=[...keys].some(isRunKey) || Math.hypot(stickX,stickY)>.85
    input.crouch=crouchToggle || keys.has('KeyC')
    input.fov=camera.fov
    call.sim_update(dt,t)
    const {x,z,blend}=output
    if(output.footfall){
      const {foot_x,foot_z,foot_side,foot_speed}=output
      const wet=transit.age.value>.5?T.MathUtils.smoothstep(waterMargin(foot_x,foot_z),0,.21):0
      if(wet>0)splash(foot_x,foot_z,t)
      audio.step(foot_speed,Math.abs(x)>2.95,wet,foot_side)
    }
    player.position.set(x,0,z)
    player.rotation.y=output.facing
    camera.position.set(output.camera_x,output.camera_y,output.camera_z)
    camera.rotation.set(output.camera_pitch,output.camera_yaw,output.camera_roll,'YXZ')
    audio.position(x,z,output.view_yaw)
    if(avatar){
      avatar.opacity=output.opacity
      avatar.update(dt,t,steps,output.crouch,blend>0?{
        capture:avatar.cam.capture,lens:camera.position,blend
      }:undefined)
    }
    // The avatar looks at the lens, not at its shaking.
    camera.rotation.x+=output.shake_pitch
    camera.rotation.y+=output.shake_yaw
    camera.rotation.z+=output.shake_roll
    camera.position.y+=output.shake_y
    return output.motion
  }
  return {
    update,
    get z(){return output.z},
    // Hold the automatic train event while leaving stream mode.
    get streaming(){return output.stream || output.blend>0}
  }
}
