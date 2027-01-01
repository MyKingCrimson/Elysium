// Where does a body get stuck? Reads the collision world of one region (regions.bin of collide.py), stands a body in every column and looks
// where it can go in, and from where it can't come out again. Numbers of the body = Parkour's and the movement thread's rules.
// Build: g++ -O3 -march=native -fopenmp -o walk walk.cpp    Run: ./walk in.bin out.bin [pull]
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <cmath>
#include <cstring>
#include <vector>
#include <algorithm>
using namespace std;
static const float RAD=0.9f, H0=1.6f, TALL=5.0f, STEP=1.25f, CEL=0.5f, VOID_=-1e6f; static float PULL=6.4f, LOW=-1e9f; static const int FAR=4;
struct Sp{float lo,hi;int id;uint8_t k;}; // k: 0 steep floor, 1 walkable (<=60), 2 flat enough to pull up on (<45), 3 body-only
struct Node{float y,c;int id;uint8_t k;}; // y feet height, c highest feet height before the head touches
template<class T> T rd(FILE*f){T v; if(fread(&v,sizeof v,1,f)!=1) exit(2); return v;}
int main(int n,char**a){
  vector<uint8_t> TAG; if(n>5){ FILE*t=fopen(a[5],"rb"); int v; while(t&&fread(&v,4,1,t)==1){ if(v>=(int)TAG.size()) TAG.resize(v+1,0); TAG[v]=1; } if(t) fclose(t); }
  auto tg=[&](int i){ return i>=0&&i<(int)TAG.size()&&TAG[i]; };
  if(n>3) PULL=atof(a[3]); if(n>4) LOW=atof(a[4]);
  FILE*f=fopen(a[1],"rb"); float x0=rd<float>(f),z0=rd<float>(f); int NX=rd<int>(f),NZ=rd<int>(f); size_t NC=(size_t)NX*NZ;
  vector<float> water(NC,VOID_); if(fread(water.data(),4,NC,f)!=NC) return 2;
  vector<vector<Sp>> col(NC);
  int nh=rd<int>(f); vector<float> pl;
  for(int h=0;h<nh;h++){ int id=rd<int>(f),np=rd<int>(f); float bb[6]; fread(bb,4,6,f); pl.resize(np*4); fread(pl.data(),4,np*4,f);
    int ax=max(0,(int)floor((bb[0]-RAD-x0)/CEL)),bx=min(NX-1,(int)ceil((bb[3]+RAD-x0)/CEL)),az=max(0,(int)floor((bb[2]-RAD-z0)/CEL)),bz=min(NZ-1,(int)ceil((bb[5]+RAD-z0)/CEL));
    for(int iz=az;iz<=bz;iz++)for(int ix=ax;ix<=bx;ix++){ float x=x0+ix*CEL,z=z0+iz*CEL;
      for(int pass=0;pass<2;pass++){ float r=pass?RAD:0; if(x<bb[0]-r||x>bb[3]+r||z<bb[2]-r||z>bb[5]+r) continue;
        float lo=bb[1],hi=bb[4],ny=1; bool out=false;
        for(int p=0;p<np;p++){ float A=pl[p*4],B=pl[p*4+1],C=pl[p*4+2],D=pl[p*4+3]+r*sqrtf(A*A+C*C); float s=D-A*x-C*z;
          if(B>1e-4f){ float y=s/B; if(y<hi){hi=y;ny=B;} } else if(B<-1e-4f){ float y=s/B; if(y>lo) lo=y; } else if(s<0){out=true;break;} }
        if(out||hi<=lo-0.02f) continue;
        size_t c=(size_t)iz*NX+ix;
        if(pass) col[c].push_back({lo-TALL,hi-H0,id,3}); else col[c].push_back({lo,hi,id,(uint8_t)(ny>0.707f?2:ny>0.5f?1:0)});
      } } }
  int nt=rd<int>(f); for(int t=0;t<nt;t++){ int id=rd<int>(f); float v[9]; fread(v,4,9,f);
    float e1[3]={v[3]-v[0],v[4]-v[1],v[5]-v[2]},e2[3]={v[6]-v[0],v[7]-v[1],v[8]-v[2]}; float nx=e1[1]*e2[2]-e1[2]*e2[1],ny=e1[2]*e2[0]-e1[0]*e2[2],nz=e1[0]*e2[1]-e1[1]*e2[0]; float l=sqrtf(nx*nx+ny*ny+nz*nz); if(l<1e-6f) continue; ny=fabsf(ny)/l;
    float mx=min(v[0],min(v[3],v[6])),Mx=max(v[0],max(v[3],v[6])),mz=min(v[2],min(v[5],v[8])),Mz=max(v[2],max(v[5],v[8]));
    for(int pass=0;pass<2;pass++){ float r=pass?RAD:CEL*0.5f;
      int ax=max(0,(int)ceil((mx-r-x0)/CEL)),bx=min(NX-1,(int)floor((Mx+r-x0)/CEL)),az=max(0,(int)ceil((mz-r-z0)/CEL)),bz=min(NZ-1,(int)floor((Mz+r-z0)/CEL));
      for(int iz=az;iz<=bz;iz++)for(int ix=ax;ix<=bx;ix++){ float X[2]={x0+ix*CEL-r,x0+ix*CEL+r},Z[2]={z0+iz*CEL-r,z0+iz*CEL+r};
        float P[12][3];int m=3; for(int i=0;i<9;i++)P[i/3][i%3]=v[i];
        for(int s=0;s<4&&m;s++){ int ax_=s<2?0:2; float lim=s<2?X[s]:Z[s-2]; float sg=(s&1)?-1:1; float Q[12][3];int q=0;
          for(int i=0;i<m;i++){ float*A=P[i],*B=P[(i+1)%m]; float da=sg*(A[ax_]-lim),db=sg*(B[ax_]-lim); if(da>=0){for(int k=0;k<3;k++)Q[q][k]=A[k];q++;} if((da>=0)!=(db>=0)){float t_=da/(da-db); for(int k=0;k<3;k++)Q[q][k]=A[k]+t_*(B[k]-A[k]);q++;} }
          m=q; for(int i=0;i<m;i++)for(int k=0;k<3;k++)P[i][k]=Q[i][k]; }
        if(!m) continue; float lo=1e9,hi=-1e9; for(int i=0;i<m;i++){lo=min(lo,P[i][1]);hi=max(hi,P[i][1]);}
        size_t c=(size_t)iz*NX+ix; if(pass) col[c].push_back({lo-TALL,hi-H0,id,3}); else col[c].push_back({min(lo,hi-0.1f),hi,id,(uint8_t)(ny>0.707f?2:ny>0.5f?1:0)}); } } }
  int nl=rd<int>(f); struct Lk{float x0,y0,z0,x1,y1,z1;}; vector<Lk> lk(nl); for(auto&l:lk) l=rd<Lk>(f); fclose(f);
  // free intervals
  vector<uint32_t> st(NC+1,0); vector<vector<Node>> tmp(NC);
  #pragma omp parallel for schedule(dynamic,4096)
  for(size_t c=0;c<NC;c++){ auto&s=col[c]; sort(s.begin(),s.end(),[](const Sp&p,const Sp&q){return p.lo<q.lo;}); float y=VOID_; int id=-1; uint8_t k=4; auto&o=tmp[c];
    for(auto&q:s){ if(q.lo>y+0.05f) o.push_back({y,q.lo,id,k}); if(q.hi>y||(q.hi>y-0.25f&&q.k<3&&k==3)){ y=max(y,q.hi); id=q.id; k=q.k; } }
    o.push_back({y,1e6f,id,k}); vector<Sp>().swap(s);
    size_t w=0; for(size_t i=0;i<o.size();i++){ if(i+1<o.size()&&o[i].k!=4&&o[i].c-o[i].y<1.7f&&(o[i+1].y<=o[i].c+0.6f||o[i].k==3)) continue; o[w++]=o[i]; } o.resize(w);
    int ix=c%NX,iz=c/NX; bool rim=ix<4||iz<4||ix>=NX-4||iz>=NZ-4; w=0; for(size_t i=0;i<o.size();i++){ if(o[i].k!=4&&o[i].y<LOW){ if(i+1==o.size()||o[i].c>LOW+1){ o[i].k=4; o[i].y=VOID_; } else continue; } if(rim&&o[i].k==4) continue; o[w++]=o[i]; } o.resize(w); } // the hollow under a thin floor is no place to stand
  for(size_t c=0;c<NC;c++) st[c+1]=st[c]+tmp[c].size(); size_t NN=st[NC]; vector<Node> N(NN); vector<uint32_t> cn(NN);
  for(size_t c=0;c<NC;c++){ for(size_t i=0;i<tmp[c].size();i++){N[st[c]+i]=tmp[c][i];cn[st[c]+i]=c;} vector<Node>().swap(tmp[c]); }
  fprintf(stderr,"%zu columns %zu places\n",NC,NN);
  { FILE*g=fopen(a[1],"rb"); fseek(g,-8,SEEK_END); float y=rd<float>(g); fclose(g);
    if(y>1e8) for(size_t c=0;c<NC;c++){ Node&t=N[st[c+1]-1]; if(t.y<-0.5f){ water[c]=max(water[c],0.f); if(t.k==4){t.y=-40;t.k=2;} } } } // open sea over whatever lies deeper than the land
  // a body on an edge still has ground under a foot: firm if a neighbour column's floor is near
  vector<uint8_t> firm(NN);
  #pragma omp parallel for schedule(dynamic,65536)
  for(size_t i=0;i<NN;i++){ if(N[i].k<3){firm[i]=1;continue;} if(N[i].k==4) continue; int x=cn[i]%NX,z=cn[i]/NX; for(int dz=-1;dz<=1&&!firm[i];dz++)for(int dx=-1;dx<=1&&!firm[i];dx++){int X=x+dx,Z=z+dz;if(X<0||Z<0||X>=NX||Z>=NZ)continue;size_t c=(size_t)Z*NX+X;for(uint32_t j=st[c];j<st[c+1];j++)if(N[j].k<3&&fabsf(N[j].y-N[i].y)<0.6f)firm[i]=1;} }
  auto src=[&](uint32_t i){ float w=water[cn[i]]; return (w>N[i].y+3)? min(w-3,N[i].c):N[i].y; }; // a swimmer starts from the water
  auto wet=[&](uint32_t i){ return water[cn[i]]>N[i].y+3; };
  auto edge=[&](uint32_t A,uint32_t B,int d)->bool{ const Node&p=N[A],&q=N[B]; if(p.k==4) return false; float y=src(A); bool g=firm[A]||wet(A);
    if(d==1&&wet(A)&&wet(B)){ float lo=max(p.y,q.y),hi=min(min(p.c,q.c),min(water[cn[A]],water[cn[B]])); if(hi>=lo) return true; }
    if(d==1){ float up=q.y-y; float m=max(y,q.y); if(m<=p.c-0.1f&&m<=q.c-0.1f){ if(up<=0.05f) return true; if(g&&up<=STEP&&(q.k!=0||up<=0.3f)) return true; if(tg(q.id)&&(up<60)) return true; } }
    if(!g||!firm[B]||q.k<2&&!(q.k==3)) return false; if(q.k==3) return false; float up=q.y-y; if(up<=0.05f||up>((tg(q.id)||tg(p.id))?60.f:PULL)||q.y>p.c+1.6f) return false;
    int x=cn[A]%NX,z=cn[A]/NX,X=cn[B]%NX,Z=cn[B]/NX; int sx=(X>x)-(X<x),sz=(Z>z)-(Z<z);
    for(int s=1;s<d;s++){ size_t c=(size_t)(z+sz*s)*NX+x+sx*s; bool ok=false; for(uint32_t j=st[c];j<st[c+1];j++) if(N[j].y<=q.y+0.3f&&N[j].c>=q.y-0.05f) ok=true; if(!ok) return false; }
    return true; };
  vector<vector<uint32_t>> LK(nl*2); vector<vector<int>> at_; vector<int> wh(NN,-1);
  for(int l=0;l<nl;l++) for(int e=0;e<2;e++){ float X=e?lk[l].x1:lk[l].x0,Y=e?lk[l].y1:lk[l].y0,Z=e?lk[l].z1:lk[l].z0; int cx=lround((X-x0)/CEL),cz=lround((Z-z0)/CEL); for(int lax=0;lax<2;lax++) for(int R2:{9,20,40,64}) if(LK[l*2+e].empty()) for(int dz=-8;dz<=8;dz++)for(int dx=-8;dx<=8;dx++){ int x=cx+dx,z=cz+dz; if(x<0||z<0||x>=NX||z>=NZ||dx*dx+dz*dz>R2) continue; size_t c=(size_t)z*NX+x; for(uint32_t j=st[c];j<st[c+1];j++) if(N[j].k!=4&&(lax||N[j].k!=0)&&((e?(N[j].y>Y-9&&N[j].y<Y+(lax?.6f:-1.6f)):(fabsf(N[j].y-Y)<(lax?4.5f:3.f)))||(wet(j)&&N[j].y<Y+2&&water[c]>Y-4))){ LK[l*2+e].push_back(j); if(wh[j]<0){wh[j]=at_.size();at_.push_back({});} at_[wh[j]].push_back(l*2+e);} } fprintf(stderr,"link %d end %d at %.0f %.0f %.0f: %zu\n",l,e,X,Y,Z,LK[l*2+e].size()); }
  vector<uint32_t> prev(getenv("TRACE")?NN:0,0xffffffff);
  vector<uint8_t> OUT; if(const char*t=getenv("AIR")){ FILE*g=fopen(t,"rb"); vector<float> bx; float v; while(fread(&v,4,1,g)==1) bx.push_back(v); fclose(g); OUT.assign(NN,0);
    #pragma omp parallel for schedule(dynamic,65536)
    for(size_t i=0;i<NN;i++){ if(N[i].c>9e5f) continue; float x=x0+cn[i]%NX*CEL,z=z0+cn[i]/NX*CEL,y=N[i].y; bool in=false; for(size_t b=0;b+5<bx.size()&&!in;b+=6) in=x>=bx[b]&&x<=bx[b+3]&&y>=bx[b+1]&&y<=bx[b+4]&&z>=bx[b+2]&&z<=bx[b+5]; OUT[i]=!in; } }
  auto run=[&](vector<uint32_t> q,bool back,vector<uint8_t>&seen){ for(auto i:q)seen[i]=1; vector<uint8_t> used(nl*2,0); while(!q.empty()){ vector<uint32_t> nx;
      #pragma omp parallel
      { vector<uint32_t> me;
        #pragma omp for schedule(dynamic,256)
        for(size_t t=0;t<q.size();t++){ uint32_t i=q[t]; if(!back&&!OUT.empty()&&OUT[i]) continue; int x=cn[i]%NX,z=cn[i]/NX; for(int dz=-1;dz<=1;dz++)for(int dx=-1;dx<=1;dx++){ if(!dx&&!dz)continue; for(int d=1;d<=FAR;d++){ int X=x+dx*d,Z=z+dz*d; if(X<0||Z<0||X>=NX||Z>=NZ)break; size_t c=(size_t)Z*NX+X; for(uint32_t j=st[c];j<st[c+1];j++){ if(seen[j])continue; if(back?edge(j,i,d):edge(i,j,d)){ uint8_t old=__sync_lock_test_and_set(&seen[j],1); if(!old){ me.push_back(j); if(!back&&!prev.empty()) prev[j]=i; } } } } } }
        #pragma omp critical
        nx.insert(nx.end(),me.begin(),me.end()); }
      size_t n0=nx.size(); for(size_t t=0;t<n0+q.size();t++){ uint32_t i=t<n0?nx[t]:q[t-n0]; if(wh[i]>=0) for(int w:at_[wh[i]]) if(!used[w]){ used[w]=1; for(uint32_t j:LK[w^1]) if(!seen[j]){seen[j]=1;nx.push_back(j);} } }
      q.swap(nx);} };
  float sx,sy,sz; vector<uint32_t> seed; f=fopen(a[1],"rb"); fseek(f,-12,SEEK_END); sx=rd<float>(f);sy=rd<float>(f);sz=rd<float>(f); fclose(f);
  if(sy>1e8){ // no start given: everybody who walks in over the edge, on what lies open to the sky
    for(size_t c=0;c<NC;c++){ int x=c%NX,z=c/NX; if((x<2||z<2||x>=NX-2||z>=NZ-2)&&(N[st[c+1]-1].k==2||wet(st[c+1]-1))) seed.push_back(st[c+1]-1); } fprintf(stderr,"%zu starts\n",seed.size()); if(seed.empty()) return 0; }
  else { int X=(sx-x0)/CEL,Z=(sz-z0)/CEL; float best=1e9; uint32_t bi=0; for(int dz=-20;dz<=20;dz++)for(int dx=-20;dx<=20;dx++){ size_t c=(size_t)(Z+dz)*NX+X+dx; for(uint32_t j=st[c];j<st[c+1];j++) if(N[j].k==2){ float e=fabsf(N[j].y-sy)+0.1f*(abs(dx)+abs(dz)); if(e<best){best=e;bi=j;} } } seed.push_back(bi); fprintf(stderr,"start at %.1f %.1f %.1f\n",x0+cn[bi]%NX*CEL,N[bi].y,z0+cn[bi]/NX*CEL); }
  vector<uint8_t> R(NN,0),B(NN,0); run(seed,false,R);
  if(const char*t=getenv("TRACE")){ float tx,ty,tz; while(sscanf(t,"%f,%f,%f",&tx,&ty,&tz)==3){ float best=1e9; uint32_t bi=0; for(size_t i=0;i<NN;i++) if(R[i]){ float e=fabsf(x0+cn[i]%NX*CEL-tx)+fabsf(z0+cn[i]/NX*CEL-tz)+fabsf(N[i].y-ty); if(e<best){best=e;bi=i;} } fprintf(stderr,"TRACE to %.1f\n",best); for(uint32_t i=bi,k=0;i!=0xffffffff&&k<4000;i=prev[i],k++) fprintf(stderr,"T %.1f %.2f %.1f c%.1f k%d id%d\n",x0+cn[i]%NX*CEL,N[i].y,z0+cn[i]/NX*CEL,N[i].c,N[i].k,N[i].id); t=strchr(t,';'); if(!t) break; t++; } } vector<uint32_t> home=seed; size_t nr=0;
  for(size_t i=0;i<NN;i++){ nr+=R[i]; int x=cn[i]%NX,z=cn[i]/NX; if(R[i]&&N[i].k!=4&&i==st[cn[i]+1]-1&&(x<2||z<2||x>=NX-2||z>=NZ-2)) home.push_back(i); } // only what lies open to the sky: a hollow that runs on under the border is no way home
  run(home,true,B); size_t tr=0,vo=0; for(size_t i=0;i<NN;i++) if(R[i]&&!B[i]){ if(N[i].k==4)vo++; else tr++; }
  fprintf(stderr,"reached %zu, stuck %zu, void %zu\n",nr,tr,vo);
  // where one gets in: a stuck place next to one that is not
  vector<uint8_t> door(NN,0);
  #pragma omp parallel for schedule(dynamic,65536)
  for(size_t i=0;i<NN;i++) if(R[i]&&B[i]){ int x=cn[i]%NX,z=cn[i]/NX; for(int dz=-1;dz<=1;dz++)for(int dx=-1;dx<=1;dx++){int X=x+dx,Z=z+dz;if(X<0||Z<0||X>=NX||Z>=NZ)continue;size_t c=(size_t)Z*NX+X;for(uint32_t j=st[c];j<st[c+1];j++)if(R[j]&&!B[j]&&j!=i&&edge(i,j,1)){door[i]=1;door[j]=1;} } }
  FILE*o=fopen(a[2],"wb"); for(size_t i=0;i<NN;i++) if(R[i]){ int fl=(B[i]?1:0)|(firm[i]?2:0)|(wet(i)?4:0)|(door[i]?8:0); int x=cn[i]%NX,z=cn[i]/NX; fwrite(&x,4,1,o);fwrite(&z,4,1,o);fwrite(&N[i].y,4,1,o);fwrite(&N[i].c,4,1,o);fwrite(&N[i].id,4,1,o); int kk=N[i].k|(fl<<8); fwrite(&kk,4,1,o);} fclose(o);
}
