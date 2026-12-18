// Stone curtain, continuous wall-walk, raised outer battlements and shore bastion.
import java.awt.*;
import java.awt.geom.*;
import java.io.IOException;
class Curtain extends Foreshore {
    static final double H=107;
    static void coping(double x0,double x1,double s,double e,double z,double rise,int base){
        box(x0,x1,s,e,z,rise,base);
        if(e-s>78) paving(x0,x1,s,e,z+rise,1,34,base);
    }
    static void curtain(double s,double e) {
        P a=at(-6,s,0),b=at(-6,e,0);
        facade(a,b,0,H,9,28,0x687382);
        // Battered footing flares six units to the outer foot x=0.
        facade(at(0,s,0),at(0,e,0),0,10,1,32,0x515d67);
        fill(0x778081,at(0,s,10),at(0,e,10),at(-6,e,16),at(-6,s,16));
        for(double y=s;y<e;y+=36)line(INK,.64,1,at(0,y,10),at(-6,y,16));
        line(0xb2b3a2,.55,1.6,at(0,s,10),at(0,e,10));
        line(INK,.66,2,at(0,s,0),at(0,e,0));
        // A broad flat deck with a low inner coping and a high external breastwork.
        paving(-98,-6,s,e,H,3,37,0x8491a1);
        coping(-99,-88,s,e,H,8,0x8b99aa);
        for(double y=s+15;y<e;y+=68){
            P q=at(-84,y,H);
            wash(q,rand(8,16),18,0x313f39,.36);
            if(r.nextDouble()<.45)line(0x4d5650,.63,1.35,q,q.plus(8,-2),q.plus(13,1),q.plus(18,-1));
        }
        gradeShadow(-98+H*DX,s+H*DY+28,e+H*DY+28,32,.44);
        facade(at(-5,s,H),at(-5,e,H),0,14,1,29,0x545d6e);
        paving(-27,-5,s,e,H+14,1,30,0x919b9f);
        line(0xded6bc,.75,1.6,at(-27,s,H+14),at(-27,e,H+14));
        line(INK,.96,2,at(-5,s,H+14),at(-5,e,H+14));
        // Merlons are individually extruded blocks on the outward lip.
        int n=Math.max(1,(int)Math.round((e-s)/63));
        double step=(e-s)/n;
        for (int j=0;j<n;j++){
            double y=s+j*step+.14*step;
            double end=y+.55*step;
            P c=at(-4,y,H+14);
            paint(0x111e2f,.43,c,c.plus(16,21),c.plus(16,21+end-y),at(-4,end,H+14));
            box(-27,-4,y,end,H+14,21,0x97a1a8);
            P l=at(-27,end,H+23),r1=at(-4,end,H+23);
            line(0x1a242d,.8,1.3,l,r1,at(-4,y,H+23));
            line(0xc3c2ad,.54,1,l.plus(0,1),r1.plus(0,1),at(-4,y,H+23).plus(0,1));
            box(-28,-3,y-.8,end+1.3,H+35,4,0xa4abb0);
        }
        line(INK,.72,1.6,at(-99,s,H+8),at(-99,e,H+8));
        // A few rain-stained courses and weep holes in the outer face.
        for(double y=s+36;y<e-15;y+=119){
            P q=at(-6,y,74);
            wash(q.plus(8,14),10,23,0x18292f,.38);
            fill(0x152332,q,q.plus(0,7),q.up(-8).plus(0,7),q.up(-8));
            line(0xadb5b1,.83,1.6,q.up(-8),q.up(-8).plus(0,7),q.plus(0,7));
        }
        for(int j=0;j<(e-s)/4;j++){
            double y=rand(s,e);
            P q=at(-6,y,rand(12,91));
            oval(q,rand(.5,2.5),rand(1.,5.),j%3==0?0x5d6949:0x3a4c4b,rand(.14,.43));
        }
    }
    static void lantern(P pin,double k){
        P q=pin.plus(0,13*k);
        wash(q,39*k,43*k,0xe78733,.35);wash(q,22*k,26*k,0xffbd52,.32);
        line(INK,1,2*k,pin.plus(-3,-1),pin,pin.plus(0,10));
        P l=q.plus(-4*k,-5*k),m=q.plus(4*k,-5*k),u=q.plus(3*k,5*k),d=q.plus(-3*k,5*k);
        fill(0x331f19,pin.plus(0,4*k),l.plus(-2*k,0),d.plus(0,k),u.plus(0,k),m.plus(2*k,0));
        fill(0xffb344,l,m,u,d);line(0xffedb7,1,3*k,q.plus(-k,-3*k),q.plus(0,3*k));
        line(0x422819,.84,k,l,d,u,m,l);line(0x473219,.9,1.3*k,m.lerp(l,.2),u.lerp(d,.2));
        wash(q,11*k,14*k,0xffc464,.49);
    }
    static void flag(P at,double w,double h){
        double x=at.x,y=at.y;
        AffineTransform old=g.getTransform();
        g.translate(x,y);g.rotate(-.26);
        P l=p(-w*.5,1),v=p(w*.5,0);
        P a=p(-w*.51,h*.59),b=p(-w*.61,h),d=p(w*.29,h*.96);
        P[] cut={l,v,p(w*.5,h*.4),p(.39*w,.68*h),d,p(-.01*w,.82*h),p(-.11*w,.96*h),p(-.18*w,.85*h),b,a,l};
        grad(l,v,0x305677,0x527a99,1,cut);
        line(INK,.95,1.3,cut);line(0x9aaeb5,.9,.96,l.plus(2,1),a.plus(2,0),b.plus(2,-5));
        double z=h*.36;
        oval(p(0,z),w*.27,w*.27,0xd7c6a2,.95);
        oval(p(w*.09,z-w*.113),w*.216,w*.226,0x406588,1);
        line(0xd9caac,.84,1.2,p(0,z+w*.29),p(0,z+w*.64));
        fill(0xd4c29e,p(0,z+w*.45),p(w*.09,z+w*.57),p(0,z+w*.75),p(-w*.09,z+w*.57));
        line(0x1f2630,1,3.3,l.plus(-4,-1),v.plus(4,-1));
        line(0xc3a16d,1,1.1,l.plus(-4,-2),v.plus(4,-2));
        g.setTransform(old);
    }
    static P[] oct(double x,double y,double w,double d,double h,double chamfer){
        double[][] m={{-1,-1+chamfer},{-1+chamfer,-1},{1-chamfer,-1},{1,-1+chamfer},{1,1-chamfer},{1-chamfer,1},{-1+chamfer,1},{-1,1-chamfer}};
        P[] ps=new P[8];for(int i=0;i<8;i++)ps[i]=at(x+w*m[i][0],y+d*m[i][1],h);return ps;
    }
    static void bastion(P[] a,double h,int n,int color){
        int[] tone={-11,-8,-21,-24,-5,4,0,-6};
        for(int j:new int[]{2,6,3,5,4}){
            facade(a[j],a[(j+1)%8],0,h,n,24,val(color,tone[j]));
        }
        P[] t=new P[9];for(int j=0;j<=8;j++)t[j]=a[j%8].up(h);
        fill(val(color,11),t);line(INK,.87,1.55,t);
    }
    static void pier(){
        // End of the patrol walk: three tiers of a heavy battered river cutwater.
        double x=-46,y=PIER_Y;
        P[] footing=oct(x,y,100,68,0,.42);
        bastion(footing,24,2,0x566678);
        for(int j:new int[]{3,4,5}){
            P l=footing[j],u=footing[j+1];
            grad(l,l.up(18),0x203646,0x4b6571,.63,l,u,u.up(16),l.up(16));
            line(0x9fc6cb,.7,1.26,l,u);
            for(int i=0;i<34;i++){
                P q=l.lerp(u,r.nextDouble()).plus(jitter(1),rand(1,6));
                line(0x9fcdda,rand(.12,.73),rand(.3,1.32),q,q.plus(rand(1,9),jitter(.95)));
            }
        }
        bastion(oct(x,y,92,60,24,.43),13,1,0x99a2a0);
        bastion(oct(x,y,80,53,37,.46),H-46,6,0x757f87);
        bastion(oct(x,y,84,56,H-9,.46),9,1,0x939ca6);
        P[] ring=oct(x,y,84,56,H,.46);
        Shape old=g.getClip();g.clip(path(ring));
        paving(-135,42,y-65,y+69,H,5,24,0x7a8896);g.setClip(old);
        for(int i:new int[]{0,2,3,4,5,6,7}){
            P a=ring[i],b=ring[(i+1)%8],o=at(x,y,H);
            P c=a.lerp(o,.195),d=b.lerp(o,.195);
            fill(0x3a485e,a,b,b.up(14),a.up(14));fill(0x8e99a7,a.up(14),b.up(14),d.up(14),c.up(14));
            line(0x283241,.93,1.55,a,b,b.up(14),a.up(14),a);
            line(0xd0c9b4,.78,1.35,c.up(14),d.up(14));
        }
        for(int i:new int[]{3,4,5,6}){
            P a=ring[i].lerp(at(x,y,H),.11);
            box(a.x-H*DX-10,a.x-H*DX+10,a.y-H*DY-(a.x-H*DX)*CROSS-9,a.y-H*DY-(a.x-H*DX)*CROSS+9,H,26,0x959ca5);
        }
        for(int i:new int[]{3,5,6}){
            P a=ring[i].lerp(at(x,y,H),.06);
            lantern(a.plus(18,15),.95);
        }
        for(int i=0;i<36;i++){
            P q=footing[4].lerp(footing[5],r.nextDouble()).up(rand(19,26));
            oval(q,rand(2,4),rand(1,3),0x67674c,.5);
        }
    }
}
