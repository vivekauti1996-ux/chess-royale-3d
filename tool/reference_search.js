const {Position,mFrom,mTo,mPromo,mFlags}=require('./reference_engine.js');
const VAL=[0,100,320,330,500,900,0];
const PST_P=[0,0,0,0,0,0,0,0,50,50,50,50,50,50,50,50,10,10,20,30,30,20,10,10,5,5,10,25,25,10,5,5,0,0,0,20,20,0,0,0,5,-5,-10,0,0,-10,-5,5,5,10,10,-20,-20,10,10,5,0,0,0,0,0,0,0,0];
const PST_N=[-50,-40,-30,-30,-30,-30,-40,-50,-40,-20,0,0,0,0,-20,-40,-30,0,10,15,15,10,0,-30,-30,5,15,20,20,15,5,-30,-30,0,15,20,20,15,0,-30,-30,5,10,15,15,10,5,-30,-40,-20,0,5,5,0,-20,-40,-50,-40,-30,-30,-30,-30,-40,-50];
const PST_B=[-20,-10,-10,-10,-10,-10,-10,-20,-10,0,0,0,0,0,0,-10,-10,0,5,10,10,5,0,-10,-10,5,5,10,10,5,5,-10,-10,0,10,10,10,10,0,-10,-10,10,10,10,10,10,10,-10,-10,5,0,0,0,0,5,-10,-20,-10,-10,-10,-10,-10,-10,-20];
const PST_R=[0,0,0,0,0,0,0,0,5,10,10,10,10,10,10,5,-5,0,0,0,0,0,0,-5,-5,0,0,0,0,0,0,-5,-5,0,0,0,0,0,0,-5,-5,0,0,0,0,0,0,-5,-5,0,0,0,0,0,0,-5,0,0,0,5,5,0,0,0];
const PST_Q=[-20,-10,-10,-5,-5,-10,-10,-20,-10,0,0,0,0,0,0,-10,-10,0,5,5,5,5,0,-10,-5,0,5,5,5,5,0,-5,0,0,5,5,5,5,0,-5,-10,5,5,5,5,5,0,-10,-10,0,5,0,0,0,0,-10,-20,-10,-10,-5,-5,-10,-10,-20];
const PST_K=[-30,-40,-40,-50,-50,-40,-40,-30,-30,-40,-40,-50,-50,-40,-40,-30,-30,-40,-40,-50,-50,-40,-40,-30,-30,-40,-40,-50,-50,-40,-40,-30,-20,-30,-30,-40,-40,-30,-30,-20,-10,-20,-20,-20,-20,-20,-20,-10,20,20,0,0,0,0,20,20,20,30,10,0,0,10,30,20];
const PST=[null,PST_P,PST_N,PST_B,PST_R,PST_Q,PST_K];
const MATE=30000;
function evaluate(p){let s=0;
  for(let sq=0;sq<128;sq++){if(sq&0x88){sq+=7;continue;}const pc=p.b[sq];if(!pc)continue;const t=pc&7,c=pc>>3;
    const f=sq&7,r=sq>>4;const idx=c===0?(7-r)*8+f:r*8+f;
    const v=VAL[t]+PST[t][idx];s+=c===0?v:-v;}
  return p.turn===0?s:-s;}
function order(p,moves){
  return moves.map(m=>{let sc=0;if(mFlags(m)&1){const v=p.b[mTo(m)]&7;const a=p.b[mFrom(m)]&7;sc=10000+VAL[v||1]*10-VAL[a]/10;}
    if(mPromo(m))sc+=VAL[mPromo(m)]*10;return [sc,m];}).sort((a,b)=>b[0]-a[0]).map(x=>x[1]);}
let nodes=0;
function qs(p,alpha,beta){nodes++;const st=evaluate(p);if(st>=beta)return beta;if(st>alpha)alpha=st;
  const us=p.turn;
  for(const m of order(p,p.pseudo(true))){p.make(m);if(p.isAttacked(p.king[us],1-us)){p.unmake(m);continue;}
    const sc=-qs(p,-beta,-alpha);p.unmake(m);if(sc>=beta)return beta;if(sc>alpha)alpha=sc;}
  return alpha;}
function nm(p,d,alpha,beta,ply){nodes++;
  if(d<=0)return qs(p,alpha,beta);
  const inchk=p.inCheck();if(inchk)d++;
  const moves=order(p,p.legal());
  if(moves.length===0)return inchk?-MATE+ply:0;
  if(p.half>=100)return 0;
  for(const m of moves){p.make(m);const sc=-nm(p,d-1,-beta,-alpha,ply+1);p.unmake(m);
    if(sc>=beta)return beta;if(sc>alpha)alpha=sc;}
  return alpha;}
function best(p,depth){let bestM=0,bestS=-1e9;
  for(const m of order(p,p.legal())){p.make(m);const sc=-nm(p,depth-1,-1e9,1e9,1);p.unmake(m);if(sc>bestS){bestS=sc;bestM=m;}}
  return {move:bestM,score:bestS};}
function rootScores(p,depth){const r=[];for(const m of p.legal()){p.make(m);const sc=-nm(p,depth-1,-1e9,1e9,1);p.unmake(m);r.push([sc,p.uci(m)]);}r.sort((a,b)=>b[0]-a[0]);return r;}
module.exports={best,evaluate,MATE,rootScores};
if(require.main===module){const p=Position.start();let t=Date.now();const r=best(p,4);console.log(p.uci(r.move),r.score,nodes,Date.now()-t,'ms');}
