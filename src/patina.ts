import { random } from './canvas'
import { yieldPage } from './startup'

const lerp=(a:number,b:number,t:number)=>a+(b-a)*t
const smooth=(t:number)=>t*t*(3-2*t)

// A seamless breakup field. Branching cracks and the broad lower-frequency
// weather pattern use different scales so consecutive slabs age differently.
export async function decayMap(){
  const n=1024,rng=random(101027)
  const canvas=document.createElement('canvas')
  canvas.width=canvas.height=n
  const ctx=canvas.getContext('2d')!
  function fracture(x:number,y:number,a:number,d:number,w:number){
    for(let i=0;i<d;i++){
      a+=(rng()-.5)*1.18
      const px=x+Math.cos(a)*(3+15*rng()),py=y+Math.sin(a)*(3+15*rng())
      ctx.lineWidth=w*(1-i/d)+.36
      ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(px,py);ctx.stroke()
      if(w>1.12 && rng()<.17)fracture(px,py,a+(rng()<.5?-1:1),12+rng()*8,w*.52)
      x=px;y=py
    }
  }
  for(let i=0;i<22;i++)fracture(n*rng(),n*rng(),rng()*6.28,17+33*rng(),.97+3*rng())
  const data=ctx.getImageData(0,0,n,n).data
  const arr=new Uint8Array(data.length)
  const sum=new Float32Array(n*n)
  for(let j=0;j<8;j++){
    if(j%2===0)await yieldPage()
    const k=4<<j,step=n/k
    const field=Float32Array.from({length:k*k},()=>rng()-.5)
    const weight=158*Math.pow(.694,j)
    for(let y=0;y<n;y++){
      const y0=Math.floor(y/step),y1=(y0+1)%k
      const v=smooth(y/step-y0)
      for(let x=0;x<n;x++){
        const x0=Math.floor(x/step),x1=(x0+1)%k
        const u=smooth(x/step-x0)
        sum[y*n+x]+=weight*lerp(lerp(field[y0*k+x0],field[y0*k+x1],u),
          lerp(field[y1*k+x0],field[y1*k+x1],u),v)
      }
    }
  }
  for(let i=0;i<sum.length;i++){
    arr[4*i]=Math.max(0,Math.min(255,128+sum[i]))
    arr[4*i+1]=data[4*i+3]
    arr[4*i+2]=rng()*255
    arr[4*i+3]=255
  }
  return arr
}

// Long skid arcs, dragged luggage, old tape marks, oily footprints and dark aggregate.
export function scuffMap() {
  const c=document.createElement('canvas')
  const n=c.width=c.height=2048
  const draw=c.getContext('2d')!
  const rand=random(912)
  draw.fillStyle='white'
  draw.fillRect(0,0,n,n)
  for(let i=0;i<760;i++) {
    const x=rand()*n,y=rand()*n
    const angle=rand()*6.28, radius=rand()*350+18
    draw.beginPath()
    draw.arc(x,y,radius,angle,angle+rand()*.47)
    draw.strokeStyle='rgba(20,15,5,'+(.04+rand()*.17)+')'
    draw.lineWidth=.4+rand()*3
    draw.stroke()
  }
  for(let i=0;i<100;i++) {
    draw.save()
    draw.translate(rand()*n,rand()*n)
    draw.rotate(rand()*.8-.4)
    draw.fillStyle='rgba(40,25,10,'+(.015+rand()*.05)+')'
    for(let j=0;j<11;j++) draw.fillRect(-7,j*4,(j>6?13:17)*(.8+rand()*.2),rand()*3)
    draw.restore()
  }
  for(let i=0;i<3700;i++) {
    draw.fillStyle='rgba(20,15,0,'+rand()*.6+')'
    draw.fillRect(n*rand(),n*rand(),.5+rand()**4*4,.8+rand()**3*4)
  }
  return c
}
