// Replay legal UI operations; never inject HP, gear, upgrades, cards or RNG state.
import fs from 'node:fs';
import {gzipSync,gunzipSync} from 'node:zlib';
import {newGame,beginExploration,tick,ascend,stats} from '../engine.js';
import {prepareAuditRun,resolveOffer} from './verify-clearability.js';
const output='godot/tests/journey-reference.json';
const copy=x=>JSON.parse(JSON.stringify(x));
function snapshot(s){
 const keys=['phase','floor','turn','steps','hp','experience','level','shards','kills','rngState','player','letter','ownedCards','augments'];
 return {...Object.fromEntries(keys.filter(k=>s[k]!==undefined).map(k=>[k,copy(s[k])])),stats:stats(s),enemies:s.enemies.map(e=>[e.baseId,e.x,e.y,e.hp]),profile:{normalClears:s.profile.normalClears,trueEnding:s.profile.trueEnding}};
}
const cases=[];
for(const spec of [{seed:1001,policy:'loot',rounds:1},{seed:419917,policy:'direct',rounds:2},{seed:9112424,policy:'control',rounds:2}]){
 const operations=[];let s;
 for(let round=0;round<spec.rounds;round++){
  s=newGame(spec.seed+round*19,s?.profile);operations.push({action:'new',seed:s.seed,expected:snapshot(s)});
  const metrics={augments:[],cards:[]};let loops=0;
  while(!['dead','ending'].includes(s.phase)){
   if(++loops>60000)throw Error('Journey did not finish');
   let op;
   if(s.augmentOffer||s.cardOffer){
    const augment=!!s.augmentOffer,offer=s.cardOffer;
    if(!resolveOffer(s,spec.policy,metrics))throw Error('Reward not resolved');
    op=augment?{action:'augment',id:metrics.augments.at(-1)}:{action:'card',key:metrics.cards.at(-1),kind:offer.selectedKind};
   }else if(s.phase==='prepare'){
    const before={...s.levels};prepareAuditRun(s,spec.policy);
    const upgrades=[];for(const id of ['commandSlots','scout'])for(let i=before[id];i<s.levels[id];i++)upgrades.push(id);
    op={action:'prepare',upgrades,orders:copy(s.orders)};
   }else if(s.phase==='awakening'){beginExploration(s);op={action:'begin'};}
   else if(s.phase==='cleared'){ascend(s);op={action:'ascend'};}
   else if(s.phase==='explore'){tick(s);op={action:'tick'};}
   else throw Error('Unexpected phase '+s.phase);
   operations.push({...op,expected:snapshot(s)});
   // Preparation is an editable phase. Commit its selected instructions with begin.
   if(op.action==='prepare'){beginExploration(s);operations.push({action:'begin',expected:snapshot(s)});}
  }
  if(round===0&&spec.rounds>1&&s.phase!=='ending')throw Error('First journey failed: '+spec.seed);
 }
 cases.push({...spec,operations});
 console.log(spec.policy,s.phase,s.runEnding,s.turn,operations.length);
}
const compact=JSON.stringify(cases);const artifact={format:'native-legal-journey/1',data:gzipSync(compact).toString('base64')};
if(process.argv.includes('--check')){
 const stored=JSON.parse(fs.readFileSync(output,'utf8'));
 if(stored.format!==artifact.format||gunzipSync(Buffer.from(stored.data,'base64')).toString('utf8')!==compact)throw Error('Regenerate legal journey reference');
}else fs.writeFileSync(output,JSON.stringify(artifact)+'\n');
console.log('LEGAL_JOURNEY_REFERENCE',cases.length,'cases',cases.reduce((n,c)=>n+c.operations.length,0),'operations');
