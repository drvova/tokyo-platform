import { drawing, rect, txt, type Pictures } from './canvas'

const carNumber=(car:number)=>drawing(128,128,c=>{
    rect(c,'#383f42',0,0,128,128)
    txt(c,String(car),64,66,95,'#fffff8')
  })

export const pictures:Pictures={
  'train-destination':drawing(800,140,c=>{
    rect(c,'#0b1010',0,0,800,140)
    rect(c,'#ce4611',11,10,284,120)
    txt(c,'快 速',152,62,75,'white')
    txt(c,'Rapid',151,112,30,'white')
    txt(c,'東　京',550,58,85,'#fff2c9')
    txt(c,'Tokyo',544,114,38,'#ffedcc')
    for(let j=0;j<800;j+=4)rect(c,'#0403028c',j,0,1,140)
    for(let j=0;j<140;j+=4)rect(c,'#04030277',0,j,800,1)
  }),
  'train-notice':drawing(256,160,c=>{
    rect(c,'#fffaf2',0,0,256,160)
    rect(c,'#2c576d',0,0,256,60)
    txt(c,'優先席',128,33,47,'#fffaf2')
    txt(c,'Priority Seats',128,83,26)
    for (let i=0;i<4;i++){
      rect(c,'#245470',18+i*57,105,49,49,7)
      txt(c,'♿',42+i*57,132,31,'white')
    }
  }),
  'train-number':drawing(256,88,c=>{
    rect(c,'#111517',0,0,256,88)
    txt(c,'1718 T',128,45,62,'#fc7d32')
  }),
  ...Object.fromEntries(Array.from({length:12},(_,i)=>[`car-${i+1}`,carNumber(i+1)])),
  'wreck-badge':drawing(640, 118, (ctx, dice) => {
    ctx.fillStyle = '#242320'
    ctx.fillRect(0, 0, 640, 118)
    txt(ctx, 'クハ E233 - 27', 320, 58, 78, '#c3b692')
    for (let i = 0; i < 1772; i++) {
      ctx.fillStyle = i % 2 ? '#271d1b98' : '#73402279'
      ctx.fillRect(dice() * 640, dice() * 118, dice() ** 4 * 18, dice() * 9)
    }
  }),
}
