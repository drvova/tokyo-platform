import url from '../ui/ui.wasm?url'
import { loadOdin } from './odin'

// Bindings for the Odin package in ui/, which writes the texts that change.
type Procedures={
  ui_start(language:number,touch:boolean,inFuture:boolean,knowsWay:boolean):void
  ui_speak(language:number):void
  ui_display(seconds:number,age:number,future:boolean):number
  ui_travelled():void
  ui_restart():void
  ui_camera(status:number):void
  ui_avatar(status:number):void
}

export let texts:Procedures

// The script in index.html sets the language. Matches `Language` in ui/words.odin.
const language=()=>document.documentElement.lang==='ja'?0:1

export async function loadTexts(touch:boolean,inFuture:boolean,knowsWay:boolean) {
  const {call,text}=await loadOdin<Procedures>(url,{page:{
    write(selector:number,selectorLength:number,property:number,propertyLength:number,at:number,length:number) {
      const element=document.querySelector(text(selector,selectorLength)) as unknown as Record<string,string>
      const key=text(property,propertyLength),value=text(at,length)
      if(element[key]!==value)element[key]=value
    }
  }})
  texts=call
  texts.ui_start(language(),touch,inFuture,knowsWay)
  window.addEventListener('languagechange',()=>texts.ui_speak(language()))
}
