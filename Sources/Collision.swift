import AppKit

// Rectangles cover only the opaque lower pot, not the crown or transparent margins.
struct PotCollision {
    static func body(_ frame:CGRect,_ local:CGRect)->CGRect {
        CGRect(x:frame.minX+local.minX*frame.width/140,
               y:frame.minY+(150-local.maxY)*frame.height/150,
               width:local.width*frame.width/140,height:local.height*frame.height/150)
    }
    static func clear(_ frames:[CGRect],locals:[CGRect],padding:CGFloat=0)->Bool {
        for i in frames.indices {for j in 0..<i {
            let r=body(frames[i],locals[i]).insetBy(dx:-padding,dy:-padding).intersection(body(frames[j],locals[j]).insetBy(dx:-padding,dy:-padding))
            if !r.isNull && r.width>0.05 && r.height>0.05{return false}
        }};return true
    }
    static func solve(_ proposed:[CGRect],locals:[CGRect],limits:[CGRect],active:Int?=nil)->[CGRect]? {
        guard proposed.count==locals.count,limits.count==locals.count else{return nil}
        var f=proposed
        func clamp(_ i:Int){f[i].origin=clampedOrigin(f[i].origin,size:f[i].size,in:limits[i])}
        for i in f.indices{clamp(i)}
        for _ in 0..<180 {
            var changed=false
            for i in f.indices {for j in 0..<i {
                let a=body(f[i],locals[i]).insetBy(dx:-1,dy:-1),b=body(f[j],locals[j]).insetBy(dx:-1,dy:-1),r=a.intersection(b)
                guard !r.isNull,r.width>0.02,r.height>0.02 else{continue};changed=true
                let horizontal=r.width<r.height*1.4
                let distance=(horizontal ? r.width:r.height)+0.08
                let sign:CGFloat=horizontal ? (a.midX>=b.midX ? 1:-1):(a.midY>=b.midY ? 1:-1)
                let areaA=max(1,a.width*a.height),areaB=max(1,b.width*b.height)
                let wa=(active==i ? 0.25:1)/sqrt(areaA),wb=(active==j ? 0.25:1)/sqrt(areaB)
                let da=sign*distance*wa/(wa+wb),db = -sign*distance*wb/(wa+wb)
                if horizontal{f[i].origin.x+=da;f[j].origin.x+=db}else{f[i].origin.y+=da;f[j].origin.y+=db}
                clamp(i);clamp(j)
            }}
            if !changed{return f}
        }
        return clear(f,locals:locals,padding:1) ? f:nil
    }
}
extension PlantView {
    // Sample the alpha mask once per size-independent plant. Exclude the soft shadow.
    var potCollisionRect:CGRect {
        if let cached=cachedPotRect{return cached}
        let (base,_,soil)=layout(),rep=sprites[0].rep
        let top=max(soil,base.minY+base.height*0.6),bottom=base.maxY-base.height*0.035
        var minX=base.maxX,maxX=base.minX
        for y in stride(from:top,to:bottom,by:1.5){for x in stride(from:base.minX,to:base.maxX,by:1.5){
            let px=min(rep.pixelsWide-1,max(0,Int((x-base.minX)/base.width*Double(rep.pixelsWide))))
            let py=min(rep.pixelsHigh-1,max(0,Int((y-base.minY)/base.height*Double(rep.pixelsHigh))))
            if (rep.colorAt(x:px,y:py)?.alphaComponent ?? 0)>0.6{minX=min(minX,x);maxX=max(maxX,x)}
        }}
        let result=CGRect(x:minX,y:top,width:max(4,maxX-minX),height:max(4,bottom-top))
        cachedPotRect=result;return result
    }
}
extension AppDelegate {
    func collisionLayout(_ frames:[CGRect],indices:[Int],active:Int?=nil)->[CGRect]? {
        let locals=indices.map{views[$0].potCollisionRect}
        let limits=frames.map{frame in (NSScreen.screens.first{$0.frame.contains(CGPoint(x:frame.midX,y:frame.midY))} ?? NSScreen.main!).visibleFrame}
        return PotCollision.solve(frames,locals:locals,limits:limits,active:active)
    }
    func movePlant(_ index:Int,to point:CGPoint,settle:Bool){
        let active=panels.indices.filter{selected.contains(ids[$0])}
        guard let slot=active.firstIndex(of:index) else{return}
        var frames=active.map{panels[$0].frame};let original=frames
        let screen=NSScreen.screens.first{$0.frame.contains(CGPoint(x:point.x+frames[slot].width/2,y:point.y+frames[slot].height/2))} ?? panels[index].screen ?? NSScreen.main!
        var goal=clampedOrigin(point,size:frames[slot].size,in:screen.visibleFrame)
        if settle{goal.y=screen.visibleFrame.minY+2}
        let start=original[slot].origin,distance=hypot(goal.x-start.x,goal.y-start.y)
        let stride=max(2,PotCollision.body(frames[slot],views[index].potCollisionRect).width/3)
        let steps=max(1,min(512,Int(ceil(distance/stride))))
        // Sweep the path in small increments so fast pointer events cannot skip pots.
        for step in 1...steps {
            var proposed=frames;let t=CGFloat(step)/CGFloat(steps)
            proposed[slot].origin=CGPoint(x:start.x+(goal.x-start.x)*t,y:start.y+(goal.y-start.y)*t)
            guard let next=collisionLayout(proposed,indices:active,active:slot) else{break}
            frames=next
        }
        for (n,i) in active.enumerated(){panels[i].setFrameOrigin(frames[n].origin)}
        if !settle,active.enumerated().first(where:{$0.element != index && hypot(frames[$0.offset].minX-original[$0.offset].minX,frames[$0.offset].minY-original[$0.offset].minY)>0.2}) != nil {
            audio.play("tap")
        }
        if settle {for i in active {savePosition(i)}}
    }
    func resolvePlacedPots(){
        let active=panels.indices.filter{selected.contains(ids[$0])}
        guard let result=collisionLayout(active.map{panels[$0].frame},indices:active) else{
            // The standard bottom layout is a bounded, non-overlapping fallback.
            if let screen=NSScreen.main {let f=bottomFrames(in:screen.visibleFrame,count:active.count,scale:plantScale,baseWidth:baseWindowWidth);for(n,i) in active.enumerated(){panels[i].setFrame(f[n],display:true)}};return
        }
        for(n,i) in active.enumerated(){panels[i].setFrameOrigin(result[n].origin)}
    }
}
#if DEBUG
extension AppDelegate {
    func collisionQA(){
        let local=CGRect(x:30,y:98,width:80,height:40),limit=CGRect(x:0,y:0,width:900,height:600)
        let proposed=[CGRect(x:120,y:20,width:140,height:150),CGRect(x:155,y:20,width:140,height:150)]
        let result=PotCollision.solve(proposed,locals:[local,local],limits:[limit,limit],active:0)!
        assert(PotCollision.clear(result,locals:[local,local]));assert(result[1].origin != proposed[1].origin,"neighbor pushes")
        for scale in [0.4,1.0,3.0] {
            for count in [2,15,37] {
                let frames=bottomFrames(in:limit,count:count,scale:scale,baseWidth:70)
                let locals=Array(repeating:local,count:count),limits=Array(repeating:limit,count:count)
                assert(PotCollision.clear(frames,locals:locals))
                var crowded=frames;crowded[0].origin=frames[1].origin
                if let solved=PotCollision.solve(crowded,locals:locals,limits:limits,active:0){
                    assert(PotCollision.clear(solved,locals:locals));assert(solved.allSatisfy{limit.contains($0)})
                }
                assert(PotCollision.solve(frames,locals:locals,limits:limits)==frames,"resting layout stable")
            }
        }
        let distant=[CGRect(x:-950,y:20,width:140,height:150),CGRect(x:150,y:20,width:140,height:150)]
        let left=CGRect(x:-1280,y:0,width:1280,height:720)
        assert(PotCollision.solve(distant,locals:[local,local],limits:[left,limit])==distant,"separate screens")
        let active=panels.indices.filter{selected.contains(ids[$0])}
        let count=stores[0].value.watering.count
        movePlant(0,to:panels[1].frame.origin,settle:false)
        assert(PotCollision.clear(active.map{panels[$0].frame},locals:active.map{views[$0].potCollisionRect}))
        movePlant(0,to:panels[0].frame.origin,settle:true)
        assert(stores[0].value.watering.count==count)
        assert(defaults.array(forKey:"position-\(ids[0])") != nil,"settled position persists")
        assert(views.allSatisfy{$0.timer==nil},"collision does not start plant animations")
        clearPositions();place()
        beginPlantDrag(0,at:100);trackPlantDrag(0,to:panels[1].frame.origin,time:100.02)
        assert(stores[0].value.watering.count==count,"fast collision preserves watering")
        assert(menu(0).items.allSatisfy{!$0.title.contains("修复") && !$0.title.contains("破坏")},"damage controls removed")
        var testFall=PlantFall(y:400);let initialSpeed=testFall.speed
        assert(testFall.step(dt:1/60,floor:0) && testFall.y<400 && testFall.speed>initialSpeed)
        var steps=0;while testFall.step(dt:1/60,floor:0){steps+=1;assert(steps<300)}
        assert(testFall.y==0 && testFall.speed==0,"landing clamps and stops")
        clearPositions();place();let screen=NSScreen.main!.visibleFrame
        panels[0].setFrameOrigin(CGPoint(x:panels[0].frame.minX,y:screen.minY+200))
        let releaseY=panels[0].frame.minY;startFall(0)
        assert(panels[0].frame.minY==releaseY,"release does not teleport")
        advanceFalls(dt:1/60);assert(panels[0].frame.minY>screen.minY+100,"first frame retains height")
        for _ in 0..<180 where !falls.isEmpty{advanceFalls(dt:1/60)}
        assert(falls.isEmpty && fallTimer==nil,"fall timer stops on landing")
        assert(PotCollision.clear(active.map{panels[$0].frame},locals:active.map{views[$0].potCollisionRect}),"falling pots do not penetrate")
        let preview=NSImage(size:NSSize(width:480,height:360));preview.lockFocusFlipped(true)
        NSColor(srgbRed:0.95,green:0.93,blue:0.88,alpha:1).setFill();NSRect(x:0,y:0,width:480,height:360).fill()
        let c=NSGraphicsContext.current!.cgContext
        for i in 0..<6 {
            c.saveGState();c.translateBy(x:Double(i%3)*160+10,y:Double(i/3)*180)
            views[i].paint(NSRect(x:0,y:0,width:140,height:150))
            NSColor.systemOrange.setStroke();let box=NSBezierPath(rect:views[i].potCollisionRect);box.lineWidth=1;box.stroke()
            (names[i] as NSString).draw(at:CGPoint(x:15,y:154),withAttributes:[.font:NSFont.systemFont(ofSize:12),.foregroundColor:NSColor.darkGray]);c.restoreGState()
        }
        preview.unlockFocus();let rep=NSBitmapImageRep(data:preview.tiffRepresentation!)!
        try! rep.representation(using:.png,properties:[:])!.write(to:root.appendingPathComponent("pot-collision-preview.png"))
        print("PASS: pot-body collision/push, crowded rejection, stable rest, 40%-300%, 37 pots, multiple displays, no watering on drag")
    }
}
#endif
