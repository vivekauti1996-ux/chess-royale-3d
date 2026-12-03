// Reference implementation (0x88) used to validate logic before porting to Dart.
const WP=1,N=2,B=3,R=4,Q=5,K=6;
const FLAG_CAP=1,FLAG_EP=2,FLAG_KS=4,FLAG_QS=8,FLAG_DP=16;
const KN=[33,31,18,14,-14,-18,-31,-33];
const KD=[16,-16,1,-1,17,15,-15,-17];
const BD=[17,15,-15,-17];
const RD=[16,-16,1,-1];
const mFrom=m=>m&127, mTo=m=>(m>>7)&127, mPromo=m=>(m>>14)&7, mFlags=m=>(m>>17)&31;
const mk=(f,t,p,fl)=>f|(t<<7)|(p<<14)|(fl<<17);
const sqName=s=>'abcdefgh'[s&7]+((s>>4)+1);
const nameSq=n=>(n.charCodeAt(0)-97)+(parseInt(n[1])-1)*16;
class Position{
  constructor(){this.b=new Array(128).fill(0);this.turn=0;this.castling=0;this.ep=-1;this.half=0;this.full=1;this.king=[4,116];this.stack=[];this.keys=[];}
  static start(){return Position.fromFen('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1');}
  static fromFen(fen){
    const p=new Position();const parts=fen.trim().split(/\s+/);
    if(parts.length<4)throw new Error('bad fen');
    const rows=parts[0].split('/');if(rows.length!==8)throw new Error('bad fen rows');
    const map={p:1,n:2,b:3,r:4,q:5,k:6};
    for(let r=0;r<8;r++){let f=0;const rank=7-r;
      for(const ch of rows[r]){
        if(ch>='1'&&ch<='8'){f+=parseInt(ch);}
        else{const lower=ch.toLowerCase();if(!(lower in map))throw new Error('bad fen piece');
          const pc=map[lower]|(ch===lower?8:0);const sq=rank*16+f;p.b[sq]=pc;if((pc&7)===K)p.king[pc>>3]=sq;f++;}
      }
      if(f!==8)throw new Error('bad fen row length');}
    p.turn=parts[1]==='b'?1:0;
    let c=0;for(const ch of parts[2]){if(ch==='K')c|=1;else if(ch==='Q')c|=2;else if(ch==='k')c|=4;else if(ch==='q')c|=8;}
    p.castling=c;p.ep=parts[3]!=='-'?nameSq(parts[3]):-1;
    p.half=parts.length>4?parseInt(parts[4])||0:0;p.full=parts.length>5?parseInt(parts[5])||1:1;
    p.keys=[p.key()];
    return p;
  }
  fen(){
    let s='';const ch=' PNBRQK';
    for(let rank=7;rank>=0;rank--){let e=0;
      for(let f=0;f<8;f++){const pc=this.b[rank*16+f];
        if(pc===0)e++;else{if(e){s+=e;e=0;}const l=ch[pc&7];s+=(pc>>3)?l.toLowerCase():l;}}
      if(e)s+=e;if(rank>0)s+='/';}
    let c='';if(this.castling&1)c+='K';if(this.castling&2)c+='Q';if(this.castling&4)c+='k';if(this.castling&8)c+='q';
    return `${s} ${this.turn?'b':'w'} ${c||'-'} ${this.ep>=0&&this.epCapturable()?sqName(this.ep):'-'} ${this.half} ${this.full}`;
  }
  epCapturable(){
    if(this.ep<0)return false;const t=this.turn;const pawn=1|(t<<3);
    const d=t===0?-16:16;
    for(const s of [this.ep+d-1,this.ep+d+1]){if(!(s&0x88)&&this.b[s]===pawn)return true;}
    return false;
  }
  key(){return this.fen().split(' ').slice(0,4).join(' ');}
  isAttacked(sq,by){
    const b=this.b;const pawn=1|(by<<3);
    const pd=by===0?[-15,-17]:[15,17];
    for(const d of pd){const s=sq+d;if(!(s&0x88)&&b[s]===pawn)return true;}
    const kn=2|(by<<3);for(const d of KN){const s=sq+d;if(!(s&0x88)&&b[s]===kn)return true;}
    const kg=6|(by<<3);for(const d of KD){const s=sq+d;if(!(s&0x88)&&b[s]===kg)return true;}
    const bi=3|(by<<3),ro=4|(by<<3),qu=5|(by<<3);
    for(const d of BD){let s=sq+d;while(!(s&0x88)){const p=b[s];if(p!==0){if(p===bi||p===qu)return true;break;}s+=d;}}
    for(const d of RD){let s=sq+d;while(!(s&0x88)){const p=b[s];if(p!==0){if(p===ro||p===qu)return true;break;}s+=d;}}
    return false;
  }
  inCheck(){return this.isAttacked(this.king[this.turn],1-this.turn);}
  pseudo(capsOnly){
    const out=[];const b=this.b;const us=this.turn;
    for(let sq=0;sq<128;sq++){
      if(sq&0x88){sq+=7;continue;}
      const pc=b[sq];if(pc===0||(pc>>3)!==us)continue;const t=pc&7;
      if(t===1){
        const dir=us===0?16:-16;const startRank=us===0?1:6;const promoRank=us===0?6:1;const r=sq>>4;
        const one=sq+dir;
        if(!(one&0x88)&&b[one]===0){
          if(r===promoRank){for(const pr of [5,4,3,2])out.push(mk(sq,one,pr,0));}
          else if(!capsOnly){out.push(mk(sq,one,0,0));
            if(r===startRank){const two=one+dir;if(b[two]===0)out.push(mk(sq,two,0,FLAG_DP));}}
        }
        for(const dd of [dir-1,dir+1]){const to=sq+dd;if(to&0x88)continue;const tp=b[to];
          if(tp!==0&&(tp>>3)!==us){
            if(r===promoRank){for(const pr of [5,4,3,2])out.push(mk(sq,to,pr,FLAG_CAP));}
            else out.push(mk(sq,to,0,FLAG_CAP));
          }else if(tp===0&&to===this.ep){out.push(mk(sq,to,0,FLAG_EP|FLAG_CAP));}
        }
      }else if(t===2||t===6){
        const dirs=t===2?KN:KD;
        for(const d of dirs){const to=sq+d;if(to&0x88)continue;const tp=b[to];
          if(tp===0){if(!capsOnly)out.push(mk(sq,to,0,0));}
          else if((tp>>3)!==us)out.push(mk(sq,to,0,FLAG_CAP));}
        if(t===6&&!capsOnly){
          const base=us===0?4:116;
          if(sq===base&&!this.isAttacked(sq,1-us)){
            const ks=us===0?1:4,qs=us===0?2:8;
            if((this.castling&ks)&&b[base+1]===0&&b[base+2]===0&&b[base+3]===(4|(us<<3))&&!this.isAttacked(base+1,1-us)&&!this.isAttacked(base+2,1-us))
              out.push(mk(sq,base+2,0,FLAG_KS));
            if((this.castling&qs)&&b[base-1]===0&&b[base-2]===0&&b[base-3]===0&&b[base-4]===(4|(us<<3))&&!this.isAttacked(base-1,1-us)&&!this.isAttacked(base-2,1-us))
              out.push(mk(sq,base-2,0,FLAG_QS));
          }
        }
      }else{
        const dirs=t===3?BD:t===4?RD:KD;
        for(const d of dirs){let to=sq+d;
          while(!(to&0x88)){const tp=b[to];
            if(tp===0){if(!capsOnly)out.push(mk(sq,to,0,0));}
            else{if((tp>>3)!==us)out.push(mk(sq,to,0,FLAG_CAP));break;}
            to+=d;}}
      }
    }
    return out;
  }
  make(m){
    const from=mFrom(m),to=mTo(m),promo=mPromo(m),fl=mFlags(m);const b=this.b;
    const pc=b[from];const us=this.turn;
    let captured=b[to];let capSq=to;
    if(fl&FLAG_EP){capSq=to+(us===0?-16:16);captured=b[capSq];b[capSq]=0;}
    this.stack.push([captured,this.castling,this.ep,this.half,capSq]);
    b[to]=promo?(promo|(us<<3)):pc;b[from]=0;
    if(fl&FLAG_KS){b[to-1]=b[to+1];b[to+1]=0;}
    if(fl&FLAG_QS){b[to+1]=b[to-2];b[to-2]=0;}
    if((pc&7)===6)this.king[us]=to;
    let c=this.castling;
    if(from===4||to===4)c&=~3;if(from===116||to===116)c&=~12;
    if(from===0||to===0)c&=~2;if(from===7||to===7)c&=~1;
    if(from===112||to===112)c&=~8;if(from===119||to===119)c&=~4;
    this.castling=c;
    this.ep=(fl&FLAG_DP)?(from+to)>>1:-1;
    this.half=((pc&7)===1||captured!==0)?0:this.half+1;
    if(us===1)this.full++;
    this.turn=1-us;
  }
  unmake(m){
    const from=mFrom(m),to=mTo(m),promo=mPromo(m),fl=mFlags(m);const b=this.b;
    const [captured,castling,ep,half,capSq]=this.stack.pop();
    this.turn=1-this.turn;const us=this.turn;if(us===1)this.full--;
    this.castling=castling;this.ep=ep;this.half=half;
    const pc=promo?(1|(us<<3)):b[to];
    b[from]=pc;b[to]=0;
    if(fl&FLAG_EP){b[capSq]=captured;}else b[to]=captured;
    if(fl&FLAG_KS){b[to+1]=b[to-1];b[to-1]=0;}
    if(fl&FLAG_QS){b[to-2]=b[to+1];b[to+1]=0;}
    if((pc&7)===6)this.king[us]=from;
  }
  legal(){
    const res=[];const us=this.turn;
    for(const m of this.pseudo(false)){this.make(m);
      if(!this.isAttacked(this.king[us],1-us))res.push(m);
      this.unmake(m);}
    return res;
  }
  perft(d){if(d===0)return 1;let n=0;for(const m of this.legal()){this.make(m);n+=this.perft(d-1);this.unmake(m);}return n;}
  uci(m){return sqName(mFrom(m))+sqName(mTo(m))+(mPromo(m)?' nbrq'[mPromo(m)-1]:'');}
  san(m){
    const fl=mFlags(m);let s;
    if(fl&FLAG_KS)s='O-O';else if(fl&FLAG_QS)s='O-O-O';
    else{
      const from=mFrom(m),to=mTo(m);const pc=this.b[from];const t=pc&7;
      s='';
      if(t!==1){s+=' PNBRQK'[t];
        let amb=false,sameFile=false,sameRank=false;
        for(const o of this.legal()){if(o===m)continue;const of=mFrom(o);
          if(mTo(o)===to&&of!==from&&(this.b[of]&15)===(pc&15)){amb=true;if((of&7)===(from&7))sameFile=true;if((of>>4)===(from>>4))sameRank=true;}}
        if(amb){if(!sameFile)s+='abcdefgh'[from&7];else if(!sameRank)s+=(from>>4)+1;else s+=sqName(from);}
      }else if(fl&FLAG_CAP)s+='abcdefgh'[from&7];
      if(fl&FLAG_CAP)s+='x';
      s+=sqName(to);
      if(mPromo(m))s+='='+' PNBRQK'[mPromo(m)];
    }
    this.make(m);
    if(this.inCheck()){s+=this.legal().length===0?'#':'+';}
    this.unmake(m);
    return s;
  }
}
module.exports={Position,mFrom,mTo,mPromo,mFlags,sqName,nameSq,mk};
