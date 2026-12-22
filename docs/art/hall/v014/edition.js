'use strict'
const studies=globalThis.PASS
const $=id=>document.getElementById(id)
const src=(id,ext='webp')=>'media/'+id+'.'+ext
const anchor=id=>'../index.html#look/'+id
let current
let left='before'
const format=i=>String(i+1).padStart(2,'0')
function film(id,label){
  return '<button class="play" data-movie="'+id+'" aria-label="Watch '+label+'">▶ &nbsp; Play</button>'
}
function image(id,caption,clip,headline=''){
  return '<figure><div class="frame"><button class="enlarge" data-still="'+id+'" aria-label="Enlarge '+caption+'"><img src="'+src(id)+'" alt="'+caption+'"><span aria-hidden="true">↗</span></button>'+
    (clip?film(id,caption):'')+'</div><figcaption>'+(headline?'<b>'+headline+'</b>':'')+caption+'</figcaption></figure>'
}
function draw(){
  current=studies.find(s=>s.key===location.hash.slice(1))||studies[0]
  const {key,title,group,story,check,clip,extras,source}=current
  const i=studies.indexOf(current)
  $('subjects').innerHTML=studies.map((s,j)=>'<a href="#'+s.key+'" '+(i===j?'aria-current="page"':'')+'><img alt="" src="'+src(s.key)+'"><span><small>'+format(j)+'</small>'+s.title+'</span></a>').join('')
  $('study').innerHTML='<div class="heading"><div><p class="step">'+group+'</p><h2>'+title+'</h2></div>'+
    '<div class="tabs" aria-label="Compare the release to"><button data-side="before" aria-pressed="'+(left==='before')+'">Before</button><button data-side="concept" aria-pressed="'+(left==='concept')+'">Concept</button></div></div>'+
    '<div class="duo">'+image(key+'-'+left,title,false,left==='before'?'Audit':'Proposal')+image(key,title,clip,'0.14 · In game')+'</div>'+
    '<div class="notes"><p>'+story+'</p><p>'+check+'</p></div>'+
    '<div class="more" style="--cells:'+(extras.length===6?3:extras.length)+'">'+extras.map(x=>image(...x)).join('')+'</div>'+
    '<div class="pager"><a href="'+anchor(key)+'">Audit record ↗</a><a href="../../../../'+source+'">Game source ↗</a>'+
    '<a class="next" href="#'+studies[(i+1)%studies.length].key+'">'+studies[(i+1)%studies.length].title+' →</a></div>'
}
$('bosses').innerHTML=[['warlord','The Warlord'],['boss_graftheart','The Graftheart'],['boss_tidecaller','The Tidecaller'],['foundry','The Foundry']].map(([key,title])=>'<a href="'+anchor(key)+'"><img src="'+src(key)+'" alt=""><span>'+title+' ↗</span></a>').join('')
const dialog=$('light')
dialog.addEventListener('close',()=>{$('full').replaceChildren()})
$('close').onclick=()=>dialog.close()
dialog.onclick=e=>{if(e.target===dialog)dialog.close()}
$('study').onclick=e=>{
  const b=e.target.closest('button')
  if(!b)return
  const {side,still,movie}=b.dataset
  if(side){
    left=side
    draw()
    $('study').querySelector('[data-side="'+side+'"]').focus({preventScroll:true})
    return
  }
  if(!movie&&!still)return
  const el=document.createElement(movie?'video':'img')
  el.setAttribute('aria-label',b.getAttribute('aria-label'))
  if(movie){
    el.src=src(movie,'mp4')
    el.poster=src(movie)
    el.playsInline=true
    el.muted=true
    el.loop=true
    el.controls=true
    el.autoplay=true
  }else{
    el.src=src(still)
    el.alt=b.querySelector('img').alt
  }
  $('full').replaceChildren(el)
  dialog.showModal()
  $('close').focus()
}
window.addEventListener('hashchange',()=>{
  if(location.hash==='#held')return
  if(dialog.open)dialog.close()
  draw()
  $('subjects').scrollIntoView({block:'start'})
})
draw()
