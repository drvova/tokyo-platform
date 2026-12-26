import * as T from 'three'

// These impossible return tickets are only visible between the two wave fronts.
export function print() {
  const sheet=document.createElement('canvas')
  sheet.width=640
  sheet.height=320
  const c=sheet.getContext('2d')!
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
  const texture=new T.CanvasTexture(sheet)
  texture.colorSpace=T.SRGBColorSpace
  texture.anisotropy=4
  return texture
}
