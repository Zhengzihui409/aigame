// Ground plane for the rampart. Coordinates are relative to the western gate foot.
import java.awt.*;
import java.awt.geom.*;
import java.io.IOException;

class Foreshore extends Stonework {
    // Gate-relative. The last walkable row projects to 635.44. The highest
    // projected merlon is 160.5 above the centre, the wet toe 96 below it.
    static final int PIER_Y=808;
    static void rubble(P a,double w,int tint){
        P l=a.plus(-w,0),u=a.plus(-w*.52,-w*.79),m=a.plus(w*.22,-w*.87),v=a.plus(w*.82,-w*.53);
        P b=a.plus(w,w*.18),d=a.plus(-w*.4,w*.37),j=a.plus(-w*.02,-w*.14);
        oval(a.plus(w*.35,1),w*1.4,w*.51,0x0d1720,.55);
        fill(tint,l,u,m,v,b,d);paint(0x181d27,.53,b,d,j,v);
        paint(0xa8b8b7,.46,l,u,m,j);
        line(0x172022,.82,1,l,u,m,v,b,d,l);line(0xa7b9bd,.6,.92,u,m,j);
    }
    static void foliage(P a,double scale){
        double w=rand(3,10)*scale;
        oval(a,w*1.15,w*.26,0x181f22,.52);
        for(int k=0;k<11;k++){
            P body=a.plus(jitter(w*.85),jitter(w*.19));
            P tip=body.plus(jitter(w*.88),-rand(.3,1.4)*w);
            double blade=rand(.7,.21*w+1);
            int tint=val(k%4==0?0x867f58:0x5d6953,jitter(14));
            P mid=body.lerp(tip,.56).plus(blade*.52,-.5*blade);
            fill(tint,body.plus(-blade*.48,0),mid.plus(-blade,0),tip,mid.plus(blade,0),body.plus(blade,0));
            line(0x142023,.94,1,body.plus(-blade*.48,0),mid.plus(-blade,0),tip);
            line(0xa6ac78,.72,.87,mid,tip);
        }
    }
    static double bank(double x) {
        return 685+14*Math.sin(x/132)+9*noise(x/44,7)+8*noise(x/16,1)+2*noise(x,2)+
            442*Math.pow(sat((Math.abs(x)-458)/544),2.8)+71*Math.sin(x/114)*sat((Math.abs(x)-356)/488);
    }
    static void water() throws IOException{
        begin(-1024,598,2048,438);
        Path2D river=new Path2D.Double();
        river.moveTo(-1024,1050);
        for(int x=-1024;x<=1024;x+=2)river.lineTo(x,bank(x));
        river.lineTo(1024,1050);
        // Seamless grass bank: dark wet earth, pebbles and a cut into the grass line.
        for(int i=-1024;i<1024;i+=9) {
            P s=p(i,bank(i));
            wash(s.plus(0,4),46,22,0x111d28,.66);
            if(r.nextDouble()<.8)rubble(s.plus(0,-rand(0,7)),rand(4,10),0x495751);
            if(r.nextDouble()<.5)foliage(s.plus(1,-6),rand(.52,1.05));
        }
        g.setPaint(new GradientPaint(0,650,c(0x375866,1),0,835,c(0x142a42,1)));g.fill(river);
        g.clip(river);
        for(int j=0;j<7000;j++){
            double x=rand(-1100,1050), y=rand(641,1040),w=rand(2,40),h=rand(.2,2.9);
            int tone=r.nextBoolean()?0x7eafba:0x0d2034;
            paint(tone,rand(.03,.28),p(x-w,y),p(x-.3*w,y-h),p(x+w,y+jitter(1)),p(x+.19*w,y+h*.72));
        }
        for(int j=0;j<2090;j++){
            double x=rand(-1100,1050),y=rand(648,1040),w=rand(5,46);
            line(j%5==0?0x9bcbd0:0x183951,rand(.16,.53),rand(.6,2.3),p(x,y),p(x+w*.42,y+jitter(1.8)),p(x+w,y+jitter(2.4)));
        }
        for(int i=-1024;i<1024;i+=13){
            double y=bank(i); P a=p(i,y);
            wash(a,47,28,0x0b1b2b,.83);
            int tint=val(0x42505a,jitter(12));
            if(r.nextDouble()<.62)rubble(a.plus(0,rand(3,9)),rand(3,12),tint);
            P foam=p(i,Math.max(y,bank(i+12))+rand(5,14));
            line(0xa2c3c9,rand(.25,.81),rand(.55,1.65),foam.plus(-3,1),foam.plus(6,-1),foam.plus(12,jitter(2)));
        }
        int[] xs={-930,-791,-530,-427,-312,-282,-240,-197,-161,-126,-95,-44,-6,24,60,95,180,230,492,540,631,784,828,897};
        for(int x:xs){
            double y=bank(x)+rand(18,72);
            for(int i=0;i<5;i++){
                P a=p(x+jitter(11),y+jitter(6)); double w=rand(3,i==0?17:9);
                rubble(a,w,0x445161);
                line(0x9aafb8,.5,.96,a.plus(-w-6,.28*w),a.plus(0,.4*w),a.plus(w+3,0));
            }
        }
        for(int j=0;j<88;j++){
            double x=jitter(93)-52, y=rand(681,PIER_Y+91);
            wash(p(x,y),61,8,0x0d1f34,.56*(1.-(y-681)/(PIER_Y+113.-681)));
        }
        for(int j=0;j<152;j++){
            double a=rand(0,Math.PI*2), d=rand(.94,1.29);
            P s=p(-61+114*d*Math.cos(a),PIER_Y+43+50*d*Math.sin(a));
            line(0xb4d6db,rand(.21,.88),rand(.6,1.53),s.plus(-rand(1,9),0),s.plus(0,jitter(2)),s.plus(rand(3,17),0));
        }
        g.setClip(null);
        export("quay_stream",.72);
    }
    static void gradeShadow(double x,double y0,double y1,double run,double opacity){
        P a=p(x,y0),b=p(x,y1),u=p(x+run,y0+run*.44),v=p(x+run,y1+run*.44);
        g.setPaint(new GradientPaint((float)x,0,c(0x111a2b,opacity),(float)(x+run),0,c(0x0a1324,0)));
        g.fill(path(a,b,v,u));
    }
    static void apron() throws IOException {
        begin(-320,-950,576,1860);
        // Sun from upper left. Ground projection always falls to the east and a little south.
        gradeShadow(-95,-970,PIER_Y-70,-70,.49);
        gradeShadow(-118,-970,PIER_Y-67,-30,.40);
        gradeShadow(-21,-975,PIER_Y-54,138,.72);
        gradeShadow(-6,-972,PIER_Y-59,42,.72);
        for(int i=-946;i<633;i+=57){
            for(int z=0;z<6;z++){
                double x=46-z*3;
                paint(0x141a29,.052,p(-30,i),p(x,i+30+jitter(2)),p(x+18,i+40),p(x+18,i+69),p(-26,i+57));
            }
        }
        for(int i=-933;i<650;i+=11){
            wash(p(-101,i),57,30,0x0a111e,.41);
            wash(p(0,i),38,26,0x0a111e,.48);
        }
        wash(p(32,12),142,113,0x091527,.73);
        wash(p(-74,79),205,88,0x101728,.95);
        wash(p(-152,100),134,72,0x101728,.90);
        wash(p(-168,86),83,46,0x0c121d,.86);
        wash(p(-135,-48),117,89,0x141d2c,.85);
        wash(p(-78,-50),168,95,0x101728,.91);
        wash(p(-36,PIER_Y-63),186,64,0x0b121d,.93);
        gradeShadow(-72,PIER_Y-120,PIER_Y+12,211,.78);
        // Cobbled threshold, grading out into the battle road.
        for(int i=-5;i<=6;i++)for(int j=-2;j<=10;j++){
            double x=j*21+(i%2)*10;
            double y=i*11.5+8-x*.045;
            double w=rand(18,21.2),h=rand(9,11.2),t=sat(1.-Math.pow(x/202,2)-Math.pow(y/87,2));
            if(t<rand(.03,.32))continue;
            g.setComposite(AlphaComposite.getInstance(AlphaComposite.SRC_OVER,(float)t));
            P m=p(x,y);
            brick(m,m.plus(w,-2.9),m.plus(3,h),val(0x696866,jitter(7)),.65);
        }
        g.setComposite(AlphaComposite.SrcOver);
        for(int i=0;i<570;i++){
            double x=(i%2==0?1:-1)*Math.abs(r.nextGaussian())*14+(i%2==0?0:-96),y=rand(-960,660);
            if(Math.abs(y)<76) continue;
            rubble(p(x,y),rand(.5,4.6),val(0x525450,jitter(17)));
        }
        // Keep loose stones and grass at ground level, out of the wall face.
        roots(-4,12,60,-941,663);
        export("wall_apron",.6);
    }
    static void roots(int x0,int x1,int rows,int lo,int hi){
        for(int i=0;i<rows;i++){
            int y=(int)rand(lo,hi);
            double x=rand(x0,x1);
            if(Math.abs(y)<61)continue;
            wash(p(x,y),18,7,0x182128,.54);
            for(int j=0;j<4;j++) rubble(p(x+jitter(4),y+jitter(5)),rand(2,6),val(0x555654,jitter(12)));
            if(i%4!=0)foliage(p(x,y),rand(.53,1.46));
        }
    }
}
