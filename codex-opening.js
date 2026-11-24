import{scene,WIDTH,HEIGHT}from'./codex-case-model.js';
import{prepareCaseTextures}from'./codex-case-textures.js';
import{createDepthRenderer}from'./codex-depth-renderer.js';
export const CODEX_OPEN_DURATION=2000,CODEX_CLOSE_DURATION=2000;
// All coordinates share the same registered 1200 x 798 book; the larger surface contains lifted sheets.
export function createCodexOpening(ctx,paper,caseImage,{createCanvas=()=>document.createElement('canvas'),createRenderer=createDepthRenderer}={}){
 const textures=prepareCaseTextures(caseImage,paper,.10,{createCanvas}),gpu=createCanvas();gpu.width=WIDTH;gpu.height=HEIGHT;
 let render,surface=gpu,position=1,fallbackCanvas;
 const result={animated:true,staticImage:'',draw(p){position=Math.max(0,Math.min(1,p));render(position);ctx.clearRect(0,0,1200,1200);ctx.drawImage(surface,-100,-98);}};
 function fallback(p){fallbackCanvas??=createCanvas();fallbackCanvas.width=WIDTH;fallbackCanvas.height=HEIGHT;surface=fallbackCanvas;const g=surface.getContext('2d');g.clearRect(0,0,WIDTH,HEIGHT);g.save();g.translate(100,298);
 if(p>=.5){g.drawImage(textures.spine,258.4375,0,83.125,798,584,0,32,798);g.drawImage(textures.left,0,0);g.drawImage(textures.right,600,0);g.drawImage(textures.paper,58,29,542,710);g.drawImage(textures.paper,600,29,542,710);}else{g.drawImage(textures.spine,258.4375,0,83.125,798,575,0,32,798);g.drawImage(textures.front,600,0);}g.restore();}
 function registerStatic(){render(1);const c=createCanvas();c.width=1200;c.height=798;c.getContext('2d').drawImage(surface,100,298,1200,798,0,0,1200,798);result.staticImage=c.toDataURL?c.toDataURL():'';}
 try{const draw=createRenderer(gpu,textures);render=p=>draw(scene(p,56));}catch{result.animated=false;render=fallback;}
 registerStatic();gpu.addEventListener?.('webglcontextlost',event=>{event.preventDefault();result.animated=false;render=fallback;registerStatic();result.onStaticImage?.(result.staticImage);result.draw(position);});
 return result;
}
