// Existing JS predictor is an authoring oracle, never a Godot runtime dependency.
import fs from 'node:fs';
import {gzipSync,gunzipSync} from 'node:zlib';
import {forecastExploration,summarizeForecast} from '../exploration-forecast.js';
import {prepareAuditRun} from './verify-clearability.js';
import {newGame,beginExploration,chooseAugment} from '../engine.js';
const unpack=file=>JSON.parse(gunzipSync(Buffer.from(JSON.parse(fs.readFileSync(file,'utf8')).data,'base64')));
const copy=x=>structuredClone(x),cases=[];
const inputCases=unpack('godot/tests/save-import-reference.json');
const metrics=r=>({samples:r.samples,chance:r.clearRate,turns:r.turns,reserve:r.remainingHp,incomplete:r.incomplete,chests:r.chests,...(r.rows?{rows:r.rows.map(({name,...row})=>row)}:{})});
for(const [name,samples] of [['direct/0/7/prepare',10],['direct/0/7/prepare',20],['direct/0/7/prepare',30],['direct/0/11/prepare',10],['direct/0/21/prepare',10],['direct/0/30/prepare',10],['control/1/11/prepare',10],['control/1/21/prepare',10],['control/1/30/prepare',10]]){
 const state=copy(inputCases.find(c=>c.name===name).state);prepareAuditRun(state,name.split('/')[0]);
 const before=JSON.stringify(state),expected=metrics(await forecastExploration(state,{samples,yieldTask:async()=>{}}));
 if(JSON.stringify(state)!==before)throw Error('Oracle mutated input');
 cases.push({name,samples,state,expected});
 console.log(name,samples,JSON.stringify(expected));
}
const trapped=newGame(808);beginExploration(trapped);chooseAugment(trapped,trapped.augmentOffer.choices[0]);
trapped.phase='prepare';trapped.grid=trapped.grid.map(r=>r.map(()=>0));trapped.grid[trapped.player.y][trapped.player.x]=1;
trapped.rooms=[];trapped.enemies=[];trapped.items=[];trapped.traps=[];
cases.push({name:'synthetic/1200-turn-cap',samples:10,state:trapped,synthetic:true,expected:metrics(await forecastExploration(trapped,{samples:10,yieldTask:async()=>{}}))});
const mixed=newGame(1001);beginExploration(mixed);chooseAugment(mixed,mixed.augmentOffer.choices[0]);
mixed.phase='prepare';mixed.hp=30;mixed.augments=['critical'];
for(const samples of[10,20,30])cases.push({name:'synthetic/mixed-clear-and-defeat',samples,state:copy(mixed),synthetic:true,expected:metrics(await forecastExploration(mixed,{samples,yieldTask:async()=>{}}))});
const reasons=copy(mixed),rule=(kind,id,target='self')=>({id:'cards',cards:true,target,conditions:[],effect:{kind,id}});
reasons.orders=[rule('action','stairs'),{...rule('action','wait'),disabled:true},rule('skill','first-aid'),rule('action','wait','enemy'),rule('action','stairs')];
reasons.themeState.used=['first-aid'];reasons.skillUses=['first-aid'];reasons.seen=reasons.grid.map(r=>r.map(Boolean));
reasons.enemies=[{...reasons.enemies[0],x:reasons.player.x+1,y:reasons.player.y,aggro:true}];reasons.grid[reasons.player.y][reasons.player.x+1]=1;
for(const snared of[false,true]){
 const state=copy(reasons);if(snared){state.hp=1;state.trapStatus.snare=5000;}
 cases.push({name:'synthetic/reasons-'+(snared?'intercepted':'combined'),samples:10,state,synthetic:true,expected:metrics(await forecastExploration(state,{samples:10,yieldTask:async()=>{}}))});
}
const summaries=[
 [{phase:'dead',turns:2,hpRatio:0},{phase:'cleared',turns:101,hpRatio:.5},{phase:'cleared',turns:9,hpRatio:.75},{phase:'explore',turns:1200,hpRatio:.125}],
 [{phase:'dead',turns:12,hpRatio:0},{phase:'explore',turns:1200,hpRatio:.25}],
 Array.from({length:30},(_,i)=>({phase:i===0?'cleared':'dead',turns:7,hpRatio:i===0?.15:0}))
].map(runs=>({runs,expected:metrics(summarizeForecast(runs))}));
const output='godot/tests/forecast-reference.json',compact=JSON.stringify({cases,summaries}),artifact={format:'native-forecast/1',data:gzipSync(compact).toString('base64')};
if(process.argv.includes('--check')){
 const stored=JSON.parse(fs.readFileSync(output,'utf8'));
 if(stored.format!==artifact.format||gunzipSync(Buffer.from(stored.data,'base64')).toString('utf8')!==compact)throw Error('Regenerate forecast reference');
}else fs.writeFileSync(output,JSON.stringify(artifact)+'\n');
console.log('FORECAST_REFERENCE',cases.length,'inputs',summaries.length,'summaries; synthetic cap is not balance evidence');
