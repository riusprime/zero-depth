// Read the card cuts from the same AtlasTexture boundaries as the in-game reward view.
const assert=require('node:assert/strict')
module.exports=function trialCards(read) {
  const view='src/app/the_trials/rewards/trial_reward_text.gd'
  const ledger='src/app/the_trials/rewards/trial_rewards.gd'
  const text=read(view), book=read(ledger), csv=read('locale/strings.csv')
  const literal=value=>JSON.parse(value.replace(/&"/g,'"').replace(/,\s*([}\]])/g,'$1'))
  const sheets=literal(text.match(/const SHEETS := (\[[\s\S]*?\n\])/)[1])
  const mutations=Object.entries(literal(book.match(/const MUTATIONS := (\{[\s\S]*?\n\})/)[1]))
  const schools=book.match(/const SPELLS := (.+)/)[1].split(' + ')
  const names=new Map()
  for(const [,key,quotes,bare] of csv.matchAll(/^(TR_PICK_\w+|SPELL_\w+),(?:"((?:[^"]|"")*)"|([^,\n]*)),/gm)){
    names.set(key,(quotes??bare).replaceAll('""','"'))
  }
  assert.equal(schools.length,5)
  assert.equal(sheets.length,3)
  const icons={}
  const cards=[]
  for(const [row,school] of schools.entries()){
    const raw=book.split('const '+school+':')[1].split('= [')[1].split(']')[0]
    const ids=[...raw.matchAll(/&"(\w+)"/g)].map(m=>m[1])
    assert.equal(ids.length,5,school)
    for(const [col,spell] of ids.entries()){
      const family=[spell,...mutations.filter(([,id])=>id===spell).map(([m])=>m)]
      assert.equal(family.length,3,spell)
      for(const [tier,id] of family.entries()){
        const {id:stem,x,y}=sheets[tier]
        const xs=x[x.length===1?0:row]
        const source='assets/ui/card_icons/icon_'+stem+'.png'
        const left=xs[col], top=y[row], w=xs[col+1]-left, h=y[row+1]-top
        const edge=Math.max(w,h,258)
        const image='trials/icons/'+id, title=names.get((tier?'TR_PICK_':'SPELL_')+id.toUpperCase())
        const look=names.get('TR_PICK_'+id.toUpperCase()+'_DESC')
        assert(w>0&&h>0&&title&&look,id)
        assert(!icons[image],image)
        icons[image]={source,left,top,w,h,edge}
        cards.push({id,title,spell,tier,school:school.toLowerCase(),look,image,source,ledger,view})
      }
    }
  }
  assert.equal(cards.length,75)
  return {cards,icons}
}
