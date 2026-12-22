'use strict'
const {rows,plates,regions,icons}=globalThis.HALL
const $=id=>document.getElementById(id)
const esc=s=>String(s??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
const nice=s=>s.replaceAll('_',' ').replace(/\b[a-z]/g,t=>t.toUpperCase())
const fmt=n=>n.toLocaleString('en-US')
const unique=arr=>[...new Set(arr)]
const updates=new Map([
  ['keeper',['keeper','Keeper at rest and casting','keeper-down']],
  ['duelist',['sheet-blade','Duelist character sheet','blade-new']],
  ['summoner',['sheet-summoner','Summoner character sheet','cast']],
  ['engineer',['sheet-engineer','Glyph Mason character sheet','idle']],
  ['machines',['workshop','Glyph Mason devices','ground']],
  ['drones',['wings','Flying glyphs','wings']],
  ['hero_blade',['sword','Duelist sword in play','blade-new']],
  ['blade',['guard','Held guard and Lunge Cleave','blade-lunge']],
  ['needle',['needle','Needle white bolts','shot-new']],
  ['needle/burst',['needle','Needle white bolts','shot-new']]
])
const revised=new Map(globalThis.PASS.map(s=>[s.key,s]))
for(const id of ['sky_strike','burning_ground','static_field','fireball']){
  revised.set(id,revised.get('overlap'))
}
function revision(r){
  const study=revised.get(r.key)
  if(study)return [study.key,study.title,study.key,'v014']
  if(r.card)return ['card-'+r.card,'Glyph Mason equipment']
  return updates.get(r.key || r.id)
}
function currentView(r){
  const row=revision(r)
  if(!row)return ''
  const [hash,title,plate,version]=row
  if(version==='v014'){
    const thumb=['sky_strike','burning_ground','static_field'].includes(r.key)?r.key:plate
    return '<a class="revision" href="v014/index.html#'+hash+'"><img alt="" src="v014/media/'+thumb+'.webp">0.14 in game · '+esc(title)+' ↗</a><h3>Before 0.14</h3>'
  }
  return '<a class="revision" href="heroes/index.html#'+esc(hash)+'">'+
    (plate?'<img alt="" src="heroes/plates/'+plate+'.webp">':'')+
    'Current look · '+esc(title)+' ↗</a>'+(plate?'<h3>Original audit</h3>':'')
}
const byKey=new Map(), byFile=new Map(), scored=rows.filter(r=>r.key)
rows.forEach((r,i)=>{
  r.i=i
  if(r.key)byKey.set(r.key,r)
  if(['Textures','VFX scenes','Presentation','Resources'].includes(r.cat))byFile.set(r.id,r)
  r.find=[r.id,r.name,r.actor,r.key,r.kind,r.family,revision(r)?.[1],r.note,r.owner,r.pattern,r.look,...r.src,...r.tags||[]].filter(Boolean).join(' ').toLowerCase().replaceAll('_',' ')
})
const key=k=>byKey.get(k)
const tag=r=>r.tier?'<span class="'+r.tier+'">'+({Core:'●',Rim:'◆',Outside:'▲'})[r.tier]+' '+r.tier+'</span>':''
const tri=r=>r.tris?fmt(r.tris)+' triangles':r.body?'Shared or procedural':''
const desc=r=>[r.cat,tri(r)||r.kind].filter(Boolean).join(' · ')
const options=(list,selected)=>list.map(([id,n])=>'<option value="'+esc(id)+'" '+(selected===id?'selected':'')+'>'+esc(n)+'</option>').join('')
function picture(f,zoom=1){
  if(!f)return ''
  if(f.startsWith('v014/media/'))return '<div class="picture"><img class="version-preview" src="'+esc(f)+'" alt="'+esc(f.split('/').pop().replace(/^court-|\.webp$/g,'').replaceAll('_',' '))+'"></div>'
  if(icons[f]){
    const {source,left,top,w,h,edge}=icons[f]
    return '<div class="picture model" role="img" aria-label="'+esc(f)+'"><svg viewBox="0 0 '+edge+' '+edge+'"><svg x="'+Math.floor((edge-w)/2)+'" y="'+Math.floor((edge-h)/2)+'" width="'+w+'" height="'+h+'" viewBox="'+left+' '+top+' '+w+' '+h+'"><image href="../../../'+source+'"/></svg></svg></div>'
  }
  const [file,x,y,c,r,w,h]=plates[f]
  return '<div class="picture '+(w===h?'model':'')+'" style="aspect-ratio:'+w+'/'+h+'" role="img" aria-label="'+esc(f)+'"><i style="background-image:url(plates/'+file+');background-size:'+c*100+'% '+r*100+'%;background-position:'+x/(c-1)*100+'% '+y/(r-1)*100+'%;transform:scale('+zoom+')"></i></div>'
}
function linked(r,inner,cl=''){
  return '<button class="'+cl+'" data-entry="'+r.i+'">'+inner+'</button>'
}
function reference(k,n,zoom=1,frame=0){
  const r=key(k)
  return linked(r,picture(r.images[frame],zoom)+'<span>'+esc(n||r.name)+'</span>')
}
$('anchors').innerHTML=linked(key('keeper'),'<div class="picture keeper" role="img" aria-label="Keeper at rest"></div><span>Keeper</span>')+reference('void','Void',1.45)+reference('wave','Wave',1.4)
const pairs=[
  [['stone_sentinel','Gatekeeper'],['warlord','Warlord'],'The Gatekeeper has 9,627 triangles and the Warlord has 12,325. The larger difference is the Warlord’s many equally sharp plate edges, spikes and mottled metal.'],
  [['starfall','Starfall'],['frozen_shore','Frozen Shore'],'Starfall reserves the brightest specks for the edge. On Frozen Shore they reach under the player. The pale hood loses contrast before the boulder silhouettes do.'],
  [['bell_keeper','Bell Keeper'],['boss_tollmaster','Tollmaster'],'These two share a bell profile, a dark opening and one warm metal band. They stay related even though the boss has almost five times as many triangles.'],
  [['wispwood','Wispwood'],['hanging_market','Hanging Market'],'The Market keeps most pattern on the perimeter. The forest repeats fine texture underfoot. Its small attackers have to compete with the same leaf shapes.'],
  [['void','Void',1.5],['wave','Wave',1.5],'The lens and the breaking crest are recognizable at a glance. Their smooth interiors work because each has one clear outer shape.'],
  [['bolts','Ordinary pulses'],['overlap','Stress capture'],'On the right the hottest marks spread across the fight. Treat this as a test of simultaneous effects. One staged stress shot cannot establish how often it happens.']
]
$('pairs').innerHTML=pairs.map(([a,b,n])=>'<article class="pair"><div class="duo">'+reference(...a)+reference(...b)+'</div><p>'+esc(n)+'</p></article>').join('')
const outside=scored.filter(r=>r.tier==='Outside')
$('outside').innerHTML=unique(outside.map(r=>r.cat)).map(c=>'<div class="flagrow"><b>'+c+'</b>'+outside.filter(r=>r.cat===c).map(r=>linked(r,esc(r.name))).join('')+'</div>').join('')
const beyond=rad=>scored.filter(r=>Math.hypot(r.x-4,r.y-3.5)>rad).length
$('sensitivity').textContent='At radius 2, '+beyond(2)+' subjects sit outside. At 2.5, '+beyond(2.5)+' sit outside. At 3, '+beyond(3)+' remain outside. Each subject counts once, regardless of encounter frequency.'
const scopes={'All looks':r=>!!r.key,'Biomes and places':r=>['Biomes','Places'].includes(r.cat),'Hero family':r=>r.cat==='Heroes',
  'Enemies and elites':r=>['Enemies','Elites'].includes(r.cat),'Bosses and finals':r=>r.cat.includes('osses'),
  'Set dressing':r=>!!r.model&&!r.actor,'Effects and interface':r=>['Effects','Interface'].includes(r.cat)||r.kind==='Spells','All GLBs':r=>!!r.model}
let mode='visual',selected=key('ice_lances'),points=[],selgroup=[]
function setMode(m){
  mode=m
  document.querySelectorAll('[data-mode]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.mode===mode))
  const choices=Object.keys(scopes).filter(c=>mode==='visual'||!['All looks','Biomes and places','Hero family','Effects and interface'].includes(c))
  const current=$('scope').value
  $('scope').innerHTML=options(choices.map(k=>[k,k]),choices.includes(current)&&!['All GLBs','All looks'].includes(current)?current:mode==='visual'?'All looks':'All GLBs')
  updateMap()
}
function updateMap(){
  const raw=mode==='tris'
  points=scored.filter(r=>scopes[$('scope').value](r)&&(!raw||r.tris))
  if(!points.includes(selected))selected=points.find(r=>r.key==='warlord')||points[0]
  $('amount').textContent=fmt(points.length)+(raw?' models':' subjects')
  $('axisX').textContent=raw?'More source triangles →':'More visible detail →'
  const out=points.filter(r=>Math.hypot(r.tris/2000-2.5,r.y-3.5)>2.5).length
  $('guide').textContent=raw?(points.length-out)+' inside the ordinary actor reference, '+out+' outside. Color and shape still show visual fit. A high count alone does not disqualify a boss.':
    'The shaded circle includes the rim. Larger marks group identical ratings. Select a mark or choose a subject from the list.'
  $('legend').innerHTML=['Core','Rim','Outside'].map(t=>'<span>'+tag({tier:t})+' &nbsp;'+points.filter(r=>r.tier===t).length+'</span>').join('')
  draw()
  showFocus()
}
function showFocus(){
  const r=selected
  const rest=points.filter(v=>!selgroup.includes(v)).sort((a,b)=>a.name.localeCompare(b.name))
  const opts=arr=>options(arr.map(o=>[o.i,o.name]),r.i)
  $('focus').innerHTML='<select id="chosen" aria-label="Inspect a plotted subject"><optgroup label="This mark · '+selgroup.length+'">'+opts(selgroup)+'</optgroup><optgroup label="Other subjects">'+opts(rest)+'</optgroup></select>'+
    picture(r.images[0])+'<div class="row"><span class="type">'+(revision(r)?'Audit · ':'')+esc(r.cat)+'</span>'+tag(r)+'</div><h3>'+esc(r.name)+'</h3><p>'+esc(r.note)+'</p>'+
    '<p class="hint">Detail '+r.x+' · Realism '+r.y+(r.tris?' · '+tri(r):'')+'</p><div class="row">'+linked(r,'Open entry ↗')+
    (selgroup.length>1?'<button id="cycle">Next of '+selgroup.length+' →</button>':'')+'</div>'+
    (revised.has(r.key)?'<a class="revision" href="v014/index.html#'+revised.get(r.key).key+'">Compare with 0.14 ↗</a>':'')
  $('chosen').onchange=e=>pickPoint(rows[+e.target.value])
  if($('cycle'))$('cycle').onclick=()=>pickPoint(selgroup[(selgroup.indexOf(r)+1)%selgroup.length])
}
function pickPoint(r){selected=r;draw();showFocus()}
function draw(){
  const raw=mode==='tris',w=$('map').clientWidth
  if(!w)return
  const step=(w-32)/10,px=x=>19+step*x,py=y=>12+(8.5-y)*step,h=py(0)+25
  const center=raw?2.5:4,cx=px(center),cy=py(3.5)
  let svg='<svg width="'+w+'" height="'+h+'" aria-label="Style map. Use the inspection list for keyboard selection." role="img">'
  const text=(x,y,n,anchor='middle',fill='#acbdca')=>'<text x="'+x+'" y="'+y+'" text-anchor="'+anchor+'" fill="'+fill+'" font-size="'+(w<470?11:12)+'">'+esc(n)+'</text>'
  const line=(x,y,X,Y,color='#2d3946')=>'<path d="M'+x+' '+y+' L'+X+' '+Y+'" fill="none" stroke="'+color+'"/>'
  for(let i=0;i<=10;i+=2){
    svg+=line(px(i),py(0),px(i),py(8.5))+text(px(i),py(0)+18,raw&&i?i*2+'k':i)
    if(i<=8)svg+=line(px(0),py(i),px(10),py(i))+text(6,py(i)+4,i)
  }
  svg+='<circle cx="'+cx+'" cy="'+cy+'" r="'+2.5*step+'" fill="#214044" stroke="#62b8b8"/>'
  if(!raw)svg+='<circle cx="'+cx+'" cy="'+cy+'" r="'+2*step+'" fill="#17323a" stroke="#457e86" stroke-dasharray="3 5"/>'
  svg+=line(cx,py(0),cx,py(8.5),'#52707a')+line(px(0),cy,px(10),cy,'#52707a')
  const groups=new Map()
  for(const r of points){
    const x=raw?r.tris/2000:r.x,y=r.y,k=x+'-'+y
    if(!groups.has(k))groups.set(k,{x:px(x),y:py(y),list:[]})
    groups.get(k).list.push(r)
  }
  const marks=[...groups.values()].sort((a,b)=>Number(a.list.includes(selected))-Number(b.list.includes(selected)))
  const labels=[]
  for(const {x,y,list} of marks){
    const hit=list.includes(selected),r=hit?selected:list[0],radius=Math.min(step*.215,(w<460?3:4)+Math.sqrt(list.length-1)*1.8)
    if(hit)selgroup=list
    const symbol=r.tier==='Core'?'<circle r="'+radius+'"/>':r.tier==='Outside'?'<path d="M0 -'+(radius+1)+' L'+(radius+1)+' '+radius+' H-'+(radius+1)+'Z"/>':'<path d="M0 -'+(radius+1)+' L'+(radius+1)+' 0 0 '+(radius+1)+' -'+(radius+1)+' 0Z"/>'
    svg+='<g class="dot" data-dot="'+r.i+'" transform="translate('+x+' '+y+')" fill="var(--'+r.tier+')"><title>'+esc(list.map(v=>v.name).join(' · '))+'</title><circle r="'+Math.max(7,radius+2)+'" fill="transparent"/>'+symbol+(hit?'<circle r="'+(radius+4)+'" fill="none" stroke="#fff4dd" stroke-width="2"/>':'')+'</g>'
  }
  const anchors=raw?['warlord','stone_sentinel','boss_twin_warden_amber','rock_large','final_boss_nemesis']:['warlord','wispwood','overlap','wave','void','keeper','boss_tollmaster','frozen_shore']
  for(const id of unique([selected.key,...anchors])){
    const mark=marks.find(m=>m.list.includes(key(id)))
    if(!mark||labels.some(l=>l.m===mark))continue
    const n=key(id).name.replace(/^The /,'').replace('Twin Wardens · Amber','Amber twin').replace('Stacked beams and fire','Stacked fire')
    const width=n.length*(w<470?6.2:7)+6
    const {x,y}=mark
    const spots=[[18,4],[-18-width,4],[12,-18],[-12-width,-18],[15,26],[-15-width,26],[4,-42],[-width,-42],[8,50],[-width,50],[8,72],[-width,72],[-width,-66],[8,-66],[-width,94],[8,-94]]
    for(const [dx,dy] of spots){
      const X=x+dx,Y=y+dy
      if(X<12||X+width>w||Y<11||Y>h-21||labels.some(l=>Math.abs(l.Y-Y)<16&&X<l.X+l.width+5&&X+width+5>l.X)||
          marks.some(m=>Math.abs(m.y-Y+4)<17&&m.x>X-14&&m.x<X+width+14))continue
      if(Math.abs(dy)>10)svg+=line(x+Math.sign(dx)*5,y+Math.sign(dy)*5,dx<0?X+width:X,Y-3,'#9babb4')
      svg+=text(X,Y,n,'start',id===selected.key?'#fff5dc':'#c6d6de')
      labels.push({m:mark,X,Y,width})
      break
    }
    if(labels.length>=(w<470?4:7))break
  }
  $('map').innerHTML=svg+'</svg>'
}
$('map').onclick=e=>{
  const dot=e.target.closest('[data-dot]')
  if(dot)pickPoint(+dot.dataset.dot===selected.i?selgroup[(selgroup.indexOf(selected)+1)%selgroup.length]:rows[+dot.dataset.dot])
}
$('modes').onclick=e=>{if(e.target.dataset.mode)setMode(e.target.dataset.mode)}
$('scope').onchange=updateMap
new ResizeObserver(draw).observe($('map'))
setMode('visual')

const groups={Reviewed:r=>r.key,Models:r=>r.model,Bosses:r=>r.cat.includes('osses'),'Enemy roster':r=>['Enemies','Elites'].includes(r.cat),'All attacks':r=>['Attacks','Player attacks','Trials','Patterns'].includes(r.cat)||(r.cat==='Trial arena'&&r.spells.length>0),'Trial spells':r=>r.castTick!==undefined,Everything:()=>true}
const cats=unique(rows.map(r=>r.cat)).filter(c=>c!=='Bosses')
const quick=['Reviewed','Biomes','Enemy roster','Bosses','Models','All attacks','Trial spells','Trials','Trial arena','Textures','VFX scenes','Everything']
const collectionName=c=>c==='Trials'?'Trial cards':c
$('quick').innerHTML=quick.map(c=>'<button data-quick="'+c+'">'+collectionName(c)+'</button>').join('')
$('cat').innerHTML=options([...Object.keys(groups),...cats].map(c=>[c,collectionName(c)]),'Biomes')
$('region').innerHTML=options([['','Any biome'],...Object.keys(regions).map(id=>[id,key(id).name])],'')
let page=0,results=[],size=30
function lookup(reset=true){
  if(reset)page=0
  const query=$('find').value.trim().toLowerCase().replaceAll('_',' ').split(/\s+/)
  const c=$('cat').value,t=$('fit').value,b=$('region').value
  results=rows.filter(r=>(groups[c]?groups[c](r):r.cat===c)&&(t==='All'||t===(r.tier||'Unscored'))&&(!b||r.regions?.includes(b))&&query.every(q=>r.find.includes(q)))
  $('total').textContent=fmt(results.length)+' entries'
  document.querySelectorAll('[data-quick]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.quick===c))
  $('results').innerHTML=results.slice(page*size,(page+1)*size).map(r=>{
    const study=revised.get(r.key)
    const f=r.images[c==='Trial spells'?1:0],label=f?(r.context?'Related view':r.cat==='Textures'?'Texture':r.cat==='VFX scenes'?'Effect strip':''):'Source only'
    const thumb=study?'<img class="version-preview" src="v014/media/'+(['sky_strike','burning_ground','static_field'].includes(r.key)?r.key:study.key)+'.webp" alt="">':picture(f)
    return linked(r,(f?'<div class="picbox">'+thumb+'</div>':'')+'<div class="caption"><div class="type">'+esc(r.cat)+'</div><strong>'+esc(r.name)+'</strong><small class="sub">'+
      (r.tier?(study?'0.14 · Prior score · ':revision(r)?'Original audit · ':'')+tag(r)+(r.tris?' · '+fmt(r.tris)+' tris':''):esc([r.kind,label].filter(Boolean).join(' · ')))+'</small></div>','tile')
  }).join('')||'<p>No matching entries. Clear filters to search the full register.</p>'
  $('prev').disabled=page===0
  $('next').disabled=(page+1)*size>=results.length
  $('page').textContent=(page+1)+' / '+Math.ceil(results.length/size)
  $('prev').parentElement.hidden=results.length<=size
}
function resetLibrary(c){
  $('find').value='';$('cat').value=c;$('fit').value='All';$('region').value='';lookup()
}
$('quick').onclick=e=>{if(e.target.dataset.quick)resetLibrary(e.target.dataset.quick)}
$('clear').onclick=()=>resetLibrary('Everything')
$('find').oninput=()=>{if($('find').value&&$('cat').value==='Biomes'&&!$('region').value)$('cat').value='Everything';lookup()}
for(const id of ['cat','fit','region'])$(id).onchange=()=>lookup()
for(const id of ['prev','next'])$(id).onclick=()=>{page+=id==='prev'?-1:1;lookup(false);$('library').scrollIntoView()}
lookup()

const stack=[],dialog=$('detail')
const entryLink=r=>'#entry/'+encodeURIComponent(r.cat)+'/'+encodeURI(r.id).replaceAll('#','%23').replaceAll('?','%3F')
const chipList=(n,list)=>list.length?'<h3>'+esc(n)+'</h3><div class="tiles">'+unique(list).map(r=>linked(r,esc((r.cat==='Trials'?'Trials · ':r.kind==='Spells'?'Campaign · ':'')+r.name))).join('')+'</div>':''
function showImage(r,i){
  const f=r.images[i]
  let note=f.startsWith('v014/media/cast-')?'0.14 · Base spell · '+r.castTick+' ticks after cast':f.startsWith('v014/media/')?'0.14 · Staged in the Trials':icons[f]?'0.14 · Live Trials atlas region':f.startsWith('audit/')?'Audit before 0.14 · captured in Godot':f.endsWith('.glb')?'Neutral mesh · source color before runtime tints':f.startsWith('assets/')?'Source image':f.includes('vfx_lab')?'Effect component · lab sample before gameplay tint and layering':r.context?'Archived view of the owner or family · exact action unverified':'Archived frame or sheet'
  $('stage').innerHTML=(f.startsWith('assets/')&&!f.endsWith('.glb')?'<img class="preview" alt="'+esc(r.name)+'" src="../../../'+esc(encodeURI(f))+'">':picture(f))+
    '<p class="hint">'+note+' · '+(i+1)+' / '+r.images.length+'</p><div class="path">'+esc(f)+'</div>'
  document.querySelectorAll('[data-frame]').forEach(b=>b.setAttribute('aria-pressed',Number(b.dataset.frame)===i))
}
function openRecord(r,push=true){
  if(push)stack.push(r)
  $('back').disabled=stack.length<2
  const region=regions[r.key],palette=region?.palette||r.palette||{}
  const meta=[r.shape,r.move,r.look,r.pattern,r.windup&&'Windup '+r.windup+' s',r.body&&'Body · '+r.body,...r.tags||[]].filter(Boolean)
  const source=r.src.map((s,i)=>'<a class="path" href="../../../'+esc(encodeURI(s))+'">'+esc(s)+(i===0&&r.line?' · line '+r.line:'')+'</a>').join('')
  const relations=rows.filter(v=>v!==r&&(v.actor===r.owner&&r.owner||r.owner&&v.key===r.owner||r.body&&r.body===v.actor||r.pattern&&r.pattern===v.id&&v.cat==='Patterns'||r.actor&&v.actor===r.actor||v.id==='gun/'+r.id||r.id==='gun/'+v.key||r.family&&(r.family===v.family||r.family===v.key)||v.family&&v.family===r.key))
  const combinations=r.cat==='Trials'?rows.filter(v=>v.spells?.includes(r.family)):
    r.spells?.length?rows.filter(v=>v.cat==='Trials'&&r.spells.includes(v.family)):[]
  const others=region?scored.filter(v=>v!==r&&v.regions?.includes(r.id)):r.regions?.map(key)||[]
  $('record').innerHTML='<div class="type">'+esc(desc(r))+'</div><h2>'+esc(r.name)+'</h2>'+
    '<div class="path"><a title="Permanent link to this entry" href="'+esc(entryLink(r))+'">'+esc(r.id)+' ↗</a></div>'+currentView(r)+
    (r.key?'<p>'+tag(r)+' · Detail '+r.x+' · Realism '+r.y+'</p><p>'+esc(r.note)+'</p>':'')+
    (meta.length?'<p>'+esc(meta.join(' · '))+'</p>':'')+
    (r.images.length?'<div id="stage"></div>'+(r.images.length>1?'<div class="film">'+r.images.map((f,i)=>'<button data-frame="'+i+'" aria-label="View '+esc(f)+'">'+picture(f)+'</button>').join('')+'</div>':''):'<p class="hint">Source entry only. No dedicated frame is registered for this item.</p>')+
    (Object.keys(palette).length?'<h3>Source palette</h3><div class="tiles">'+Object.entries(palette).map(([k,v])=>'<span class="swatch"><i style="background:'+v+'"></i>'+esc(k)+'<small>'+v+'</small></span>').join('')+'</div>':'')+
    (region?'<p class="hint">'+Object.entries(region.light).map(([k,v])=>esc(k.replaceAll('_',' ')+' '+v)).join(' · ')+'</p>':'')+
    chipList(r.cat==='Trials'?'In the arena':'Spells and mutations',combinations)+
    chipList('Related entries',relations)+chipList('Effect components',(r.components||[]).map(id=>byFile.get(id)))+chipList(region?'Linked roster and kit':'Biome links',others)+
    chipList('Attacks and behaviors',r.actor?rows.filter(v=>v.cat==='Attacks'&&v.owner===r.actor):[])+
    chipList('Textures',(r.textures||region?.textures||[]).map(f=>byFile.get(f)).filter(Boolean))+
    (source?'<h3>Project sources</h3>'+source:'')
  if(r.images.length)showImage(r,r.castTick===undefined?0:1)
  if(!dialog.open)dialog.showModal()
  dialog.scrollTop=0
  $('close').focus({preventScroll:true})
}
document.addEventListener('click',e=>{
  const entry=e.target.closest('[data-entry]'),frame=e.target.closest('[data-frame]')
  if(entry)openRecord(rows[+entry.dataset.entry])
  if(frame)showImage(stack.at(-1),+frame.dataset.frame)
})
$('back').onclick=()=>{stack.pop();openRecord(stack.at(-1),false)}
$('close').onclick=()=>dialog.close()
dialog.onclose=()=>{stack.length=0}
// Stable entry links survive a reordered catalog and open from a local checkout.
function followLink(){
  const hash=location.hash
  if(hash==='#arena'||hash==='#trials'||hash==='#casts'){
    if(dialog.open)dialog.close()
    resetLibrary(hash==='#arena'?'Trial arena':hash==='#casts'?'Trial spells':'Trials')
    $('library').scrollIntoView()
    return
  }
  let r
  if(hash.startsWith('#look/'))r=key(hash.slice(6))
  if(hash.startsWith('#entry/'))r=rows.find(v=>entryLink(v)===hash)
  if(r&&stack.at(-1)!==r)openRecord(r)
}
window.addEventListener('hashchange',followLink)
followLink()
