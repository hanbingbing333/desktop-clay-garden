import AppKit

final class GardenAudio {
    var enabled=true
    var volume:Float=0.25
    var muted=false
    private var last:[String:Double]=[:]
    private var playing:[NSSound]=[]
    func play(_ name:String){
        guard enabled,!muted,volume>0 else{return}
        let now=ProcessInfo.processInfo.systemUptime
        guard now-(last[name] ?? -100)>0.13 else{return};last[name]=now
        guard let url=Bundle.main.url(forResource:name,withExtension:"wav"),let sound=NSSound(contentsOf:url,byReference:false) else{return}
        playing.removeAll{!$0.isPlaying};guard playing.count<3 else{return}
        sound.volume=max(0,min(1,volume));playing.append(sound);sound.play()
    }
}

final class SandView:NSView {
    override var isFlipped:Bool{true}
    var strokes:[[CGPoint]]=[]
    private var drawing=false
    var sound:(()->Void)?
    var saved:(([[CGPoint]])->Void)?
    var area:CGRect{bounds.insetBy(dx:24,dy:24)}
    required init?(coder:NSCoder){nil}
    override init(frame:NSRect){super.init(frame:frame);setAccessibilityElement(true);setAccessibilityRole(.image);setAccessibilityLabel("枯山水沙盘，按住鼠标拖动耙出沙纹")}
    func normalized(_ p:CGPoint)->CGPoint{CGPoint(x:max(0,min(1,(p.x-area.minX)/area.width)),y:max(0,min(1,(p.y-area.minY)/area.height)))}
    func location(_ p:CGPoint)->CGPoint{CGPoint(x:area.minX+p.x*area.width,y:area.minY+p.y*area.height)}
    override func mouseDown(with e:NSEvent){let p=convert(e.locationInWindow,from:nil);drawing=area.contains(p);guard drawing else{return};if strokes.count>=60{strokes.removeFirst()};strokes.append([normalized(p)]);sound?();needsDisplay=true}
    override func mouseDragged(with e:NSEvent){guard drawing,!strokes.isEmpty else{return};let p=normalized(convert(e.locationInWindow,from:nil)),last=strokes[strokes.count-1].last!;guard hypot(p.x-last.x,p.y-last.y)>0.005 else{return};if strokes[strokes.count-1].count<128{strokes[strokes.count-1].append(p)};sound?();needsDisplay=true}
    override func mouseUp(with e:NSEvent){if drawing{saved?(strokes)};drawing=false}
    func clear(){strokes=[];saved?(strokes);needsDisplay=true}
    override func draw(_ dirty:NSRect){
        NSColor(srgbRed:0.92,green:0.90,blue:0.84,alpha:1).setFill();bounds.fill()
        let tray=NSBezierPath(roundedRect:area.insetBy(dx:-8,dy:-8),xRadius:34,yRadius:34)
        NSGradient(starting:NSColor(srgbRed:0.47,green:0.34,blue:0.25,alpha:1),ending:NSColor(srgbRed:0.28,green:0.22,blue:0.18,alpha:1))?.draw(in:tray,angle:90)
        NSGraphicsContext.saveGraphicsState();defer{NSGraphicsContext.restoreGraphicsState()}
        let sand=NSBezierPath(roundedRect:area,xRadius:28,yRadius:28);sand.addClip()
        NSGradient(starting:NSColor(srgbRed:0.92,green:0.85,blue:0.68,alpha:1),ending:NSColor(srgbRed:0.82,green:0.73,blue:0.55,alpha:1))?.draw(in:sand,angle:90)
        for i in 0..<1100 {let x=area.minX+Double((i*79)%1103)/1103*area.width,y=area.minY+Double((i*149)%1109)/1109*area.height;NSColor.white.withAlphaComponent(i%2==0 ? 0.20:0.08).setFill();NSRect(x:x,y:y,width:0.7,height:0.7).fill()}
        for stroke in strokes where stroke.count>1 {for lane in -2...2 {
            let line=NSBezierPath();line.lineCapStyle = .round;line.lineJoinStyle = .round
            for i in stroke.indices {
                let p=location(stroke[i]),a=location(stroke[max(0,i-1)]),b=location(stroke[min(stroke.count-1,i+1)]),length=max(0.01,hypot(b.x-a.x,b.y-a.y)),offset=Double(lane)*4
                let q=CGPoint(x:p.x-(b.y-a.y)/length*offset,y:p.y+(b.x-a.x)/length*offset)
                if i==0{line.move(to:q)}else{line.line(to:q)}
            }
            NSColor(srgbRed:0.53,green:0.43,blue:0.28,alpha:0.40).setStroke();line.lineWidth=1.6;line.stroke()
            NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current?.cgContext.translateBy(x:0,y:-1);NSColor.white.withAlphaComponent(0.28).setStroke();line.lineWidth=0.7;line.stroke();NSGraphicsContext.restoreGraphicsState()
        }}
        for (x,y,w,h) in [(0.66,0.20,58.0,44.0),(0.77,0.35,32.0,26.0)] {
            let r=CGRect(x:area.minX+x*area.width,y:area.minY+y*area.height,width:w,height:h)
            NSColor.black.withAlphaComponent(0.12).setFill();NSBezierPath(ovalIn:r.offsetBy(dx:1,dy:3)).fill()
            NSGradient(starting:NSColor(srgbRed:0.47,green:0.47,blue:0.41,alpha:1),ending:NSColor(srgbRed:0.24,green:0.26,blue:0.23,alpha:1))?.draw(in:NSBezierPath(ovalIn:r),angle:65)
        }
    }
}
extension AppDelegate {
    func configureAudio(){audio.enabled=defaults.object(forKey:"soundEnabled") as? Bool ?? true;audio.volume=Float(max(0,min(1,defaults.object(forKey:"soundVolume") as? Double ?? 0.25)))
        #if DEBUG
        if ProcessInfo.processInfo.environment["UNIFIED_QA_DIRECTORY"] != nil{audio.muted=true}
        #endif
    }
    @objc func toggleSound(){audio.enabled.toggle();defaults.set(audio.enabled,forKey:"soundEnabled");soundControl?.state=audio.enabled ? .on:.off;for i in views.indices{views[i].menu=menu(i)};status.menu=menu(nil)}
    @objc func changeVolume(_ sender:NSSlider){audio.volume=Float(sender.doubleValue);defaults.set(sender.doubleValue,forKey:"soundVolume")}
    @objc func testSound(){audio.play("tap")}
    @objc func openSand(){
        if sandWindow==nil {
            let w=NSWindow(contentRect:CGRect(x:0,y:0,width:600,height:390),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false);w.title="枯山水 · 慢慢耙一会儿";w.minSize=CGSize(width:420,height:300);w.isReleasedWhenClosed=false;w.center()
            let sand=SandView(frame:CGRect(x:0,y:42,width:600,height:348));sand.autoresizingMask=[.width,.height]
            if let data=defaults.data(forKey:"sandStrokes"),let rows=try? JSONDecoder().decode([[[Double]]].self,from:data){sand.strokes=Array(rows.suffix(60)).map{Array($0.prefix(128)).compactMap{$0.count==2 && $0.allSatisfy{$0.isFinite && $0>=0 && $0<=1} ? CGPoint(x:$0[0],y:$0[1]):nil}}}
            sand.sound={[weak self] in self?.audio.play("sand")};sand.saved={[weak self] lines in let rows=lines.map{$0.map{[$0.x,$0.y]}};if let data=try? JSONEncoder().encode(rows){self?.defaults.set(data,forKey:"sandStrokes")}}
            w.contentView!.addSubview(sand);sandView=sand
            let reset=NSButton(title:"抚平沙面",target:self,action:#selector(clearSand));reset.bezelStyle = .rounded;reset.frame=CGRect(x:16,y:6,width:115,height:30);w.contentView!.addSubview(reset)
            let tip=NSTextField(labelWithString:"按住拖动留下沙纹 · 关闭后自动保留");tip.frame=CGRect(x:145,y:12,width:400,height:20);tip.textColor = .secondaryLabelColor;w.contentView!.addSubview(tip);sandWindow=w
        };sandWindow?.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    }
    @objc func clearSand(){sandView?.clear();audio.play("sand")}
}

#if DEBUG
extension AppDelegate {
    func relaxQA(){
        for name in ["tap","land","sand"]{let url=Bundle.main.url(forResource:name,withExtension:"wav")!;let sound=NSSound(contentsOf:url,byReference:false)!;assert(sound.duration>0 && sound.duration<0.3,"sound decodes")}
        let was=audio.enabled;toggleSound();assert(audio.enabled != was && defaults.bool(forKey:"soundEnabled")==audio.enabled);toggleSound()
        let slider=NSSlider();slider.doubleValue=0.2;changeVolume(slider);assert(abs(audio.volume-0.2)<0.001 && defaults.double(forKey:"soundVolume")==0.2,"volume persists")
        openSand();let sand=sandView!
        func pointer(_ type:NSEvent.EventType,_ p:CGPoint)->NSEvent{NSEvent.mouseEvent(with:type,location:sand.convert(p,to:nil),modifierFlags:[],timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:sandWindow!.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!}
        sand.clear();let a=CGPoint(x:sand.area.minX+30,y:sand.area.midY),endPoint=CGPoint(x:a.x+100,y:a.y+20)
        sand.mouseDown(with:pointer(.leftMouseDown,a));sand.mouseDragged(with:pointer(.leftMouseDragged,endPoint));sand.mouseUp(with:pointer(.leftMouseUp,endPoint));assert(sand.strokes.count==1 && sand.strokes[0].count==2,"native pointer rakes sand")
        sand.mouseDown(with:pointer(.leftMouseDown,CGPoint(x:-20,y:-20)));sand.mouseDragged(with:pointer(.leftMouseDragged,a));sand.mouseUp(with:pointer(.leftMouseUp,a));assert(sand.strokes[0].count==2,"outside press cannot change earlier stroke")
        sand.strokes=[(0..<60).map{let t=Double($0)/59;return CGPoint(x:0.08+t*0.74,y:0.57+sin(t*6)*0.12)},(0..<40).map{let t=Double($0)/39;return CGPoint(x:0.08+t*0.45,y:0.22+t*0.15)}]
        sand.saved?(sand.strokes)
        let saved=try! JSONDecoder().decode([[[Double]]].self,from:defaults.data(forKey:"sandStrokes")!);assert(saved.count==2 && saved[0].count==60,"sand strokes persist")
        let b=sand.bitmapImageRepForCachingDisplay(in:sand.bounds)!;sand.cacheDisplay(in:sand.bounds,to:b);try! b.representation(using:.png,properties:[:])!.write(to:root.appendingPathComponent("sand-preview.png"))
        clearSand();assert(sand.strokes.isEmpty && (try! JSONDecoder().decode([[[Double]]].self,from:defaults.data(forKey:"sandStrokes")!)).isEmpty,"sand reset persists")
        assert(views.allSatisfy{$0.timer==nil},"relax tools do not restart plant animations")
        print("PASS: 3 WAV effects decode; mute/volume persistence; sand drawing/save/reset; plants remain static")
    }
}
#endif
