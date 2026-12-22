// Optional maintenance tool. Render the source meshes in a common orthographic view.
// Run with Node and sharp available. All paths written by this tool are inside this directory.
const fs = require('node:fs')
const path = require('node:path')
const sharp = require('sharp')
const root = path.resolve(__dirname, '../../..')
const input = file => fs.readFileSync(path.join(root, file))
const folder = path.join(__dirname, 'plates')
const shots = require('./captures.json')
const files = fs.readdirSync(path.join(root,'assets'), {recursive:true,withFileTypes:true})
  .filter(e=>e.isFile()).map(e=>path.relative(root,path.join(e.parentPath,e.name)).replaceAll('\\','/')).sort()
const db = {}
const bg = '#1c2633'
sharp.cache(false)
sharp.concurrency(2)

async function model(file) {
  const b = input(file), end = 20 + b.readUInt32LE(12)
  const g = JSON.parse(b.toString('utf8',20,end))
  const id = path.basename(file,'.glb')
  const enemy = file.includes('/enemies/'), boss = file.includes('/bosses/')
  const yaw = boss && id.startsWith('boss_') ? 1.16 : id==='crawler_queen' ? -1.05 :
    enemy || boss ? 0.5 : 1.04
  const sn=Math.sin(yaw), cs=Math.cos(yaw), el=enemy ? .52 : .4, st=Math.sin(el), ct=Math.cos(el)
  const size=480, parts=[], textures={}
  let left=Infinity,top=Infinity,right=-Infinity,bottom=-Infinity
  function values(i) {
    const a=g.accessors[i], v=g.bufferViews[a.bufferView]
    const Type=({5126:Float32Array,5121:Uint8Array,5123:Uint16Array,5125:Uint32Array})[a.componentType]
    const stride=({VEC3:3,VEC2:2,SCALAR:1})[a.type]
    if(v.byteStride && v.byteStride!==stride*Type.BYTES_PER_ELEMENT) throw Error(file+' stride')
    return new Type(b.buffer,b.byteOffset+end+8+(v.byteOffset||0)+(a.byteOffset||0),a.count*stride)
  }
  for(const node of g.nodes.filter(n=>n.mesh!=null)) {
    if(node.matrix || node.rotation || node.scale) throw Error(file+' needs a node transform')
    const [dx,dy,dz]=node.translation||[0,0,0]
    for(const pr of g.meshes[node.mesh].primitives) {
      const m=g.materials[pr.material].pbrMetallicRoughness, verts=[]
      const im=g.images?.[g.textures?.[m?.baseColorTexture?.index]?.source]
      let texture
      if(im) {
        const view=g.bufferViews[im.bufferView], start=end+8+(view.byteOffset||0)
        texture=textures[im.bufferView]??=await sharp(b.subarray(start,start+view.byteLength))
          .resize({width:1024,withoutEnlargement:true}).removeAlpha().toColourspace('srgb')
          .raw().toBuffer({resolveWithObject:true})
      }
      const pos=values(pr.attributes.POSITION)
      for(let i=0;i<pos.length;i+=3) {
        const x=pos[i]+dx,y=pos[i+1]+dy,z=pos[i+2]+dz
        const u=x*sn-z*cs,q=x*cs+z*sn,v=q*st-y*ct
        verts.push([u,v,y*st+q*ct])
        left=Math.min(left,u)
        right=Math.max(right,u)
        top=Math.min(top,v)
        bottom=Math.max(bottom,v)
      }
      parts.push({verts,texture,uv:values(pr.attributes.TEXCOORD_0),idx:values(pr.indices),factor:m?.baseColorFactor})
    }
  }
  const scale=size*.9/Math.max(right-left,bottom-top)
  const zbuf=new Float32Array(size**2).fill(-Infinity), data=Buffer.alloc(size*size*3)
  for(let i=0;i<data.length;i+=3) data.writeUIntBE(0x1c2633,i,3)
  for(const {verts,texture,uv,idx,factor} of parts) {
    for(const v of verts) {
      v[0]=(v[0]-(right+left)/2)*scale+size/2
      v[1]=(v[1]-(bottom+top)/2)*scale+size/2
      v[2]*=scale
    }
    for(let i=0;i<idx.length;i+=3) {
      const a=idx[i],d=idx[i+1],e=idx[i+2]
      const [x,y,z]=verts[a],[x1,y1,z1]=verts[d],[x2,y2,z2]=verts[e]
      const u=x1-x,v=y1-y,h=z1-z,U=x2-x,V=y2-y,H=z2-z,det=u*V-v*U
      if(Math.abs(det)<.001) continue
      const nx=v*H-h*V,ny=h*U-u*H
      const light=.8+.36*Math.max(0,(-.35*nx-.67*ny+.62*det)*Math.sign(det)/Math.hypot(nx,ny,det))
      for(let j=Math.ceil(Math.min(y,y1,y2));j<=Math.max(y,y1,y2);j++)
        for(let k=Math.ceil(Math.min(x,x1,x2));k<=Math.max(x,x1,x2);k++) {
          const s=((k-x)*V-(j-y)*U)/det,t=(u*(j-y)-v*(k-x))/det,r=1-s-t
          if(r<0||s<0||t<0) continue
          const at=j*size+k,depth=z+h*s+H*t
          if(depth<zbuf[at]) continue
          zbuf[at]=depth
          let off=0
          if(texture) {
            const ut=uv[2*a]*r+uv[2*d]*s+uv[2*e]*t,vt=uv[2*a+1]*r+uv[2*d+1]*s+uv[2*e+1]*t
            const {width,height}=texture.info
            off=(Math.floor((ut-Math.floor(ut))*width)+Math.floor((vt-Math.floor(vt))*height)*width)*3
          }
          for(let c=0;c<3;c++) data[3*at+c]=Math.min(255,(texture?texture.data[off+c]:220)*light*Math.sqrt(factor?.[c]??1))
        }
    }
  }
  return sharp(data,{raw:{width:size,height:size,channels:3}})
}
async function pack(group,paths,w,h,cols,rows,quality) {
  const count=cols*rows
  for(let offset=0;offset<paths.length;offset+=count) {
    const cells=[],name=group+'-'+String(offset/count+1).padStart(2,'0')+'.webp'
    for(const file of paths.slice(offset,offset+count)) {
      const i=cells.length,x=i%cols,y=Math.floor(i/cols)
      const image=group==='models'?await model(file):group==='audit'?
        sharp(path.join(process.argv[3],path.basename(file))):sharp(input(file))
      const bytes=await image.resize(w,h,{fit:'contain',background:bg}).flatten({background:bg}).png().toBuffer()
      cells.push({input:bytes,left:w*x,top:h*y})
      db[file]=[name,x,y,cols,rows,w,h]
    }
    await sharp({create:{width:w*cols,height:h*rows,channels:3,background:bg}})
      .composite(cells).webp({quality,effort:3}).toFile(path.join(folder,name))
    console.log(name,cells.length)
  }
}
async function main() {
  fs.mkdirSync(folder,{recursive:true})
  const only=process.argv[2]
  // Preserve packed audit evidence when the original build captures are offline.
  if(only && !['audit','models','textures','frames'].includes(only)) throw Error('Unknown group '+only)
  const refresh=only ? [only] : ['models','textures','frames','lab']
  if(only==='frames')refresh.push('lab')
  for(const [file,cell] of Object.entries(require('./plates.json'))){
    if(!refresh.includes(cell[0].split('-')[0])) db[file]=cell
  }
  if(only==='audit'){
    if(!process.argv[3]) throw Error('The audit pass needs the original capture folder.')
    const audit=[...new Set(Object.values(require('./evidence.json')).flat())].sort()
    await pack('audit',audit.map(f=>'audit/'+f),480,270,4,5,81)
  }
  if(!only||only==='models') await pack('models',files.filter(f=>f.endsWith('.glb')),240,240,10,8,90)
  if(!only||only==='textures') await pack('textures',files.filter(f=>/\.(png|jpe?g|webp)$/i.test(f)),144,144,12,12,80)
  if(!only||only==='frames') {
    const {lab,...screens}=shots
    await pack('frames',[...new Set(Object.values(screens).flat())],640,360,4,5,81)
    await pack('lab',lab,360,160,6,9,83)
  }
  fs.writeFileSync(path.join(__dirname,'plates.json'),JSON.stringify(db,null,0)+'\n')
}
main().catch(e=>{console.error(e);process.exitCode=1})
