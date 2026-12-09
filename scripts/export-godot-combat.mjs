import fs from 'node:fs';
import {createCombatFeedback,queueCombatFeedback,advanceCombatFeedback,hitPresentation,combatShake,feedbackGhosts,ghostOpacity} from '../combat-feedback.js';
const cases=[];
for(const speed of[.5,1,2,4])for(const reduced of[false,true])for(const boss of[false,true]){
 const actor={x:6,y:5,hp:0,boss,type:'slime'},other={x:5,y:6,hp:20},state={enemies:[other]};
 const hits=[{x:6,y:5,damage:7,hero:false,impact:'melee',source:{x:5,y:5}},{x:6,y:5,damage:2,hero:false,impact:'melee',source:{x:5,y:5}},{x:5,y:5,damage:3,hero:true,impact:'melee',source:{x:5,y:6}},{x:5,y:5,damage:1,hero:true,impact:'trap'},{x:5,y:6,damage:4,hero:false,impact:'skill',skill:true,skillId:'sweep',source:{x:5,y:5}}];
 const f=createCombatFeedback();queueCombatFeedback(f,hits,[{x:actor.x,y:actor.y,actor},{x:other.x,y:other.y,actor:other}],state,{speed,heroDuration:300,enemyDuration:Math.min(360,300/speed)});
 const frames=[];for(const time of[0,16,33,50,67,105,135,150,200,300,350,400,540,850,1000]){const fired=advanceCombatFeedback(f,time,{reducedMotion:reduced});frames.push({time,clock:f.time,actorTime:f.actorTime,hold:f.holdUntil,fired:fired.map(e=>e.id),enemy:hitPresentation(f,actor,{reducedMotion:reduced}),hero:hitPresentation(f,null,{hero:true,reducedMotion:reduced}),shake:combatShake(f,{reducedMotion:reduced}),ghosts:feedbackGhosts(f,state.enemies).length,opacity:ghostOpacity(f,actor)});}
 cases.push({speed,reduced,boss,hits,frames});
}
const output='godot/tests/combat-reference.json',text=JSON.stringify(cases,(_k,v)=>typeof v==='number'?Math.round(v*1e8)/1e8:v)+'\n';
if(process.argv.includes('--check')){if(fs.readFileSync(output,'utf8').replace(/\r\n/g,'\n')!==text)throw Error('Regenerate combat reference');}else fs.writeFileSync(output,text);
console.log('COMBAT_REFERENCE '+cases.length+' contact/stop/knock/flash/shake/ghost cases');
