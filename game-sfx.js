import {SFX_CUES} from './sfx-assets.js';
export class GameSfx {
 constructor({context=()=>new (globalThis.AudioContext||globalThis.webkitAudioContext)(),load=url=>fetch(url,{signal:AbortSignal.timeout(30000)}),now=()=>performance.now(),muted=()=>false}={}){Object.assign(this,{makeContext:context,load,now,muted});this.enabled=true;this.volume=30;this.buffers=new Map();this.voices=[];this.last=new Map();this.epoch=0;}
 configure({enabled=this.enabled,volume=this.volume}={}){this.enabled=enabled;this.volume=Math.max(0,Math.min(100,Number(volume)||0));if(!enabled||!this.volume||this.muted())this.stop();else for(const v of this.voices)v.gain.gain.value=this.volume/100*.18*SFX_CUES[v.id].gain;}
 ready(){return this.loading??=this.preload().catch(e=>{this.loading=null;throw e;});}
 async preload(){this.context??=this.makeContext();await Promise.all(Object.entries(SFX_CUES).map(async([id,cue])=>{const r=await this.load(cue.url);if(!r.ok)throw Error('SFX '+id+' HTTP '+r.status);const b=await this.context.decodeAudioData(await r.arrayBuffer());this.buffers.set(id,b);}));}
 stop(){this.epoch++;for(const v of [...this.voices])v.source.stop();this.voices=[];}
 play(id){if(!SFX_CUES[id]||!this.enabled||!this.volume||this.muted()||!this.buffers.has(id))return false;const at=this.now();if(at-(this.last.get(id)??-Infinity)<100)return false;this.last.set(id,at);const epoch=this.epoch;
 const start=()=>{if(epoch!==this.epoch||!this.enabled||!this.volume||this.muted())return;const cue=SFX_CUES[id];if(this.voices.length>=6){const victim=[...this.voices].sort((a,b)=>SFX_CUES[a.id].priority-SFX_CUES[b.id].priority)[0];if(SFX_CUES[victim.id].priority>cue.priority)return;victim.source.stop();this.voices=this.voices.filter(v=>v!==victim);}
 const source=this.context.createBufferSource(),gain=this.context.createGain(),voice={id,source,gain};source.buffer=this.buffers.get(id);gain.gain.value=this.volume/100*.18*cue.gain;source.connect(gain);gain.connect(this.context.destination);source.onended=()=>{source.disconnect();gain.disconnect();this.voices=this.voices.filter(v=>v!==voice);};this.voices.push(voice);source.start();};
 if(this.context.state==='suspended')this.context.resume().then(start).catch(()=>{});else start();return true;}
}
export function skillSound(id){if(id.startsWith('boss-'))return id;if(['first-aid','breathe','small-prayer','mend','gamble-heal','bite'].includes(id))return 'heal';if(['warp','homeward'].includes(id))return 'warp';if(['iron-stance','shield-stance','shield-bash','guard','fortress'].includes(id))return 'guard';return 'skill';}
