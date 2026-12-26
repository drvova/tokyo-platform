import { blank, drawing, random, type Page, type Painter, type Pictures, type Random } from './canvas'

// The front of each bay occupies one atlas tile. Glass, mullions and the
// surrounding tiled wall share UVs between the albedo, ORM and light maps.
const walls = [
  '#c6b9a8', '#b0afa7', '#927965', '#d6d1c7',
  '#814f42', '#bdbdb2', '#8c9592', '#d2bf9f',
]

function rect(c: Page, color: string | CanvasGradient, x: number, y: number, w: number, h: number) {
  c.fillStyle = color
  c.fillRect(x, y, w, h)
}

function wall(c: Page, rand: Random, style: number) {
  const tile = [13, 32, 9, 64, 9, 16, 32, 8][style]
  const height = [6, 24, 6, 64, 6, 16, 32, 7][style]
  rect(c, walls[style], 0, 0, 256, 256)
  for (let j = 0; j < 256; j += height) {
    rect(c, '#2422224b', 0, j, 256, 1)
    rect(c, '#ffffff35', 0, j + 1, 256, 1)
    for (let i = style === 4 && j % 12 ? -tile / 2 : 0; i < 256; i += tile) {
      rect(c, '#21191b3f', i, j, 1, height)
      c.globalAlpha = rand() * .052
      rect(c, rand() < .52 ? 'black' : 'white', i + 1, j, tile - 1, height)
      c.globalAlpha = 1
    }
  }
  const runoff = c.createLinearGradient(0, 0, 0, 256)
  runoff.addColorStop(0, '#140f0c8f')
  runoff.addColorStop(.19, '#120f0c09')
  runoff.addColorStop(.76, '#180d0b00')
  runoff.addColorStop(1, '#25130031')
  rect(c, runoff, 0, 0, 256, 256)
  for (let i = 0; i < 45; i++) {
    const x = rand() * 256
    const h = rand() ** 3 * 102
    const stain = c.createLinearGradient(x, 0, x, h)
    stain.addColorStop(0, '#27201542')
    stain.addColorStop(1, '#261b1300')
    rect(c, stain, x, 0, rand() * 12 + 1, h)
  }
}

function room(c: Page, orm: Page, light: Page, rand: Random, style: number, variant: number) {
  if (variant === 7) return
  const service = variant === 6
  const office = style === 1 || style === 3 || style === 6
  const x = service ? 84 : office ? 1 : 39
  const y = service ? 60 : office ? 37 : 42
  const w = 256 - 2 * x
  const h = service ? 62 : office ? 145 : style === 4 ? 132 : 184
  const alu = style === 2 || style === 4 ? '#705646' : '#969996'
  const count = service || !office ? 2 : 3
  const span = (w - 6) / count
  const on = !service && rand() < .14
  const shade = Math.floor(rand() * 7)
  const sky = c.createLinearGradient(0, y, 0, y + h)
  sky.addColorStop(0, '#39474e')
  sky.addColorStop(.42, on ? '#af8966' : '#6a7b7e')
  sky.addColorStop(.46, on ? '#907651' : '#5a6769')
  sky.addColorStop(1, on ? '#66513b' : '#232b2f')
  rect(c, '#33251c36', x - 1, y + h + 2, w + 2, 10)
  rect(c, '#322820', x - 1, y - 1, w + 2, h + 4)
  rect(c, alu, x + 1, y + 1, w - 2, h)
  rect(c, '#161919', x + 2, y + 2, w - 4, h - 4)
  for (let k = 0; k < count; k++) {
    const a = x + 5 + span * k
    const width = span - 4
    rect(c, sky, a, y + 4, width, h - 9)
    rect(orm, '#ff3474', a, y + 4, width, h - 9)
    if (on) rect(light, '#b37239', a, y + 4, width, h - 9)
    if (shade < 4 && !service) {
      const drop = (shade === 0 ? rand() * .75 : .9) * (h - 9)
      rect(c, on ? '#ebd9b67d' : '#b7b3ac78', a, y + 4, width, drop)
      if (office) {
        for (let r = 0; r < drop; r += 3) rect(c, '#181b184d', a, y + 4 + r, width, .85)
      } else {
        for (let r = 0; r < width; r += 5) {
          rect(c, rand() < .42 ? '#151c1942' : '#eee8e22e', a + r, y + 4, rand() * 4, drop)
        }
      }
    }
    // Irregular roofline reflected in the lower part of the glass
    for (let i = 0; i < width; i += 14) {
      const rise = (.14 + rand() * .28) * (h - 9)
      rect(c, '#16212444', a + i, y + h - 5 - rise, Math.min(14, width - i), rise)
    }
    if (on && office) rect(light, '#fff5de', a + 4, y + 17, width - 8, 3)
    rect(c, alu, a - 4, y + 3, 3, h - 6)
    rect(c, '#d4d2c6', a - 3, y + 3, 1, h - 6)
    rect(c, '#1118176c', a, y + 3, 2, h - 7)
  }
  if (!service && style !== 3) {
    const cut = y + h * (office ? .22 : .63)
    rect(c, '#1b1c1d', x, cut, w, 4)
    rect(c, alu, x, cut, w, 2.7)
  }
  if (variant === 5 && !office) {
    rect(c, '#665f58', x + 3, y + 3, w - 6, h - 6)
    for (let i = 4; i < h - 3; i += 5) rect(c, '#c3b9a8', x + 3, y + i, w - 6, 3)
    rect(orm, '#ffae32', x + 3, y + 3, w - 6, h - 6)
    rect(light, '#000000', x + 3, y + 3, w - 6, h - 6)
  }
  rect(c, '#1016166e', x + 3, y + 2, w - 6, 6)
  rect(c, '#cecfc7', x - 2, y + h - 1, w + 4, 2)
  for (const corner of [x, x + w - 4]) {
    const stain = c.createLinearGradient(0, y + h + 3, 0, 256)
    stain.addColorStop(0, '#291f1588')
    stain.addColorStop(1, '#291f1500')
    rect(c, stain, corner, y + h + 3, 4, 256 - y - h)
  }
}

// All three share one generator, so 'facades' keeps the others for their turn.
const others = new Map<string, HTMLCanvasElement>()
function windows() {
  const rand = random(322)
  const c = blank(2048, 2048)
  const orm = blank(1024, 1024)
  const light = blank(1024, 1024)
  rect(orm, '#ffdf08', 0, 0, 1024, 1024)
  rect(light, '#000000', 0, 0, 1024, 1024)
  orm.scale(.5, .5)
  light.scale(.5, .5)
  for (let style = 0; style < walls.length; style++) {
    for (let variant = 0; variant < 8; variant++) {
      for (const ctx of [c, orm, light]) {
        ctx.save()
        ctx.translate(variant * 256, style * 256)
        ctx.beginPath()
        ctx.rect(0, 0, 256, 256)
        ctx.clip()
      }
      wall(c, rand, style)
      room(c, orm, light, rand, style, variant)
      for (const ctx of [c, orm, light]) ctx.restore()
    }
  }
  others.set('facade-surfaces', orm.canvas)
  others.set('facade-lights', light.canvas)
  return c.canvas
}

function other(name: string) {
  const canvas = others.get(name)!
  others.delete(name)
  return canvas
}

const hoardings = [
  ['中央ゼミ', '受験と進学の個別指導', '高円寺校', '#00589d', '#ffffff'],
  ['お部屋探し', '高 円 寺 不 動 産', '賃 貸', '#087768', '#fbf6d9'],
  ['富士薬局', 'くすり ・ 化粧品', '処方せん', '#fcf6e6', '#ae181c'],
  ['高円寺歯科', '土曜・日曜診療', '駅 徒歩１分', '#f4f6f3', '#18538f'],
  ['カラオケ', '歌のひろば', '２４時間', '#a00e19', '#f9f3e5'],
  ['珈琲 茶房', 'C O F F E E    &    T E A', '喫 茶', '#443024', '#f8e6ca'],
  ['杉並信用金庫', 'S U G I N A M I   B A N K', '高円寺支店', '#f7f5ea', '#175182'],
  ['北口商店街', 'お買物は地元で', '純 情', '#c03821', '#ffefce'],
  ['魚市場', '産地直送・旬の肴', '大 衆 酒 場', '#f1e8cd', '#24252b'],
  ['個別指導塾', '小学生・中学生・高校生', '無料体験', '#214d80', '#ffffed'],
  ['古着倉庫', 'USED CLOTHING', '高円寺店', '#d7aa39', '#20252a'],
  ['東京ホーム', 'あなたの住まいを考える', '売 買', '#ffefe1', '#077278'],
]

function boards() {
  const ctx = blank(2048, 1536)
  hoardings.forEach(([name, copy, badge, bg, fg], index) => {
    ctx.save()
    ctx.translate(index % 2 * 1024, Math.floor(index / 2) * 256)
    rect(ctx, bg, 0, 0, 1024, 256)
    ctx.textAlign = 'center'
    if ([2, 3, 6].includes(index)) {
      if (index === 6) {
        ctx.strokeStyle = fg
        ctx.lineWidth = 20
        for (const x of [112, 180]) {
          ctx.beginPath()
          ctx.arc(x, 125, 61, 0, 2 * Math.PI)
          ctx.stroke()
        }
      } else {
        rect(ctx, fg, 102, 32, 71, 189)
        rect(ctx, fg, 42, 91, 191, 71)
      }
      ctx.fillStyle = fg
      ctx.font = '900 144px "Yu Gothic", Meiryo, sans-serif'
      ctx.fillText(name, 635, 154, 676)
      ctx.font = 'bold 44px "Yu Gothic", Meiryo, sans-serif'
      ctx.fillText(copy + '    ' + badge, 635, 219, 670)
    } else if ([5, 7, 8, 10].includes(index)) {
      ctx.strokeStyle = fg
      ctx.lineWidth = 3
      ctx.strokeRect(17, 15, 990, 226)
      ctx.fillStyle = fg
      ctx.font = 'bold 137px "Yu Mincho", serif'
      ctx.fillText(name, 512, 156, 880)
      ctx.font = '38px "Yu Mincho", serif'
      ctx.fillText(copy + '    /    ' + badge, 512, 217, 840)
    } else {
      rect(ctx, fg, 741, 36, 251, 165)
      ctx.fillStyle = fg
      ctx.font = '900 157px "Yu Gothic", Meiryo, sans-serif'
      ctx.fillText(name, 378, 158, 675)
      ctx.font = 'bold 43px "Yu Gothic", Meiryo, sans-serif'
      ctx.fillText(copy, 378, 225, 640)
      ctx.fillStyle = bg
      ctx.font = 'bold 62px "Yu Gothic", Meiryo, sans-serif'
      ctx.fillText(badge, 866, 139, 233)
    }
    for (let i = 0; i < 1024; i += 256) {
      rect(ctx, '#18121630', i, 0, 2, 256)
      rect(ctx, '#ffffff42', i + 2, 0, 2, 256)
    }
    const fade = ctx.createLinearGradient(0, 0, 0, 256)
    fade.addColorStop(0, '#25100045')
    fade.addColorStop(.09, '#25100000')
    fade.addColorStop(.84, '#25100000')
    fade.addColorStop(1, '#2510001a')
    rect(ctx, fade, 0, 0, 1024, 256)
    ctx.restore()
  })
  return ctx.canvas
}

function projectingSigns() {
  const ctx = blank(1536, 512)
  hoardings.forEach(([name, , badge, bg, fg], index) => {
    ctx.save()
    ctx.translate(index * 128, 0)
    rect(ctx, bg, 0, 0, 128, 512)
    rect(ctx, fg, 5, 5, 118, 70)
    ctx.textAlign = 'center'
    ctx.fillStyle = bg
    ctx.font = 'bold 30px "Yu Gothic", Meiryo, sans-serif'
    ctx.fillText(badge, 64, 51, 109)
    ctx.fillStyle = fg
    const chars = Array.from(name.replace(' ', ''))
    const step = 413 / chars.length
    ctx.font = `bold ${Math.min(98, step)}px "Yu Gothic", Meiryo, sans-serif`
    chars.forEach((letter, i) => ctx.fillText(letter, 64, 77 + (i + .86) * step))
    ctx.restore()
  })
  return ctx.canvas
}

// A whole building.
const highRise = (style: number): Painter => rand => {
  const ctx = blank(768, 1024)
  const c = ctx.canvas
  ctx.fillStyle = walls[style]
  ctx.fillRect(0, 0, c.width, c.height)
  const cols = style === 6 ? 12 : 6
  const spacing = c.width / cols
  const inset = style === 4 ? 22 : style === 6 ? 2 : 12
  for (let i = 0; i < 12; i++) {
    const y = Math.floor(i * 1024 / 12)
    for (let j = 0; j < cols; j++) {
      const x = j * spacing
      const tone = 44 + rand() * 78
      ctx.fillStyle = rand() < .06 ? '#ce9e62' : `rgb(${tone},${tone + 12},${tone + 17})`
      ctx.fillRect(x + inset, y + 8, spacing - 2 * inset, 59)
      ctx.fillStyle = '#121f239b'
      ctx.fillRect(x + inset, y + 8, spacing - 2 * inset, 6)
      ctx.fillStyle = '#ccccbe'
      ctx.fillRect(x + spacing / 2 - 2, y + 8, 3, 59)
    }
    ctx.fillStyle = '#0b0d1055'
    ctx.fillRect(0, y, 768, style === 4 ? 20 : 5)
    ctx.fillStyle = '#f0efdb'
    ctx.fillRect(0, y - 5, 768, 4)
  }
  return c
}

// Branchlets drawn at several depths in each crown. Each twig forks into
// smaller clusters so the outlines remain irregular against a bright sky.
function crown(rand: Random) {
  const c = blank(512, 512)
  const colors = ['#72833a', '#51672d', '#44572a', '#687e38', '#8e9241', '#39472b']
  function fork(x: number, y: number, length: number, angle: number, level: number) {
    const endX = x + Math.sin(angle) * length
    const endY = y - Math.cos(angle) * length
    c.beginPath()
    c.strokeStyle = '#423927'
    c.lineWidth = level * 1.3
    c.moveTo(x, y)
    c.lineTo(endX, endY)
    c.stroke()
    if (level > 1) {
      for (const dir of [-1, 0, 1]) fork(endX, endY, length * .64, angle + (dir + rand() - .5) * .7, level - 1)
      return
    }
    for (let i = 0; i < 83; i++) {
      const radius = Math.sqrt(rand()) * 62
      const a = rand() * Math.PI * 2
      c.fillStyle = colors[Math.floor(rand() * colors.length)]
      c.beginPath()
      c.ellipse(endX + radius * Math.sin(a), endY + radius * Math.cos(a),
        1 + rand() * 4, 4 + rand() * 8, rand() * Math.PI, 0, Math.PI * 2)
      c.fill()
    }
  }
  for (const dir of [-1, 0, 1]) fork(256, 443, 118, dir * .55, 4)
  return c.canvas
}

const letters = (text: string, color: string) => drawing(1024, 224, c => {
    c.font = '900 200px "Yu Mincho", "Meiryo", serif'
    c.textAlign = 'center'
    c.textBaseline = 'middle'
    const dx = 1024 / text.length
    for (let i = 0; i < text.length; i++) {
      c.fillStyle = '#564739'
      c.fillText(text[i], dx * (i + .5) + 6, 135, dx * .9)
      c.fillStyle = color
      c.fillText(text[i], dx * (i + .5), 119, dx * .9)
    }
  })

export const pictures:Pictures={
  'facades':windows,
  'facade-surfaces':()=>other('facade-surfaces'),
  'facade-lights':()=>other('facade-lights'),
  'billboards':boards,
  'projecting-signs':projectingSigns,
  'high-rise-1':highRise(1),
  'high-rise-4':highRise(4),
  'high-rise-5':highRise(5),
  'high-rise-6':highRise(6),
  'air-conditioner':drawing(240, 164, c => {
    c.fillStyle = '#bcbaaf'
    c.fillRect(0, 0, 240, 164)
    c.fillStyle = '#464742'
    c.beginPath()
    c.arc(86, 82, 76, 0, Math.PI * 2)
    c.fill()
    c.strokeStyle = '#adaea3'
    c.lineWidth = 2
    for (let i = 8; i < 80; i += 6) {
      c.beginPath()
      c.arc(86, 82, i, 0, 2 * Math.PI)
      c.stroke()
    }
    c.fillStyle = '#727573'
    c.fillRect(174, 0, 2, 164)
    c.fillStyle = '#467793'
    c.fillRect(190, 20, 40, 8)
    c.fillStyle = '#efe6cf'
    c.fillRect(190, 34, 40, 22)
  }),
  'tree-crown':crown,
  'viaduct-notice':drawing(256, 128, c => {
    c.fillStyle = '#d7d4c0'
    c.fillRect(0, 0, 256, 128)
    c.fillStyle = '#292624'
    c.font = '800 101px sans-serif'
    c.fillText('1 5', 81, 96)
    c.fillRect(14, 22, 17, 81)
    c.fillRect(41, 22, 11, 81)
  }),
  'arch-koenji':letters('高円寺', '#cb501f'),
  'arch-junjo':letters('純情商店街', '#0085a8'),
}
