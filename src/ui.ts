import { waterSSR } from './waterline'
import { isMobile } from './device'
import { loadTexts, texts } from './texts'

// Match `Show` in ui/ui.odin.
const shows={reflections:1,wayBack:2,returnHint:4,date:8}

export class StartupError extends Error {
  constructor(readonly reason:'webgpu'|'lost',cause?:unknown){
    super(reason,{cause})
  }
}

export function stationUI(startInFuture:boolean){
  if(isMobile)document.body.classList.add('mobile')
  const reflections=document.getElementById('reflections')!
  const ssr=document.getElementById('ssr')!
  const planar=document.getElementById('planar')!
  const mobileCross=document.getElementById('mobileCross')!
  const touchUI=document.getElementById('touchUI')!
  const btnPerf=document.getElementById('btnPerf')!
  const cross=document.querySelector<HTMLButtonElement>('#cross')!
  const returnHint=document.getElementById('returnHint')!
  const loading=document.getElementById('loading')!
  const line=loading.querySelector<HTMLElement>('.line')!
  let lost=false
  let peekTimer=0
  let onPerfToggle:(()=>boolean)|undefined
  const travelKey='koenji.travelUsed'
  let travelUsed=false
  try { travelUsed=localStorage.getItem(travelKey)==='1' } catch { /* Storage may be blocked. */ }

  function setSSR(enabled:boolean){
    waterSSR.value=enabled
    ssr.setAttribute('aria-pressed',String(enabled))
    planar.setAttribute('aria-pressed',String(!enabled))
  }
  ssr.onclick=()=>setSSR(true)
  planar.onclick=()=>setSSR(false)
  setSSR(waterSSR.value)

  return {
    load:()=>loadTexts(isMobile,startInFuture,travelUsed),
    ready(){
      cross.disabled=false
      touchUI.setAttribute('aria-hidden',String(!isMobile))
      document.body.classList.add('ready')
    },
    acknowledgeTravel(){
      texts.ui_travelled()
      try { localStorage.setItem(travelKey,'1') } catch { /* Remember for this page only. */ }
    },
    bindPerf(handler:()=>boolean){
      onPerfToggle=handler
      btnPerf.onclick=()=>{
        const on=handler()
        btnPerf.setAttribute('aria-pressed',String(on))
      }
    },
    syncPerf(on:boolean){
      btnPerf.setAttribute('aria-pressed',String(on))
    },
    togglePerf(){
      const on=onPerfToggle?.()
      if(typeof on==='boolean')btnPerf.setAttribute('aria-pressed',String(on))
    },
    toggleReflections(){
      if(reflections.hidden)return
      setSSR(!waterSSR.value)
      if(!document.body.classList.contains('help')){
        reflections.classList.add('peek')
        clearTimeout(peekTimer)
        peekTimer=window.setTimeout(()=>reflections.classList.remove('peek'),1600)
      }
    },
    progress(percent:number){
      line.style.setProperty('--progress',String(percent/100))
      line.setAttribute('aria-valuenow',String(Math.round(percent)))
    },
    display(t:number,age:number,future:boolean){
      const shown=texts.ui_display(t,age,future)
      reflections.hidden=!(shown&shows.reflections)
      mobileCross.hidden=!(shown&shows.wayBack)
      returnHint.classList.toggle('show',!!(shown&shows.returnHint))
      document.body.classList.toggle('travel',!!(shown&shows.date))
    },
    fail(error:unknown){
      if(lost)return
      const reason=error instanceof StartupError?error.reason:'load'
      lost=reason==='lost'
      loading.classList.add('failed')
      const message=document.querySelector<HTMLTemplateElement>(`#${reason}Failure`)!
      document.getElementById('status')!.replaceChildren(message.content.cloneNode(true))
    }
  }
}
