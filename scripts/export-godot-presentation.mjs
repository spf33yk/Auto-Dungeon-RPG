import fs from 'node:fs';
import {cameraFor} from '../map-view.js';
import {roomMapTiles} from '../map-discovery.js';
import {enemyAttackFrame} from '../enemy-attack-animation.js';
import {characterAttackDuration} from '../character-animation.js';
import {newGame} from '../engine.js';
import {lightingShadeColors} from '../scene-lighting.js';
import {createEnemyIdleSampler} from '../enemy-idle.js';
import {damageFrame} from '../damage-view.js';
const data={camera:[],timing:[],movement:[],attacks:[],minimap:[],shade:[],noise:[],idle:[],damage:[]};
for(const [width,height]of[[1280,720],[1920,1080],[900,600]])for(const fog of[false,true])for(const zoom of[.8,1,1.2])data.camera.push({width,height,fog,zoom,scale:cameraFor({x:3,y:4},fog?2:3,width,height,zoom*100).scale});
for(const speed of[.5,1,2,4])for(const actor of['mukuro','segare']){
 const definition=JSON.parse(fs.readFileSync('art/characters/'+actor+'-march64-v1/sprites.json','utf8'));
 data.timing.push({speed,actor,turn:.420/speed,move:Math.min(190,340/speed)/Math.min(1,speed)/1000,attack:characterAttackDuration(definition,speed)/1000});
}
for(const progress of[0,.1,.25,.5,.75,1,1.5])data.movement.push({progress,x:1+(1-Math.pow(1-Math.min(1,progress),3)),y:2});
for(const progress of[0,.1,.2,.3,.45,.6,.8,1])for(const [x,y]of[[1,0],[0,1],[3,4]])data.attacks.push({progress,x,y,frame:enemyAttackFrame({from:{x:0,y:0},to:{x,y},time:0,duration:300},progress*300)});
for(const seed of[808,1001]){
 const s=newGame(seed);s.themeState.mappedRooms=[2];s.themeState.mappedTiles=[s.stairs.y*47+s.stairs.x];
 const state=Object.fromEntries(['grid','seen','visited','rooms','obstacles','player','themeState'].map(k=>[k,s[k]]));
 data.minimap.push({state,tiles:roomMapTiles(s).sort((a,b)=>a.y-b.y||a.x-b.x)});
}
for(const brightness of[0,25,50,75,100])data.shade.push({brightness,stops:lightingShadeColors(brightness+50).slice(1).map(c=>parseInt(c.slice(-2),16)/255)});
for(let i=0;i<32*24;i++){let n=Math.imul(i+81110,0x45d9f3b);n^=n>>>16;data.noise.push(Math.fround((n>>>0)/4294967295));}
for(const actor of[{baseId:'enemy-0-0',x:3,y:4},{baseId:'enemy-9-1',x:17,y:23}]){
 const sample=createEnemyIdleSampler();
 for(const time of[0,100,350,700,1400,1550])for(const blocked of[false,true])data.idle.push({actor,time,blocked,pose:sample(actor,time,{attacking:blocked})});
}
for(const time of[-1,0,50,100,550,849,850])for(const stack of[0,1,3])data.damage.push({time,stack,frame:damageFrame({time:0,stack},time)});
const output='godot/tests/presentation-reference.json',text=JSON.stringify(data,(_key,value)=>typeof value==='number'?Math.round(value*1e8)/1e8:value)+'\n';
if(process.argv.includes('--check')){if(fs.readFileSync(output,'utf8').replace(/\r\n/g,'\n')!==text)throw Error('Regenerate presentation reference');}
else fs.writeFileSync(output,text);
console.log('PRESENTATION_REFERENCE camera, movement, timing, enemy attacks, room minimap');
