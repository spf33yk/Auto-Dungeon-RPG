// Authoring oracle only: real v16 exports at legal journey checkpoints.
import fs from 'node:fs';
import {gzipSync,gunzipSync} from 'node:zlib';
import {newGame,beginExploration,tick,ascend,stats,validateSave} from '../engine.js';
import {prepareAuditRun,resolveOffer} from './verify-clearability.js';
import {startExchange,chooseExchange} from '../extensions.js';
const copy=x=>JSON.parse(JSON.stringify(x));
const output='godot/tests/save-import-reference.json',cases=[],covered=new Set();
function snapshot(s){
 const keys=['phase','floor','hp','experience','level','shards','rngState','steps','turn','player','ownedCards','augments','skillUses','themeState','cardOffer','augmentOffer','letter','levels','extensions'];
 return {...Object.fromEntries(keys.filter(k=>s[k]!==undefined).map(k=>[k,copy(s[k])])),stats:stats(s),enemies:s.enemies.map(e=>[e.baseId,e.x,e.y,e.hp]),profile:{normalClears:s.profile.normalClears,trueEnding:s.profile.trueEnding}};
}
for(const policy of ['direct','control']){
 let s;const seed=policy==='direct'?419917:9112424;
 for(let round=0;round<2;round++){
  s=newGame(seed+round*19,s?.profile);const metrics={augments:[],cards:[]};let loops=0;
  while(true){
   if(++loops>60000)throw Error('Journey did not finish');
   const tags=[s.phase,s.cardOffer?'card-'+(s.cardOffer.selectedKind||'category'):'',s.augmentOffer?'augment':'',s.enemies.some(e=>e.bossCast)?'boss-cast':'',s.enemies.some(e=>e.control)?'control':'',Object.keys(s.themeState.buffs).length?'buff':''].filter(Boolean).join('/');
   const name=`${policy}/${round}/${s.floor}/${tags}`,capture=!covered.has(name),before=capture?copy(s):null;
   if(capture&&!validateSave(before))throw Error('Invalid browser fixture: '+name);
   let action={kind:'none'};
   if(s.augmentOffer||s.cardOffer){
    const augment=!!s.augmentOffer,offer=s.cardOffer;
    if(!resolveOffer(s,policy,metrics))throw Error('Reward not resolved');
    action=augment?{kind:'augment',id:metrics.augments.at(-1)}:{kind:'card',key:metrics.cards.at(-1),selectedKind:offer.selectedKind||null};
   }else if(['dead','ending'].includes(s.phase)){}
   else if(s.phase==='prepare'){prepareAuditRun(s,policy);action={kind:'prepare'};}
   else if(s.phase==='awakening'){beginExploration(s);action={kind:'begin'};}
   else if(s.phase==='cleared'){ascend(s);action={kind:'ascend'};}
   else if(s.phase==='explore'){tick(s);action={kind:'tick'};}
   if(capture){covered.add(name);cases.push({name,state:before,action,expected:action.kind==='prepare'?null:snapshot(s)});}
   if(action.kind==='none')break;
   if(action.kind==='prepare')beginExploration(s);
  }
  if(s.phase!=='ending')throw Error('Legal journey failed');
 }
}
// Paid candidate selection is a saveable intermediate state; no second fee on resume.
const exchange=copy(cases.find(c=>c.state.phase==='prepare'&&c.state.shards>=10&&['action:retreat','action:wait'].every(k=>c.state.ownedCards.includes(k))&&!c.state.orders.some(r=>['retreat','wait'].includes(r.effect.id))).state);
if(!startExchange(exchange,['action:retreat','action:wait']))throw Error('Exchange fixture failed');
const before=copy(exchange),key=exchange.exchangeOffer.choices[0];
if(!validateSave(before)||!chooseExchange(exchange,key))throw Error('Invalid exchange fixture');
cases.push({name:'paid-exchange',state:before,action:{kind:'exchange',key},expected:snapshot(exchange)});
const compact=JSON.stringify(cases),artifact={format:'browser-v16-import/1',data:gzipSync(compact).toString('base64')};
if(process.argv.includes('--check')){
 const stored=JSON.parse(fs.readFileSync(output,'utf8'));
 if(stored.format!==artifact.format||gunzipSync(Buffer.from(stored.data,'base64')).toString('utf8')!==compact)throw Error('Regenerate browser import reference');
}else fs.writeFileSync(output,JSON.stringify(artifact)+'\n');
console.log('SAVE_IMPORT_REFERENCE',cases.length,'legal checkpoints; controlled',cases.filter(c=>c.state.enemies.some(e=>e.control)).length,'boss casts',cases.filter(c=>c.state.enemies.some(e=>e.bossCast)).length);
