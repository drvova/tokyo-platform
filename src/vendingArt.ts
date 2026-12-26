import { drawing, ink, mincho, random, rect, txt, white, type Pictures } from './canvas'

// Matches the drinks in model/vending.odin.
const brands = [
  ['天然水','ALPS', '#daebfb','#077597'],
  ['緑茶','若 葉','#6cb122','#f8ffdc'],
  ['濃い茶','深 む し','#165e32','#f3de79'],
  ['SODA','POP','#0849c4','#f2f7ff'],
  ['BLACK','珈 琲','#14171c','#dca865'],
  ['LATTE','MILK','#ded9bb','#3b2117'],
  ['林檎','青 森','#da2b16','#ffffff'],
  ['LEMON','SQUASH','#f4d929','#186346'],
  ['珈琲','微 糖','#a8511d','#ffdb7c'],
  ['Cola','CLASSIC','#be071e','#ffeee7'],
  ['SWEAT','SPORT','#79d5de','#0949a7'],
  ['紅茶','午後の旅','#f5cda9','#932718'],
] as const

const prices=(hot:boolean)=>drawing(1550,51,c => {
    rect(c,hot ? '#bd1e16' : '#1177ce',0,0,1550,51)
    for(let i=0;i<12;i++) {
      const x=(i+.5)*1550/12
      rect(c,white,x-53,15,106,34,5)
      txt(c,hot ? 'あったか～い' : 'つめた～い',x,8,13,white)
      txt(c,['¥ 140','¥ 160','¥ 150','¥ 130'][i%4],x,33,30,ink,900)
    }
  })

export const pictures:Pictures={
  'drink-labels':drawing(2048,1536,c => {
    brands.forEach(([name,sub,bg,fg],i) => {
      c.save()
      c.translate((i%4)*512, Math.floor(i/4)*512)
      rect(c,bg,0,0,512,512)
      rect(c,fg,0,14,512,8)
      rect(c,fg,0,473,512,21)
      txt(c, sub, 256, 81, 42, fg)
      c.save()
      c.translate(256,239)
      c.rotate(-.14)
      const vertical = /^[^A-Z]/.test(name)
      if (vertical) {
        for(let j=0;j<name.length;j++) {
          txt(c,name[j],0,(j-(name.length-1)*.5)*91,101,fg,700,mincho)
        }
      } else {
        c.scale(1,1.87)
        txt(c,name,0,0,284/name.length,fg,900)
      }
      c.restore()
      rect(c,fg,175,401,162,47,6)
      txt(c, i===4||i===8 ? '185 g' : '500 ml',256,426,35,bg)
      for(let j=0;j<21;j++) rect(c,fg,12+j*4,97,1+j%4,233)
      const v=c.createLinearGradient(86,0,421,0)
      for(const [position,shade] of [[0,.6],[.22,0],[.27,.25],[.55,0],[.61,.43],[.74,0],[1,.62]]) {
        v.addColorStop(position,'rgba(255,255,255,'+shade+')')
      }
      c.fillStyle = v
      c.fillRect(0,0,512,512)
      c.restore()
    })
  }),
  'prices-cold':prices(false),
  'prices-hot':prices(true),
  'ic-reader':drawing(288,381,c => {
    rect(c,ink,0,0,288,381)
    rect(c,'#93dfcd',18,21,252,89,6)
    txt(c,'ご利用できます',144,52,29)
    txt(c,'¥ 0',222,86,28)
    rect(c,'#27a4d2',26,133,236,159,30)
    txt(c,'IC',144,196,92,white)
    txt(c,'タッチしてください',144,264,21,white)
    txt(c,'交通系電子マネー',144,335,23,white)
  }),
  'vending-logo':drawing(731,105,c => {
    rect(c,'#f3faf7',0,0,731,105)
    txt(c,'aqua+',158,45,91,'#00a3bc',900)
    txt(c,'駅で、ひといき。',492,51,35,'#045672')
    rect(c,'#0885b0',652,0,79,105)
    txt(c,'24h',690,59,31,white)
  }),
  'water-advert':drawing(850,300,c => {
    const water=c.createLinearGradient(0,0,830,300)
    water.addColorStop(0,'#01558d')
    water.addColorStop(1,'#73c9db')
    c.fillStyle=water
    c.fillRect(0,0,850,300)
    const r=random(51)
    for(let i=0; i<70;i++) {
      const x=r()*850, y=r()*300,s=r()**3*28+3
      rect(c,'#ffffff20',x-s,y-s,s*2,s*2,s)
      rect(c,'#ffffff50',x-s*.58,y-s*.46,s*.37,s*.32,s)
    }
    txt(c,'水のふるさとへ。',318,112,70,white,600,mincho)
    txt(c,'信 州 の 天 然 水',315,225,36,white)
    c.translate(734,141)
    c.rotate(.25)
    rect(c,'#a1deff',-51,-92,102,219,24)
    rect(c,white,-26,-117,52,29,6)
    rect(c,'#f4fcff',-52,-42,104,122,3)
    txt(c,'天然水',0,15,30,'#116887')
  }),
  'vending-info':drawing(412,400,c => {
    rect(c,white,0,0,412,400)
    rect(c,'#156287',0,0,412,61)
    txt(c,'自動販売機  管理番号',207,32,35,white)
    txt(c,'T K – 0 8 3 4',206,113,53)
    txt(c,'商品が出ない場合・おつりの不足',206,181,23)
    txt(c,'金額と商品名をお知らせください',206,221,23)
    rect(c,'#fbe53a',16,260,380,66)
    txt(c,'駅係員にお申し出ください',206,296,28)
    txt(c,'飲料サービスセンター',206,362,31)
  }),
  'recycling-kinds':drawing(620,107,c=>{
    rect(c,white,0,0,620,107)
    rect(c,'#0684b2',0,0,310,34)
    rect(c,'#19824c',310,0,310,34)
    txt(c,'CANS / BOTTLES',156,18,25,white)
    txt(c,'PET BOTTLES',465,18,25,white)
    txt(c,'あきカン・びん',156,75,34)
    txt(c,'ペットボトル',465,75,34)
  }),
  'coffee-advert':drawing(680,816,c=>{
    const bg=c.createRadialGradient(390,242,43,523,291,810)
    bg.addColorStop(0,'#d95123')
    bg.addColorStop(.69,'#801a11')
    bg.addColorStop(1,'#310f10')
    c.fillStyle=bg
    c.fillRect(0,0,680,816)
    const rand=random(321)
    for(let i=0;i<270;i++) {
      const x=rand()*680, y=rand()*790
      const r=1+rand()**5*25
      rect(c,'#ffd3771a',x,y,r,r,r/2)
    }
    c.save()
    c.translate(431,396)
    c.rotate(.205)
    function cylinder(y:number,w:number,h:number,shades:string[]) {
      const gradient=c.createLinearGradient(-w*.5,0,w*.5,0)
      shades.forEach((s,i)=>gradient.addColorStop(i/(shades.length-1),s))
      c.fillStyle=gradient
      c.beginPath()
      c.roundRect(-w/2,y,w,h,13)
      c.fill()
    }
    const gold=['#55382c','#f0d5a7','#fff4d7','#ddb571','#c99853','#ffdfa9','#755433']
    cylinder(-234,247,479,gold)
    cylinder(-207,274,439,['#100e14','#3c3936','#211e1f','#11101a','#0b0b0d','#2b2825','#111015'])
    cylinder(-221,262,27,gold)
    cylinder(202,264,24,gold)
    txt(c,'珈 琲',0,-89,82,'#eae4d3',900,mincho)
    txt(c,'東   京   焙   煎',0,-13,31,'#f3ba65')
    txt(c,'BLACK',0,60,66,white,900,'Georgia')
    txt(c,'無  糖',0,132,44,'#ead39c')
    for(let i=0;i<430;i++){
      const x=rand()*250-125,y=rand()*402-200,r=rand()**3*6+.6
      rect(c,'#00000073',x,y,r,r,r*.5)
      rect(c,'#ffffff92',x+1,y-.5,r*.6,r*.4,r*.2)
    }
    c.restore()
    Array.from('一息、つこう。').forEach((s,i)=>txt(c,s,108,78+i*88,83,white,700,mincho))
    rect(c,'#110e11',0,698,680,118)
    txt(c,'KŌENJI  COFFEE',340,763,62,'#e9d8ba',700,'Georgia')
  }),
  'recycling-mark':drawing(400,410,c=>{
    rect(c,'#f3f5e9',0,0,400,410)
    rect(c,'#226854',10,10,380,390)
    txt(c,'リサイクル',200,72,58,white)
    for(let i=0;i<3;i++){
      c.save()
      c.translate(200,205)
      c.rotate(2.094395*i)
      c.translate(0,-57)
      c.fillStyle=white
      c.beginPath()
      for(const [x,y] of [[-62,-14],[25,-14],[25,-34],[64,0],[25,34],[25,14],[-80,14]])c.lineTo(x,y)
      c.fill()
      c.restore()
    }
    txt(c,'飲料容器専用',200,349,48,white)
  }),
}
