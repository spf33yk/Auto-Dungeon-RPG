// Synthetic boundary fixtures, never balance/clearability evidence.
import fs from 'node:fs';
import {gzipSync,gunzipSync} from 'node:zlib';
import {newGame,tick,stats} from '../engine.js';
import {themedSkills,themedAugments} from '../build-themes.js';
import {augmentStats,augmentStars} from '../set-bonuses.js';
import {grantCard} from '../card-inventory.js';
const copy=x=>JSON.parse(JSON.stringify(x));
const rule=(id,enemy=false)=>({id:'cards',cards:true,target:enemy?'enemy':'self',conditions:[],effect:{kind:'skill',id}});
const base=newGame(808);base.phase='explore';base.augmentStarted=true;
base.grid=Array.from({length:35},(_,y)=>Array.from({length:47},(_,x)=>+(x>0&&x<46&&y>0&&y<34)));
base.seen=base.grid.map(r=>r.map(Boolean));base.visited=base.grid.map(r=>r.map(()=>false));base.rooms=[{x:1,y:1,w:45,h:33}];base.obstacles=[];base.traps=[];
base.player={x:10,y:10};base.stairs={x:13,y:10};base.items=[{x:12,y:10,type:'fragment'}];
base.enemies=[{...base.enemies[0],x:11,y:10,hp:500,maxHp:1000,aggro:true}];base.skillUses=[];
base.extensions={unlocked:[],uses:{},serviceRevision:1,cardRerolls:0,augmentRerolls:0};
function setupSkill(s,id,enemy,variant){
 s.orders=[rule(id,enemy)];grantCard(s,'skill:'+id);
 s.hp=variant==='critical'?1:variant==='full'?54:variant==='half'?27:variant==='above-half'?28:26;
 if(variant.startsWith('time-'))s.steps=s.turn=Number(variant.slice(5));
 if(variant.endsWith('-end'))s.steps=s.turn=2;
 if(variant.endsWith('-expired'))s.steps=s.turn=3;
 const foe=s.enemies[0];foe.hp=variant==='critical'?1:variant==='full'?1000:500;
 if(variant==='distant')foe.x=15;
 const theme=enemy?(foe.control={visited:[],state:copy(s.themeState),guardHits:0,unharmedTurns:0,mended:false,warped:false}).state:s.themeState;
 if(variant==='rooted'||variant.startsWith('root-'))(enemy?(foe.trapStatus={}):s.trapStatus).snare=3;
 if(variant==='locked'||variant.startsWith('lock-'))theme.buffs.attackLock={value:1,until:3};
 if(variant==='used'){s.themeState.used=[id];s.skillUses=[id];}
 if(variant==='legacy-used')(enemy?foe.control:s)[id==='mend'?'mended':'warped']=true;
}
function setupAugment(s,id,count,hp,steps,disabled){
 const a=themedAugments.find(a=>a.id===id),ids=themedSkills.filter(k=>k.themeId===a.themeId).slice(0,count).map(k=>k.id);
 s.augments=[id];s.hp=hp;s.steps=steps;s.turn=steps;s.levels.commandSlots=4;
 s.orders=ids.length?ids.map(id=>({...rule(id),...(disabled?{disabled:true}:{})})):[{id:'cards',cards:true,target:'self',conditions:[],effect:{kind:'action',id:'stairs'}}];
 for(const id of ids)grantCard(s,'skill:'+id);
}
function snapshot(s){
 const keys=['kills','floorKills','turn','steps','player','hp','phase','rngState','shards','experience','level','skillUses','themeState','guardHits','mended','warped','heroWeakenedHits','trapStatus'];
 const enemies=s.enemies.map(e=>{const o=Object.fromEntries(['baseId','x','y','hp','maxHp','weakenedHits','trapStatus','attack','defense','reinforcement','reinforcementTier'].filter(k=>e[k]!==undefined).map(k=>[k,copy(e[k])]));if(e.control){o.control=copy(e.control);o.control.themeState=o.control.state;delete o.control.state;}return o;});
 return {...Object.fromEntries(keys.filter(k=>s[k]!==undefined).map(k=>[k,copy(s[k])])),enemies};
}
const skills=[];
for(const skill of themedSkills)for(const enemy of[false,true]){
 if(enemy&&['trap-step','treasure-bet','homeward'].includes(skill.id))continue;
 for(const variant of['injured','full','critical','distant','rooted','locked','used','half','above-half','time-98','time-99','time-198','time-199','root-end','root-expired','lock-end','lock-expired',...(['mend','warp'].includes(skill.id)?['legacy-used']:[])]){
  const s=copy(base);setupSkill(s,skill.id,enemy,variant);tick(s);
  skills.push({id:skill.id,enemy,variant,expected:snapshot(s)});
 }
}
const augments=[];
for(const a of themedAugments)for(const count of[0,1,3,6])for(const hp of[1,26,27,43,44,54])for(const steps of[0,39,40,59,60,99,100,199,200]){
 const s=copy(base);setupAugment(s,a.id,count,hp,steps,false);
 augments.push({id:a.id,count,hp,steps,disabled:false,expected:{stars:augmentStars(s,a.id),params:augmentStats(s,a.id),stats:stats(s)}});
}
for(const a of themedAugments){const s=copy(base);setupAugment(s,a.id,6,26,200,true);augments.push({id:a.id,count:6,hp:26,steps:200,disabled:true,expected:{stars:augmentStars(s,a.id),params:augmentStats(s,a.id),stats:stats(s)}});}
// Run real turns on both sides of probability and reinforcement boundaries.
const interactions=[];
function record(name,patch,turns=1){
 const s=Object.assign(copy(base),copy(patch)),expected=[];
 for(let t=0;t<turns&&s.phase==='explore';t++){tick(s);expected.push(snapshot(s));}
 interactions.push({name,patch,expected});
}
for(const [skill,bonus] of [
 ['coin-strike',['critical','risky-blade','pity','destiny']],
 ['bite',['leech','blood','desperate','double-strike']],
 ['shield-bash',['first-shield','shell','moon','reserve']],
 ['gamble-heal',['enlightenment','destiny','undying']],
 ['life-bet',['blood-pact','leech','critical','pity']],
 ['sweep',['surrounded','hunter','double-strike','risky-blade']]
]){
 for(let seed=1;seed<=24;seed++){
  const s=copy(base);setupSkill(s,skill,false,'injured');
  if(skill==='sweep')s.enemies.push({...s.enemies[0],x:9});
  record(skill+'/'+seed,{rngState:Math.imul(seed,2654435761)>>>0,hp:s.hp,orders:s.orders,ownedCards:s.ownedCards,abilities:s.abilities,enemies:s.enemies,augments:bonus,turn:199,steps:199},4);
 }
}
for(const reinforcement of [false,true])for(const seed of [1,17,808,9191]){
 record('kill/'+reinforcement+'/'+seed,{rngState:seed,orders:[],enemies:[{...base.enemies[0],hp:1,reinforcement}],augments:['hunter','leech','blood-pact','double-strike'],hp:25});
}
record('continuous-stay',{steps:294,turn:294,orders:[],items:[],enemies:[],trapStatus:{snare:5000},rngState:771},300);
for(const floor of [6,11,16,21,26,29,30])for(const step of [299,300,301,359,360,480,540,780,1020,1200]){
 record('spawn/'+floor+'/'+step,{floor,steps:step-1,turn:step-1,rngState:floor*step,orders:[],items:[],enemies:[]});
}
for(const [name,extra] of Object.entries({stop:{debugUsed:true,debugNoReinforcements:true},stale:{debugUsed:false,debugNoReinforcements:true},full:{enemies:Array.from({length:16},(_,i)=>({...base.enemies[0],x:20+i,y:20,period:7}))}})){
 record(name,{steps:299,turn:299,orders:[],items:[],enemies:[],...extra});
}
console.log('STAY',interactions.find(c=>c.name==='continuous-stay').expected.at(-1).steps);
console.log('INTERACTIONS',interactions.length,interactions.flatMap(c=>c.expected).length);
const data={base,skills,augments,interactions},compact=JSON.stringify(data),path='godot/tests/boundaries-reference.json',artifact={format:'native-boundaries/1',data:gzipSync(compact).toString('base64')};
if(process.argv.includes('--check')){const stored=JSON.parse(fs.readFileSync(path,'utf8'));if(stored.format!==artifact.format||gunzipSync(Buffer.from(stored.data,'base64')).toString('utf8')!==compact)throw Error('Regenerate boundary reference');}else fs.writeFileSync(path,JSON.stringify(artifact)+'\n');
console.log('BOUNDARY_REFERENCE',skills.length,'skill turns,',augments.length,'augment stat boundaries (synthetic fixtures)');
