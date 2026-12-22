// Rebuild the Ruins cover car with Node, from this repo, using
// node scripts/assets/car_wreck.cjs
// One opaque, flat-shaded surface. Each hard face samples one clay palette cell.
// Keep the original bounds since the kit uses their ratios for placement.
'use strict'
const fs = require('node:fs')
const path = require('node:path')
const {deflateSync, crc32} = require('node:zlib')
const crypto = require('node:crypto')
const root = path.resolve(__dirname, '../..')
const target = 'assets/models/kit/car_wreck.glb'
const xyz = [], shades = []
const UP = [0,1,0], FRONT = [-1,0,0], BACK = [1,0,0]
const point = (a,b,t) => a.map((v,k) => v * (1-t) + b[k] * t)
const diff = (a,b) => a.map((v,k) => v - b[k])
const cross = (a,b) => a.map((_,k) => a[(k+1)%3]*b[(k+2)%3] - a[(k+2)%3]*b[(k+1)%3])
const dot = (a,b) => a.reduce((v,n,k) => v + n*b[k],0)
const unit = v => v.map(n => n / Math.hypot(...v))
const linear = h => h.match(/../g).map(d => {
  const x = parseInt(d,16) / 255
  return x < 0.04045 ? x/12.92 : ((x+0.055)/1.055)**2.4
})
function face(away, tint, a, b, c, ...tail) {
  const n = cross(diff(b,a),diff(c,a))
  if (Math.hypot(...n) > 1e-7) {
    xyz.push(...(dot(n,away) < 0 ? [a,c,b] : [a,b,c]))
    shades.push(tint)
  }
  if (tail.length) face(away, tint, a, c, ...tail)
}
const sienna = 'b96c53', brick = 'ce7545', umber = '986751', brown = '835440'
const clay = 'd8935c', roof = 'c08866', lip = 'e6ac7d', edge = 'b57a59'
const recess = '4c3730', joint = '593d35', ash = '765d52', trim = '8a7160'
const glass = '312729', pane = '392e30', tar = '292327', rubber = '4b3b37'

// Crumpled body. Car nose is -X, +Z is the near side in the Ruins barricade.
function block(center, half, top, side) {
  const [x,y,z] = center, [w,h,d] = half
  const p = [[x-w,y-h,z-d],[x+w,y-h,z-d],[x+w,y-h,z+d],[x-w,y-h,z+d]]
  const q = p.map(([u,v,k]) => [u,v+2*h,k])
  face(UP,top,...q)
  face([0,-1,0],recess,...p)
  for (let i=0;i<4;i++) {
    const j = (i+1)%4
    face(diff(p[i],center),side,p[i],p[j],q[j],q[i])
  }
}
block([0,0.51,0],[2.13,0.23,0.76],joint,brown)
block([-0.02,0.76,0],[2.13,0.085,0.89],umber,umber)
block([0,0.99,0],[1.16,0.15,0.70],glass,glass)
block([0.00,0.285,0],[0.92,0.085,0.886],brown,ash)
block([-2.14,0.39,-0.025],[0.116,0.095,0.922],trim,ash)
block([2.12,0.38,0.025],[0.136,0.105,0.92],trim,trim)

// Wheels are recessed dodecagons with a single dark iron centre.
function wheel(x, side) {
  const normal = [0,0,side]
  const at = (i,r,d) => [x + Math.cos(i*Math.PI/6)*r, 0.377 + Math.sin(i*Math.PI/6)*r, side*d]
  const rings = [[0.375,0.705],[0.377,0.911],[0.336,0.954],[0.206,0.954],
    [0.18,0.926],[0.138,0.934],[0.122,0.95],[0.0,0.95]]
  const colors = [tar, '685242',rubber,tar,ash,'b3795a','99664b']
  for(let i=0;i<12;i++){
    for(let k=0;k<colors.length;k++){
      const tangent = [Math.cos((i+0.5)*Math.PI/6),Math.sin((i+0.5)*Math.PI/6),0]
      face(k===0 ? tangent : normal,colors[k],at(i,...rings[k]),at(i+1,...rings[k]),
        at(i+1,...rings[k+1]),at(i,...rings[k+1]))
    }
  }
}

for (const s of [-1,1]) {
  const N = [0,0,s]
  const body = (c,depth,...points) => face(N,c,...points.map(([x,y]) => [x,y,depth*s]))
  for(const x of [-1.416,1.416]){
    wheel(x,s)
    const outer = [], inner = []
    for(let i=0;i<=6;i++){
      const a = i * Math.PI/6
      outer.push([x + Math.cos(a)*0.476,0.365 + Math.sin(a)*0.486])
      inner.push([x + Math.cos(a)*0.415,0.365 + Math.sin(a)*0.413])
    }
    for(let i=0;i<6;i++){
      const a = outer[i], b = outer[i+1]
      body(x<0 ? brown : umber,0.909,a,b,[b[0],0.932],[a[0],0.932])
      body(i%3===0 ? ash : edge,0.922,a,b,inner[i+1],inner[i])
      face(N,recess,...[inner[i],inner[i+1]].map(([u,v])=>[u,v,s*0.923]),
        ...[inner[i+1],inner[i]].map(([u,v])=>[u,v,s*0.818]))
    }
  }
  body(umber,0.907,[-2.15,0.93],[-1.892,0.93],[-1.892,0.36],[-2.15,0.395])
  body(brown,0.907,[2.135,0.93],[1.892,0.93],[1.892,0.36],[2.135,0.395])
  body(joint,0.908,[-0.94,0.317],[0.94,0.317],[0.94,0.95],[-0.94,0.95])
  body(sienna,0.917,[-0.918,0.362],[0.075,0.36],[0.04,0.93],[-0.917,0.93])
  body('ac6953',0.917,[0.099,0.36],[0.913,0.36],[0.923,0.93],[0.064,0.93])
  // Broad broken-edged areas of sun-baked paint.
  body(brick,0.919,[-0.9,0.44],[-0.32,0.45],[-0.09,0.612],[-0.29,0.80],[-0.78,0.75])
  body('d47540',0.920,[-0.9,0.67],[-0.53,0.48],[-0.2,0.61],[-0.44,0.74],[-0.86,0.73])
  body(umber,0.921,[-0.9,0.88],[-0.48,0.73],[-0.26,0.75],[-0.12,0.90])
  body(brown,0.921,[-0.91,0.41],[-0.56,0.405],[-0.74,0.53])
  body(brick,0.919,[0.13,0.43],[0.74,0.48],[0.84,0.58],[0.79,0.76],[0.5,0.82],[0.12,0.68])
  body(umber,0.921,[0.23,0.70],[0.55,0.73],[0.64,0.84],[0.3,0.83])
  body(brown,0.920,[0.64,0.46],[0.90,0.43],[0.90,0.66],[0.72,0.56])
  body(sienna,0.923,[1.44,0.89],[1.91,0.61],[2.094,0.62],[2.085,0.82])
  body(brick,0.923,[-2.09,0.53],[-1.84,0.61],[-1.53,0.861],[-2.13,0.82])
  body(trim,0.923,[-0.9,0.31],[0.91,0.31],[0.91,0.364],[-0.9,0.366])
  face([0,1,s],edge,[-2.15,0.91,s*0.91],[2.13,0.91,s*0.91],
    [2.13,0.99,s*0.811],[-2.15,0.976,s*0.81])
  body(umber,0.924,[-0.654,0.662],[-0.57,0.585],[-0.439,0.654],[-0.46,0.69])
  body(umber,0.924,[-0.42,0.491],[-0.27,0.459],[-0.23,0.52],[-0.35,0.528])
  body(clay,0.924,[0.48,0.589],[0.694,0.58],[0.77,0.71],[0.652,0.66])
  body(umber,0.924,[0.14,0.435],[0.27,0.458],[0.305,0.543],[0.215,0.511])
  // Door lips and a single opening, with no central pillar.
  body(lip,0.929,[-0.9,0.9],[0.9,0.9],[0.9,0.923],[-0.9,0.923])
  body(trim,0.928,[0.559,0.813],[0.804,0.813],[0.804,0.848],[0.562,0.848])
  const a = [-1.02,0.967,s*0.812], b = [1.32,0.974,s*0.812]
  const c = [1.00,1.581,s*0.739], d = [-0.71,1.556,s*0.74]
  const w = [-0.938,1.011,s*0.809], x = [1.117,1.017,s*0.809]
  const y = [0.893,1.498,s*0.738], z = [-0.639,1.488,s*0.738]
  face(N,umber,a,b,x,w)
  face(N,sienna,b,c,y,x)
  face(N,edge,c,d,z,y)
  face(N,clay,d,a,w,z)
  face(N,glass,w,x,y,z)
  face(N,pane,point(w,x,0.47),x,y,point(y,z,0.27))
}

function endplate(sign, x, low, high, width, tint) {
  face([sign,0,0],tint,[x,low,-width],[x,low,width],[x,high,width],[x,high,-width])
}
endplate(-1,-2.154,0.43,0.934,0.9,brown)
endplate(-1,-2.161,0.565,0.81,0.624,recess)
endplate(1,2.139,0.411,0.933,0.902,sienna)
for (const s of [-1,1]) {
  block([2.141,0.78,s*0.691],[0.019,0.062,0.173],umber,'662e23')
  block([-2.159,0.719,s*0.727],[0.016,0.086,0.131],ash,'544037')
}

// Windscreens, an empty engine bay and a lifted, folded bonnet.
face(FRONT,glass,[-1.02,0.967,-0.812],[-1.02,0.967,0.812],[-0.71,1.556,0.74],[-0.71,1.556,-0.74])
face(BACK,pane,[1.32,0.974,-0.812],[1.32,0.974,0.812],[1,1.581,0.739],[1,1.581,-0.739])
for (const s of [-1,1]) {
  face(FRONT,edge,[-1.03,0.967,s*0.813],[-1.03,0.967,s*0.73],[-0.716,1.556,s*0.68],[-0.716,1.556,s*0.744])
  face(BACK,edge,[1.33,0.974,s*0.816],[1.33,0.974,s*0.69],[1.007,1.581,s*0.644],[1.007,1.581,s*0.74])
}
face(UP,tar,[-2.15,0.951,-0.81],[-2.15,0.951,0.81],[-1.01,0.979,0.81],[-1.01,0.979,-0.81])
block([-1.66,0.97,-0.196],[0.31,0.098,0.342],recess,joint)
const bonnet = [[-1.008,0.997,-0.807],[-1.005,0.995,0.82],
  [-1.742,1.544,0.792],[-1.933,1.498,0.337],[-2.116,1.385,-0.266],[-2.104,1.36,-0.831]]
const fold = [-1.574,1.247,0.148]
for(let i=0;i<bonnet.length;i++){
  const a = bonnet[i], b = bonnet[(i+1)%bonnet.length]
  face(UP,[edge,roof,clay,brick,roof,sienna][i],a,b,fold)
  face(diff(a,fold),brown,a,b,diff(b,[0,0.053,0]),diff(a,[0,0.053,0]))
}
// Bare seams along the lifted lip.
for (let i=2;i<5;i++){
  const a = bonnet[i], b = bonnet[i+1]
  const u = point(a,fold,0.06), v = point(b,fold,0.09)
  u[1] += 0.006
  v[1] += 0.006
  face(UP,i===2 ? lip : clay,a,b,v,u)
}
face(UP,umber,[1.259,0.999,-0.812],[1.272,1.0,0.812],[2.14,0.985,0.82],[2.14,0.985,-0.82])
face(UP,roof,[1.32,1.009,-0.759],[1.32,1.009,0.756],[2.084,1.004,0.729],[2.096,1.005,-0.717])
face(UP,edge,[1.66,1.013,0.65],[1.964,1.009,0.14],[2.078,1.008,0.693])
// One collapsed, asymmetrical crown with a broken seam.
const rim = [[-0.752,1.609,-0.727],[-0.728,1.606,0.068],[-0.733,1.621,0.732],
  [0.063,1.63,0.748],[0.452,1.649,0.752],[1.008,1.636,0.731],
  [1.029,1.636,-0.101],[1.018,1.632,-0.74],[0.237,1.682,-0.758],[-0.353,1.577,-0.747]]
const inner = [[-0.42,1.58,-0.42],[-0.483,1.546,0.028],[-0.523,1.57,0.384],
  [-0.113,1.51,0.523],[0.39,1.566,0.458],[0.824,1.65,0.60],[0.714,1.62,-0.042],
  [0.792,1.579,-0.459],[0.269,1.677,-0.508],[-0.175,1.477,-0.388]]
const valley = [0.326,1.244,0.089]
for(let i=0;i<rim.length;i++){
  const j = (i+1)%rim.length, a = rim[i], b = rim[j]
  const u = inner[i], v = inner[j]
  face(UP,[edge,roof,roof,clay,roof,roof,edge,edge,sienna,roof][i],a,b,u)
  face(UP,[edge,roof,edge,edge,roof,sienna,roof,roof,umber,edge][i],u,b,v)
  if (i%2===0) {
    const chips = [point(a,b,0.09), point(a,u,0.33), point(a,b,0.48)]
    for (const p of chips) p[1] += 0.004
    face(UP, i===2 ? lip : edge,...chips)
  }
  face(UP,[umber,'89533d',roof,umber,edge,'b97952',umber,'855740',brown,'895c4a'][i],u,v,valley)
  face(diff(a,valley),i%3===0 ? lip : edge,a,b,[b[0],1.496,b[2]],[a[0],1.496,a[2]])
}

// Produce a glTF 2.0 binary, indexed per facet to preserve every hard normal.
const dims = [1,0.30528375506401062,0.4266144931316376]
const low = [-0.5,-0.1516633927822113,-0.21624267101287842]
const high = low.map((x,k)=>x+dims[k])
const min = low.map((_,k)=>Math.min(...xyz.map(p=>p[k])))
const max = high.map((_,k)=>Math.max(...xyz.map(p=>p[k])))
const scaled = xyz.map(p=>p.map((x,k)=>low[k]+dims[k]*(x-min[k])/(max[k]-min[k])))
// A 128px palette travels inside the GLB and works in both the game and the
// offline art library. Each colour has a 16px swatch and a generous gutter.
const palette = [...new Set(shades)]
if (palette.length > 64) throw Error('More than 64 paint swatches')
function u32(n) {
  const block = Buffer.alloc(4)
  block.writeUInt32BE(n)
  return block
}
function chunk(kind, content) {
  const part = Buffer.concat([Buffer.from(kind),content])
  return Buffer.concat([u32(content.length),part,u32(crc32(part))])
}
function paint() {
  const pixels = Buffer.alloc(128*(128*3+1))
  const swatches = palette.map(c=>Buffer.from(c,'hex'))
  for(let y=0;y<128;y++) for(let x=0;x<128;x++) {
    const cell = (y>>4)*8 + (x>>4)
    if(swatches[cell]) swatches[cell].copy(pixels,y*385+1+x*3)
  }
  return Buffer.concat([
    Buffer.from('89504e470d0a1a0a','hex'),
    chunk('IHDR',Buffer.concat([u32(128),u32(128),Buffer.from([8,2,0,0,0])])),
    chunk('IDAT',deflateSync(pixels,{level:9})),
    chunk('IEND',Buffer.alloc(0))
  ])
}
const positions = [], normals = [], texcoords = [], indices = []
const lookup = new Map()
for (let t=0;t<shades.length;t++) {
  const tri = scaled.slice(t*3,t*3+3)
  const n = unit(cross(diff(tri[1],tri[0]),diff(tri[2],tri[0])))
  for (const [j,p] of tri.entries()) {
    const cell = palette.indexOf(shades[t])
    const key = [...p,...n,cell,j].map(x=>x.toFixed(7)).join(',')
    if (!lookup.has(key)) {
      lookup.set(key,positions.length/3)
      positions.push(...p)
      normals.push(...n)
      texcoords.push(((cell%8) + (j===0 ? 0.42 : 0.56))/8,((cell>>3) + (j===1 ? 0.42 : 0.56))/8)
    }
    indices.push(lookup.get(key))
  }
}

const chunks = [], bufferViews = [], accessors = []
let offset = 0
function stream(values, type, width, opts={}) {
  const element = type === 'SCALAR'
  const view = element ? new Uint16Array(values) : new Float32Array(values)
  const bytes = Buffer.from(view.buffer)
  const pad = (4 - bytes.length % 4) % 4
  bufferViews.push({buffer:0, byteOffset:offset, byteLength:bytes.length, target:element ? 34963 : 34962})
  chunks.push(bytes,Buffer.alloc(pad))
  offset += bytes.length + pad
  accessors.push({bufferView:bufferViews.length-1,componentType:element?5123:5126,count:values.length/width,type,...opts})
  return accessors.length - 1
}
const attributes = {
  POSITION:stream(positions,'VEC3',3,{min:low,max:high}),
  NORMAL:stream(normals,'VEC3',3), TEXCOORD_0:stream(texcoords,'VEC2',2)
}
const primitive = {attributes,indices:stream(indices,'SCALAR',1),material:0}
const paintBytes = paint()
const paintView = bufferViews.length
bufferViews.push({buffer:0, byteOffset:offset, byteLength:paintBytes.length})
chunks.push(paintBytes,Buffer.alloc((4-paintBytes.length%4)%4))
offset += paintBytes.length + (4-paintBytes.length%4)%4
const model = {
  images:[{name:'clay_palette',bufferView:paintView,mimeType:'image/png'}],
  textures:[{sampler:0,source:0}],samplers:[{magFilter:9728,minFilter:9728,wrapS:33071,wrapT:33071}],
  asset:{version:'2.0', generator:'Zero Depth / car_wreck.cjs'},
  scene:0, scenes:[{nodes:[0]}], nodes:[{name:'CrushedSaloon',mesh:0}],
  materials:[{name:'FiredClay',doubleSided:true,
    pbrMetallicRoughness:{baseColorTexture:{index:0},baseColorFactor:[1,1,1,1],roughnessFactor:0.94,metallicFactor:0}}],
  meshes:[{name:'RuinsCar',primitives:[primitive]}],
  buffers:[{byteLength:offset}],bufferViews,accessors
}
const info = Buffer.from(JSON.stringify(model))
const data = Buffer.concat([info, Buffer.alloc((4-info.length%4)%4,32)])
const binary = Buffer.concat(chunks)
const head = Buffer.alloc(20)
head.write('glTF')
head.writeUInt32LE(2,4)
head.writeUInt32LE(28+data.length+binary.length,8)
head.writeUInt32LE(data.length,12)
head.write('JSON',16)
const bin = Buffer.alloc(8)
bin.writeUInt32LE(binary.length)
bin.write('BIN\0',4)
const bytes = Buffer.concat([head,data,bin,binary])
const digest = crypto.createHash('sha256').update(bytes).digest('hex')
const file = path.join(root,target)
const manifest = path.join(root,'assets/models/manifest.json')
const old = fs.readFileSync(manifest,'utf8')
const pattern = /("path": "assets\/models\/kit\/car_wreck.glb",\s*"sha256": ")[0-9a-f]{64}/
if (!pattern.test(old)) throw Error('Missing car_wreck manifest entry')
if(process.argv.includes('--check')) {
  if(!bytes.equals(fs.readFileSync(file)) || !old.match(pattern)[0].endsWith(digest)) {
    throw Error('Model or manifest has changed')
  }
} else {
  fs.writeFileSync(file,bytes)
  fs.writeFileSync(manifest,old.replace(pattern,(_,prefix)=>prefix+digest))
}
console.log('Ruins wreck',shades.length,'triangles',positions.length/3,'vertices',bytes.length,'bytes',digest)
