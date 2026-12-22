'use strict'
const data = globalThis.CAST
const el = id => document.getElementById(id)
const webp = name => 'plates/' + name + '.webp'
const pathFor = row => document.documentElement.dataset.edition === 'review'
  ? 'icons/' + row.icon.split('/').pop() : '../../../../' + row.icon
const byId = id => data.icons.find(row => row.i === id)
const show = (name, value) => { el(name).textContent = value }

function button(parent, label, action) {
  const b = document.createElement('button')
  b.type = 'button'
  b.textContent = label
  b.addEventListener('click', action)
  parent.append(b)
  return b
}

function choices(parent, labels, pick, first = 0) {
  const group = el(parent)
  function select(index, clicked = false) {
    Array.from(group.children).forEach((b, i) => b.setAttribute('aria-pressed', String(i === index)))
    pick(index, clicked)
  }
  labels.forEach((text, i) => button(group, text, () => select(i, true)))
  select(first)
  return select
}

function picture(id, src, alt) {
  const img = el(id)
  img.alt = alt
  img.src = webp(src)
}

choices('pose-buttons', data.poses.map(p => p[1]), i => {
  const [file,label,text] = data.poses[i]
  picture('cover',file,label + '. ' + text)
  el('cover').parentElement.classList.toggle('contain', i >= 3)
  show('pose-id', (i === 5 ? 'Concept' : i === 3 || i >= 6 ? 'Live menu' : 'Engine') + '  /  0' + (i + 1))
  show('pose-copy',text)
})

const selectPair = choices('pair-buttons',data.pairs.map(row => row[1]), i => {
  const [id,title,a,b,before,after,copy] = data.pairs[i]
  picture('first',a,title + ' · ' + before)
  picture('second',b,title + ' · ' + after)
  show('first-label',before)
  show('second-label',after)
  for(const key of ['first','second']) el(key).parentElement.classList.toggle('roster',id === 'roster')
  show('pair-id', title)
  show('pair-copy',copy)
})

const film = el('film')
const stamp = t => Math.floor(t/60) + '∶' + (t%60).toFixed(1).padStart(4,'0')
let activeClip = 0
function playAt(time) {
  film.currentTime = time
  film.play().catch(() => {})
}
function markTime() {
  const items = data.clips[activeClip][4]
  const at = items.reduce((j,[start],i) => start <= film.currentTime + 0.001 ? i : j,0)
  Array.from(el('chapters').children).forEach((b,i) => b.setAttribute('aria-current',String(i === at)))
}
const playClip = choices('reels',data.clips.map(row=>row[1]),(i,clicked) => {
  activeClip = i
  const [id,label,poster,detail,times] = data.clips[i]
  const path = 'clips/' + id + '.mp4'
  film.pause()
  film.style.aspectRatio = i === 0 ? '1920 / 760' : i === 3 ? '1920 / 924' : '16 / 9'
  film.poster = webp(poster)
  film.src = path
  film.setAttribute('aria-label',label + '. ' + detail)
  el('film-open').href = path
  show('film-copy',detail)
  el('chapters').replaceChildren()
  times.forEach(([time,name]) => {
    const b = button(el('chapters'),name,()=>playAt(time))
    const tag = document.createElement('span')
    tag.textContent = stamp(time)
    b.prepend(tag)
    b.title = 'Play ' + name + ' at ' + time + ' seconds'
  })
  markTime()
  if(clicked) playAt(0)
})
film.addEventListener('timeupdate',markTime)
film.addEventListener('seeked',markTime)
film.addEventListener('loadedmetadata',()=>{film.style.aspectRatio=film.videoWidth+' / '+film.videoHeight})

let hero = 1, angle = 0
const poses = [['studio','Standing'],['flourish','Gesture'],['front','Front'],['side','Side'],['back','Back'],['stride','Walk'],['run','Run'],['dash','Dash'],['after-dash','Recovery']]
function study(){
  const row = data.heroes[hero], pose = poses[angle]
  picture('reference',row.reference,row.name + ' character sheet')
  picture('rig',pose[0],row.name + ' in the studio · ' + pose[1])
  el('rig').style.setProperty('--slice',-25*hero+'%')
  show('rig-label','Godot · '+ pose[1])
  show('hero-name',row.name)
  show('hero-copy',row.description)
}
const selectHero = choices('cast-buttons',data.heroes.map(h=>h.name),i => {hero=i;study()},1)
choices('views',poses.map(p=>p[1]),i => {angle=i;study()})

const Workshop = [
  ['ground','Devices','The seven ground devices and three flying glyphs in the game engine.'],
  ['action','Firing','The same ten constructs in motion.'],
  ['sigil','Pulse Sigil','The ring on the floor shows the pulse radius.'],
  ['orb','Astral Orb','The faceted orb moves along the path between the two rune anchors.'],
  ['wings','Flying glyphs','Three flying glyphs support the Mason in the Ruins.']
]
data.palette.forEach(([name,hex])=>{
  const item = document.createElement('span')
  const swatch = document.createElement('i')
  swatch.style.background = hex
  item.title = hex
  item.append(swatch,name)
  el('palette').append(item)
})
let chosen = 0
function selectIcon(id){
  const row = byId(id)
  chosen = id
  Array.from(el('icons').children).forEach(b=>b.setAttribute('aria-pressed', String(Number(b.dataset.id)===id)))
  show('active-name',row.label)
  show('active-copy',row.desc)
  show('icon-type',row.type + ' / ' + String(row.i+2).padStart(2,'0'))
  el('active-image').src = pathFor(row)
  el('active-image').alt = row.label
  el('open-icon').href = pathFor(row)
  el('open-icon').download = row.icon.split('/').pop()
  el('watch').hidden = row.time === null
}
el('watch').addEventListener('click',()=>{
  playClip(4)
  playAt(byId(chosen).time)
  el('motion').scrollIntoView()
})
const filters = ['All','Ground','Parts','Flight','Tools']
const filter = choices('filters',filters,i=>{
  const icons = el('icons')
  icons.replaceChildren()
  const relevant = data.icons.filter(row => i === 0 || (i===1 && row.i<6) || (i>1 && data.slots[i]===row.type))
  relevant.forEach(row=>{
    const b = button(icons,row.label,()=>selectIcon(row.i))
    b.dataset.id = row.i
    const img = document.createElement('img')
    img.alt = ''
    img.src = pathFor(row)
    b.prepend(img)
  })
  selectIcon(relevant.some(row=>row.i===chosen)?chosen:relevant[0].i)
})
const showMachine = choices('machine-views',Workshop.map(row=>row[1]),i=>{
  const [file,,copy] = Workshop[i]
  picture('kit',file,copy)
  const key = el('key')
  key.replaceChildren()
  if(i<2){
    data.deviceOrder.forEach((id,j)=>{
      const b=button(key,byId(id).label,()=>{
        filter(0)
        selectIcon(id)
        el('active-image').closest('aside').scrollIntoView({block:'center'})
      })
      const index = document.createElement('span')
      index.textContent=String(j+1).padStart(2,'0')
      b.prepend(index)
    })
  }else{
    const p=document.createElement('p')
    p.textContent=copy
    key.append(p)
  }
})

const dialog = el('enlarge')
document.querySelectorAll('[data-zoom]').forEach(b=>b.addEventListener('click',()=>{
  const img = b.querySelector('img')
  el('full').src=img.src
  el('full').alt=img.alt
  dialog.showModal()
}))
dialog.addEventListener('click',()=>dialog.close())

function deepLink(){
  const slug=location.hash.slice(1)
  const n=data.pairs.findIndex(p=>p[0]===slug)
  if(n>=0){selectPair(n);el('changes').scrollIntoView();return}
  const index=data.heroes.findIndex(row=>'sheet-'+row.id===slug)
  if(index>=0){selectHero(index);el('studies').scrollIntoView();return}
  const card=data.icons.find(row=>'card-'+row.key.toLowerCase().split('.').pop()===slug)
  if(card){
    filter(0)
    selectIcon(card.i)
    el('active-image').closest('aside').scrollIntoView({block:'center'})
    return
  }
  if(slug==='wings'){showMachine(4);el('workshop').scrollIntoView()}
}
addEventListener('hashchange',deepLink)
if(location.hash) addEventListener('load',deepLink)
el('registry').href=URL.createObjectURL(new Blob([JSON.stringify(data,null,2)],{type:'application/json'}))
