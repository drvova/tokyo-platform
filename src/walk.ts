import { audio } from './audio'
import { transit } from './transit'
import { sim } from './sim'
import { texts } from './texts'
import type { stationUI } from './ui'
import type { createAvatar } from './avatar'
import type { Renderer } from './render'

// Match `Key`, `Pointer_Kind` and `Reaction` in sim/controls.odin.
const keyCodes=[
  'KeyW','KeyA','KeyS','KeyD','ShiftLeft','ShiftRight','KeyC',
  'ArrowUp','ArrowDown','ArrowLeft','ArrowRight',
  'KeyF','KeyH','KeyM','KeyN','KeyP','KeyR','KeyT','KeyV','Escape'
]
const pointerKinds=['mouse','touch','pen']
const reaction={begin:1,focus:2,capture:4,lock:8}

export function walker(canvas:HTMLCanvasElement,odin:Renderer,ui:ReturnType<typeof stationUI>,avatar?:ReturnType<typeof createAvatar>) {
  const {call,output,moments}=sim
  for(const {x,z,w,d,height} of odin.obstacles){
    if(!call.sim_add_obstacle(x,z,w,d,height))throw Error('Too many obstacles')
  }
  const cam=avatar?.cam
  const help=(show:boolean)=>document.body.classList.toggle('help',show)
  const stick=document.getElementById('stick')
  const stickKnob=document.getElementById('stickKnob')
  const btnCrouch=document.getElementById('btnCrouch')
  const btnMute=document.getElementById('btnMute')
  const btnRestart=document.getElementById('btnRestart')
  function resetStick(){
    stick?.classList.remove('active')
    if(stickKnob)stickKnob.style.transform=''
  }
  function moveStick({pointerId,clientX,clientY}:PointerEvent){
    if(!stick||!stickKnob)return
    const rect=stick.getBoundingClientRect()
    const radius=rect.width*.34
    const knob=sim.moveStick(
      pointerId,
      (clientX-(rect.left+rect.width*.5))/radius,
      (clientY-(rect.top+rect.height*.5))/radius
    )
    if(knob)stickKnob.style.transform=`translate(${(knob[0]*radius).toFixed(1)}px,${(knob[1]*radius).toFixed(1)}px)`
  }
  function listen(){
    audio.audio_start(transit.age,moments.reveal,moments.collapse,moments.duration)
  }
  const locked=()=>document.pointerLockElement===canvas
  function begin(){
    transit.running=true
    listen()
    if(!output.stream)help(false)
  }
  function resetPointer(){
    const looking=call.sim_drop_pointers()
    if(canvas.hasPointerCapture(looking))canvas.releasePointerCapture(looking)
    resetStick()
  }
  function clear(){
    resetPointer()
    call.sim_halt()
  }
  function restart(){
    call.sim_restart()
    avatar?.restart()
    btnCrouch?.setAttribute('aria-pressed','false')
    texts.ui_restart()
    begin()
    clear()
  }
  function nextMode(){
    if(!cam)return
    // The stick and drags don't carry over, except between FPS and TPS.
    const enteringTPS=output.first_person
    if(!enteringTPS)resetPointer()
    call.sim_next_mode()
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
  window.addEventListener('blur',()=>{clear();audio.audio_pause()})
  window.addEventListener('focus',()=>{if(transit.running)listen()})
  canvas.addEventListener('pointerdown',event=>{
    if(!document.body.classList.contains('ready'))return
    const {pointerId,pointerType,button,clientX,clientY}=event
    const reactions=call.sim_pointer_press(pointerId,pointerKinds.indexOf(pointerType),button===0,clientX,clientY)
    if(reactions&reaction.begin)begin()
    if(reactions&reaction.focus)canvas.focus()
    if(reactions&reaction.capture)try { canvas.setPointerCapture(pointerId) } catch { /* ignore */ }
    if(reactions&reaction.lock && !locked()) {
      // Drag and arrow-key look remain usable in embedded browser windows.
      try {void canvas.requestPointerLock?.()?.catch(()=>{})} catch { /* drag */ }
    }
  })
  canvas.addEventListener('pointermove',({pointerId,clientX,clientY})=>{
    call.sim_pointer_move(pointerId,clientX,clientY,canvas.clientHeight)
  })
  const endLook=({pointerId}:PointerEvent)=>call.sim_pointer_release(pointerId)
  canvas.addEventListener('wheel',e=>{
    e.preventDefault()
    call.sim_wheel(e.deltaY)
  },{passive:false})
  canvas.addEventListener('pointerup',endLook)
  canvas.addEventListener('pointercancel',endLook)
  canvas.addEventListener('lostpointercapture',endLook)
  canvas.addEventListener('dblclick',()=>call.sim_front())
  // iOS Safari reliably unlocks AudioContext on touchend as well as pointerdown.
  canvas.addEventListener('touchend',()=>{if(transit.running)listen()},{passive:true})

  if(stick){
    stick.addEventListener('pointerdown',event=>{
      if(!document.body.classList.contains('ready') || !call.sim_stick_press(event.pointerId))return
      event.stopPropagation()
      begin()
      stick.classList.add('active')
      try { stick.setPointerCapture(event.pointerId) } catch { /* ignore */ }
      moveStick(event)
    })
    stick.addEventListener('pointermove',moveStick)
    const endStick=({pointerId}:PointerEvent)=>{
      if(call.sim_stick_release(pointerId))resetStick()
    }
    stick.addEventListener('pointerup',endStick)
    stick.addEventListener('pointercancel',endStick)
  }

  window.addEventListener('pointerup',()=>call.sim_mouse_release())
  window.addEventListener('mousemove',e=>call.sim_mouse_move(e.movementX,e.movementY,locked()))
  function cross(){
    ui.acknowledgeTravel()
    if(!output.stream)begin()
    transit.travel()
    canvas.focus()
  }
  document.querySelectorAll('#cross,#mobileCross,#returnHint').forEach(button=>button.addEventListener('click',cross))
  btnCrouch?.addEventListener('click',()=>{
    begin()
    btnCrouch.setAttribute('aria-pressed',String(!!call.sim_toggle_crouch()))
  })
  function toggleMute(){
    btnMute?.setAttribute('aria-pressed',String(!!audio.audio_toggle()))
  }
  btnMute?.addEventListener('click',()=>{
    begin()
    toggleMute()
  })
  btnRestart?.addEventListener('click',restart)
  // In the order of `Action` in sim/controls.odin. The first is to do nothing.
  const actions=[
    undefined,begin,ui.toggleReflections,()=>help(!document.body.classList.contains('help')),
    toggleMute,ui.togglePerf,cross,()=>{clear();help(true)},nextMode,()=>cam?.recenter(),restart
  ]
  const prevented=[begin,cross]
  window.addEventListener('keydown',e=>{
    if(e.metaKey||e.ctrlKey||e.altKey||e.repeat||!document.body.classList.contains('ready'))return
    if(e.target instanceof HTMLSelectElement && e.code.startsWith('Arrow'))return
    const key=keyCodes.indexOf(e.code)
    const act=key<0?undefined:actions[call.sim_key_press(key)]
    if(!act)return
    if(prevented.includes(act))e.preventDefault()
    act()
  })
  window.addEventListener('keyup',e=>{
    const key=keyCodes.indexOf(e.code)
    if(key>=0)call.sim_key_release(key)
  })
  // Returns where the camera is, and how fast the player moves.
  function update(dt:number,t:number,fov:number){
    call.sim_update(dt,t,fov)
    const {x,z,blend,camera_x,camera_y,camera_z}=output
    if(output.footfall){
      const {foot_x,foot_z,foot_side,foot_speed}=output
      const wet=transit.age>.5?odin.render_footstep(foot_x,foot_z,t):0
      audio.audio_step(foot_speed,wet,foot_side,Math.abs(x)>2.95,transit.age)
    }
    audio.audio_update(x,z,output.view_yaw,transit.nose,transit.seconds,transit.age,transit.night)
    // The avatar looks at the lens, not at its shaking.
    avatar?.update(dt,t,blend>0?{lens:[camera_x,camera_y,camera_z],blend}:undefined)
    return {
      x:camera_x,y:camera_y+output.shake_y,z:camera_z,
      yaw:output.camera_yaw+output.shake_yaw,
      pitch:output.camera_pitch+output.shake_pitch,
      roll:output.camera_roll+output.shake_roll,
      speed:output.motion
    }
  }
  return {
    update,
    get z(){return output.z},
    // Hold the automatic train event while leaving stream mode.
    get streaming(){return output.stream || output.blend>0}
  }
}
