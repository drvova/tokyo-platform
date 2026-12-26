struct Params { width: u32, height: u32, blocksX: u32, _pad: u32 };
@group(0) @binding(0) var<storage, read> blocks: array<vec4<u32>>;
@group(0) @binding(1) var outTex: texture_storage_2d<rgba8unorm, write>;
@group(0) @binding(2) var<uniform> p: Params;

// 2-subset partition table (64 entries, 16 bits each: 1 bit per texel)
const PART2 = array<u32, 64>(
  0xccccu, 0x8888u, 0xeeeeu, 0xecc8u, 0xc880u, 0xfeecu, 0xfec8u, 0xec80u,
  0xc800u, 0xffecu, 0xfe80u, 0xe800u, 0xffe8u, 0xff00u, 0xfff0u, 0xf000u,
  0xf710u, 0x008eu, 0x7100u, 0x08ceu, 0x008cu, 0x7310u, 0x3100u, 0x8cceu,
  0x088cu, 0x3110u, 0x6666u, 0x366cu, 0x17e8u, 0x0ff0u, 0x718eu, 0x399cu,
  0xaaaau, 0xf0f0u, 0x5a5au, 0x33ccu, 0x3c3cu, 0x55aau, 0x9696u, 0xa55au,
  0x73ceu, 0x13c8u, 0x324cu, 0x3bdcu, 0x6996u, 0xc33cu, 0x9966u, 0x0660u,
  0x0272u, 0x04e4u, 0x4e40u, 0x2720u, 0xc936u, 0x936cu, 0x39c6u, 0x639cu,
  0x9336u, 0x9cc6u, 0x817eu, 0xe718u, 0xccf0u, 0x0fccu, 0x7744u, 0xee22u
);

// 3-subset partition table (64 entries, 32 bits each: 2 bits per texel)
const PART3 = array<u32, 64>(
  0xaa685050u, 0x6a5a5040u, 0x5a5a4200u, 0x5450a0a8u, 0xa5a50000u, 0xa0a05050u, 0x5555a0a0u, 0x5a5a5050u,
  0xaa550000u, 0xaa555500u, 0xaaaa5500u, 0x90909090u, 0x94949494u, 0xa4a4a4a4u, 0xa9a59450u, 0x2a0a4250u,
  0xa5945040u, 0x0a425054u, 0xa5a5a500u, 0x55a0a0a0u, 0xa8a85454u, 0x6a6a4040u, 0xa4a45000u, 0x1a1a0500u,
  0x0050a4a4u, 0xaaa59090u, 0x14696914u, 0x69691400u, 0xa08585a0u, 0xaa821414u, 0x50a4a450u, 0x6a5a0200u,
  0xa9a58000u, 0x5090a0a8u, 0xa8a09050u, 0x24242424u, 0x00aa5500u, 0x24924924u, 0x24499224u, 0x50a50a50u,
  0x500aa550u, 0xaaaa4444u, 0x66660000u, 0xa5a0a5a0u, 0x50a050a0u, 0x69286928u, 0x44aaaa44u, 0x66666600u,
  0xaa444444u, 0x54a854a8u, 0x95809580u, 0x96969600u, 0xa85454a8u, 0x80959580u, 0xaa141414u, 0x96960000u,
  0xaaaa1414u, 0xa05050a0u, 0xa0a5a5a0u, 0x96000000u, 0x40804080u, 0xa9a8a9a8u, 0xaaaaaa44u, 0x2a4a5254u
);

const ANCHOR2 = array<u32, 64>(
  15u,15u,15u,15u,15u,15u,15u,15u,15u,15u,15u,15u,15u,15u,15u,15u,
  15u, 2u, 8u, 2u, 2u, 8u, 8u,15u, 2u, 8u, 2u, 2u, 8u, 8u, 2u, 2u,
  15u,15u, 6u, 8u, 2u, 8u,15u,15u, 2u, 8u, 2u, 2u, 2u,15u,15u, 6u,
   6u, 2u, 6u, 8u,15u,15u, 2u, 2u,15u,15u,15u,15u,15u, 2u, 2u,15u
);

const ANCHOR3A = array<u32, 64>(
   3u, 3u,15u,15u, 8u, 3u,15u,15u, 8u, 8u, 6u, 6u, 6u, 5u, 3u, 3u,
   3u, 3u, 8u,15u, 3u, 3u, 6u,10u, 5u, 8u, 8u, 6u, 8u, 5u,15u,15u,
   8u,15u, 3u, 5u, 6u,10u, 8u,15u,15u, 3u,15u, 5u,15u,15u,15u,15u,
   3u,15u, 5u, 5u, 5u, 8u, 5u,10u, 5u,10u, 8u,13u,15u,12u, 3u, 3u
);

const ANCHOR3B = array<u32, 64>(
  15u, 8u, 8u, 3u,15u,15u, 3u, 8u,15u,15u,15u,15u,15u,15u,15u, 8u,
  15u, 8u,15u, 3u,15u, 8u,15u, 8u, 3u,15u, 6u,10u,15u,15u,10u, 8u,
  15u, 3u,15u,10u,10u, 8u, 9u,10u, 6u,15u, 8u,15u, 3u, 6u, 6u, 8u,
  15u, 3u,15u,15u,15u,15u,15u,15u,15u,15u,15u,15u, 3u,15u,15u, 8u
);

const W2 = array<u32, 4>(0u, 21u, 43u, 64u);
const W3 = array<u32, 8>(0u, 9u, 18u, 27u, 37u, 46u, 55u, 64u);
const W4 = array<u32, 16>(0u, 4u, 9u, 13u, 17u, 21u, 26u, 30u, 34u, 38u, 43u, 47u, 51u, 55u, 60u, 64u);

fn readBits(b: vec4<u32>, pos: u32, count: u32) -> u32 {
  if (count == 0u) { return 0u; }
  let wIdx = pos >> 5u;
  let bit = pos & 31u;
  let mask = (1u << count) - 1u;
  let lo = select(select(b.x, b.y, wIdx == 1u), select(b.z, b.w, wIdx == 3u), wIdx >= 2u);
  if (bit + count <= 32u) {
    return (lo >> bit) & mask;
  }
  let hiIdx = wIdx + 1u;
  let hi = select(select(b.x, b.y, hiIdx == 1u), select(b.z, b.w, hiIdx == 3u), hiIdx >= 2u);
  return ((lo >> bit) | (hi << (32u - bit))) & mask;
}

fn unquant(v: u32, bits: u32) -> u32 {
  let s = v << (8u - bits);
  return s | (s >> bits);
}

fn interp(e0: u32, e1: u32, w: u32) -> u32 {
  return ((64u - w) * e0 + w * e1 + 32u) >> 6u;
}

fn weightFor(idx: u32, bits: u32) -> u32 {
  if (bits == 2u) { return W2[idx]; }
  if (bits == 3u) { return W3[idx]; }
  return W4[idx];
}

fn indexBitOffset(texel: u32, bits: u32, a1: u32, a2: u32) -> u32 {
  var o = texel * bits;
  if (texel > 0u) { o -= 1u; }
  if (a1 < 16u && texel > a1) { o -= 1u; }
  if (a2 < 16u && texel > a2) { o -= 1u; }
  return o;
}

@compute @workgroup_size(8, 8, 1)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
  if (gid.x >= p.width || gid.y >= p.height) { return; }
  let bx = gid.x >> 2u;
  let by = gid.y >> 2u;
  let b = blocks[by * p.blocksX + bx];
  let texel = ((gid.y & 3u) << 2u) | (gid.x & 3u);

  let modeByte = b.x & 0xffu;
  if (modeByte == 0u) {
    textureStore(outTex, vec2<i32>(gid.xy), vec4<f32>(0.0));
    return;
  }
  let mode = countTrailingZeros(modeByte);
  var pos = mode + 1u;

  var ns = 1u; var pb = 0u; var rb = 0u; var isb = 0u;
  var cb = 0u; var ab = 0u; var epb = 0u; var spb = 0u;
  var ib = 0u; var ib2 = 0u;
  if (mode == 0u) { ns = 3u; pb = 4u; cb = 4u; epb = 1u; ib = 3u; }
  else if (mode == 1u) { ns = 2u; pb = 6u; cb = 6u; spb = 1u; ib = 3u; }
  else if (mode == 2u) { ns = 3u; pb = 6u; cb = 5u; ib = 2u; }
  else if (mode == 3u) { ns = 2u; pb = 6u; cb = 7u; epb = 1u; ib = 2u; }
  else if (mode == 4u) { ns = 1u; rb = 2u; isb = 1u; cb = 5u; ab = 6u; ib = 2u; ib2 = 3u; }
  else if (mode == 5u) { ns = 1u; rb = 2u; cb = 7u; ab = 8u; ib = 2u; ib2 = 2u; }
  else if (mode == 6u) { ns = 1u; cb = 7u; ab = 7u; epb = 1u; ib = 4u; }
  else { ns = 2u; pb = 6u; cb = 5u; ab = 5u; epb = 1u; ib = 2u; }

  let part = readBits(b, pos, pb); pos += pb;
  let rot = readBits(b, pos, rb); pos += rb;
  let idxSel = readBits(b, pos, isb); pos += isb;

  var subset = 0u;
  var a1 = 16u;
  var a2 = 16u;
  if (ns == 2u) {
    subset = (PART2[part] >> texel) & 1u;
    a1 = ANCHOR2[part];
  } else if (ns == 3u) {
    subset = (PART3[part] >> (texel * 2u)) & 3u;
    a1 = ANCHOR3A[part];
    a2 = ANCHOR3B[part];
  }

  let nEp = ns * 2u;
  let rBase = pos;
  let gBase = rBase + nEp * cb;
  let bBase = gBase + nEp * cb;
  let aBase = bBase + nEp * cb;
  let pBase = aBase + nEp * ab;
  let pCount = epb * nEp + spb * ns;
  let idxBase = pBase + pCount;

  let e0i = subset * 2u;
  let e1i = e0i + 1u;

  var r0 = readBits(b, rBase + e0i * cb, cb);
  var r1 = readBits(b, rBase + e1i * cb, cb);
  var g0 = readBits(b, gBase + e0i * cb, cb);
  var g1 = readBits(b, gBase + e1i * cb, cb);
  var b0 = readBits(b, bBase + e0i * cb, cb);
  var b1 = readBits(b, bBase + e1i * cb, cb);
  var a0 = 255u;
  var a1v = 255u;
  if (ab > 0u) {
    a0 = readBits(b, aBase + e0i * ab, ab);
    a1v = readBits(b, aBase + e1i * ab, ab);
  }

  let cbEff = cb + epb + spb;
  let abEff = ab + epb;
  if (epb == 1u) {
    let p0 = readBits(b, pBase + e0i, 1u);
    let p1 = readBits(b, pBase + e1i, 1u);
    r0 = (r0 << 1u) | p0; r1 = (r1 << 1u) | p1;
    g0 = (g0 << 1u) | p0; g1 = (g1 << 1u) | p1;
    b0 = (b0 << 1u) | p0; b1 = (b1 << 1u) | p1;
    if (ab > 0u) { a0 = (a0 << 1u) | p0; a1v = (a1v << 1u) | p1; }
  } else if (spb == 1u) {
    let ps = readBits(b, pBase + subset, 1u);
    r0 = (r0 << 1u) | ps; r1 = (r1 << 1u) | ps;
    g0 = (g0 << 1u) | ps; g1 = (g1 << 1u) | ps;
    b0 = (b0 << 1u) | ps; b1 = (b1 << 1u) | ps;
  }

  r0 = unquant(r0, cbEff); r1 = unquant(r1, cbEff);
  g0 = unquant(g0, cbEff); g1 = unquant(g1, cbEff);
  b0 = unquant(b0, cbEff); b1 = unquant(b1, cbEff);
  if (ab > 0u) {
    a0 = unquant(a0, abEff); a1v = unquant(a1v, abEff);
  }

  let isAnchor = (texel == 0u) || (texel == a1) || (texel == a2);
  let i1Bits = select(ib, ib - 1u, isAnchor);
  let i1Pos = idxBase + indexBitOffset(texel, ib, a1, a2);
  let idx1 = readBits(b, i1Pos, i1Bits);
  let w1 = weightFor(idx1, ib);

  var wC = w1;
  var wA = w1;
  if (ib2 > 0u) {
    let idx2Base = idxBase + 16u * ib - 1u;
    let i2Bits = select(ib2, ib2 - 1u, texel == 0u);
    let i2Pos = idx2Base + select(texel * ib2 - 1u, 0u, texel == 0u);
    let idx2 = readBits(b, i2Pos, i2Bits);
    let w2 = weightFor(idx2, ib2);
    if (idxSel == 1u) {
      wC = w2;
      wA = w1;
    } else {
      wC = w1;
      wA = w2;
    }
  }

  var R = interp(r0, r1, wC);
  var G = interp(g0, g1, wC);
  var B = interp(b0, b1, wC);
  var A = select(255u, interp(a0, a1v, wA), ab > 0u);

  if (rot == 1u) { let tmp = A; A = R; R = tmp; }
  else if (rot == 2u) { let tmp = A; A = G; G = tmp; }
  else if (rot == 3u) { let tmp = A; A = B; B = tmp; }

  textureStore(outTex, vec2<i32>(gid.xy), vec4<f32>(f32(R), f32(G), f32(B), f32(A)) / 255.0);
}
