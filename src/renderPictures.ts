import { type Random } from './canvas'
import { pictures } from './pictures'

type Memory={exports:{memory:WebAssembly.Memory},loadString(at:number,length:number):string}

export function canvasPixels(canvas:HTMLCanvasElement) {
  return canvas.getContext('2d')!.getImageData(0,0,canvas.width,canvas.height).data
}

// Page side of `Page` in model/page.odin: Odin's pictures are canvases here, by number.
export function pictureHandler(memory:Memory) {
  const canvases:HTMLCanvasElement[]=[]

  function paint(at:number,length:number,seed:number,size:number) {
    const name=memory.loadString(at,length)
    const painter=pictures[name]
    if(!painter)throw Error('No picture '+name)
    // Continue with the generator of the parts around the picture. Matches `random` in
    // model/random.odin.
    let [current]=new Uint32Array(memory.exports.memory.buffer,seed,1)
    const rand:Random=()=>(current=(Math.imul(current,1664525)+1013904223)>>>0)/4294967296
    const canvas=painter(rand)
    const {buffer}=memory.exports.memory
    new Uint32Array(buffer,seed,1)[0]=current
    new Int32Array(buffer,size,2).set([canvas.width,canvas.height])
    return canvases.push(canvas)-1
  }

  function new_sheet(width:number,height:number) {
    const canvas=document.createElement('canvas')
    canvas.width=width
    canvas.height=height
    return canvases.push(canvas)-1
  }

  function place(sheet:number,picture:number,x:number,y:number,margin:number) {
    const c=canvases[sheet].getContext('2d')!
    const image=canvases[picture]
    const {width:w,height:h}=image
    c.drawImage(image,x,y)
    c.drawImage(image,0,0,w,1,x,y-margin,w,margin)
    c.drawImage(image,0,h-1,w,1,x,y+h,w,margin)
    c.drawImage(image,0,0,1,h,x-margin,y,margin,h)
    c.drawImage(image,w-1,0,1,h,x+w,y,margin,h)
    c.drawImage(image,0,0,1,1,x-margin,y-margin,margin,margin)
    c.drawImage(image,w-1,0,1,1,x+w,y-margin,margin,margin)
    c.drawImage(image,0,h-1,1,1,x-margin,y+h,margin,margin)
    c.drawImage(image,w-1,h-1,1,1,x+w,y+h,margin,margin)
  }

  function read_picture(picture:number,rgba:number) {
    new Uint8Array(memory.exports.memory.buffer).set(canvasPixels(canvases[picture]),rgba)
  }

  return {canvases,imports:{paint,new_sheet,place,read_picture}}
}
