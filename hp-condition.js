// The row target selects who acts; an HP condition can independently select whose HP to read.
export const isHpCondition=c=>['hp-below','hp-above'].includes(c?.id);
export const hpSubject=(condition,actor='self')=>condition.subject??actor;
export const conditionIdentity=(c,actor='self')=>c.id+(isHpCondition(c)?':'+hpSubject(c,actor):'');
export function visibleHpEnemy(s,canSee){
 const distance=e=>Math.abs(e.x-s.player.x)+Math.abs(e.y-s.player.y);
 return s.enemies.filter(e=>e.hp>0&&Number.isFinite(e.maxHp)&&e.maxHp>0&&canSee(s,e.x,e.y)).sort((a,b)=>Number(Boolean(b.boss))-Number(Boolean(a.boss))||distance(a)-distance(b)||a.y-b.y||a.x-b.x)[0]||null;
}
export function hpConditionMatches(s,c,actor,actorIsEnemy,ctx){
 const explicit=c.subject,reference=explicit==='self'?{hp:s.hp,maxHp:ctx.stats(s).maxHp}:explicit==='enemy'?visibleHpEnemy(s,ctx.canSee):actorIsEnemy?actor:{hp:s.hp,maxHp:ctx.stats(s).maxHp};
 if(!reference||!Number.isFinite(reference.hp)||!Number.isFinite(reference.maxHp)||reference.maxHp<=0)return false;
 const ratio=reference.hp/reference.maxHp*100;return c.id==='hp-below'?ratio<=c.value:ratio>=c.value;
}
export function hpConditionName(c,actor='self'){
 const owner=c.subject===undefined?'':hpSubject(c,actor)==='self'?'自分の':'敵の';
 return owner+'HPが'+c.value+'%'+(c.id==='hp-below'?'以下':'以上');
}
