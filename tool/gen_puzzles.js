const {Position,mFrom,mTo,mPromo}=require('./reference_engine.js');
const S=require('./reference_search.js');
const fs=require('fs');
function matesIn1(p){const r=[];for(const m of p.legal()){p.make(m);if(p.inCheck()&&p.legal().length===0)r.push(p.uci(m));p.unmake(m);}return r;}
function mate2(p){const out=[];for(const m of p.legal()){p.make(m);let ok=p.legal().length>0;
  if(ok){for(const r of p.legal()){p.make(r);const mm=matesIn1(p);p.unmake(r);if(mm.length===0){ok=false;break;}}}
  p.unmake(m);if(ok)out.push(m);}return out;}
function playU(p,u){const m=p.legal().find(x=>p.uci(x)===u);if(!m)throw new Error('illegal '+u+' in '+p.fen());p.make(m);return m;}
const puzzles=[];
let idc=1;
const add=(o)=>puzzles.push(Object.assign({id:'p'+String(idc++).padStart(3,'0')},o));
// mate in 1
const m1=[
['6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1','Back-rank finish','The enemy king is boxed in by its own pawns. Use the back rank.',700],
['r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4','Scholar\'s mate','The f7 pawn is only defended by the king.',650],
['6rk/6pp/8/6N1/8/8/8/6K1 w - - 0 1','Smothered mate','The king has no squares at all. A knight check cannot be captured.',800],
['6k1/5ppp/8/8/8/8/5PPP/3Q2K1 w - - 0 1','Queen on the back rank','Same idea, different piece.',650],
['rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2','Fool\'s mate','White weakened the diagonal to the king.',600],
['7k/R7/5N2/8/8/8/8/6K1 w - - 0 1','Rook and knight','The knight guards the escape square; the rook delivers the blow.',750],
['4r1k1/5ppp/8/8/8/8/5PPP/4R1K1 w - - 0 1','Trade into mate','Capture the defender with check.',700],
['7k/5K2/8/8/8/8/8/6Q1 w - - 0 1','Queen and king','Several queen moves mate here; find one.',600],
['k7/8/1K6/8/8/8/8/7R w - - 0 1','Rook endgame mate','The king covers the escape squares; the rook checks.',650],
];
for(const [fen,title,hint,rating] of m1){const p=Position.fromFen(fen);const ms=matesIn1(p);if(!ms.length)throw new Error('no mate '+title);add({title,theme:'mateIn1',fen,solution:[ms[0]],alts:ms.slice(1),rating,hint});}
// mate in 2
const m2=[
['r2qkb1r/pp2nppp/3p4/2pNN1B1/2BnP3/3P4/PPP2PPP/R2bK2R w KQkq - 1 0','Knight check, bishop mate','Force the g-pawn to capture, then strike f7.',1100],
['6k1/8/8/8/8/8/R7/1R4K1 w - - 0 1','Rook ladder','Cut the king off along one rank, then mate on the other.',900],
['kbK5/pp6/1P6/8/8/8/8/R7 w - - 0 1','The rook sacrifice','Give up the rook to open the b-file for your pawn.',1000],
];
for(const [fen,title,hint,rating] of m2){const p=Position.fromFen(fen);const ks=mate2(p);if(ks.length<1)throw new Error('m2 count '+title+ks.length);
  const k=ks[0];const ku=p.uci(k);const altU=ks.slice(1).map(x=>p.uci(x));p.make(k);
  // defender reply: the one that delays mate / first legal ordered by search
  let reply=S.best(p,2).move;p.make(reply);const ru=p.uci(reply);const mm=matesIn1(p);if(!mm.length)throw new Error('no mate after reply '+title);
  add({title,theme:'mateIn2',fen,solution:[ku,ru,mm[0]],alts:altU,rating,hint});}
// endgame mate in 2
const eg=[['k7/8/3K4/8/8/8/3Q4/8 w - - 0 1','Queen and king technique',1000],['8/8/8/8/5R2/2K5/k7/8 w - - 0 1','Rook cuts the king off',1050],['k2K4/8/8/8/8/8/7R/8 w - - 0 1','Rook and king corner mate',1000],['2k5/4Q3/K7/8/8/8/8/8 w - - 0 1','Queen restricts the king',1000],['8/8/8/4K2k/4Q3/8/8/8 w - - 0 1','Queen mating net',1100]];
for(const [fen,title,rating] of eg){const p=Position.fromFen(fen);const ks=mate2(p);if(ks.length<1)throw new Error('eg '+title);
  const k=ks[0];const ku=p.uci(k);p.make(k);let reply=S.best(p,2).move;p.make(reply);const ru=p.uci(reply);const mm=matesIn1(p);if(!mm.length)throw new Error('eg no mate');
  add({title,theme:'endgame',fen,solution:[ku,ru,mm[0]],alts:ks.slice(1).map(x=>{p.unmake(reply);p.unmake(k);const u=p.uci(x);p.make(k);p.make(reply);return u;}),rating,hint:'Restrict the king first; the mate follows on the next move. Avoid stalemate!'});}
// tactics
const tac=[
['r3k3/8/8/3N4/8/8/8/4K3 w - - 0 1','fork','Knight fork on the king and rook','A knight check can attack two pieces at once.',900],
['q3k3/8/8/3N4/8/8/8/4K3 w - - 0 1','fork','Royal fork','Look for a check that also hits the queen.',950],
['4k3/8/4n3/8/3P4/8/8/K3R3 w - - 0 1','pin','Attack the pinned knight','The knight cannot move without exposing its king. Win it.',1100],
['k7/8/b7/8/8/8/8/R3K3 w - - 0 1','pin','Win the pinned bishop','The bishop is pinned to its king along the a-file.',1000],
['8/8/r3k3/8/8/8/8/4K2R w - - 0 1','skewer','Rook skewer','Check the king so it must move and expose the rook behind it.',1000],
['r3k3/8/8/8/8/8/8/1K5R w - - 0 1','skewer','Back-rank skewer','A rook check along the 8th rank forces the king aside and exposes the rook on a8.',1050],
['4k3/8/8/7q/8/8/4B3/4R1K1 w - - 0 1','discovered','Discovered check wins the queen','Move the bishop with tempo: the rook behind it gives check.',1150],
];
for(const [fen,theme,title,hint,rating] of tac){const p=Position.fromFen(fen);
  const rs=S.rootScores(p,5);const top=rs[0];const alts=rs.slice(1).filter(x=>top[0]-x[0]<=20).map(x=>x[1]);
  const u1=top[1];playU(p,u1);const r=S.best(p,4);const u2=p.uci(r.move);p.make(r.move);
  const r3=S.best(p,3);const sol=[u1,u2];
  if((p.b[mTo(r3.move)]&7)>=2)sol.push(p.uci(r3.move));
  add({title,theme,fen,solution:sol,alts,rating,hint});}
// ---- puzzles dart
const themeMap={mateIn1:'PuzzleTheme.mateIn1',mateIn2:'PuzzleTheme.mateIn2',fork:'PuzzleTheme.fork',pin:'PuzzleTheme.pin',skewer:'PuzzleTheme.skewer',discovered:'PuzzleTheme.discovered',endgame:'PuzzleTheme.endgame'};
const q=s=>"'"+s.replace(/'/g,"\\'")+"'";
let d="// GENERATED by tool/gen_data (every puzzle verified with the rules engine).\nimport '../models/models.dart';\n\nconst List<Puzzle> kPuzzles = [\n";
for(const p of puzzles){d+=`  Puzzle(\n    id: ${q(p.id)},\n    title: ${q(p.title)},\n    theme: ${themeMap[p.theme]},\n    fen: ${q(p.fen)},\n    solution: [${p.solution.map(q).join(', ')}],\n    alts: [${p.alts.map(q).join(', ')}],\n    rating: ${p.rating},\n    hint: ${q(p.hint)},\n  ),\n`;}
d+="];\n";
fs.writeFileSync('../lib/data/static/puzzle_data.dart',d);
console.log('puzzles',puzzles.length);
puzzles.forEach(p=>console.log(p.id,p.theme,p.title,p.solution.join(' '),p.alts.join(',')));
module.exports={puzzles};
