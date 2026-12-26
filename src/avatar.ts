import type { StreamPose } from './renderAvatar'
import type { Renderer } from './render'
import { sim } from './sim'
import { texts } from './texts'
import { webcam } from './webcam'

const sample='AvatarSample_L.vrm'
// Matches `Avatar` in ui/words.odin.
const notices=['loading','failed','wrongFile'] as const

export function createAvatar(odin:Renderer){
  let isCut=true,request=0
  const status=document.getElementById('avatarStatus')!
  let timeout=0
  function message(show:()=>void,ms=0){
    clearTimeout(timeout)
    show()
    if(ms)timeout=window.setTimeout(()=>{status.textContent=''},ms)
  }

  const notify=(notice:typeof notices[number],ms=0)=>
    message(()=>texts.ui_avatar(notices.indexOf(notice)),ms)

  async function load(file?:File){
    const id=++request
    if(file)notify('loading')
    try{
      const data=file?await file.arrayBuffer():await fetch(import.meta.env.BASE_URL+sample).then(r=>{
        if(!r.ok)throw new Error(r.statusText)
        return r.arrayBuffer()
      })
      if(id!==request)return
      await odin.loadAvatar(data)
      if(file && id===request)message(()=>{status.textContent=file.name},2400)
    }catch(error){
      if(id!==request)return
      console.warn('VRM load failed',error)
      notify('failed',file?5000:0)
    }
  }

  const ready=load()
  const cam=webcam(odin)
  window.addEventListener('dragover',e=>{
    if(!e.dataTransfer?.types.includes('Files'))return
    e.preventDefault()
    e.dataTransfer.dropEffect='copy'
    document.body.classList.add('dropping')
  })
  window.addEventListener('dragleave',e=>{
    if(!e.relatedTarget)document.body.classList.remove('dropping')
  })
  window.addEventListener('drop',e=>{
    e.preventDefault()
    document.body.classList.remove('dropping')
    const file=e.dataTransfer?.files[0]
    if(!file || !/\.vrm$/i.test(file.name)){
      notify('wrongFile',3500)
      return
    }
    void ready.then(()=>load(file))
  })

  return {
    ready,cam,
    restart(){isCut=true},
    // Follows the player in `sim`.
    update(dt:number,time:number,stream?:StreamPose){
      cam.update()
      const {output:{x,z,facing,crouch,opacity},steps}=sim
      odin.moveAvatar({time,dt,position:{x,y:0,z},yaw:facing,crouch,steps,opacity,isCut,stream})
      isCut=false
    }
  }
}
