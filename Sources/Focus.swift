import AppKit

struct FocusRecord:Codable {var completed:Date;var minutes:Int}
struct GardenFocus:Codable {
    var minutes=25
    var remaining:Double=1500
    var deadline:Date?
    var history:[FocusRecord]=[]
    mutating func start(at now:Date){if remaining<=0{remaining=Double(minutes*60)};deadline=now.addingTimeInterval(remaining)}
    mutating func pause(at now:Date){if let end=deadline{remaining=max(0,end.timeIntervalSince(now))};deadline=nil}
    mutating func tick(at now:Date)->Bool {
        guard let end=deadline else{return false};remaining=max(0,end.timeIntervalSince(now))
        if remaining==0{deadline=nil;history.append(FocusRecord(completed:now,minutes:minutes));history=Array(history.suffix(365));return true};return false
    }
}
extension AppDelegate {
    var desktopTucked:Bool{defaults.bool(forKey:"desktopTucked")}
    @objc func toggleDesktop(){defaults.set(!desktopTucked,forKey:"desktopTucked");place();renderCards();desktopButton?.title=desktopTucked ? "恢复桌面植物":"暂时收起植物"}
    func configureFocus(){
        if let data=defaults.data(forKey:"gardenFocus"),var saved=try? JSONDecoder().decode(GardenFocus.self,from:data){
            saved.minutes=max(1,min(180,saved.minutes));saved.remaining=max(0,min(Double(saved.minutes*60),saved.remaining.isFinite ? saved.remaining:1500));saved.deadline=nil;focus=saved
        }
    }
    @objc func sleepFocus(_ note:Notification){pauseForQuit();updateFocus();focusHint?.stringValue="电脑休眠，计时已暂停。"}
    func saveFocus(){if let data=try? JSONEncoder().encode(focus){defaults.set(data,forKey:"gardenFocus")}}
    func pauseForQuit(){focus.pause(at:Date());saveFocus();focusTimer?.invalidate();focusTimer=nil}
    func updateFocus(){
        let seconds=max(0,Int(ceil(focus.remaining))),clock=String(format:"%02d:%02d",seconds/60,seconds%60)
        focusClock?.stringValue=clock
        focusAction?.title=focus.deadline == nil ? "开始 / 继续":"暂停"
        let today=focus.history.filter{Calendar.current.isDateInToday($0.completed)}
        focusSummary?.stringValue="今天完成 \(today.count) 轮 · \(today.reduce(0){$0+$1.minutes}) 分钟"
        status.button?.title=focus.deadline != nil ? "🪴 "+clock:"🪴"
    }
    @objc func toggleFocus(){
        if focus.deadline != nil{_ = focus.tick(at:Date());focus.pause(at:Date());focusTimer?.invalidate();focusTimer=nil}
        else{
            focus.start(at:Date())
            let t=Timer(timeInterval:1,repeats:true){[weak self] _ in guard let self else{return};if self.focus.tick(at:Date()){self.focusTimer?.invalidate();self.focusTimer=nil;self.focusHint?.stringValue="完成一轮，休息一下。";self.audio.play("tap")};self.updateFocus();self.saveFocus()};focusTimer=t;RunLoop.main.add(t,forMode:.common)
            focusHint?.stringValue="安静计时，随时可以暂停。"
        };saveFocus();updateFocus()
    }
    @objc func resetFocus(){focusTimer?.invalidate();focusTimer=nil;focus.deadline=nil;focus.remaining=Double(focus.minutes*60);focusHint?.stringValue="准备好了再开始。";saveFocus();updateFocus()}
    @objc func chooseFocus(_ sender:NSPopUpButton){focus.minutes=[5,15,25,45][max(0,min(3,sender.indexOfSelectedItem))];resetFocus()}
    @objc func openFocus(){
        if focusWindow==nil {
            let w=NSWindow(contentRect:CGRect(x:0,y:0,width:380,height:310),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false);w.title="专注小花园";w.isReleasedWhenClosed=false;w.center()
            let clock=NSTextField(labelWithString:"");clock.font = .monospacedDigitSystemFont(ofSize:54,weight:.light);clock.alignment = .center;clock.frame=CGRect(x:20,y:210,width:340,height:74);w.contentView!.addSubview(clock);focusClock=clock
            let durations=NSPopUpButton(frame:CGRect(x:85,y:169,width:210,height:28));durations.addItems(withTitles:["专注5分钟","专注15分钟","专注25分钟","专注45分钟"]);durations.selectItem(at:[5,15,25,45].firstIndex(of:focus.minutes) ?? 2);durations.target=self;durations.action=#selector(chooseFocus);w.contentView!.addSubview(durations)
            let start=NSButton(title:"开始 / 继续",target:self,action:#selector(toggleFocus));start.bezelStyle = .rounded;start.frame=CGRect(x:30,y:118,width:150,height:34);w.contentView!.addSubview(start);focusAction=start
            let reset=NSButton(title:"重新计时",target:self,action:#selector(resetFocus));reset.bezelStyle = .rounded;reset.frame=CGRect(x:200,y:118,width:150,height:34);w.contentView!.addSubview(reset)
            let summary=NSTextField(labelWithString:"");summary.alignment = .center;summary.frame=CGRect(x:20,y:80,width:340,height:22);w.contentView!.addSubview(summary);focusSummary=summary
            let hint=NSTextField(labelWithString:"准备好了再开始。");hint.alignment = .center;hint.textColor = .secondaryLabelColor;hint.frame=CGRect(x:20,y:47,width:340,height:22);w.contentView!.addSubview(hint);focusHint=hint
            let sand=NSButton(title:"休息时耙一会儿沙",target:self,action:#selector(openSand));sand.bezelStyle = .rounded;sand.frame=CGRect(x:90,y:9,width:200,height:29);w.contentView!.addSubview(sand);focusWindow=w
        };updateFocus();focusWindow?.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    }
}
#if DEBUG
extension AppDelegate {
    func focusQA(){
        let now=Date();var model=GardenFocus();model.minutes=5;model.remaining=300;model.start(at:now)
        assert(!model.tick(at:now.addingTimeInterval(60)) && model.remaining==240)
        model.pause(at:now.addingTimeInterval(75));assert(model.deadline==nil && model.remaining==225)
        model.start(at:now.addingTimeInterval(100));assert(model.tick(at:now.addingTimeInterval(325)) && model.history.count==1)
        assert(!model.tick(at:now.addingTimeInterval(400)) && model.history.count==1,"completion exactly once")
        let counts=stores.map{$0.value.watering.count},selection=selected
        toggleDesktop();assert(desktopTucked && panels.allSatisfy{!$0.isVisible} && selected==selection)
        toggleDesktop();assert(!desktopTucked && selected==selection && stores.map{$0.value.watering.count}==counts)
        toggleDesktop();assert(desktopTucked)
        let show=NSButton(checkboxWithTitle:"摆到桌面",target:nil,action:nil);show.tag=20;show.state = .on;toggle(show)
        assert(!desktopTucked && panels[20].isVisible && selected.contains(ids[20]),"explicit show exits tucked mode")
        show.state = .off;toggle(show);assert(!panels[20].isVisible)
        assert(selected==selection && stores.map{$0.value.watering.count}==counts,"show/hide preserves care and original selection")
        focus=model;saveFocus();let restored=try! JSONDecoder().decode(GardenFocus.self,from:defaults.data(forKey:"gardenFocus")!);assert(restored.history.count==1)
        openFocus();let v=focusWindow!.contentView!,b=v.bitmapImageRepForCachingDisplay(in:v.bounds)!;v.cacheDisplay(in:v.bounds,to:b);try! b.representation(using:.png,properties:[:])!.write(to:root.appendingPathComponent("focus-preview.png"))
        resetFocus();assert(focus.remaining==300 && focusTimer==nil)
        print("PASS: focus pause/resume, single completion, local history, reversible desktop tuck without changing care or selection")
    }
}
#endif
