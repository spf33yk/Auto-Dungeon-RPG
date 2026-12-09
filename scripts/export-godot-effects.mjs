import fs from 'node:fs';
import {skillEffectFrame,skillEffectBox,heroSkillCenter,enemySkillCenter} from '../skill-effects.js';
import {SKILL_EFFECT_FORMAT as format} from '../skill-effect-art.js';
import {drawTrapEffects} from '../trap-effects.js';
import {warningTiles} from '../boss-techniques-view.js';
const data={frames:[],boxes:[],heroes:[],enemies:[],traps:[],warnings:[]};
let t=0;const times=new Set([-1,0,2799,2800]);for(const duration of format.durationsMs){t+=duration;for(const delta of[-1,0,1])times.add(t+delta);}
for(const time of [...times].sort((a,b)=>a-b))for(const reduced of[false,true])data.frames.push({time,reduced,frame:skillEffectFrame({time:0},time,format,{reducedMotion:reduced})});
for(const id of Object.keys(format.skills))for(const size of[32,64,96])data.boxes.push({id,size,box:skillEffectBox(format.skills[id],{x:314.5,y:271.25},format,size)});
for(const actor of['mukuro','segare'])for(const size of[32,64,96]){const definition=JSON.parse(fs.readFileSync('art/characters/'+actor+'-march64-v1/sprites.json','utf8'));data.heroes.push({actor,size,center:heroSkillCenter({x:3.25,y:6.5},definition,{offsetX:4,offsetY:-2},size,format)});}
for(let index=-1;index<25;index++)for(const size of[32,64,96])data.enemies.push({index,size,center:enemySkillCenter({x:96,y:64,width:size,height:size},index<0?null:{x:index%5*64,y:Math.floor(index/5)*64},format)});
for(const type of['spike','teleport','snare','weaken','alarm','mist'])for(const time of[-1,0,100,840,1007,1008,1200,2200,2399,2400])for(const reduced of[false,true])for(const destination of[null,{x:9,y:7}]){
 const event={type,start:0,at:{x:3,y:4},hero:false,destination},draws=[],ctx={save(){},restore(){},globalAlpha:1,drawImage(_atlas,...values){draws.push({values,alpha:this.globalAlpha});}};
 drawTrapEffects(ctx,[event],time,{complete:true,naturalWidth:384,naturalHeight:256},()=>true,{reducedMotion:reduced});data.traps.push({event,time,reduced,draws});
}
for(const id of['boss-b20','boss-b10','boss-b1'])for(const origin of[{x:0,y:0},{x:5,y:5}]){const state={grid:Array.from({length:10},(_,y)=>Array.from({length:12},(_,x)=>+(x!==4||y!==4)))},enemy={baseId:id,bossCast:{origin,target:{x:6,y:5}}};data.warnings.push({state,enemy,tiles:warningTiles(state,enemy)});}
const output='godot/tests/effects-reference.json',text=JSON.stringify(data,(_k,v)=>typeof v==='number'?Math.round(v*1e8)/1e8:v)+'\n';if(process.argv.includes('--check')){if(fs.readFileSync(output,'utf8').replace(/\r\n/g,'\n')!==text)throw Error('Regenerate effects reference');}else fs.writeFileSync(output,text);console.log('EFFECTS_REFERENCE '+data.boxes.length+' anchors, '+data.frames.length+' frame boundaries, '+data.traps.length+' trap samples');
