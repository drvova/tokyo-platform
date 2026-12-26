import { blank, random, type Page, type Pictures, type Random } from './canvas'

const tau = Math.PI * 2

// Four species at the same texel density. Veins and variations are baked
// once; the actual leaves are bent along the midrib in model/overgrowth.odin.
function foliage(){
  const g=blank(1024,1024)
  const rng=random(2618)
  const line=(x:number,y:number,u:number,v:number,w:number,color:string)=>{
    g.lineWidth=w;g.strokeStyle=color;g.beginPath();g.moveTo(x,y)
    g.quadraticCurveTo(.62*x+.38*u,.38*y+.62*v,u,v);g.stroke()
  }
  function leaf(ivy:boolean){
    g.fillStyle='#ebedc8'
    g.beginPath()
    g.moveTo(256,457)
    for(const s of [-1,1]){
      g.moveTo(256,457)
      if(ivy){
        g.bezierCurveTo(256+s*57,493,256+s*137,439,256+s*232,430)
        g.quadraticCurveTo(256+s*205,356,256+s*155,289)
        g.quadraticCurveTo(256+s*150,254,256+s*221,241)
        g.quadraticCurveTo(256+s*150,193,256+s*95,191)
        g.quadraticCurveTo(256+s*53,180,256,9)
      }else{
        g.bezierCurveTo(256+s*295,392,256+s*241,176,256,9)
      }
      g.closePath()
    }
    g.fill()
    g.save();g.clip()
    for(const s of [1,-1]){
      const shade=g.createLinearGradient(256,0,256+s*226,0)
      shade.addColorStop(0,'#232d2188')
      shade.addColorStop(.31,s===1?'#66755561':'#52603c27')
      shade.addColorStop(1,'#78835112')
      g.fillStyle=shade;g.fillRect(256,0,s*247,512)
      for(let j=0;j<19;j++){
        const y=454-j*22
        const x=256+s*(50+Math.sin(j*.19)*192)
        line(256,y,x,y-114,1.77,'#f6edbb6e')
        for(let k=1;k<7;k++){
          const px=256+(x-256)*k/7
          line(px,y-114*k/7,px+s*41,y-114*k/7-14,.88,'#f4e9a957')
        }
      }
      if(ivy)for(const [x,y] of [[219,429],[218,239],[145,282]])line(256,453,256+s*x,y,5,'#fafadfbb')
    }
    for(let j=0;j<22000;j++){
      g.fillStyle=rng()<.56?'#1d311025':'#fdfcb930'
      g.fillRect(rng()*512,rng()*512,1+rng()**5*8,2+rng()**5*6)
    }
    g.restore()
    line(256,510,256,20,5,'#fffecc')
    line(259,450,259,21,2,'#4a582964')
  }
  leaf(true)
  g.save();g.translate(512,0);leaf(false);g.restore()
  g.save();g.translate(0,512)
  // Fern frond with alternating tapering pinnae.
  for(let j=0;j<27;j++){
    const y=443-j*15.6,w=(.46+.54*Math.sin((j+1)/28*Math.PI))*(1-j/33)*234
    for(const s of [-1,1]){
      g.save()
      g.translate(256,y+rng()*6)
      g.scale(s,1);g.rotate(-.32-j*.02)
      const span=w*(.84+rng()*.22)
      for(let k=0;k<19;k++){
        const x=span*k/20,r=(1-k/23)*(.7+rng()*.5)
        line(x,0,x+span*.09,-13*r,7*r,'#c9d5a3')
        line(x,0,x+span*.09,12*r,6*r,'#acb483')
      }
      line(0,0,span,0,2,'#e6e8ae');g.restore()
    }
  }
  line(256,510,256,8,5,'#b4ab6d');g.restore()
  g.translate(512,512)
  for(let j=0;j<66;j++){
    const x=130+rng()*252, tip=17+rng()**1.23*300,dx=(x-256)*.64+rng()*154-77
    const width=2+rng()*6
    const gradient=g.createLinearGradient(0,tip,0,510)
    gradient.addColorStop(0,rng()<.22?'#fffac0':'#e8f2cf')
    gradient.addColorStop(.51,'#bec691')
    gradient.addColorStop(1,'#393924')
    g.fillStyle=gradient
    g.beginPath();g.moveTo(x,510)
    g.quadraticCurveTo(x+dx*.18,tip+44,x+dx,tip)
    g.quadraticCurveTo(x+dx*.18+width,tip+48,x+width,510)
    g.fill()
  }
  return g.canvas
}

function bark() {
  const c = blank(512, 512)
  const rand = random(4432)
  c.fillStyle = '#534538'
  c.fillRect(0, 0, 512, 512)
  // Two scales of elongated fissures. Periodic drift avoids a ring at the seam.
  for (let i = 0; i < 440; i++) {
    const x = rand() * 512
    const shift = rand() * tau
    const w = 1 + 22 * rand() ** 3
    const length = 12 + rand() * 145
    const y = rand() * 512
    const tone = rand() < .48 ? '#231d13' : '#9e9071'
    c.globalAlpha = .14 + rand() * .39
    for (let j = 0; j < length; j += 2) {
      const yy = (y + j) % 512
      const xx = x + Math.sin(yy * tau / 128 + shift) * 4 + 7 * Math.sin(yy * tau / 512)
      const r = w * Math.sin(j * Math.PI / length) * .5 + rand() * 2
      c.fillStyle = tone
      c.fillRect(xx - r, yy, 2 * r, 3)
      c.fillStyle = '#271e13'
      c.fillRect(xx - r, yy, 1.1, 2.2)
    }
  }
  for (let i = 0; i < 570; i++) {
    const x = rand() * 512, y = rand() * 512
    c.globalAlpha = rand() * .43 + .1
    c.fillStyle = rand() < .66 ? '#838554' : '#bbbd9b'
    for (let j = 0; j < 16; j++) c.fillRect(x + rand() * 10, y + rand() * 13, 1 + rand() * 3, 2)
  }
  return c.canvas
}

// A spray has visible petioles, bifurcating twigs and two-tone blades.
// Its origin is on the lower edge, where the 3D twig terminates.
function spray(c: Page, rand: Random, variant: number) {
  const hue = [85, 77, 97, 81][variant]
  function leaf(x: number, y: number, angle: number, h: number) {
    const w = h * (.135 + .24 * rand())
    const tilt = rand() * .67 - .33
    const lum = 22 + 21 * rand() + 7 * (1 - y / 768)
    const tone = hue + rand() * 19 - 8
    c.save()
    c.translate(x, y)
    c.rotate(angle)
    c.strokeStyle = '#524a21'
    c.lineWidth = 1.5
    c.beginPath()
    c.moveTo(0, 0)
    c.lineTo(w * tilt, -.24 * h)
    c.stroke()
    c.translate(w * tilt, -.21 * h)
    for (const side of [-1, 1]) {
      c.fillStyle = `hsl(${tone + side * 3},${42 + rand() * 23}%,${lum + side * 4}%)`
      c.beginPath()
      c.moveTo(-side * .65, 0)
      c.bezierCurveTo(side * w, -.13 * h, side * w + tilt * w, -.55 * h, tilt * w, -h)
      c.quadraticCurveTo(w * tilt * .18 - side, -.6 * h, -side * .65, 0)
      c.fill()
    }
    c.restore()
  }
  function twig(x: number, y: number, a: number, length: number, rank: number) {
    c.strokeStyle = rank > 1 ? '#443620' : '#66552b'
    c.lineWidth = 1.2 + rank * rank * .64
    const dx = Math.sin(a) * length, dy = -Math.cos(a) * length
    const bent = (rand() - .5) * .17
    c.beginPath()
    c.moveTo(x, y)
    c.quadraticCurveTo(x + .5 * dx + bent * dy, y + .5 * dy - bent * dx, x + dx, y + dy)
    c.stroke()
    if (rank === 0) {
      for (let i = 0; i < 7; i++) {
        const t = .14 + .134 * i
        const bend = 2 * (1 - t) * t * bent
        const ax = x + dx * t + bend * dy, ay = y + dy * t - bend * dx
        leaf(ax, ay, a + (i % 2 ? -1 : 1) * (.48 + rand() * .98), 19 + rand() * 23)
      }
      leaf(x + dx, y + dy, a, 25 + rand() * 23)
      return
    }
    const count = rank === 1 ? 5 : 3
    for (let i = 0; i < count; i++) {
      const t = (i + 1.7) / (count + .7)
      const spread = i === count - 1 ? rand() * .47 - .235
        : (i % 2 ? -1 : 1) * (.46 + rand() * .68)
      const bend = 2 * (1 - t) * t * bent
      twig(x + dx * t + bend * dy, y + dy * t - bend * dx,
        a * .87 + spread, length * (.55 + rand() * .21), rank - 1)
    }
  }
  c.lineCap = 'round'
  for (const side of [-1, 1, 0]) {
    twig(384, 760, side * (.61 + rand() * .26) + (variant - 1.5) * .084,
      side === 0 ? 239 : 192, 3)
  }
}

function sprays() {
  const c = blank(1536, 1536)
  const rand = random(21621)
  for (let i = 0; i < 4; i++) {
    c.save()
    c.translate((i % 2) * 768, (i >> 1) * 768)
    c.beginPath()
    c.rect(5, 5, 758, 758)
    c.clip()
    spray(c, rand, i)
    c.restore()
  }
  return c.canvas
}

export const pictures:Pictures={
  'foliage':foliage,
  'bark':bark,
  'leaf-sprays':sprays,
}
