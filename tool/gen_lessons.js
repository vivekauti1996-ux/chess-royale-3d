const {Position,sqName}=require('./reference_engine.js');
const fs=require('fs');
const START='rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
function sanLine(line,fen=START){const p=Position.fromFen(fen);const out=[];
  for(const s of line.split(' ')){const m=p.legal().find(x=>p.san(x).replace(/[+#]/g,'')===s);if(!m)throw new Error('bad san '+s+' in '+line);out.push(p.uci(m));p.make(m);}return out;}
function checkLegal(fen,ucis){const p=Position.fromFen(fen);for(const u of ucis){const m=p.legal().find(x=>p.uci(x)===u);if(!m)throw new Error('illegal '+u+' @ '+p.fen());p.make(m);}return p;}
function anyLegal(fen){return Position.fromFen(fen).legal().length>0;}
const L=[];
const lesson=(id,title,subtitle,icon,steps)=>L.push({id,title,subtitle,icon,steps});
const step=(o)=>Object.assign({fen:START,demo:[],task:null,taskAny:false,hl:[],arrows:[]},o);
// 1 fundamentals
lesson('fundamentals','Chess Fundamentals','The board, the goal and how a game ends','school',[
 step({title:'The board and the armies',text:'Chess is played on an 8×8 board. Each player starts with 16 pieces: eight pawns, two rooks, two knights, two bishops, a queen and a king. The board is set so that each player has a light square in the right-hand corner, and the queen stands on her own colour.',hl:['a1','h1','a8','h8']}),
 step({title:'The goal: checkmate',text:'You win by trapping the enemy king so that it is attacked and cannot escape. Watch: the king is boxed in by its own pawns, so the rook delivers checkmate on the back rank.',fen:'6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1',demo:['a1a8'],arrows:['a1a8']}),
 step({title:'Your turn: give checkmate',text:'White weakened the king side with f3 and g4. Black to move: find the move that ends the game at once.',fen:'rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2',task:['d8h4'],hl:['e1']}),
 step({title:'Careful: stalemate is a draw',text:'If the side to move has no legal move but is not in check, the game is a draw. Here White can win easily — but the natural-looking Qg6 leaves Black without a move. Watch the result.',fen:'7k/8/5K2/8/8/8/8/6Q1 w - - 0 1',demo:['g1g6'],arrows:['g1g6']}),
]);
// 2 pieces
const mv=(id,name,text,fen,hl)=>step({title:name,text,fen,taskAny:true,hl});
lesson('pieces','How the Pieces Move','Rook, bishop, queen, knight, king and pawn','extension',[
 mv('r','The rook','The rook moves any number of squares along a rank or a file. Tap the rook, then any highlighted square.','7k/8/8/8/3R4/8/8/K7 w - - 0 1',['d4']),
 mv('b','The bishop','The bishop moves diagonally and always stays on squares of the same colour.','8/7k/8/8/3B4/8/8/K7 w - - 0 1',['d4']),
 mv('q','The queen','The queen combines the rook and the bishop: she is the most powerful piece.','8/8/8/8/3Q4/8/8/K6k w - - 0 1',['d4']),
 mv('n','The knight','The knight jumps in an L-shape: two squares in one direction and one to the side. It is the only piece that can jump over others.','7k/8/8/8/3N4/8/8/K7 w - - 0 1',['d4']),
 mv('k','The king','The king moves one square in any direction. It can never move into check.','7k/8/8/8/3K4/8/8/8 w - - 0 1',['d4']),
 step({title:'The pawn',text:'Pawns move forward one square, or two from their starting square, and capture diagonally. Push the pawn two squares.',fen:'7k/8/8/8/8/8/4P3/K7 w - - 0 1',task:['e2e4'],hl:['e2']}),
 step({title:'Promotion',text:'A pawn that reaches the far rank is promoted — almost always to a queen. Promote this pawn.',fen:'8/P6k/8/8/8/8/8/K7 w - - 0 1',task:['a7a8q'],hl:['a8']}),
 step({title:'Special move: castling',text:'Once per game the king may move two squares toward a rook, and that rook jumps to the other side. You may not castle out of, through or into check, nor after moving the king or that rook. Castle kingside.',fen:'r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQkq - 0 1',task:['e1g1'],hl:['e1','h1']}),
 step({title:'Special move: en passant',text:'If an enemy pawn advances two squares and lands beside your pawn, you may capture it as if it had moved only one square — but only immediately. Capture en passant.',fen:'4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2',task:['e5d6'],hl:['d5','e5']}),
]);
// 3 opening principles
lesson('opening-principles','Opening Principles','Centre, development and king safety','flag',[
 step({title:'1. Control the centre',text:'The central squares e4, d4, e5 and d5 give your pieces the most freedom. Open with a central pawn.',task:['e2e4','d2d4'],hl:['e4','d4','e5','d5']}),
 step({title:'2. Develop your pieces',text:'Bring knights and bishops into the game before moving anything twice. Develop a knight toward the centre.',fen:'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',task:['g1f3','b1c3'],hl:['f3','c3']}),
 step({title:'3. Castle early',text:'Castling tucks the king behind pawns and connects your rooks. You can castle now.',fen:'r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4',task:['e1g1'],hl:['e1','h1']}),
 step({title:'4. Avoid early queen adventures',text:'Bringing the queen out early lets the opponent gain time by attacking her. Develop minor pieces first and keep the queen flexible.',fen:'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',hl:['d1']}),
]);
// 4 centre
lesson('centre','Center Control','Why the middle of the board matters','center_focus_strong',[
 step({title:'A knight in the centre',text:'A knight on e5 attacks up to eight squares. On the rim it attacks only two to four. Compare the two knights — the central one is far stronger.',fen:'7k/8/8/4N3/8/8/8/K6N w - - 0 1',hl:['e5','h1']}),
 step({title:'Claim the centre with pawns',text:'Pawns in the centre take space and restrict enemy pieces. Support them with pieces. Play d4 to build a classical pawn centre.',fen:'r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3',task:['d2d4'],hl:['d4','e4']}),
 step({title:'Challenge the centre',text:'If your opponent holds the centre, strike at it with a pawn break. Black plays ...d5 against 1.e4.',fen:'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',task:['d7d5','e7e5','c7c5'],hl:['d5','e5','c5']}),
]);
// 5 tactics
lesson('tactics','Tactical Patterns','Forks, pins, skewers and discovered attacks','bolt',[
 step({title:'The fork',text:'A fork attacks two or more pieces at once. A knight check on c7 attacks both the king and the rook on a8.',fen:'r3k3/8/8/3N4/8/8/8/4K3 w - - 0 1',task:['d5c7'],hl:['c7','e8','a8']}),
 step({title:'The pin',text:'A pinned piece cannot move without exposing something more valuable behind it. The knight on e6 is pinned to its king. Win it.',fen:'4k3/8/4n3/8/3P4/8/8/K3R3 w - - 0 1',task:['d4d5','e1e6'],hl:['e6','e8']}),
 step({title:'The skewer',text:'A skewer is a reverse pin: the more valuable piece is attacked first and must move, exposing the piece behind it. Check the king along the rank.',fen:'r3k3/8/8/8/8/8/8/1K5R w - - 0 1',task:['h1h8'],hl:['h8','a8']}),
 step({title:'Discovered attack',text:'Move one piece and uncover an attack from another. The bishop moves with discovered check from the rook — and captures the queen.',fen:'4k3/8/8/7q/8/8/4B3/4R1K1 w - - 0 1',task:['e2h5','e2f3','e2g4','e2d1'],hl:['e2','e1','h5']}),
]);
// 6 middlegame
lesson('middlegame','Middle-game Strategy','Plans, pawn structure and piece activity','psychology',[
 step({title:'Make a plan',text:'In the middle game, ask three questions every move: What is my opponent threatening? Which of my pieces is worst placed? Where can I create a weakness? Here White has an easy plan: use the open file.',fen:'r4rk1/pp3ppp/2n5/8/8/2N5/PP3PPP/3RR1K1 w - - 0 1',hl:['d1','e1']}),
 step({title:'Rooks belong on open files',text:'Rooks need open lines. Place the rook on the open d-file.',fen:'r4rk1/pp3ppp/8/8/8/8/PP3PPP/R3R1K1 w - - 0 1',task:['a1d1','e1d1'],hl:['d1']}),
 step({title:'The passed pawn',text:'A passed pawn has no enemy pawn to stop it on its file or adjacent files. Push it — it ties down enemy pieces.',fen:'8/5k2/8/3P4/8/8/5K2/8 w - - 0 1',task:['d5d6'],hl:['d5']}),
 step({title:'King safety',text:'Keep pawns in front of a castled king. Advancing the f-, g- and h-pawns creates targets for the opponent. Do not open lines toward your own king unless you have a concrete reason.',fen:'r1bq1rk1/ppp2ppp/2np1n2/2b1p3/2B1P3/2NP1N2/PPP2PPP/R1BQ1RK1 w - - 0 7',hl:['g1','f2','g2','h2']}),
]);
// 7 endgames
function eg(fen){const p=Position.fromFen(fen);return p;}
lesson('endgames','Endgame Techniques','Opposition, promotion and basic mates','emoji_events',[
 step({title:'Kings and opposition',text:'Kings face each other with one square between them: the side that must move gives way. Gaining the opposition lets your king advance. Here White to move is in opposition, which is a disadvantage — the king must step aside.',fen:'8/8/4k3/8/4K3/8/8/8 w - - 0 1',hl:['e4','e6']}),
 step({title:'Queen and king mate',text:'Use the queen to confine the king, bring your king close, then finish. Watch the standard technique.',fen:'k7/8/3K4/8/8/8/3Q4/8 w - - 0 1',demo:'MATE2',arrows:['d6c7']}),
 step({title:'Rook and king mate',text:'The rook cuts off the king along a rank while your own king helps. Watch the corner mate.',fen:'k2K4/8/8/8/8/8/7R/8 w - - 0 1',demo:'MATE2',arrows:['d8c7']}),
 step({title:'Promote the pawn',text:'The side that promotes first usually wins. Advance your pawn and promote.',fen:'8/P6k/8/8/8/8/8/K7 w - - 0 1',task:['a7a8q'],hl:['a8']}),
]);
// 8 famous openings
const OP=[
 ['Italian Game','e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d4','White aims the bishop at f7 and prepares a strong centre with c3 and d4. It leads to rich, open play.'],
 ['Ruy Lopez','e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7','The bishop pressures the knight that defends e5. White builds slowly for a long-term advantage.'],
 ['Sicilian Defence','e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6','Black fights for the centre asymmetrically and creates counter-play on the queen side. The most popular reply to 1.e4.'],
 ['French Defence','e4 e6 d4 d5 Nc3 Bb4','Black builds a solid pawn chain and strikes at the centre with ...d5. A good choice for strategic players.'],
 ["Queen's Gambit",'d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7','White offers the c-pawn to deflect Black from the centre. Not a real gambit — Black cannot easily keep the pawn.'],
 ["King's Indian Defence",'d4 Nf6 c4 g6 Nc3 Bg7 e4 d6 Nf3 O-O','Black lets White take the centre, then attacks it with pieces and pawn breaks. Rich in attacking chances.'],
 ['London System','d4 d5 Nf3 Nf6 Bf4 e6 e3 Bd6','A solid system: develop the same way against almost any defence. Easy to learn.'],
];
lesson('openings','Famous Openings','Learn the ideas behind classic lines','auto_stories',OP.map(([n,line,t])=>step({title:n,text:t+' Press "Show me" to see the main line.',demo:sanLine(line)})));
// validate
for(const l of L){for(const s of l.steps){
  if(s.demo==='MATE2'){const p=Position.fromFen(s.fen);// compute: key move + reply + mate
    const S=require('./reference_search.js');
    const ks=[];for(const m of p.legal()){p.make(m);let ok=p.legal().length>0;if(ok){for(const r of p.legal()){p.make(r);let mate=false;for(const m2 of p.legal()){p.make(m2);if(p.inCheck()&&p.legal().length===0)mate=true;p.unmake(m2);}p.unmake(r);if(!mate){ok=false;break;}}}p.unmake(m);if(ok)ks.push(m);}
    const k=ks[0];const ku=p.uci(k);p.make(k);const rep=S.best(p,2).move;const ru=p.uci(rep);p.make(rep);let mu=null;for(const m2 of p.legal()){p.make(m2);if(p.inCheck()&&p.legal().length===0)mu=p.uci(m2);p.unmake(m2);}
    s.demo=[ku,ru,mu];}
  checkLegal(s.fen,s.demo);
  if(s.task)for(const t of s.task){checkLegal(s.fen,[t]);}
  if(s.taskAny&&!anyLegal(s.fen))throw new Error('no moves');
  Position.fromFen(s.fen);
}}
const q=s=>"'"+s.replace(/\\/g,'\\\\').replace(/'/g,"\\'").replace(/\$/g,'\\$')+"'";
const lst=a=>'['+a.map(q).join(', ')+']';
let d="// GENERATED lesson content (all positions and moves verified with the rules engine).\nimport '../models/lesson.dart';\n\nconst List<Lesson> kLessons = [\n";
for(const l of L){d+=`  Lesson(\n    id: ${q(l.id)},\n    title: ${q(l.title)},\n    subtitle: ${q(l.subtitle)},\n    icon: ${q(l.icon)},\n    steps: [\n`;
 for(const s of l.steps){d+=`      LessonStep(\n        title: ${q(s.title)},\n        text: ${q(s.text)},\n        fen: ${q(s.fen)},\n        demo: ${lst(s.demo)},\n        task: ${s.task?lst(s.task):'[]'},\n        taskAny: ${s.taskAny},\n        highlights: ${lst(s.hl)},\n        arrows: ${lst(s.arrows)},\n      ),\n`;}
 d+="    ],\n  ),\n";}
d+="];\n";
fs.writeFileSync('../lib/data/static/lesson_data.dart',d);
console.log('lessons',L.length,'steps',L.reduce((a,l)=>a+l.steps.length,0));
