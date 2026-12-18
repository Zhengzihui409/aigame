// Build with JDK 17: javac *.java && java -Djava.awt.headless=true WestWall
import java.awt.*;
import java.awt.geom.*;
import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;

public class WestWall extends Curtain {
    static P door(P a,P b,double u,double z){
        return a.lerp(b,.5+u/Math.hypot(b.x-a.x,b.y-a.y)).up(z);
    }
    static P arch(P a,P b,double rad,double t){
        return door(a,b,Math.cos(t)*rad,44+Math.sin(t)*rad);
    }
    static void entry(P a,P b){
        P[] hole=new P[21];
        hole[0]=door(a,b,31,0);
        for(int i=0;i<=18;i++)hole[i+1]=arch(a,b,31,Math.PI*i/18.);
        hole[20]=door(a,b,-31,0);
        fill(0x111825,hole);
        Shape old=g.getClip();
        g.clip(path(hole));
        grad(door(a,b,0,32),door(a,b,0,2),0x151e2c,0x72523c,1,
            door(a,b,-34,39),door(a,b,34,39),door(a,b,34,-2),door(a,b,-34,-2));
        for(int i=-28;i<=28;i+=7){
            P tip=door(a,b,i,32+jitter(1.4));
            line(0x513d30,1,3.7,tip,door(a,b,i,80));line(0xb3956e,.8,1.1,tip,door(a,b,i,80));
            fill(0x9e8163,tip.plus(-3,-3),tip.plus(3,-3),tip.up(-7));
        }
        for(int i=39;i<=62;i+=12){
            P l=door(a,b,-31,i),q=door(a,b,31,i);
            line(0x2e3038,1,6,l,q);line(0x897661,.8,1.25,l,q);
        }
        g.setClip(old);
        for(double x:new double[]{-41,31}){
            for(int i=0;i<4;i++){
                double h=i*11;
                brick(door(a,b,x,h+11),door(a,b,x+10,h+11),door(a,b,x,h),0x949a99,1);
            }
        }
        for(int i=0;i<13;i++){
            double t=Math.PI*i/13.,q=Math.PI*(i+1)/13.;
            double w=(i==6)?46:41;
            P v=arch(a,b,w,t),m=arch(a,b,w,q),j=arch(a,b,31,q),k=arch(a,b,31,t);
            fill(val(0x9aa09f,jitter(9)),v,m,j,k);
            line(0x283341,1,1.4,v,m,j,k,v);line(0xc6c2aa,.88,1.2,v,m);
        }
        for(int i:new int[]{-47,47})lantern(door(a,b,i,62),1.34);
    }
    static void roof(P[] rim,P center){
        P apex=center.up(54);
        for(int i=1;i<7;i++){
            P a=rim[i],b=rim[(i+1)%8];
            int color=new int[]{0,0x3d5871,0x2e4863,0x334c69,0x47617b,0x4b6683,0x526a86}[i];
            grad(apex,a,val(color,25),val(color,-6),1,apex,a,b);
            for(int t=0;t<7;t++){
                double f=t/7.,v=(t+1)/7.;
                P l=a.lerp(apex,f),r1=b.lerp(apex,f);
                line(INK,.88,1.6,l,r1);
                line(0x87a1a9,.51,1,l.plus(0,-1.3),r1.plus(0,-1.3));
                for(int j=1;j<8-t;j++){
                    double u=(j+(t%2==1?.44:0))/(8.-t);
                    line(INK,.64,.8,l.lerp(r1,u),a.lerp(apex,v).lerp(b.lerp(apex,v),u));
                }
            }
            line(0x202e41,1,2.3,a,apex,b);
            line(0xc1c6bd,.6,1,a.plus(-1,0),apex);
        }
        line(0x1a283e,1,3,apex,apex.up(39));oval(apex.up(39),2.8,2.5,0xdec291,1);
        P m=apex.up(36);
        P[] streamer={m,m.plus(-15,-5),m.plus(-28,-2),m.plus(-58,-8),m.plus(-41,2),m.plus(-55,6),m.plus(-28,11),m.plus(-8,9),m.plus(8,15),m};
        fill(0x457496,streamer);line(0x142031,1,1.6,streamer);
        line(0xc7b68c,.9,1.3,m.plus(0,2),m.plus(-14,-2),m.plus(-30,0),m.plus(-43,-3));
    }
    static void tower(double x,double y,double w,double d,double z,boolean peaked){
        double f=.47;
        bastion(oct(x,y,w+4,d+5,0,f),17,2,0x66727b);
        bastion(oct(x,y,w+2,d+3,17,f),9,1,0x8b9092);
        P[] wall=oct(x,y,w,d,26,f);
        bastion(wall,z-34,(int)((z-34)/10.8),0x858f99);
        for(int j:new int[]{3,4,5}){
            P q=wall[j].lerp(wall[j+1],.5);
            if(j==5){
                flag(q.up(z-47),Math.min(24,w*.56),Math.min(62,z-67));continue;
            }
            P a=q.up(z-53),b=q.up(z-74);
            line(0xbfc1b3,.67,8.5,a,b);line(0x192435,1,6.7,a.plus(0,-2),b.plus(0,-2));line(0x495161,.9,1.4,a.plus(1,0),b.plus(1,0));
        }
        P[] shelf=oct(x,y,w+4,d+3,z-9,f);
        bastion(shelf,12,1,0x86919d);
        for(int i=3;i<=6;i++){
            P a=shelf[i],b=shelf[(i+1)%8];
            for(int k=0;k<=3;k++){
                P h=a.lerp(b,k*.25);
                line(INK,.5,5,h,h.up(-6));
                line(0x7f8d9d,.86,3,h,h.up(-4));
            }
        }
        if(peaked){roof(oct(x,y,w+9,d+8,z+3,f),at(x,y,z+3));return;}
        P[] crown=oct(x,y,w+4,d+3,z+3,f);
        for(int i:new int[]{1,0,7,2,6,3,5,4}){
            P m=crown[i],q=crown[(i+1)%8],center=at(x,y,z+3);
            P n=m.lerp(center,.25),o=q.lerp(center,.25);
            fill(0x58677e,m,q,q.up(7),m.up(7));
            fill(0x9da8a5,m.up(7),q.up(7),o.up(7),n.up(7));
            line(INK,.94,1.12,m,q,q.up(7),m.up(7),m);
            P a=m.lerp(q,.21),b=m.lerp(q,.8);
            fill(0x697485,a.up(7),b.up(7),b.up(20),a.up(20));
            line(INK,1,1.3,a.up(7),b.up(7),b.up(20),a.up(20),a.up(7));
            P c=a.lerp(center,.25),corner=b.lerp(center,.25);
            fill(0x9da4a8,a.up(20),b.up(20),corner.up(20),c.up(20));
            line(INK,.89,1.1,a.up(20),b.up(20),corner.up(20),c.up(20),a.up(20));
        }
    }
    static void gate(){
        bastion(oct(-88,2,91,105,0,.32),14,2,0x595d62);
        bastion(oct(-88,2,87,101,14,.32),9,1,0x717980);
        P a=p(-115,63),b=p(-6,-40),d=p(-153,2);
        // The level entry court turns from the angled doors onto the road.
        P left=p(-87,42),right=p(-14,-35);
        P south=p(31,60),north=p(30,-46);
        fill(0x424449,left,right,north,south);
        for(int i=0;i<8;i++){
            P t0=left.lerp(right,i/8.),t1=left.lerp(right,(i+1)/8.);
            P s0=south.lerp(north,i/8.),s1=south.lerp(north,(i+1)/8.);
            int n=Math.max(2,(int)Math.round((s0.x-t0.x)/23.));
            for(int j=0;j<n;j++){
                P l=t0.lerp(s0,j*1./n),k=t1.lerp(s1,j*1./n);
                P q=t0.lerp(s0,(j+1.)/n),u=t1.lerp(s1,(j+1.)/n);
                fill(val(0x767575,jitter(7)),l,q,u,k);
                line(0x353943,.9,1.1,l,k,u);
                line(0xa5a098,.62,1.2,k.plus(0,1.35),u.plus(0,1.35));
            }
        }
        wash(p(-60,6),96,44,0x171f2a,.69);
        wash(p(-64,65),90,25,0x1a1f2a,.8);
        wash(p(-12,-61),60,34,0x141a25,.72);
        facade(a,b,0,123,11,23,0x79848f);
        facade(a,b,0,16,1,28,0x6c737b);
        facade(a,b,98,12,1,30,0x929aa2);
        entry(a,b);
        for(int i=0;i<6;i++){
            P a0=a.lerp(b,i/6.),b0=a.lerp(b,(i+1)/6.);
            P k=a0.up(123),m=b0.up(123);
            P j=k.plus(d.x-a.x,d.y-a.y);
            brick(k,m,j,0x788499,1.2);
            P l=k.lerp(m,.18),u=k.lerp(m,.87);
            fill(0x858f98,l,u,u.up(17),l.up(17));line(INK,1,1.6,l,u,u.up(17),l.up(17),l);
            brick(l.up(17),u.up(17),l.up(17).plus(-9,-10),0x97a1ab,1.2);
        }
        tower(-43,-77,37,39,151,true);
        tower(-137,63,40,38,152,false);
    }
    public static void main(String[] args) throws Exception{
        water();
        apron();
        begin(-320,-950,448,1860);
        roots(-128,-104,81,-950,605);
        curtain(-1010,-12);
        gate();
        curtain(108,682);
        pier();
        roots(-4,12,58,-941,610);
        flag(at(-3,352,78),23,51);
        flag(at(-3,-309,78),23,51);
        lantern(at(-3,331,68),1.08);
        lantern(at(-3,-334,68),1.08);
        export("western_curtain",1);
        // Independent alignment proof on a neutral mat. Never used as a game screenshot.
        BufferedImage proof=new BufferedImage(790,1160,BufferedImage.TYPE_INT_RGB);
        g=proof.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION,RenderingHints.VALUE_INTERPOLATION_BICUBIC);
        g.translate(386,328);
        g.setColor(c(0x51565a,1));g.fillRect(-410,-360,888,1250);
        for(String key:new String[]{"quay_stream","wall_apron","western_curtain"}){
            BufferedImage t=ImageIO.read(new File(key+".png"));
            g.drawImage(t,key.equals("quay_stream")?-1024:-320,key.equals("quay_stream")?598:-950,t.getWidth()/K,t.getHeight()/K,null);
        }
        g.dispose();
        ImageIO.write(proof,"png",new File("proof.png"));
    }
}
