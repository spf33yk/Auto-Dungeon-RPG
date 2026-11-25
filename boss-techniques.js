import{bossSkills}from'./field-events.js';
const pos=p=>({x:p.x,y:p.y}),distance=(a,b)=>Math.abs(a.x-b.x)+Math.abs(a.y-b.y);
// A cast belongs to floor steps, while its VFX belongs to an independent presentation clock.
export function advanceBossTechnique(s,e,{canStart=false,blocked=false,maxHeroHp,hitHero,lineOfSight,log,onSkillEffect}={}){
 const id=e.baseId||e.id,skill=e.boss&&bossSkills[id];
 if(e.bossCast){
  const cast=e.bossCast;if(blocked){delete e.bossCast;log(s,e.name+'の構えが崩れた。','good boss-cancel');return true;}
  if(s.steps<cast.releaseAt)return true;
  delete e.bossCast;
  if(skill.cancelHeroHpRatio!==undefined&&s.hp/maxHeroHp()>skill.cancelHeroHpRatio){log(s,e.name+'の「'+skill.name+'」は、骸が立て直したため中断した。','good boss-cancel');return true;}
  const d=distance(cast.origin,s.player),onTile=skill.pattern==='tile'?distance(cast.target,s.player)===0:d>= (skill.minRange||0)&&d<=skill.range;
  const landed=onTile&&lineOfSight(s,cast.origin,s.player);
  log(s,e.name+'は「'+skill.name+'」を放った。','bad boss-skill');
  // Even a miss gets a skill notification and an effect on the actual threatened location.
  if(!landed)log(s,'骸は「'+skill.name+'」をかわした。','good');
  if(landed)hitHero(e,skill.power,id);
  onSkillEffect?.({id,side:'enemy',from:pos(e),caster:pos(e),targets:landed?[pos(s.player)]:[],...(landed?{}:{ground:skill.pattern==='tile'?pos(cast.target):pos(cast.origin)})});
  return true;
 }
 if(!skill||!canStart||blocked||s.profile.normalClears<1||e.bossSkillUsed||e.hp/e.maxHp>skill.hpRatio||distance(e,s.player)>skill.range||!lineOfSight(s,e,s.player))return false;
 e.bossSkillUsed=true;e.bossCast={startedAt:s.steps,releaseAt:s.steps+skill.chargeTurns,origin:pos(e),target:pos(s.player)};
 log(s,e.name+'は「'+skill.name+'」の構え！ '+skill.chargeTurns+'ターン後に発動。','bad boss-warning');return true;
}
export function validBossCasts(s){return (s.enemies||[]).every(e=>{
 if(e.bossSkillUsed!==undefined&&typeof e.bossSkillUsed!=='boolean')return false;
 if(e.bossCast===undefined)return true;
 const c=e.bossCast,skill=bossSkills[e.baseId||e.id],point=p=>p&&Number.isInteger(p.x)&&Number.isInteger(p.y)&&Boolean(s.grid?.[p.y]?.[p.x]);
 return Boolean(s.profile?.normalClears>0&&e.boss&&skill&&e.bossSkillUsed===true&&c&&Number.isSafeInteger(c.startedAt)&&c.startedAt>=0&&c.startedAt<=s.steps&&Number.isSafeInteger(c.releaseAt)&&c.releaseAt===c.startedAt+skill.chargeTurns&&point(c.origin)&&point(c.target));
 });}
