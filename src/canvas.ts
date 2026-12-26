export type Page=CanvasRenderingContext2D
export type Random=()=>number
// Draws on a canvas of its own. `rand` is only for pictures that share it with the
// parts around them.
export type Painter=(rand:Random)=>HTMLCanvasElement
export type Pictures=Record<string,Painter>

// Matches `random` in model/random.odin.
export function random(seed: number):Random {
  return () => ((seed = (Math.imul(seed,1664525)+1013904223) >>> 0) / 4294967296)
}

export function blank(width:number,height:number):Page {
  const canvas=document.createElement('canvas')
  canvas.width=width
  canvas.height=height
  return canvas.getContext('2d')!
}

export function drawing(width:number,height:number,draw:(c:Page,rand:Random)=>void):Painter {
  return rand=>{
    const c=blank(width,height)
    draw(c,rand)
    return c.canvas
  }
}

export const ink = '#121820'
export const orange = '#f06415'
export const white = '#fafbf3'
export const mincho = '"Yu Mincho", "Hiragino Mincho ProN", "MS Mincho", serif'

export function rect(c: Page, color: string, x: number, y: number, w: number, h: number, r = 0) {
  c.fillStyle = color
  if (r === 0) c.fillRect(x, y, w, h)
  else {
    c.beginPath()
    c.roundRect(x, y, w, h, r)
    c.fill()
  }
}

export function txt(c: Page, words: string, x: number, y: number, size: number, color = ink,
    weight = 700, family = 'Arial, "BIZ UDGothic", Meiryo, sans-serif') {
  c.fillStyle = color
  c.textAlign = 'center'
  c.textBaseline = 'middle'
  c.font = weight + ' ' + size + 'px ' + family
  c.fillText(words, x, y)
}
