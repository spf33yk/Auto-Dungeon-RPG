// Camera is above the paper: positive z moves the cover toward the reader.
export function bookSurface(progress,u,v){const angle=Math.PI*progress,depth=600*u*Math.sin(angle),perspective=6000/(6000-depth);return{x:600+600*u*Math.cos(angle)*perspective,y:399+(v*798-399)*perspective,z:depth};}

export const CODEX_OPEN_DURATION=1400;
export const CODEX_CLOSE_DURATION=1400;
export function createCodexOpening(ctx,paper,cover,{createCanvas=()=>document.createElement('canvas')}={}){
const texture=()=>{const c=createCanvas();c.width=600;c.height=798;return c;};
const front=texture(),back=texture(),right=texture();const f=front.getContext('2d'),b=back.getContext('2d'),r=right.getContext('2d');
const scale=Math.min(600/cover.naturalWidth,798/cover.naturalHeight);f.drawImage(cover,(600-cover.naturalWidth*scale)/2,0,cover.naturalWidth*scale,cover.naturalHeight*scale);
b.drawImage(paper,0,0,paper.naturalWidth/2,paper.naturalHeight,0,0,600,798);r.drawImage(paper,paper.naturalWidth/2,0,paper.naturalWidth/2,paper.naturalHeight,0,0,600,798);
for(const g of [b,r]){g.fillStyle='rgba(255,245,220,.10)';g.fillRect(g===b?58:6,36,536,710);}
let position=0;

function triangle(img,s,t){ctx.save();ctx.beginPath();ctx.moveTo(t[0].x,t[0].y);ctx.lineTo(t[1].x,t[1].y);ctx.lineTo(t[2].x,t[2].y);ctx.closePath();ctx.clip();const [a,b,c]=s,[p,q,r]=t,D=a.x*(b.y-c.y)+b.x*(c.y-a.y)+c.x*(a.y-b.y);const A=(p.x*(b.y-c.y)+q.x*(c.y-a.y)+r.x*(a.y-b.y))/D,B=(p.y*(b.y-c.y)+q.y*(c.y-a.y)+r.y*(a.y-b.y))/D,C=(p.x*(c.x-b.x)+q.x*(a.x-c.x)+r.x*(b.x-a.x))/D,E=(p.y*(c.x-b.x)+q.y*(a.x-c.x)+r.y*(b.x-a.x))/D,F=(p.x*(b.x*c.y-c.x*b.y)+q.x*(c.x*a.y-a.x*c.y)+r.x*(a.x*b.y-b.x*a.y))/D,G=(p.y*(b.x*c.y-c.x*b.y)+q.y*(c.x*a.y-a.x*c.y)+r.y*(a.x*b.y-b.x*a.y))/D;ctx.transform(A,B,C,E,F,G);ctx.drawImage(img,0,0);ctx.restore();}
function draw(p){position=Math.max(0,Math.min(1,p));const theta=position*Math.PI,co=Math.cos(theta),si=Math.sin(theta);ctx.clearRect(0,0,1200,1000);ctx.save();ctx.translate(0,100);ctx.shadowColor='#0009';ctx.shadowBlur=20;ctx.shadowOffsetY=12;ctx.drawImage(right,600,0);ctx.shadowColor='transparent';
// One continuous board surface: u=0 is the fixed spine, u=1 the free edge.
const point=(u,v)=>bookSurface(position,u,v);
const underside=position>=.5,img=underside?back:front,uv=(u,v)=>({x:(underside?1-u:u)*600,y:v*798});
if(Math.abs(co)>.002){for(let i=0;i<48;i++){const u=i/48,w=(i+1)/48;for(let j=0;j<1;j++){const v=j,h=j+1;const s=[uv(u,v),uv(w,v),uv(w,h),uv(u,h)],t=[point(u,v),point(w,v),point(w,h),point(u,h)];triangle(img,[s[0],s[1],s[2]],[t[0],t[1],t[2]]);triangle(img,[s[0],s[2],s[3]],[t[0],t[2],t[3]]);}}
// Broad, restrained light response follows board orientation, never replacing paper texture.
ctx.beginPath();const a=point(0,0),z=point(1,0),c=point(1,1),d=point(0,1);ctx.moveTo(a.x,a.y);ctx.lineTo(z.x,z.y);ctx.lineTo(c.x,c.y);ctx.lineTo(d.x,d.y);ctx.closePath();ctx.fillStyle=`rgba(20,13,7,${si*.17})`;ctx.fill();}
const shadow=ctx.createLinearGradient(600,0,600+Math.max(2,si*100),0);shadow.addColorStop(0,`rgba(20,12,5,${si*.26})`);shadow.addColorStop(1,'#140c0500');ctx.fillStyle=shadow;ctx.fillRect(600,25,Math.max(2,si*100),748);ctx.strokeStyle=`rgba(91,64,35,${.3+si*.3})`;ctx.lineWidth=2+si*5;ctx.beginPath();ctx.moveTo(600,20);ctx.lineTo(600,778);ctx.stroke();ctx.restore();}
return{draw};
}
