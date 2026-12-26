import type { Renderer } from './render'
import type { Tracker } from './tracking.worker'

// Page side of render/webcam.odin, which makes sense of what the trackers find. Times are
// in seconds.
export type WebcamExports={
  render_webcam_reset():void
  render_webcam_ready(tracker:number):void
  render_webcam_lose(tracker:number):void
  render_webcam_wants(tracker:number,now:number):number
  render_webcam_see(tracker:number,answer:number,count:number,now:number):void
  render_webcam_center(now:number):void
  render_webcam_look(now:number):number
}
// Match `Tracker` and `Sight` in render/webcam/webcam.odin.
const trackers:Tracker[]=['face','body','hands']
const sights=[undefined,'search','tracking','centered'] as const

const messages={
  permission:['カメラの許可を待っています','Waiting for camera permission'],
  loading:['トラッキングを準備中…','Loading tracking…'],
  search:['顔をカメラに向けてください','Look at the camera'],
  tracking:['トラッキング中','Tracking'],
  centered:['正面を設定しました','Centered'],
  denied:['ブラウザでカメラを許可してください','Allow camera access in the browser'],
  camera:['カメラを接続し、他のアプリの使用状況を確認してください','Check the camera connection and close other camera apps'],
  unavailable:['カメラには HTTPS または localhost が必要です','Camera requires HTTPS or localhost'],
  failed:['トラッキングを開始できませんでした','Could not start tracking']
}
type Status=keyof typeof messages

const seconds=()=>performance.now()*.001

export function webcam(odin:Renderer){
  const label=document.getElementById('cameraStatus')!
  const retry=document.getElementById('retryCamera')!
  const center=document.querySelector<HTMLButtonElement>('#centerFace')!
  let session:AbortController|undefined
  let status:Status='permission'
  function display(){
    label.textContent=messages[status][document.documentElement.lang==='ja'?0:1]
    center.disabled=!session || status!=='tracking' && status!=='centered'
    label.classList.toggle('tracking',!center.disabled)
  }
  window.addEventListener('languagechange',display)
  function stop(){
    session?.abort()
    session=undefined
    odin.render_webcam_reset()
    display()
  }
  const recenter=()=>odin.render_webcam_center(seconds())
  // For each frame.
  function update(){
    const sight=session && sights[odin.render_webcam_look(seconds())]
    if(!sight||sight===status)return
    status=sight
    display()
  }

  async function start(){
    stop()
    session=new AbortController()
    const {signal}=session
    function show(next:Status){
      if(signal.aborted)return
      status=next
      display()
    }
    function fail(message:Status,error?:unknown){
      if(signal.aborted)return
      if(error)console.warn('Webcam',error)
      show(message)
      stop()
      retry.hidden=false
      document.body.classList.add('help')
    }
    retry.hidden=true
    show('permission')
    if(!navigator.mediaDevices?.getUserMedia)return fail('unavailable')
    const video=document.createElement('video')
    video.muted=true
    try{
      const stream=await navigator.mediaDevices.getUserMedia({
        video:{width:{ideal:640},height:{ideal:480},frameRate:{ideal:30}},audio:false
      })
      const release=()=>{
        stream.getTracks().forEach(track=>track.stop())
        video.srcObject=null
      }
      // The user may have left stream mode during the permission prompt.
      if(signal.aborted)return release()
      signal.addEventListener('abort',release)
      stream.getVideoTracks()[0].addEventListener('ended',()=>fail('camera'),{signal})
      video.srcObject=stream
      show('loading')
      await video.play()
    }catch(error){
      return fail(error instanceof DOMException && error.name==='NotAllowedError'?'denied':'camera')
    }
    if(signal.aborted)return
    // Returns what hands it a picture.
    function run(kind:Tracker,number:number){
      const worker=new Worker(new URL('./tracking.worker.ts',import.meta.url),{type:'module'})
      signal.addEventListener('abort',()=>worker.terminate())
      function failed(error:unknown){
        if(signal.aborted)return
        if(kind!=='hands')return fail('failed',error)
        worker.terminate()
        odin.render_webcam_lose(number)
        console.warn('Hand tracking disabled',error)
      }
      worker.onerror=e=>failed(e.message)
      worker.onmessage=({data})=>{
        if(signal.aborted)return
        if(data.error)failed(data.error)
        else if(data.ready)odin.render_webcam_ready(number)
        else odin.see(number,data.answer,seconds())
      }
      worker.postMessage({kind,base:new URL(import.meta.env.BASE_URL,document.baseURI).href})
      return (time:number)=>{
        if(!odin.render_webcam_wants(number,time*.001))return
        const frame=new VideoFrame(video)
        worker.postMessage({time,frame},[frame])
      }
    }
    try{
      const running=trackers.map(run)
      function sample(time:number){
        if(signal.aborted)return
        try{
          for(const give of running)give(time)
          video.requestVideoFrameCallback(sample)
        }catch(error){fail('failed',error)}
      }
      video.requestVideoFrameCallback(sample)
    }catch(error){fail('failed',error)}
  }

  retry.onclick=start
  center.onclick=recenter
  return {start,stop,recenter,update}
}
