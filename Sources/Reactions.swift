import AppKit

struct ReactionPose {
    var amount:Double=0,angle:Double=0,xScale:Double=1,yScale:Double=1,dx:Double=0,dy:Double=0
}
struct PlantReaction {
    let title:String
    var duration:Double=2.4,bend:Double=0.04,lift:Double=0,frequency:Double=1.4,xPulse:Double=0,yPulse:Double=0
    var mode:String="sway",particle:String="none",color:NSColor = .systemGreen
    static let all:[PlantReaction]=[
        .init(title:"松针抖一抖",bend:0.018,frequency:5.0,particle:"needle"),
        .init(title:"嫩芽探探头",duration:2.9,bend:0.025,lift:2,frequency:0.9,yPulse:0.04,particle:"sprout"),
        .init(title:"大叶点点头",bend:0.07,lift:1,frequency:1.0,xPulse:0.02),
        .init(title:"爱心叶舒展",duration:2.8,bend:0.02,frequency:1.0,xPulse:0.09,yPulse:0.03),
        .init(title:"圆叶晃悠悠",bend:0.035,lift:2,frequency:1.7,mode:"wave"),
        .init(title:"小夹子合拢",duration:3.3,bend:0,frequency:0.6,mode:"trap"),
        .init(title:"蝴蝶叶轻合",duration:3.0,bend:0.015,frequency:0.9,mode:"fold"),
        .init(title:"串珠轻轻摇",duration:2.8,bend:0.01,frequency:1.8,mode:"wave"),
        .init(title:"小金桔颤颤",bend:0.045,lift:1.2,frequency:2.3),
        .init(title:"蓝花轻飘飘",duration:3.1,bend:0.035,frequency:1.1,particle:"petal",color:NSColor(srgbRed:0.58,green:0.68,blue:0.91,alpha:1)),
        .init(title:"草莓点点头",bend:0.035,lift:2,frequency:1.8,yPulse:0.03),
        .init(title:"兔耳打招呼",bend:0.08,frequency:1.3),
        .init(title:"卷叶荡秋千",duration:2.9,bend:0.025,frequency:1.1,mode:"wave"),
        .init(title:"小枝慢慢摆",duration:2.8,bend:0.06,frequency:0.75),
        .init(title:"含羞草合叶",duration:3.7,bend:0,frequency:0.6,mode:"fold"),
        .init(title:"小瓶子摆荡",duration:2.8,bend:0.018,frequency:1.2,mode:"wave"),
        .init(title:"石头探个头",bend:0,lift:2.8,frequency:1.4,yPulse:0.08),
        .init(title:"弹簧叶回弹",duration:2.8,bend:0.03,lift:2,frequency:2.4,yPulse:0.13,mode:"wave"),
        .init(title:"藤尖画小弧",duration:2.9,bend:0.08,frequency:1.0,mode:"vine"),
        .init(title:"小蘑菇弹弹",duration:2.4,bend:0,lift:3,frequency:2.4,mode:"mushroom"),
        .init(title:"红枫落小叶",duration:3.4,bend:0.025,frequency:0.8,particle:"maple",color:NSColor(srgbRed:0.72,green:0.26,blue:0.16,alpha:1)),
        .init(title:"松枝轻鞠躬",duration:2.8,bend:0.09,frequency:0.65),
        .init(title:"红果轻轻晃",bend:0.035,frequency:2.0,xPulse:0.025),
        .init(title:"山茶花点头",duration:2.9,bend:0.03,frequency:0.8,mode:"blossom"),
        .init(title:"蕨叶舒展开",duration:3,bend:0.03,frequency:0.9,xPulse:0.08,yPulse:0.03,mode:"wave"),
        .init(title:"小菇冒个头",bend:0,lift:2.2,frequency:1.5,mode:"round"),
        .init(title:"树瘤扭扭身",bend:0.055,lift:1,frequency:1.4,xPulse:0.025,mode:"burl"),
        .init(title:"莲座舒展开",duration:2.8,bend:0.012,frequency:0.9,xPulse:0.09,yPulse:0.04),
        .init(title:"小熊掌招手",duration:2.8,bend:0.07,frequency:1.2,mode:"wave"),
        .init(title:"厚叶点点头",duration:2.7,bend:0.055,frequency:1.3,yPulse:0.02),
        .init(title:"叶尖轻轻颤",bend:0.012,frequency:4.2,xPulse:0.025),
        .init(title:"豆豆弹一弹",bend:0.025,lift:2.5,frequency:2.1,yPulse:0.08,mode:"wave"),
        .init(title:"牡丹轻颤瓣",duration:3.0,bend:0.035,frequency:0.9,mode:"blossom",particle:"petal",color:NSColor(srgbRed:0.94,green:0.58,blue:0.57,alpha:1)),
        .init(title:"荷叶起涟漪",duration:3.4,bend:0.025,frequency:0.8,mode:"wave",particle:"ripple",color:NSColor(srgbRed:0.43,green:0.64,blue:0.57,alpha:1)),
        .init(title:"兰叶轻轻摆",duration:3.0,bend:0.045,frequency:0.8,mode:"wave"),
        .init(title:"桂花落几朵",duration:3.6,bend:0.025,frequency:0.9,particle:"floret",color:NSColor(srgbRed:0.94,green:0.63,blue:0.20,alpha:1)),
        .init(title:"梅花落小瓣",duration:3.5,bend:0.03,frequency:0.9,particle:"petal",color:NSColor(srgbRed:0.83,green:0.25,blue:0.28,alpha:1))
    ]
    static func forIndex(_ i:Int)->PlantReaction {all.indices.contains(i) ? all[i]:PlantReaction(title:"轻轻摇一摇",bend:0.04,frequency:1.2)}
    func pose(at age:Double,reduced:Bool=false)->ReactionPose {
        guard age>=0,age<=duration else{return ReactionPose()}
        let t=age/duration,e=pow(max(0,sin(Double.pi*t)),0.8)
        if reduced{return ReactionPose(amount:e)}
        let wave=sin(age*frequency*2*Double.pi)*e
        return ReactionPose(amount:e,angle:bend*wave,xScale:1+xPulse*wave,yScale:1+yPulse*wave,dx:0,dy:-lift*abs(wave))
    }
}

final class PlantPreview:NSView {
    weak var source:PlantView?
    override var isFlipped:Bool{true}
    init(frame:NSRect,source:PlantView){self.source=source;super.init(frame:frame);setAccessibilityElement(true);setAccessibilityRole(.image);setAccessibilityLabel("植物静态预览")}
    required init?(coder:NSCoder){nil}
    override func draw(_ dirtyRect:NSRect){guard let source,let c=NSGraphicsContext.current?.cgContext else{return};c.saveGState();defer{c.restoreGState()};c.clip(to:bounds);let scale=min(bounds.width/140,bounds.height/150);c.translateBy(x:(bounds.width-140*scale)/2,y:bounds.height-150*scale);c.scaleBy(x:scale,y:scale);source.paint(NSRect(x:0,y:0,width:140,height:150))}
    override func mouseDown(with event:NSEvent){source?.react()}
    override func accessibilityPerformPress()->Bool{source?.react();return true}
}

extension PlantView {
    var reaction:PlantReaction{PlantReaction.forIndex(speciesIndex)}
    func reactionAge(at now:Double=ProcessInfo.processInfo.systemUptime)->Double? {
        #if DEBUG
        if let age=forcedReactionAge{return age}
        #endif
        return reactionStart.map{now-$0}
    }
    func react(delay:Double=0){reactionStart=nil;burst=nil;timer?.invalidate();timer=nil;needsDisplay=true}
    func ensureAnimator(){
        guard timer == nil else{return}
        let t=Timer(timeInterval:1/30,repeats:true){[weak self] t in
            guard let self else{t.invalidate();return}
            if !self.advanceAnimation(at:ProcessInfo.processInfo.systemUptime){t.invalidate();self.timer=nil}
        };timer=t;RunLoop.main.add(t,forMode:.common)
    }
    @discardableResult func advanceAnimation(at now:Double)->Bool {
        if let start=burst,now-start>1.6{burst=nil}
        if let start=reactionStart,now-start>reaction.duration{reactionStart=nil}
        needsDisplay=true;reactionPreview?.needsDisplay=true
        return burst != nil || reactionStart != nil
    }
    func withPose(_ pose:ReactionPose,pivot:NSPoint,draw:()->Void){
        guard let c=NSGraphicsContext.current?.cgContext else{return};c.saveGState();defer{c.restoreGState()}
        c.translateBy(x:pivot.x+pose.dx,y:pivot.y+pose.dy);c.rotate(by:pose.angle);c.scaleBy(x:pose.xScale,y:pose.yScale);c.translateBy(x:-pivot.x,y:-pivot.y);draw()
    }
    func drawCanopy(_ rect:NSRect,soil:Double,age:Double?) {
        guard let c=NSGraphicsContext.current?.cgContext else{return}
        if let age,drawRefinedCanopy(rect,soil:soil,age:age){return}
        let reduced=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let pose=age.map{reaction.pose(at:$0,reduced:reduced)} ?? ReactionPose()
        guard pose.amount>0.001,!reduced else{sprites[0].draw(rect);return}
        let mode=reaction.mode
        if mode=="trap" || mode=="blossom" {
            var regions:[NSRect]=[]
            let normalized:[NSRect]
            if mode=="trap"{normalized=[NSRect(x:0.06,y:0.08,width:0.43,height:0.29),NSRect(x:0.65,y:0.19,width:0.35,height:0.30)]}
            else if speciesIndex==23{normalized=[NSRect(x:0.12,y:0.14,width:0.50,height:0.39)]}
            else{normalized=[NSRect(x:0.02,y:0.03,width:0.77,height:0.49)]}
            for r in normalized{regions.append(NSRect(x:rect.minX+r.minX*rect.width,y:rect.minY+r.minY*rect.height,width:r.width*rect.width,height:r.height*rect.height))}
            c.saveGState();for r in regions{let outside=CGMutablePath();outside.addRect(NSRect(x:0,y:0,width:140,height:soil));outside.addEllipse(in:r);c.addPath(outside);c.clip(using:.evenOdd)};sprites[0].draw(rect);c.restoreGState()
            for (i,r) in regions.enumerated(){c.saveGState();c.addEllipse(in:r);c.clip();var head=ReactionPose(amount:pose.amount)
                if mode=="trap"{head.yScale=1-0.35*FinePlantMotion.closure(age:age ?? 0,duration:reaction.duration)}else{head.angle=pose.angle;head.dy = -1.6*pose.amount*sin((age ?? 0)*3+Double(i))}
                withPose(head,pivot:NSPoint(x:r.midX,y:r.midY)){sprites[0].draw(rect)};c.restoreGState()
            };return
        }
        if mode=="wave" {
            let top=max(0,rect.minY),height=max(1,soil-top),strips=22
            for i in 0..<strips{let y=top+height*Double(i)/Double(strips),h=height/Double(strips)+0.08;c.saveGState();c.clip(to:NSRect(x:0,y:y,width:140,height:h));var wave=pose;wave.dx=sin((age ?? 0)*5-Double(i)*0.24)*pose.amount*2.4
                withPose(wave,pivot:NSPoint(x:70,y:soil)){sprites[0].draw(rect)};c.restoreGState()
            };return
        }
        var shape=pose
        if mode=="fold"{shape.xScale=1-(speciesIndex==14 ? 0.65:0.38)*pose.amount;shape.yScale=1-0.035*pose.amount}
        if mode=="vine" {
            let split=rect.minY+(soil-rect.minY)*0.55
            c.saveGState();c.clip(to:NSRect(x:0,y:split,width:140,height:soil-split));sprites[0].draw(rect);c.restoreGState()
            c.saveGState();c.clip(to:NSRect(x:0,y:0,width:140,height:split));withPose(shape,pivot:NSPoint(x:70,y:split)){sprites[0].draw(rect)};c.restoreGState();return
        }
        withPose(shape,pivot:NSPoint(x:70,y:soil)){sprites[0].draw(rect)}
    }
    func animatedMushrooms(age:Double?)->[(Int,NSRect,Double)]{
        let pose=age.map{reaction.pose(at:$0,reduced:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)} ?? ReactionPose()
        return mushroomPieces().enumerated().map { i,item in
            var r=item.1
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {let wave=sin((age ?? 0)*12-Double(i)*0.75)*pose.amount;r.origin.y-=abs(wave)*3.2;r.size.height*=1+0.10*wave;r.origin.y-=item.1.height*0.10*wave}
            return(item.0,r,item.2)
        }
    }
    func drawWood(_ base:NSRect,age:Double?){
        let pose=age.map{reaction.pose(at:$0,reduced:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)} ?? ReactionPose()
        if speciesIndex==26{withPose(pose,pivot:NSPoint(x:base.midX,y:base.maxY)){sprites[0].draw(base)};return}
        guard speciesIndex==25,pose.amount>0.001,!NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,let c=NSGraphicsContext.current?.cgContext else{sprites[0].draw(base);return}
        let r=NSRect(x:base.minX+base.width*0.66,y:base.minY+base.height*0.49,width:base.width*0.28,height:base.height*0.36)
        c.saveGState();let path=CGMutablePath();path.addRect(base);path.addEllipse(in:r);c.addPath(path);c.clip(using:.evenOdd);sprites[0].draw(base);c.restoreGState()
        c.saveGState();c.addEllipse(in:r);c.clip();var bob=ReactionPose();bob.dy = -2.2*pose.amount;withPose(bob,pivot:NSPoint(x:r.midX,y:r.maxY)){sprites[0].draw(base)};c.restoreGState()
    }
    func drawReactionParticles(age:Double?,canopy:NSRect,soil:Double){
        guard let age,age>=0,age<reaction.duration,let c=NSGraphicsContext.current?.cgContext else{return}
        let reduced=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,pose=reaction.pose(at:age,reduced:reduced)
        if reduced{NSColor(srgbRed:0.57,green:0.70,blue:0.40,alpha:pose.amount*0.35).setFill();NSBezierPath(ovalIn:NSRect(x:65,y:soil-6,width:10,height:5)).fill();return}
        if (0..<15).contains(speciesIndex){return}
        let kind=reaction.particle
        if kind=="sprout" {
            let h=15*pose.amount,x=80.0,y=soil+1
            NSColor(srgbRed:0.38,green:0.52,blue:0.22,alpha:0.85).setStroke();let p=NSBezierPath();p.move(to:NSPoint(x:x,y:y));p.curve(to:NSPoint(x:x+2,y:y-h),controlPoint1:NSPoint(x:x-1,y:y-h*0.5),controlPoint2:NSPoint(x:x+1,y:y-h));p.lineWidth=1.2;p.stroke()
            NSColor(srgbRed:0.53,green:0.66,blue:0.30,alpha:pose.amount).setFill();NSBezierPath(ovalIn:NSRect(x:x-4,y:y-h,width:5,height:3)).fill();NSBezierPath(ovalIn:NSRect(x:x+1,y:y-h-2,width:5,height:3)).fill();return
        }
        if kind=="ripple" {
            for i in 0..<3{let t=(age/1.7+Double(i)*0.33).truncatingRemainder(dividingBy:1),w=5+20*t;reaction.color.withAlphaComponent((1-t)*pose.amount*0.6).setStroke();let p=NSBezierPath(ovalIn:NSRect(x:70-w/2,y:soil+1-w*0.10,width:w,height:w*0.23));p.lineWidth=0.6;p.stroke()};return
        }
        guard kind != "none" else{return}
        let count=kind=="needle" ? 4:3
        for i in 0..<count {
            let t=(age-Double(i)*0.25)/max(0.8,reaction.duration-0.5);guard t>=0,t<1 else{continue}
            let x=canopy.midX+Double(i-1)*9+sin(t*5+Double(i))*5,y=canopy.minY+canopy.height*0.23+t*30
            let alpha=sin(Double.pi*t)*0.8
            c.saveGState();c.translateBy(x:x,y:y);c.rotate(by:t*2+Double(i))
            let path=NSBezierPath()
            if kind=="maple"{for j in 0..<10{let a=Double(j)*Double.pi/5,r=j.isMultiple(of:2) ? 3.4:1.6;let p=NSPoint(x:cos(a)*r,y:sin(a)*r);if j==0{path.move(to:p)}else{path.line(to:p)}};path.close()}
            else if kind=="floret" {for j in 0..<4{let a=Double(j)*Double.pi/2;path.appendOval(in:NSRect(x:cos(a)*1.5-1.2,y:sin(a)*1.5-1.2,width:2.4,height:2.4))}}
            else{path.appendOval(in:NSRect(x:-1.6,y:-2.4,width:kind=="needle" ? 0.8:3.2,height:4.8))}
            let color=kind=="needle" ? NSColor(srgbRed:0.35,green:0.53,blue:0.22,alpha:1):reaction.color
            if let gradient=NSGradient(starting:color.blended(withFraction:0.20,of:.white)!.withAlphaComponent(alpha),ending:color.withAlphaComponent(alpha)){gradient.draw(in:path,angle:70)}
            c.restoreGState()
        }
    }
}
