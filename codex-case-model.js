import{CASE_LAYOUT,caseAtlasUV}from'./codex-case-layout.js';
// Registered to the equal-sized panels of continuous-case.png (704 x 960 source units).
export const CASE_FIT={x:7.4,y:0,width:585.2,height:798,radius:18};
export const OUTLINE=(()=>{const {x,y,width:w,height:h,radius:r}=CASE_FIT,points=[];for(const[cx,cy,start]of[[x+w-r,y+r,-Math.PI/2],[x+w-r,y+h-r,0],[x+r,y+h-r,Math.PI/2],[x+r,y+r,Math.PI]])for(let i=0;i<8;i++){const a=start+i/7*Math.PI/2;points.push([(cx+r*Math.cos(a))/600,(cy+r*Math.sin(a))/798]);}return points;})();
export const WIDTH=1400,HEIGHT=1300;
const camera={x:0,y:.25,z:1};
// Straight-on planes stay upright and parallel. Only the edge depth offsets downwards.
export function project({x,y,z}){return{x:700+(x-600),y:700+(y-399)-z*.25,depth:z};}
const W=(x,y,z)=>({x,y,z});
function frontFacing(normal){return normal.x*camera.x+normal.y*camera.y+normal.z*camera.z>0;}
export const coverPhase=p=>Math.max(0,Math.min(1,(p-.02)/.72));
export const leafPhase=(p,i)=>{const start=.06+i*.07,end=[.80,.8666666667,.9333333333,1][i];return Math.max(0,Math.min(1,(p-start)/(end-start)));};
export const BOARD_THICKNESS=5;
export const paperTransfer=p=>Math.max(0,Math.min(1,(p-.74)/.26));
export function casePoint(p,t,u,v,offset=0){const theta=coverPhase(p)*Math.PI,r=Math.max(0,t)/2;return W(600+600*u*Math.cos(theta)-(r+offset)*Math.sin(theta),798*v,12+r+600*u*Math.sin(theta)+(r+offset)*Math.cos(theta));}
export function bindingPoint(p,t,u,v){const y=798*v,A=casePoint(p,t,CASE_FIT.x/600,y/798,BOARD_THICKNESS),B=W(600+CASE_FIT.x,y,12),angle=coverPhase(p)*Math.PI,d=Math.hypot(A.x-B.x,A.z-B.z),length=Math.min(Math.max(8,t*.75),d*(.6-.15*coverPhase(p))),C=W(A.x-length*Math.cos(angle),y,A.z-length*Math.sin(angle)),D=W(B.x-length,y,B.z),q=1-u;return W(q*q*q*A.x+3*q*q*u*C.x+3*q*u*u*D.x+u*u*u*B.x,y,q*q*q*A.z+3*q*q*u*C.z+3*q*u*u*D.z+u*u*u*B.z);}
// A bent sheet keeps its arc length instead of collapsing to a knife edge at 90 degrees.
export const LEAF_U_SAMPLES=[...Array.from({length:25},(_,i)=>i/24),.99,.994,.997,.999].sort((a,b)=>a-b);
export function leafSurface(p,t,index,u,v){const theta=coverPhase(p)*Math.PI,phi=leafPhase(p,index)*Math.PI,r=Math.max(0,t)/2,lift=Math.max(0,Math.sin(phi)),curl=Math.min(.72*lift,Math.max(0,theta-phi)*.92);let x,z;if(curl<.000001){x=542*u*Math.cos(phi);z=542*u*Math.sin(phi);}else{const start=phi+curl,end=start-2*curl*u;x=542*(Math.sin(start)-Math.sin(end))/(2*curl);z=542*(Math.cos(end)-Math.cos(start))/(2*curl);}const radius=7,d=Math.max(0,radius-(1-u)*542),corner=radius-Math.sqrt(Math.max(0,radius*radius-d*d)),trim=lift*(corner+7*Math.sin(Math.PI*u));return W(600+x,36+710*v+trim*(1-2*v),12+r+z);}
export function scene(progress,thickness=56){const p=Math.max(0,Math.min(1,progress)),t=Math.max(0,thickness),angle=coverPhase(p)*Math.PI,co=Math.cos(angle),si=Math.sin(angle),top=12,cmd=[];
 const poly=(points,fill,stroke='#47301e',width=1)=>cmd.push({type:'polygon',points:points.map(project),fill,stroke,width});
 const line=(points,stroke,width=1)=>cmd.push({type:'line',points:points.map(project),stroke,width});
 const image=(texture,points,reverse=false,range,opacity=1)=>cmd.push({type:'image',texture,points:points.map(project),reverse,range,opacity});
 // One fixed rear cover is present throughout; its texture already includes the leather perimeter.
 image('case',[W(600+CASE_FIT.x,0,12),W(600+CASE_FIT.x+CASE_FIT.width,0,12),W(600+CASE_FIT.x+CASE_FIT.width,798,12),W(600+CASE_FIT.x,798,12)]);Object.assign(cmd.at(-1),{role:'rear',panel:'back',segments:1,uv:[caseAtlasUV(744,16),caseAtlasUV(40,16),caseAtlasUV(40,976),caseAtlasUV(744,976)]});
 // Thin case boards surround a thick paper block. The hinge centre is fixed.
 const board=BOARD_THICKNESS,half=board/2;
 const point=(u,v,offset)=>casePoint(p,t,u,v,offset+half);
 const transfer=paperTransfer(p),rightHeight=t*(1-transfer/2),leftHeight=t*transfer/2,inner=600+32*(1-Math.min(1,coverPhase(p)/.5));
 const paperFace=(points,fill,role)=>{poly(points,fill,fill,.4);cmd.at(-1).role=role;};
 const block=(x0,x1,height,side)=>{if(x1-x0<.5||height<.1)return;const z=12+height-.4;
 image('paper',[W(x0,36,z),W(x1,36,z),W(x1,746,z),W(x0,746,z)]);cmd.at(-1).role='paper-block';
 paperFace([W(x0,746,12),W(x1,746,12),W(x1,746,z),W(x0,746,z)],'#d2c19f','paper-edge');
 const edge=side==='left'?x0:x1;paperFace([W(edge,36,12),W(edge,746,12),W(edge,746,z),W(edge,36,z)],'#e0d2b5','paper-edge');
 for(let layer=14;layer<z;layer+=2.2){line([W(x0,746,layer),W(x1,746,layer)],'#8d7d5a99',.65);cmd.at(-1).role='paper-layer';line([W(edge,36,layer),W(edge,746,layer)],'#a5977799',.5);cmd.at(-1).role='paper-layer';}
 };
 block(inner,1142,rightHeight,'right');if(transfer>0)block(600-542*transfer,600,leftHeight,'left');
 // A continuous leather case joins both board attachments, including at full opening.
 for(let n=0;n<32;n++){const u=n/32,v=(n+1)/32,A=bindingPoint(p,t,u,0),B=bindingPoint(p,t,v,0),C=bindingPoint(p,t,v,1),D=bindingPoint(p,t,u,1);image('case',[A,B,C,D]);Object.assign(cmd.at(-1),{role:'binding',segments:1,uv:[caseAtlasUV(844-100*u,16),caseAtlasUV(844-100*v,16),caseAtlasUV(844-100*v,976),caseAtlasUV(844-100*u,976)]});}
 const normal={x:-si,y:0,z:co},showFront=frontFacing(normal),offset=showFront?half:-half;
 const surfaces=[];
 const face=(points,fill,n)=>{if(frontFacing(n))surfaces.push({points,fill,depth:points.map(project).reduce((a,v)=>a+v.depth,0)/points.length});};
 // Rounded, textured leather wraps the same registered silhouette on every edge.
 if(board){const ringPoint=(A,k)=>{const angle=Math.PI*k,spine=A[0]<.15,r=1.2,cx=A[0]-.5,cy=A[1]-.5,len=Math.hypot(cx,cy)||1;return point(A[0]+cx/len*Math.sin(angle)*r/600,A[1]+cy/len*Math.sin(angle)*r/798,half*Math.cos(angle));};
 for(let i=0;i<OUTLINE.length;i+=2){const A=OUTLINE[i],B=OUTLINE[(i+2)%OUTLINE.length];for(let j=0;j<8;j++){const k=j/8,l=(j+1)/8,points=[ringPoint(A,k),ringPoint(B,k),ringPoint(B,l),ringPoint(A,l)],ab={x:points[1].x-points[0].x,y:points[1].y-points[0].y,z:points[1].z-points[0].z},ac={x:points[3].x-points[0].x,y:points[3].y-points[0].y,z:points[3].z-points[0].z};let normal={x:ab.y*ac.z-ab.z*ac.y,y:ab.z*ac.x-ab.x*ac.z,z:ab.x*ac.y-ab.y*ac.x};normal={x:-normal.x,y:-normal.y,z:-normal.z};if(!frontFacing(normal))continue;if(A[0]<.06&&B[0]<.06)continue;const vertical=Math.abs(B[1]-A[1])>=Math.abs(B[0]-A[0]),spine=A[0]<.15&&B[0]<.15;const uv=vertical?[{x:(spine?22:420)+28*k,y:A[1]*798},{x:(spine?22:420)+28*k,y:B[1]*798},{x:(spine?22:420)+28*l,y:B[1]*798},{x:(spine?22:420)+28*l,y:A[1]*798}]:[{x:A[0]*600,y:350+28*k},{x:B[0]*600,y:350+28*k},{x:B[0]*600,y:350+28*l},{x:A[0]*600,y:350+28*l}];
 const shade=.50+.42*Math.sin(Math.PI*(k+l)/2);surfaces.push({points,texture:'front',uv,role:'edge',tint:[shade,shade*.95,shade*.88,1],depth:points.reduce((sum,q)=>sum+q.z,0)/4});}}
 }
 const facePoints=[point(CASE_FIT.x/600,0,offset),point((CASE_FIT.x+CASE_FIT.width)/600,0,offset),point((CASE_FIT.x+CASE_FIT.width)/600,1,offset),point(CASE_FIT.x/600,1,offset)];surfaces.push({points:facePoints,texture:'case',role:'cover',uv:[caseAtlasUV(844,16),caseAtlasUV(1548,16),caseAtlasUV(1548,976),caseAtlasUV(844,976)],depth:facePoints.map(project).reduce((a,v)=>a+v.depth,0)/4});
 // Four leaves trail the cover; each has a continuous curved span attached at the spine.
 for(let index=0;index<4;index++){const f=leafPhase(p,index);if(f<=0)continue;const point=(u,v)=>leafSurface(p,t,index,u,v);
 for(let n=0;n<LEAF_U_SAMPLES.length-1;n++){const u=Math.max(LEAF_U_SAMPLES[n],(1-Math.min(1,coverPhase(p)/.5))*.045),w=LEAF_U_SAMPLES[n+1];if(w<=u)continue;const points=[point(u,0),point(w,0),point(w,1),point(u,1)],shade=Math.round(255*si*(.10+.42*Math.pow(1-u,3)));surfaces.push({points,texture:f>.5?'leaf-back':'leaf-front',reverse:f>.5,range:[u,w],shade:0,depth:points.map(project).reduce((a,v)=>a+v.depth,0)/4});}}
 surfaces.sort((a,b)=>a.depth-b.depth);for(const surface of surfaces){if(surface.texture){image(surface.texture,surface.points,surface.reverse,surface.range);cmd.at(-1).role=surface.role||(surface.range?'leaf':'cover');if(surface.uv){cmd.at(-1).uv=surface.uv;cmd.at(-1).segments=1;cmd.at(-1).tint=surface.tint;}if(surface.range){cmd.at(-1).segments=1;if(surface.shade>0)poly(surface.points,'#000000'+surface.shade.toString(16).padStart(2,'0'),'#00000000',0);}}else poly(surface.points,surface.fill,surface.fill,.5);}

 if(coverPhase(p)>.98){const h=12+t/2+.7;for(let n=0;n<8;n++){const alpha=Math.round(32*(1-n/8)).toString(16).padStart(2,'0');for(const side of [-1,1]){const a=600+side*n*2,b=600+side*(n+1)*2;poly([W(a,36,h),W(b,36,h),W(b,746,h),W(a,746,h)],'#382819'+alpha,'#00000000',0);cmd.at(-1).role='gutter-shadow';}}}
 return cmd;
}
export function triangles(command){const result=[],q=command.points,at=(u,v)=>({x:(1-u)*((1-v)*q[0].x+v*q[3].x)+u*((1-v)*q[1].x+v*q[2].x),y:(1-u)*((1-v)*q[0].y+v*q[3].y)+u*((1-v)*q[1].y+v*q[2].y),depth:(1-u)*((1-v)*q[0].depth+v*q[3].depth)+u*((1-v)*q[1].depth+v*q[2].depth)}),uv=(u,v)=>{if(command.uv){const q=command.uv;return{x:(1-u)*((1-v)*q[0].x+v*q[3].x)+u*((1-v)*q[1].x+v*q[2].x),y:(1-u)*((1-v)*q[0].y+v*q[3].y)+u*((1-v)*q[1].y+v*q[2].y)};}const a=command.range?command.range[0]+u*(command.range[1]-command.range[0]):u;return{x:(command.reverse?1-a:a)*600,y:v*798};};const count=command.segments||32;for(let i=0;i<count;i++){const u=i/count,w=(i+1)/count,s=[uv(u,0),uv(w,0),uv(w,1),uv(u,1)],d=[at(u,0),at(w,0),at(w,1),at(u,1)];for(const ids of [[0,1,2],[0,2,3]]){const [a,b,c]=ids.map(i=>s[i]),[p,q,r]=ids.map(i=>d[i]),D=a.x*(b.y-c.y)+b.x*(c.y-a.y)+c.x*(a.y-b.y);const center={x:(p.x+q.x+r.x)/3,y:(p.y+q.y+r.y)/3};const expanded=[p,q,r].map(v=>{const dx=v.x-center.x,dy=v.y-center.y,k=.45/(Math.hypot(dx,dy)||1);return{x:v.x+dx*k,y:v.y+dy*k};});result.push({points:[p,q,r],uv:[a,b,c],matrix:[(p.x*(b.y-c.y)+q.x*(c.y-a.y)+r.x*(a.y-b.y))/D,(p.y*(b.y-c.y)+q.y*(c.y-a.y)+r.y*(a.y-b.y))/D,(p.x*(c.x-b.x)+q.x*(a.x-c.x)+r.x*(b.x-a.x))/D,(p.y*(c.x-b.x)+q.y*(a.x-c.x)+r.y*(b.x-a.x))/D,(p.x*(b.x*c.y-c.x*b.y)+q.x*(c.x*a.y-a.x*c.y)+r.x*(a.x*b.y-b.x*a.y))/D,(p.y*(b.x*c.y-c.x*b.y)+q.y*(c.x*a.y-a.x*c.y)+r.y*(a.x*b.y-b.x*a.y))/D]});}}return result;}

