import { drawing, ink, orange, rect, txt, white, type Page, type Pictures } from './canvas'

function number(c: Page, no: string, x: number, y: number, s: number) {
  const a = s / 2
  rect(c, orange, x - a, y - a, s, s, .15*s)
  rect(c, white, x - .78*a, y - .78*a, s*.78, s*.78, .06*s)
  txt(c, 'JC', x, y - .175*s, s*.26)
  txt(c, no, x, y + .155*s, s*.405)
}

const stationName=(west:boolean)=>drawing(1840, 572, c => {
    rect(c, '#f0f4ef', 0, 0, 1840, 572)
    const green = '#208238'
    number(c, '07', 466, 149, 173)
    txt(c, '高 円 寺', 913, 129, 174)
    txt(c, 'こうえんじ', 915, 252, 61)
    txt(c, '高圆寺', 1326, 119, 44, ink, 400)
    txt(c, '고엔지', 1325, 179, 40, ink, 400, '"Malgun Gothic",sans-serif')
    c.save()
    if (!west) {
      c.translate(1840, 0)
      c.scale(-1, 1)
    }
    c.fillStyle = green
    c.beginPath()
    c.moveTo(0, 310)
    c.lineTo(1717, 310)
    c.lineTo(1835, 354)
    c.lineTo(1717, 398)
    c.lineTo(0, 398)
    c.fill()
    c.restore()
    rect(c, orange, 874, 310, 92, 88)
    txt(c, 'Kōenji', 920, 476, 102)
    for (const right of [false, true]) {
      const next = west === right
      const x = right ? 1477 : 363
      number(c, next ? '08' : '06', right ? 1712 : 128, 477, 113)
      txt(c, next ? 'あさがや' : 'なかの', x, 447, 63)
      txt(c, next ? 'Asagaya' : 'Nakano', x, 521, 52)
    }
    const shade = c.createLinearGradient(0, 0, 0, 572)
    shade.addColorStop(0, '#4c534f58')
    shade.addColorStop(.08, '#ffffff00')
    shade.addColorStop(.85, '#ffffff00')
    shade.addColorStop(1, '#63604d42')
    c.fillStyle = shade
    c.fillRect(0, 0, 1840, 572)
  })

const destination=(out:boolean)=>drawing(1536, 430, c => {
    rect(c, white, 0, 0, 1536, 430)
    rect(c, ink, 0, 0, 354, 430)
    rect(c, orange, 354, 0, 57, 430)
    txt(c, out ? '4' : '3', 176, 238, 396, white)
    txt(c, '中央線（快速）', 795, 97, 85)
    txt(c, 'Chūō Line (Rapid)', 796, 177, 46)
    number(c, '07', 1376, 110, 152)
    rect(c, '#acb0b2', 452, 216, 1036, 3)
    txt(c, out ? '立川・八王子・高尾 方面' : '中野・新宿・東京 方面', 964, 293, 82)
    txt(c, out ? 'for Tachikawa, Hachiōji & Takao' : 'for Nakano, Shinjuku & Tōkyō', 968, 383, 49)
  })

const departure=(out:boolean)=>drawing(1536, 428, c => {
    rect(c, '#12171a', 0, 0, 1536, 428)
    rect(c, orange, 4, 4, 1528, 10)
    txt(c, out ? '４   中央線   立川・高尾方面' : '３   中央線   新宿・東京方面', 412, 61, 47, white)
    txt(c, '次の電車  NEXT TRAINS', 1211, 63, 38, white)
    for (const i of [0, 1]) {
      const y = 178 + 152 * i
      const green = '#87ff80'
      const amber = '#ff8c24'
      rect(c, '#050807', 12, y - 64, 1512, 141)
      rect(c, '#ff661e', 36, y - 50, 254, 111)
      txt(c, '快 速', 163, y + 7, 88, ink)
      txt(c, out ? ['17:26','17:32'][i] : ['17:25','17:30'][i], 485, y + 12, 115, amber)
      txt(c, out ? ['高　尾','青　梅'][i] : '東　京', 925, y + 8, 108, amber)
      txt(c, '12 両', 1343, y + 9, 89, green)
    }
    for (let x = 0; x < 1536; x += 6) rect(c, '#00000077', x, 103, 1.8, 325)
    for (let y = 104; y < 428; y += 6) rect(c, '#00000088', 0, y, 1536, 2)
  })

// In the order of `signals` in model/rails.odin.
const signalNumbers = [4, 3, 12, 10, 9, 7]

export const pictures:Pictures={
  'boarding-arrow':drawing(128,128,(c,rand)=>{
    c.fillStyle='#fff5da'
    c.beginPath()
    c.moveTo(64,6)
    c.lineTo(125,67)
    c.lineTo(91,67)
    c.lineTo(91,120)
    c.lineTo(37,120)
    c.lineTo(37,67)
    c.lineTo(3,67)
    c.closePath()
    c.fill()
    c.globalCompositeOperation='destination-out'
    for(let i=0;i<2400;i++)c.fillRect(rand()*128,rand()*128,rand()*3,rand()*2)
  }),
  'boarding-mark':drawing(768,224,(c,rand)=>{
    c.fillStyle='#ddd8be'
    c.fillRect(0,0,768,224)
    c.fillStyle='#c05018'
    c.fillRect(7,7,754,210)
    c.fillStyle='#f1e7d5'
    c.textAlign='center'
    c.font='900 87px "Yu Gothic", sans-serif'
    c.fillText('乗 車 口',384,111)
    c.font='bold 54px Arial'
    c.fillText('Boarding Point',384,183)
    c.globalCompositeOperation='destination-out'
    for(let i=0;i<12500;i++) c.fillRect(rand()*768,rand()*224,rand()**4*5,rand()*3)
    for(let i=0;i<140;i++) c.fillRect(rand()*768,rand()*224,rand()*47,rand()*2)
  }),
  'stairwell-tiles':drawing(512,1024,c=>{
    c.fillStyle='#827c71'
    c.fillRect(0,0,512,1024)
    for(let y=0;y<16;y++)for(let x=0;x<4;x++){
      c.fillStyle=[6,7].includes(y)?'#ae5421':'#d3cfc1'
      c.fillRect(x*128+1,y*64+1,126,62)
    }
  }),
  'exit':drawing(1024,256,c=>{
    c.fillStyle='#fbbd00'
    c.fillRect(0,0,1024,256)
    c.fillStyle='#181815'
    c.font='bold 145px "Yu Gothic",sans-serif'
    c.fillText('↓  出口',35,155)
    c.font='bold 45px Arial'
    c.fillText('Exit',280,215)
    c.font='bold 62px "Yu Gothic",sans-serif'
    c.fillText('北口 ・ 南口',545,122)
    c.font='bold 36px Arial'
    c.fillText('North & South Gates',559,190)
  }),
  'platform-end':drawing(512,256,c=>{
    c.fillStyle='#e8e6d9'
    c.fillRect(0,0,512,256)
    c.fillStyle='#b42e17'
    c.fillRect(6,6,500,156)
    c.fillStyle='white'
    c.font='bold 100px "Yu Gothic",sans-serif'
    c.fillText('立入禁止',52,124)
    c.fillStyle='#252525'
    c.font='bold 49px Arial'
    c.fillText('NO ENTRY',123,225)
  }),
  // Only floats through the station during the eclipse.
  'return-ticket':drawing(640,320,c=>{
    c.fillStyle='#e7e7d7'
    c.fillRect(0,0,640,320)
    c.strokeStyle='#73969c4d'
    for(let i=-10;i<=20;i++){
      for(let j=0;j<25;j++){
        c.beginPath()
        c.ellipse(i*46+Math.sin(j*.23)*45,j*14,26,14,.68,0,Math.PI*2)
        c.stroke()
      }
    }
    c.fillStyle='#bb5839'
    c.fillRect(0,0,640,27)
    c.fillStyle='#23222b'
    c.font='bold 41px "Yu Gothic", sans-serif'
    c.fillText('乗 車 券',30,80)
    c.font='bold 55px "Yu Gothic", sans-serif'
    c.fillText('高円寺　→　高円寺',30,164)
    c.font='28px monospace'
    c.fillText('当日限り有効　　下車前途無効',30,226)
    c.fillText('17:24:46     0427－00　 高円寺駅発行',30,286)
    c.beginPath()
    c.arc(544,79,32,0,Math.PI*2)
    c.lineWidth=5
    c.strokeStyle=c.fillStyle='#b63e27'
    c.stroke()
    c.fillText('済',530,88)
  }),
  'dropped-ticket':drawing(320,170,c=>{
    c.fillStyle='#e2c3a7'
    c.fillRect(0,0,320,170)
    c.fillStyle='#484039'
    c.font='bold 34px sans-serif'
    c.fillText('高円寺 → 180円',26,71)
    c.font='20px sans-serif'
    c.fillText('当日限り有効   下車前途無効',17,119)
  }),
  'column-band':drawing(512,256,c=>{
    c.fillStyle='#e0e3dc'
    c.fillRect(0,0,512,256)
    c.fillStyle='#b9382a'
    c.transform(1,0,-.84,1,0,0)
    for(let x=0;x<740;x+=155)c.fillRect(x,0,73,256)
  }),
  'column-number':drawing(128,168,c=>{
    c.fillStyle='#36444a'
    c.fillRect(0,0,128,168)
    c.fillStyle='#fff'
    c.font='bold 31px sans-serif'
    c.fillText('杉  並',20,43)
    c.font='bold 72px sans-serif'
    c.fillText('07',23,130)
  }),
  'koenji-local':drawing(768,260,c=>{
    c.fillStyle='#eff4ed'
    c.fillRect(0,0,768,260)
    c.fillStyle='#242729'
    c.font='bold 92px sans-serif'
    c.fillText('高 円 寺',208,94)
    c.fillStyle='#3c9339'
    c.fillRect(0,115,768,46)
    c.fillStyle='#ffcc24'
    c.fillRect(349,115,72,46)
    c.fillStyle='#292b28'
    c.font='bold 60px Arial'
    c.fillText('Kōenji',286,226)
  }),
  'local-line':drawing(1088,350,c=>{
    c.fillStyle='#eee8dc'
    c.fillRect(0,0,1088,350)
    c.fillStyle='#323939'
    c.fillRect(0,0,268,350)
    c.fillStyle='#f9ca13'
    c.fillRect(268,0,55,350)
    c.fillStyle='white'
    c.font='bold 324px Arial'
    c.fillText('2',46,291)
    c.fillStyle='#262823'
    c.font='bold 98px "Yu Gothic",sans-serif'
    c.fillText('中央・総武線',374,139)
    c.font='bold 65px "Yu Gothic",sans-serif'
    c.fillText('中野・新宿・千葉方面',371,268)
  }),
  'name-west':stationName(true),
  'name-east':stationName(false),
  'line-to-tachikawa':destination(true),
  'line-to-tokyo':destination(false),
  'departures-to-tachikawa':departure(true),
  'departures-to-tokyo':departure(false),
  'way-out':drawing(1280, 357, c => {
    rect(c, '#ffda13', 0, 0, 1280, 357)
    rect(c, ink, 37, 37, 275, 275, 24)
    txt(c, '↓', 174, 152, 249, '#ffda13')
    txt(c, '出口', 563, 116, 134)
    txt(c, 'Exit', 562, 253, 83)
    rect(c, ink, 786, 38, 5, 277)
    txt(c, '北口 ・ 南口', 1028, 124, 61)
    txt(c, 'North / South', 1028, 226, 52)
    txt(c, '改札・のりかえ', 1028, 291, 38)
  }),
  'column-name':drawing(192, 1024, c => {
    rect(c, white, 0, 0, 192, 1024)
    rect(c, orange, 0, 0, 192, 84)
    number(c, '07', 96, 189, 153)
    ;[...'こうえんじ'].forEach((char,i) => txt(c, char, 96, 358+118*i, 112))
    rect(c, '#43972c', 0, 901, 192, 123)
    txt(c, '高円寺', 96, 941, 47, white)
    txt(c, 'Kōenji', 96, 992, 35, white)
  }),
  'emergency-stop':drawing(400, 257, c => {
    rect(c, white, 0, 0, 400, 257)
    rect(c, '#d4060b', 8, 8, 384, 156)
    txt(c, 'ＳＴＯＰ', 200, 86, 85, white)
    txt(c, '非常停止ボタン', 200, 197, 45)
    txt(c, 'EMERGENCY STOP BUTTON', 200, 237, 23)
  }),
  'clock-dial':drawing(512, 512, c => {
    c.beginPath()
    c.arc(256, 256, 255, 0, Math.PI * 2)
    c.fillStyle = '#ade8b3'
    c.fill()
    c.translate(256,256)
    for (let i = 0; i < 60; i++) {
      rect(c, ink,-3,-250, i%5 === 0 ? 11 : 5, i%5 === 0 ? 35 : 10)
      c.rotate(Math.PI/30)
    }
    for (let i = 1; i <= 12; i++) {
      txt(c,String(i), 175*Math.sin(i*Math.PI/6), -175*Math.cos(i*Math.PI/6), 54)
    }
    txt(c, 'TOKYO', 0, -100, 20)
  }),
  'signal-numbers':drawing(192 * signalNumbers.length, 156, ctx => {
    ctx.fillStyle = '#21231f'
    ctx.fillRect(0, 0, 192 * signalNumbers.length, 156)
    ctx.fillStyle = '#e5e3d3'
    ctx.font = 'bold 112px Arial'
    ctx.textAlign = 'center'
    signalNumbers.forEach((number, i) => ctx.fillText(String(number), 96 + 192 * i, 120))
  }),
}
