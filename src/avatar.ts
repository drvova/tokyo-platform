import type { StreamPose } from './renderAvatar'
import type { Renderer } from './render'
import { sim } from './sim'
import { webcam } from './webcam'

const sample='AvatarSample_L.vrm'

export function createAvatar(odin:Renderer){
  let isCut=true,request=0
  const status=document.getElementById('avatarStatus')!
  let timeout=0
  const ja=()=>document.documentElement.lang==='ja'
  function message(text:string,ms=0){
    clearTimeout(timeout)
    status.textContent=text
    if(ms)timeout=window.setTimeout(()=>{status.textContent=''},ms)
  }

  async function load(file?:File){
    const id=++request
    if(file)message(ja()?'VRM を読み込み中…':'Loading VRM…')
    try{
      const data=file?await file.arrayBuffer():await fetch(import.meta.env.BASE_URL+sample).then(r=>{
        if(!r.ok)throw new Error(r.statusText)
        return r.arrayBuffer()
      })
      if(id!==request)return
      await odin.loadAvatar(data)
      if(file && id===request)message(file.name,2400)
    }catch(error){
      if(id!==request)return
      console.warn('VRM load failed',error)
      message(ja()?'読み込めませんでした。別の VRM をドロップしてください。':'Could not load avatar. Drop another VRM file.',file?5000:0)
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
      message(ja()?'.vrm ファイルをドロップしてください。':'Drop a .vrm file.',3500)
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
