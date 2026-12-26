type Memory={exports:{memory:WebAssembly.Memory},loadString(at:number,length:number):string}

// In the order of `Photo` in art/canvas.odin.
const photoFiles=['train.webp','ramen.webp']
let photos:HTMLImageElement[]=[]

// The posters need these before they can be drawn.
export async function loadPhotos() {
  photos=await Promise.all(photoFiles.map(async name=>{
    const image=new Image()
    image.src=import.meta.env.BASE_URL+'station/'+name
    await image.decode()
    return image
  }))
}

// Page side of art/canvas.odin, which draws on `canvases` by number.
export function canvasHandler(memory:Memory) {
  const canvases:CanvasRenderingContext2D[]=[]
  const css=(color:number)=>'#'+(color>>>0).toString(16).padStart(8,'0')

  // Matches `Stop` in art/canvas.odin.
  function stops(gradient:CanvasGradient,at:number,count:number) {
    const view=new DataView(memory.exports.memory.buffer,at,count*16)
    for(let i=0;i<count;i++)gradient.addColorStop(view.getFloat64(i*16,true),css(view.getUint32(i*16+8,true)))
    return gradient
  }

  return {canvases,imports:{
    new_canvas(width:number,height:number) {
      const canvas=document.createElement('canvas')
      canvas.width=width
      canvas.height=height
      return canvases.push(canvas.getContext('2d')!)-1
    },
    clear_canvases:()=>{canvases.length=0},
    read_canvas(c:number,rgba:number) {
      const {width,height}=canvases[c].canvas
      new Uint8Array(memory.exports.memory.buffer).set(canvases[c].getImageData(0,0,width,height).data,rgba)
    },

    save:(c:number)=>canvases[c].save(),
    restore:(c:number)=>canvases[c].restore(),
    translate:(c:number,x:number,y:number)=>canvases[c].translate(x,y),
    rotate:(c:number,angle:number)=>canvases[c].rotate(angle),
    scale:(c:number,x:number,y:number)=>canvases[c].scale(x,y),
    shear:(c:number,x:number)=>canvases[c].transform(1,0,x,1,0,0),

    fill_color:(c:number,color:number)=>{canvases[c].fillStyle=css(color)},
    fill_linear(c:number,x0:number,y0:number,x1:number,y1:number,at:number,count:number) {
      canvases[c].fillStyle=stops(canvases[c].createLinearGradient(x0,y0,x1,y1),at,count)
    },
    fill_radial(c:number,x0:number,y0:number,r0:number,x1:number,y1:number,r1:number,at:number,count:number) {
      canvases[c].fillStyle=stops(canvases[c].createRadialGradient(x0,y0,r0,x1,y1,r1),at,count)
    },
    stroke_color:(c:number,color:number)=>{canvases[c].strokeStyle=css(color)},
    line_width:(c:number,width:number)=>{canvases[c].lineWidth=width},
    round_caps:(c:number)=>{canvases[c].lineCap='round'},
    opacity:(c:number,opacity:number)=>{canvases[c].globalAlpha=opacity},
    erase:(c:number)=>{canvases[c].globalCompositeOperation='destination-out'},

    fill_rect:(c:number,x:number,y:number,w:number,h:number)=>canvases[c].fillRect(x,y,w,h),
    stroke_rect:(c:number,x:number,y:number,w:number,h:number)=>canvases[c].strokeRect(x,y,w,h),
    clip_rect(c:number,x:number,y:number,w:number,h:number) {
      canvases[c].beginPath()
      canvases[c].rect(x,y,w,h)
      canvases[c].clip()
    },

    begin_path:(c:number)=>canvases[c].beginPath(),
    close_path:(c:number)=>canvases[c].closePath(),
    move_to:(c:number,x:number,y:number)=>canvases[c].moveTo(x,y),
    line_to:(c:number,x:number,y:number)=>canvases[c].lineTo(x,y),
    curve_to:(c:number,cx:number,cy:number,x:number,y:number)=>canvases[c].quadraticCurveTo(cx,cy,x,y),
    bezier_to(c:number,ax:number,ay:number,bx:number,by:number,x:number,y:number) {
      canvases[c].bezierCurveTo(ax,ay,bx,by,x,y)
    },
    arc:(c:number,x:number,y:number,r:number,from:number,to:number)=>canvases[c].arc(x,y,r,from,to),
    ellipse(c:number,x:number,y:number,rx:number,ry:number,angle:number) {
      canvases[c].ellipse(x,y,rx,ry,angle,0,Math.PI*2)
    },
    round_rect:(c:number,x:number,y:number,w:number,h:number,r:number)=>canvases[c].roundRect(x,y,w,h,r),
    fill:(c:number)=>canvases[c].fill(),
    stroke:(c:number)=>canvases[c].stroke(),
    clip:(c:number)=>canvases[c].clip(),

    font(c:number,weight:number,size:number,at:number,length:number) {
      canvases[c].font=`${weight} ${size}px ${memory.loadString(at,length)}`
    },
    align(c:number,align:number,baseline:number) {
      canvases[c].textAlign=align===1?'center':'start'
      canvases[c].textBaseline=baseline===1?'middle':'alphabetic'
    },
    text(c:number,at:number,length:number,x:number,y:number,most:number) {
      canvases[c].fillText(memory.loadString(at,length),x,y,most)
    },

    draw_photo(c:number,photo:number,x:number,y:number,w:number,h:number) {
      canvases[c].drawImage(photos[photo],x,y,w,h)
    },
    draw_canvas(c:number,source:number,sx:number,sy:number,sw:number,sh:number,x:number,y:number,w:number,h:number) {
      canvases[c].drawImage(canvases[source].canvas,sx,sy,sw,sh,x,y,w,h)
    }
  }}
}
