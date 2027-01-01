// simp2.mjs FILE TARGET ERR sloppy : like simp.mjs with a wanted number of corners and a bigger allowed error
import fs from 'fs'; import { MeshoptSimplifier as S } from 'meshoptimizer'; await S.ready;
const [,,f,r,err,sl]=process.argv, b=fs.readFileSync(f), n=b.readInt32LE(0), k=b.readInt32LE(4), A=new Float32Array(b.buffer.slice(b.byteOffset+8,b.byteOffset+8+n*32)), I=new Uint32Array(b.buffer.slice(b.byteOffset+8+n*32,b.byteOffset+8+n*32+k*4)), P=new Float32Array(n*3), T=new Float32Array(n*5);
for(let i=0;i<n;i++){for(let j=0;j<3;j++)P[i*3+j]=A[i*8+j];for(let j=0;j<5;j++)T[i*5+j]=A[i*8+3+j];}
const want=Math.max(3,Math.floor(+r)*3); let [o]=S.simplifyWithAttributes(I,P,3,T,5,[.08,.08,.08,.4,.4],null,want,+err,['Permissive']);
if(sl&&o.length>want*1.4){const q=S.simplifySloppy(I,P,3,null,want,1);o=q[0]} fs.writeFileSync(f+'.out',Buffer.from(o.buffer,o.byteOffset,o.byteLength));
