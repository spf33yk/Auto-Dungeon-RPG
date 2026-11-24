import test from'node:test';import assert from'node:assert/strict';import{scene,triangles,WIDTH,HEIGHT,coverPhase,leafPhase,project,leafSurface,casePoint,bindingPoint,BOARD_THICKNESS}from'./codex-case-model.js';
test('thickness belongs to the paper block while the cover board stays thin',()=>{for(const t of [0,56,84]){const face=scene(0,t).find(c=>c.role==='cover');assert.ok(Math.abs(face.points[0].depth-casePoint(0,t,0,0).z-BOARD_THICKNESS)<1e-8);}assert.ok(scene(0,84).filter(c=>c.role==='paper-layer').length>scene(0,56).filter(c=>c.role==='paper-layer').length);});test('all cover poses produce finite mesh coordinates and stay inside the preview',()=>{for(const t of [0,56,84])for(let i=0;i<=100;i++){for(const c of scene(i/100,t)){for(const p of c.points){assert.ok(Number.isFinite(p.x)&&Number.isFinite(p.y));assert.ok(p.x>=0&&p.x<=WIDTH&&p.y>=0&&p.y<=HEIGHT);}if(c.type==='image')for(const a of triangles(c))assert.ok(a.matrix.every(Number.isFinite));}}});
test('closed cover shows leather and fully open cover shows its paper interior',()=>{assert.equal(scene(0,56).find(x=>x.role==='cover').texture,'case');assert.ok(scene(1,56).some(x=>x.role==='cover'&&x.texture==='case'));assert.equal(scene(1,56).filter(x=>x.type==='image').at(-1).texture,'leaf-back');});

test('reference timing opens the cover first and trails four leaves in order',()=>{for(const p of [.1,.3,.5,.7]){assert.ok(coverPhase(p)>=leafPhase(p,0));for(let i=0;i<3;i++)assert.ok(leafPhase(p,i)>=leafPhase(p,i+1));}for(let i=0;i<4;i++){assert.equal(leafPhase(0,i),0);assert.equal(leafPhase(1,i),1);}});
test('closed book faces remain upright with no angled camera',()=>{const a=project({x:600,y:0,z:70}),b=project({x:1200,y:0,z:70}),c=project({x:600,y:798,z:70});assert.equal(a.y,b.y);assert.equal(a.x,c.x);});

test('nearly closed book has one decorated cover and hides the inner frame at the spine',()=>{for(const p of [0,.06,.1,.2]){const commands=scene(p,56);assert.equal(commands.filter(c=>c.texture==='case'&&c.role==='cover').length,1);assert.equal(commands.filter(c=>c.role==='rear').length,1);}const leaves=scene(.1,56).filter(c=>c.texture?.startsWith('leaf-'));assert.ok(leaves.length>0);assert.ok(leaves.flatMap(c=>c.points).every(p=>p.x>708));});

test('paper never crosses the cover interior plane in any of the 101 frames',()=>{for(const t of [0,56,84])for(let n=0;n<=100;n++){const p=n/100,theta=coverPhase(p)*Math.PI,top=12+t/2;for(let i=0;i<4;i++)for(let j=0;j<=32;j++){const q=leafSurface(p,t,i,j/32,.5),signed=-Math.sin(theta)*(q.x-600)+Math.cos(theta)*(q.z-top)-t/2;assert.ok(signed<=1e-7,'paper crosses cover at '+[t,n,i,j,signed]);}}});
test('every frame contains one moving cover face with no duplicated decorated exterior',()=>{for(let n=0;n<=100;n++){const commands=scene(n/100,56);assert.equal(commands.filter(c=>c.role==='cover').length,1);assert.ok(commands.filter(c=>c.texture==='case'&&c.role==='cover').length<=1);}});

test('rear cover remains visible at the same coordinates in all frames',()=>{const base=scene(0,56).find(c=>c.role==='rear');for(let n=0;n<=100;n++){const rear=scene(n/100,56).filter(c=>c.role==='rear');assert.equal(rear.length,1);assert.deepEqual(rear[0].points,base.points);assert.equal(rear[0].opacity,1);}});
test('all leaf roots share the spine and land on the same page plane',()=>{for(let n=0;n<=100;n++)for(let i=0;i<4;i++){const p=n/100,root=leafSurface(p,56,i,0,0);assert.equal(root.x,600);assert.equal(root.y,36);assert.equal(root.z,40);}for(let i=0;i<4;i++){const a=leafSurface(1,56,i,0,0),b=leafSurface(1,56,i,1,1);assert.ok(Math.abs(a.z-b.z)<1e-7);assert.equal(b.x,58);assert.equal(b.y,746);}});



test('the closed and opened case rests around the same fixed binding axis',()=>{for(const t of [0,56,84]){assert.equal(casePoint(0,t,0,0).z,12+t);assert.equal(casePoint(1,t,0,0).z,12);for(let n=0;n<=100;n++){const a=casePoint(n/100,t,0,0),angle=coverPhase(n/100)*Math.PI;assert.ok(Math.abs((a.x-600)**2+(a.z-12-t/2)**2-(t/2)**2)<1e-7);}}});test('rear cover material and silhouette do not switch between closed and open',()=>{const rear=scene(0,56).find(c=>c.role==='rear');for(let n=0;n<=100;n++)assert.deepEqual(scene(n/100,56).find(c=>c.role==='rear'),rear);});







