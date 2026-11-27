import fs from 'node:fs';import path from 'node:path';import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
const studio=path.resolve(process.argv[2]||'C:/Users/81908/.agents/skills/lumina-sfx'),root=path.dirname(fileURLToPath(import.meta.url));fs.mkdirSync(root+'/designs',{recursive:true});
const layer=(id,pitchShift=0,gain=1,offsetSec=0)=>({id,gain,offsetSec,macros:{pitchShift,space:'dry',wetness:0}});
const cues=[
['ui-focus','選択位置の移動','UI','settings-focus-felt-tick',-3],
['ui-tab','タブの切り替え','UI','settings-tab-walnut-detent',-3],
['ui-confirm','決定・適用','UI','settings-apply-overcentre-latch',-3],
['ui-back','戻る・閉じる','UI','settings-back-suede-release',-3],
['ui-toggle-on','設定オン','UI','settings-toggle-engage-brass',-4],
['ui-toggle-off','設定オフ','UI','settings-toggle-off-cork',-4],
['ui-slider','音量等の目盛り','UI','settings-slider-knurled-index',-3],
['card-lift','カードを持ち上げる','カード','menu-item-lifted-for-dragging',-3],
['card-seat','カードが土台にはまる','カード','inventory-magnet-seat',-4],
['card-reject','配置できない・警告','カード',null,0,[layer('settings-list-edge-felt-bumper',-5),layer('settings-list-edge-felt-bumper',-8,.8,.11)]],
['reward-select','報酬・オーグメントの決定','報酬',null,0,[layer('settings-toggle-engage-brass',-3,.6),layer('crystal-pickup-tick',-4,.65,.035)]],
['reroll','候補のリロール','報酬',null,0,[layer('book-page-turn',-2,.75),layer('settings-tab-walnut-detent',-3,.5,.25)]],
['book-open','図鑑を開く','図鑑','ledger-opened-across-a-desk',-2],
['book-page','図鑑のページをめくる','図鑑','book-page-turn',-2],
['book-close','図鑑を閉じる','図鑑','book-cover-shut',-3],
['letter','古びた遺書を広げる','図鑑','book-page-turn',-5],
['sword','通常攻撃','戦闘','light-blade-swish',-3],
['critical','会心・連撃','戦闘',null,0,[layer('light-blade-swish',-2),layer('light-blade-swish',-5,.8,.12)]],
['skill','汎用スキル発動','戦闘','shadow-spell-cast',-3],
['hurt','骸の被弾','戦闘','bone-crunch',-3],
['guard','防御・盾の技','戦闘','steel-parry-and-release',-5],
['heal','回復スキル','戦闘','healing-spell-bloom',-2],
['warp','転移','戦闘','blink-teleport',-3],
['trap','罠の発動','探索','mechanical-warning-bell-sharp-trip',-7],
['debuff','弱体化・状態異常','探索','mana-depleted-note',-6],
['pickup','記憶の欠片の取得','探索','crystal-pickup-tick',-4],
['chest','宝箱を開ける','探索','wooden-chest-open',-2],
['floor-clear','階の踏破','探索','rune-puzzle-solved',-3],
['boss-charge','ボスが構える','ボス',null,0,[layer('mana-depleted-note',-9),layer('mana-depleted-note',-6,.75,.32)]],
['boss-b20','封門斬','ボス',null,0,[layer('light-blade-swish',-8,1),layer('steel-parry-and-release',-7,.7,.15)]],
['boss-b10','霧冠の波動','ボス','frost-spell-cast',-7],
['boss-b1','暁門の一撃','ボス',null,0,[layer('portal-snap-closed',-8,.7),layer('rune-puzzle-solved',-5,.8,.1)]],
['boss-cancel','回復で大技を中断','ボス',null,0,[layer('settings-back-suede-release',-4,.5),layer('healing-spell-bloom',-5,.6,.04)]]
];
const catalog=JSON.parse(fs.readFileSync(studio+'/catalog.json','utf8')).sounds;
const results=[];
for(const [id,label,group,source,pitch,layers] of cues){
 const spec={id:'mukuro-'+id,name:label,layers:layers||[layer(source,pitch)],macros:{space:'dry',wetness:0}};
 const specPath=root+'/designs/'+id+'.json';fs.writeFileSync(specPath,JSON.stringify(spec,null,2)+'\n');
 const proc=spawnSync(process.execPath,['scripts/remix.mjs','--spec',specPath,'--format','wav','--extremes','--dest',root],{cwd:studio,encoding:'utf8',maxBuffer:5e6});
 if(proc.status!==0)throw Error(id+' '+proc.stdout+' '+proc.stderr);
 const report=JSON.parse(proc.stdout);if(!report.pass)throw Error(id+' QA failed');
 const sources=spec.layers.map(l=>catalog.find(s=>s.id===l.id));
 results.push({id,label,group,file:'mukuro-'+id+'.wav',design:'designs/'+id+'.json',qa:report,sources});
 fs.writeFileSync(root+'/manifest.json',JSON.stringify({version:1,status:'ゲーム採用',created:'2026-11-28',studio:'Lumina SFX 1.5.0',cues:results},null,2)+'\n');
 console.log(id+' OK '+report.variants+' variants');
}
fs.copyFileSync(studio+'/LICENSE',root+'/LICENSE-LUMINA.txt');
