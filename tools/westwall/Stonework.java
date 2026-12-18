// The western curtain of Nightwatch. Orthographic, hand-authored game geometry.
// Project once at double density for the mobile renderer. No source bitmap or editor filters.
import java.awt.*;
import java.awt.geom.*;
import java.awt.image.BufferedImage;
import java.io.File;
import java.io.IOException;
import java.util.Random;
import javax.imageio.ImageIO;

class Stonework {
    static final int K=2;
    static final int INK=0x182131, SEAM=0x354151, EDGE=0x9da9b4;
    static final int SLATE=0x646e80, FACE=0x5d687c, TOP=0x8895a6;
    static final double DX=-.32, DY=-.86, CROSS=-.22;
    static final Random r=new Random(887169);
    static BufferedImage canvas;
    static Graphics2D g;
    static int left,top;
    static void begin(int x,int y,int width,int height){
        left=x;top=y;
        canvas=new BufferedImage(K*width,K*height,BufferedImage.TYPE_INT_ARGB);
        g=canvas.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING,RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_STROKE_CONTROL,RenderingHints.VALUE_STROKE_PURE);
        g.scale(K,K);g.translate(-x,-y);
    }
    static int clamp(double v){return (int)Math.min(255,Math.max(0,v+.5));}
    static int col(double a,double b,double c){return clamp(a)*65536+clamp(b)*256+clamp(c);}
    static int mix(int a,int b,double t){
        return col((a>>16)*(1-t)+(b>>16)*t, (a>>8&255)*(1-t)+(b>>8&255)*t, (a&255)*(1-t)+(b&255)*t);
    }
    static int val(int a,double k){return col((a>>16)+k,(a>>8&255)+k,(a&255)+k);}
    static Color c(int a,double alpha){return new Color(a&0xffffff|clamp(alpha*255)<<24,true);}
    static double rand(double a,double b){return a+r.nextDouble()*(b-a);}
    static double jitter(double a){return rand(-a,a);}
    static double sat(double k){return Math.max(0.,Math.min(1.,k));}
    static class P{
        final double x,y;
        P(double x,double y){this.x=x;this.y=y;}
        P plus(double dx,double dy){return new P(x+dx,y+dy);}
        P lerp(P b,double t){return new P(x+(b.x-x)*t,y+(b.y-y)*t);}
        P up(double z){return plus(z*DX,z*DY);}
        P offset(double dx,double dy){return plus(dx,dy+CROSS*dx);}
    }
    static P p(double x,double y){return new P(x,y);}
    static P at(double x,double y,double h){return new P(x,y+CROSS*x).up(h);}
    static Path2D path(P...ps){
        Path2D shape=new Path2D.Double();shape.moveTo(ps[0].x,ps[0].y);
        for(int i=1;i<ps.length;i++)shape.lineTo(ps[i].x,ps[i].y);
        return shape;
    }
    static void paint(int bg,double a,P...ps){g.setColor(c(bg,a));g.fill(path(ps));}
    static void fill(int bg,P...ps){paint(bg,1,ps);}
    static void grad(P a,P b,int c1,int c2,double alpha,P...ps){
        g.setPaint(new GradientPaint((float)a.x,(float)a.y,c(c1,alpha),(float)b.x,(float)b.y,c(c2,alpha)));g.fill(path(ps));
    }
    static void line(int color,double alpha,double width,P...ps){
        g.setStroke(new BasicStroke((float)width,BasicStroke.CAP_ROUND,BasicStroke.JOIN_ROUND));
        g.setColor(c(color,alpha));g.draw(path(ps));
    }
    static void oval(P m,double w,double h,int color,double opacity){
        g.setColor(c(color,opacity));g.fill(new Ellipse2D.Double(m.x-w,m.y-h,w*2,h*2));
    }
    static void wash(P m,double w,double h,int color,double opacity){
        AffineTransform prior=g.getTransform();g.translate(m.x,m.y);g.scale(w,h);
        g.setPaint(new RadialGradientPaint(0,0,1,new float[]{0,.48f,1},new Color[]{c(color,opacity),c(color,opacity*.55),c(color,0)}));
        g.fill(new Ellipse2D.Double(-1,-1,2,2));g.setTransform(prior);
    }
    static double hash(int x,int y){
        int n=x*1935427+y*170273+872945;n=(n^(n>>>16))*0x45d9f3b;n=(n^(n>>>16))*0x45d9f3b;
        return (n&0x7fffffff)/1073741824.-1.;
    }
    static double noise(double x,double y){
        int i=(int)Math.floor(x),j=(int)Math.floor(y);
        double a=x-i,b=y-j; a=a*a*(3.-2.*a);b=b*b*(3.-2.*b);
        return (hash(i,j)*(1.-a)+hash(i+1,j)*a)*(1.-b)+(hash(i,j+1)*(1.-a)+hash(i+1,j+1)*a)*b;
    }
    static void export(String name,double grain) throws IOException{
        g.dispose();
        // Low-frequency pigment variation and fine paper fibre. Do not displace edges.
        for(int j=0;j<canvas.getHeight();j++)for(int i=0;i<canvas.getWidth();i++){
            int argb=canvas.getRGB(i,j);
            if(argb>>>24==0)continue;
            double x=left+(double)i/K,y=top+(double)j/K;
            double f=noise(x*.47,y*.47),s=noise(x*.08,y*.08),q=noise(x*.16+f*.16,y*.16+s*.25);
            double tone=grain*(7*noise(x*.026,y*.026)+5*s+3.5*q+6*f+4.5*noise(x,y)+4.5*hash(i,j)-3.6*Math.sin(f*7+q*5));
            int rgb=argb&0xffffff;
            canvas.setRGB(i,j,(argb&0xff000000)|col((rgb>>16)+tone+s*3,(rgb>>8&255)+tone,(rgb&255)+tone-s*4));
        }
        ImageIO.write(canvas,"png",new File(name+".png"));
    }
    static P uv(P a,P b,P d,double u,double v){return a.lerp(b,u).plus((d.x-a.x)*v,(d.y-a.y)*v);}
    // Individual stone in an affine face, small natural bevel, brushed light and imperfections.
    static void brick(P a,P b,P d,int base,double bevel){
        double w=Math.hypot(b.x-a.x,b.y-a.y),h=Math.hypot(d.x-a.x,d.y-a.y);
        if(w<1||h<1)return;
        double i=Math.min(.16,rand(.6,1.5)/w),j=Math.min(.17,rand(.5,1.6)/h);
        P[] points={uv(a,b,d,i,.012),uv(a,b,d,.49,jitter(.022)),uv(a,b,d,1-i,.01),
            uv(a,b,d,.991,j),uv(a,b,d,.988,1-j*rand(.6,1.6)),uv(a,b,d,1-i,.987),
            uv(a,b,d,.46,.985+jitter(.014)),uv(a,b,d,i,.99),uv(a,b,d,.01,1-j),uv(a,b,d,.01,j)};
        double temp=jitter(1);
        int stone=val(mix(base,temp>0?0xb8a58d:0x607da3,.15*Math.abs(temp)),jitter(9));
        grad(a,d,val(stone,6),val(stone,-7),1,points);
        line(0x151d27,.63,.97*bevel,points);
        line(0xced3d0,.40,1.22*bevel,uv(a,b,d,i,.04),uv(a,b,d,.48,.045+jitter(.015)),uv(a,b,d,1-i,.05));
        line(0x283044,.46,1.52*bevel,points[7],points[6],points[5],points[4]);
        if(r.nextDouble()<.65){
            double at=rand(.12,.9);
            line(0xf3debc,.37,bevel,uv(a,b,d,at-.07,.065),uv(a,b,d,at+.06,.056));
        }
        if(r.nextDouble()<.21){
            double t=rand(.16,.83);
            line(0x2b3138,.69,.86,uv(a,b,d,t,.01),uv(a,b,d,t+.06,.16),uv(a,b,d,t-.02,.28));
        }
        for(int k=0;k<3;k++){
            P spot=uv(a,b,d,rand(.1,.90),rand(.12,.84));
            oval(spot,rand(.45,1.6),rand(.3,1.0),k%2==0?0x313c4c:0xabb7af,rand(.1,.38));
        }
    }
    // Masonry on any vertical plane. Input is the two ends of its bottom edge.
    static void facade(P a,P b,double z,double height,int rows,double pitch,int colour){
        double len=Math.hypot(b.x-a.x,b.y-a.y);
        double dz=height/rows;
        P p=a.up(z),q=b.up(z);
        fill(val(colour,-24),p,q,q.up(height),p.up(height));
        for(int j=0;j<rows;j++){
            double d=0;
            double v=z+dz*j;
            int shade=val(colour,10*((double)j/rows-.5)-13*Math.exp(-j*.73));
            for(int k=0;d<len-.01;k++){
                double step=pitch*rand(.78,1.18);
                if(k==0 && j%2==1)step*=.53;
                double next=(len-d-step < pitch*.39)?len:d+step;
                P a0=a.lerp(b,d/len).up(v+dz),b0=a.lerp(b,next/len).up(v+dz);
                brick(a0,b0,a0.up(-dz),shade,1);
                d=next;
            }
        }
        line(INK,.92,1.3,p,q,q.up(height),p.up(height),p);
    }
    // Constant horizontal plane. Capstones are laid in a staggered bond.
    static void paving(double x0,double x1,double y0,double y1,double z,int courses,double pitch,int base){
        double width=(x1-x0)/courses;
        fill(val(base,-26),at(x0,y0,z),at(x1,y0,z),at(x1,y1,z),at(x0,y1,z));
        for(int j=0;j<courses;j++){
            double x=x0+j*width,y=y0;
            for(int n=0;y<y1-.01;n++){
                double step=pitch*rand(.81,1.17);
                if(n==0&&j%2==1)step*=.6;
                double e=y1-y-step<pitch*.38?y1:y+step;
                brick(at(x,y,z),at(x+width,y,z),at(x,e,z),base,1.22);
                y=e;
            }
        }
    }
    static void box(double x0,double x1,double y0,double y1,double z,double height,int color){
        P a=at(x0,y0,z),b=at(x1,y0,z),c=at(x1,y1,z),d=at(x0,y1,z);
        grad(b,b.up(height),val(color,-47),val(color,-29),1,b,c,c.up(height),b.up(height));
        grad(c,c.up(height),val(color,-41),val(color,-13),1,c,d,d.up(height),c.up(height));
        brick(a.up(height),b.up(height),d.up(height),color,1.2);
        line(INK,.87,1.4,b.up(height),b,c,d,d.up(height));
        line(0xd2d2bc,.45,1.5,d.up(height),c.up(height));
        line(INK,.9,1.15,c,c.up(height));
    }
}
