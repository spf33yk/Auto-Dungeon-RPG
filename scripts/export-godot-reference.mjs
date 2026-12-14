// Authoring-time export only. The Godot game never executes JavaScript rules.
import fs from 'node:fs';
import crypto from 'node:crypto';
import * as d from '../data.js';
import {cardCatalog} from '../card-catalog.js';
import {INITIAL_CARDS} from '../card-access.js';
import {augments} from '../augments.js';
import {AUGMENT_GROWTH} from '../augment-growth.js';
import {augmentStrength} from '../augment-strength.js';
import {buildThemes,themedSkills} from '../build-themes.js';
import {bossSkills,fieldEvents} from '../field-events.js';
import {EXTENSIONS} from '../extensions.js';
import {TRAPS} from '../traps.js';
import {thoughtText} from '../thought-view.js';
import * as story from '../story-text.js';
import {normalEndingLines} from '../normal-ending.js';
import {awakeningLines} from '../awakening.js';
import {random,newGame,beginExploration,tick,chooseAugment,chooseChestCard} from '../game-engine.js';
import {generateDungeonLayout} from '../dungeon-layout.js';
import {SKILL_EFFECT_FORMAT} from '../skill-effect-art.js';
const check=process.argv.includes('--check');
const canonicalText=path=>fs.readFileSync(path,'utf8').replace(/^\uFEFF/,'').replace(/\r\n/g,'\n');
const write=(path,value,pretty=true)=>{
 const text=JSON.stringify(value,null,pretty?2:undefined)+'\n';
 if(check){if(!fs.existsSync(path)||canonicalText(path)!==text)throw Error('Regenerate native reference: '+path);}
 else fs.writeFileSync(path,text);
};
const augmentDescriptions=Object.fromEntries(augments.map(a=>[a.id,[0,1,3,6].map(n=>{
 const ids=themedSkills.filter(k=>k.themeId===a.themeId).slice(0,n).map(k=>k.id);
 return augmentStrength(a,{augments:[a.id],ownedCards:ids.map(id=>'skill:'+id),abilities:ids,orders:ids.map(id=>({cards:true,effect:{kind:'skill',id}}))});
})]));
const data={zones:d.zones,monsters:d.monsters,equipment:d.equipment,upgrades:d.skills,rewards:d.rewardDefinitions,enemyDropTables:d.enemyDropTables,cards:cardCatalog,initialCards:INITIAL_CARDS,augments,growth:AUGMENT_GROWTH,themes:buildThemes,skills:themedSkills,bossSkills,fieldEvents,extensions:EXTENSIONS,traps:TRAPS,story:{opening:[awakeningLines(0),awakeningLines(1)],ending:{first:normalEndingLines(0,'first'),will:normalEndingLines(1,'will'),missed:normalEndingLines(1,'missed')},fragments:[0,1].map(n=>Object.fromEntries([8,14,19,25].map(f=>[f,story.storyFragment(f,n)]))),boss:[0,1].map(n=>Object.fromEntries([11,21,30].map(f=>[f,story.bossMemory(f,n)]))),willPickup:story.WILL_PICKUP_LINE,willUnlock:story.WILL_UNLOCK_LINE},augmentDescriptions};
write('godot/data/definitions.json',data);
const intents=['','固定指示：古びた遺書の宝箱を取得','固定指示：宝箱を取得','進路の敵に向き合う','封じられた宝箱。まだ思い出せない','階段は封印中。中ボスを倒す必要がある','階段を封じる門番の気配','基本行動：見つけた階段へ向かう','基本行動：探索を終え、階段へ',
 ...cardCatalog.filter(c=>['skill','action'].includes(c.kind)).map(c=>'カード指示：'+c.name),
 ...d.monsters.map(m=>'隣接する'+m.name+'と交戦')];
write('godot/data/field-thoughts.json',{opening:[0,1].map(story.openingThought),lines:Object.fromEntries(intents.map(i=>[i,thoughtText(i)]))});
write('godot/data/effects.json',SKILL_EFFECT_FORMAT);
const cases=[];
for(const seed of [1,808,20261203])for(const floor of [1,6,11,16,25]){
 const rng=random(seed+floor*997),map=generateDungeonLayout(floor,rng,{layout:'rooms'});
 cases.push({seed:seed+floor*997,floor,grid:map.grid,rooms:map.rooms,start:map.start,end:map.end});
}
write('godot/tests/layout-reference.json',cases,false);
const initialFields=['grid','rooms','player','stairs','enemies','items','traps','obstacles','ownedCards','hp','shards','level','rngState','gimmick'];
write('godot/tests/initial-reference.json',[1,808,20261203].map(seed=>{
 const state=newGame(seed);return{seed,state:Object.fromEntries(initialFields.map(k=>[k,state[k]]))};
}),false);
const fields=['player','enemies','items','hp','experience','level','rngState','steps','phase','shards','kills'];
const turns=[];
for(const seed of [1,808,20261203]){
 const s=newGame(seed);beginExploration(s);const augment=s.augmentOffer.choices[0];chooseAugment(s,augment);beginExploration(s);
 const frames=[];
 for(let i=0;i<180&&s.phase==='explore';i++){
  if(s.cardOffer)chooseChestCard(s,s.cardOffer.choices[0]);
  if(s.augmentOffer)chooseAugment(s,s.augmentOffer.choices[0]);
  tick(s);frames.push(JSON.parse(JSON.stringify(Object.fromEntries(fields.map(k=>[k,s[k]])))));
 }
 turns.push({seed,augment,frames});
}
write('godot/tests/turn-reference.json',turns,false);
const inputs=['game-engine.js','data.js','card-orders.js','card-catalog.js','card-access.js','build-themes.js','augment-growth.js','augment-strength.js','field-events.js','story-text.js','normal-ending.js','awakening.js','dungeon-layout.js','skill-effect-art.js'];
write('godot/data/REFERENCE.json',{comparisonBaseline:'ab31cd5',textNormalization:'UTF-8 without BOM, LF',definitionInputs:Object.fromEntries(inputs.map(p=>[p,crypto.createHash('sha256').update(canonicalText(p)).digest('hex')])),executableCode:false});
console.log((check?'Checked':'Exported')+' native data: 52 cards, 30 skills, 30 augments, 15 layouts, 3 initial states, '+turns.reduce((n,c)=>n+c.frames.length,0)+' turns');
