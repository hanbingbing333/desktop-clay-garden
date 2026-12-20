import AppKit
import ImageIO
import UniformTypeIdentifiers

struct PlantState: Codable {
    var startedOn = Date()
    var watering: [Date] = []
    var origin: [Double]?
    var scale = 0.85
    var calendarGrowth: Bool?
    func progress(at now: Date = Date()) -> Double {
        let calendar = Calendar.current
        let elapsed = max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: startedOn), to: calendar.startOfDay(for: now)).day ?? 0)
        let days = Set(watering.filter { $0 <= now }.map { calendar.startOfDay(for: $0) }).count
        return Double(min(70, calendarGrowth == true ? elapsed:min(elapsed, days))) / 70
    }
}

final class Store {
    let url: URL
    var value: PlantState
    var legacy: [String:Any]?
    static func day(_ date:Date)->String {let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat="yyyy-MM-dd";return f.string(from:date)}
    static func date(_ day:String)->Date? {let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat="yyyy-MM-dd";return f.date(from:day)}
    init(directory:URL,filename:String="plant.json",isLegacy:Bool=false)throws {
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        url=directory.appendingPathComponent(filename)
        if isLegacy {
            let object: [String:Any]
            if FileManager.default.fileExists(atPath:url.path) {
                guard let d=try JSONSerialization.jsonObject(with:Data(contentsOf:url)) as? [String:Any] else{throw CocoaError(.fileReadCorruptFile)};object=d
            }else{object=["plantedOn":Self.day(Date()),"wateredOn":[],"growthSchedule":["startedOn":Self.day(Date()),"durationDays":70]]}
            guard let planted=object["plantedOn"] as? String,let water=object["wateredOn"] as? [String] else{throw CocoaError(.fileReadCorruptFile)}
            let started=(object["growthSchedule"] as? [String:Any])?["startedOn"] as? String ?? planted
            guard let start=Self.date(started) else{throw CocoaError(.fileReadCorruptFile)}
            var dates:[Date]=[];for day in water {guard let d=Self.date(day) else{throw CocoaError(.fileReadCorruptFile)};dates.append(d)}
            value=PlantState(startedOn:start,watering:dates);value.calendarGrowth=true;legacy=object
        }else if FileManager.default.fileExists(atPath:url.path) {value=try JSONDecoder().decode(PlantState.self,from:Data(contentsOf:url))}
        else {value=PlantState();try save(value)}
    }
    func save(_ next:PlantState)throws {
        let data:Data
        if var original=legacy {
            original["wateredOn"]=next.watering.map{Self.day($0)}
            data=try JSONSerialization.data(withJSONObject:original,options:[.prettyPrinted,.sortedKeys])
            try data.write(to:url,options:.atomic);legacy=original
        }else {
            let e=JSONEncoder();e.outputFormatting=[.prettyPrinted,.sortedKeys];data=try e.encode(next)
            try data.write(to:url,options:.atomic)
        };value=next
    }
}

struct Sprite {
    let image: NSImage
    let rep: NSBitmapImageRep
    init(_ bitmap: CGImage) { image = NSImage(cgImage: bitmap, size: NSSize(width: bitmap.width,height: bitmap.height)); rep = NSBitmapImageRep(cgImage: bitmap) }
    func draw(_ rect: NSRect, alpha: Double = 1) { image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: [.interpolation:NSImageInterpolation.high]) }
    func hit(_ point: NSPoint, rect: NSRect) -> Bool {
        guard rect.contains(point) else { return false }
        let x = min(rep.pixelsWide-1,Int((point.x-rect.minX)/rect.width*Double(rep.pixelsWide)))
        let y = min(rep.pixelsHigh-1,Int((point.y-rect.minY)/rect.height*Double(rep.pixelsHigh)))
        return (rep.colorAt(x:x,y:y)?.alphaComponent ?? 0) > 0.2
    }
}

final class PlantView: NSView {
    override var isFlipped: Bool { true }
    let sprites: [Sprite]
    let drop: Sprite
    let mushrooms: [Sprite]
    var progress: Double = 0 { didSet { needsDisplay = true } }
    var water: (() -> Void)?
    var moved: (() -> Void)?
    var draggingTo:((NSPoint,Double)->Void)?
    var dragBegan:((Double)->Void)?
    var cachedPotRect:CGRect?
    var burst: TimeInterval?
    var reactionStart: TimeInterval?
    weak var reactionPreview: PlantPreview?
    #if DEBUG
    var forcedReactionAge: Double?
    #endif
    var timer: Timer?
    var press: (point: NSPoint, origin: NSPoint)?
    var dragging = false
    let speciesIndex: Int
    init(index: Int, customURL:URL?=nil) throws {
        speciesIndex=index
        func bitmap(_ name: String) throws -> CGImage {
            guard let u=Bundle.main.url(forResource:name,withExtension:"png"), let source=CGImageSourceCreateWithURL(u as CFURL,nil), let b=CGImageSourceCreateImageAtIndex(source,0,nil) else { throw CocoaError(.fileReadCorruptFile) }; return b
        }
        if let customURL {
            guard let source=CGImageSourceCreateWithURL(customURL as CFURL,nil),let image=CGImageSourceCreateImageAtIndex(source,0,nil) else{throw CocoaError(.fileReadCorruptFile)}
            sprites=[Sprite(image)]
        }else{sprites=[Sprite(try bitmap("plant-\(index)"))]}
        drop = Sprite(try bitmap("drop"))
        let atlas=try bitmap("parts")
        mushrooms=[CGRect(x:601,y:120,width:446,height:502),CGRect(x:1200,y:221,width:371,height:401),CGRect(x:1780,y:364,width:253,height:258)].map{Sprite(atlas.cropping(to:$0)!)}
        super.init(frame:NSRect(x:0,y:0,width:140,height:150))
        wantsLayer=true; setAccessibilityElement(true);setAccessibilityRole(.button);setAccessibilityLabel("给小植物浇水")
    }
    required init?(coder:NSCoder) { nil }
    func layout()->(NSRect,NSRect,Double) {
        let heights:[Double]=[100,96,99,98,98,89,101,90,99,99,91,90,96,100,98,103,86,96,94,78,101,97,102,94,88,77,81,82,98,104,86,100,105,100,104,102,108]
        let ratios:[Double]=[0.68,0.68,0.68,0.68,0.68,0.59,0.65,0.45,0.63,0.66,0.61,0.60,0.60,0.66,0.68,0.69,0.53,0.64,0.66,0.2,0.82,0.76,0.77,0.72,0.74,0.3,0.3,0.64,0.67,0.70,0.62,0.68,0.72,0.75,0.77,0.74,0.77]
        let img=sprites[0].image.size
        let scale=min((speciesIndex<heights.count ? heights[speciesIndex]:96)/img.height,92/img.width)
        let rect=NSRect(x:70-img.width*scale/2,y:139-img.height*scale,width:img.width*scale,height:img.height*scale)
        let soil=rect.minY+rect.height*(speciesIndex<ratios.count ? ratios[speciesIndex]:0.70)
        let factor=1+progress*0.18
        let grown=NSRect(x:70-rect.width*(1+progress*0.06)/2,y:soil-(soil-rect.minY)*factor,width:rect.width*(1+progress*0.06),height:rect.height*factor)
        return(rect,grown,soil)
    }
    func mushroomPieces()->[(Int,NSRect,Double)] {
        func part(_ i:Int,_ x:Double,_ bottom:Double,_ w:Double,_ h:Double,_ factor:Double,_ alpha:Double=1)->(Int,NSRect,Double){(i,NSRect(x:x-w*factor/2,y:bottom-h*factor,width:w*factor,height:h*factor),alpha)}
        return [part(0,51,89,29,32,0.80+0.20*progress),part(1,94,116,23,25,0.75+0.25*progress),part(2,50,135,11,12,0.65+0.35*progress),part(2,83,135,14,15,max(0.1,progress),min(1,max(0,(progress-0.08)*6))),part(1,68,137,15,16,max(0.1,progress),min(1,max(0,(progress-0.3)*4)))]
    }
    override func hitTest(_ point:NSPoint)->NSView? {
        let p=convert(point,from:superview)
        let (base,grown,soil)=layout()
        return (sprites[0].hit(p,rect:(speciesIndex == 19 || speciesIndex == 25 || speciesIndex == 26) ? base:(p.y<soil ? grown:base)) || (speciesIndex == 19 && mushroomPieces().contains{$0.2>0.2 && mushrooms[$0.0].hit(p,rect:$0.1)})) ? self:nil
    }
    override func acceptsFirstMouse(for event:NSEvent?)->Bool { true }
    override func mouseDown(with event:NSEvent) { guard let w=window else{return};press=(w.convertPoint(toScreen:event.locationInWindow),w.frame.origin);dragging=false;dragBegan?(event.timestamp) }
    override func mouseDragged(with event:NSEvent) {
        guard let w=window,let p=press else{return};let current=w.convertPoint(toScreen:event.locationInWindow);let dx=current.x-p.point.x,dy=current.y-p.point.y
        guard dragging || hypot(dx,dy)>4 else{return};dragging=true
        let screen=NSScreen.screens.first{$0.frame.contains(current)} ?? w.screen ?? NSScreen.main!
        let next=clampedOrigin(NSPoint(x:p.origin.x+dx,y:p.origin.y+dy),size:w.frame.size,in:screen.visibleFrame)
        if let draggingTo{draggingTo(next,event.timestamp)}else{w.setFrameOrigin(next)}
    }
    override func mouseUp(with event:NSEvent) { mouseDragged(with:event);guard press != nil else{return};press=nil;if dragging {moved?()} else {water?()} }
    override func accessibilityPerformPress()->Bool {water?();return true}
    func animateWater() { needsDisplay=true }
    override func draw(_ dirtyRect:NSRect){paint(dirtyRect)}
    func paint(_ dirtyRect:NSRect) {

        guard let context=NSGraphicsContext.current?.cgContext else{return}
        context.saveGState();defer{context.restoreGState()};context.clip(to:NSRect(x:0,y:0,width:140,height:150));context.clear(dirtyRect)
        let age:Double?=nil
        let (base,grown,soil)=layout()
        if speciesIndex == 19 {
            let pieces=animatedMushrooms(age:age);mushrooms[pieces[0].0].draw(pieces[0].1)
            sprites[0].draw(base)
            for (i,r,a) in pieces.dropFirst(){mushrooms[i].draw(r,alpha:a)}
        }else if speciesIndex == 25 || speciesIndex == 26 {
            drawWood(base,age:age)
        }else {
            NSGraphicsContext.saveGraphicsState();NSBezierPath(rect:NSRect(x:0,y:soil,width:140,height:150-soil)).addClip();sprites[0].draw(base);NSGraphicsContext.restoreGraphicsState()
            NSGraphicsContext.saveGraphicsState();NSBezierPath(rect:NSRect(x:0,y:0,width:140,height:soil)).addClip();drawCanopy(grown,soil:soil,age:age);NSGraphicsContext.restoreGraphicsState()
        }
    }
}

func clampedOrigin(_ point:NSPoint,size:NSSize,in visible:NSRect)->NSPoint {
 NSPoint(x:max(visible.minX,min(point.x,visible.maxX-size.width)),y:max(visible.minY,min(point.y,visible.maxY-size.height)))
}
func bottomFrames(in visible:NSRect,count:Int,scale:Double=1,baseWidth:Double?=nil)->[NSRect] {
 guard count>0 else{return []}
 let gap:Double=2,pad:Double=12,rowGap:Double=5
 let available=max(1,visible.width-pad*2)
 let automatic=min(112,max(1,(available-Double(count-1)*2)/Double(count)))
 var width=min(available,max(1,(baseWidth ?? automatic)*scale))
 var columns=max(1,min(count,Int((available+gap+0.0000001)/(width+gap))))
 var rows=(count+columns-1)/columns
 while Double(rows)*width*150/140+Double(rows-1)*rowGap>visible.height-4 && width>1 {
  width=max(1,width*0.97);columns=max(1,min(count,Int((available+gap+0.0000001)/(width+gap))));rows=(count+columns-1)/columns
 }
 let height=min(visible.height-4,width*150/140)
 return (0..<count).map { index in
  let row=index/columns,column=index%columns,items=min(columns,count-row*columns)
  let total=Double(items)*width+Double(items-1)*gap
  return NSRect(x:visible.midX-total/2+Double(column)*(width+gap),y:visible.minY+2+Double(row)*(height+rowGap),width:width,height:height)
 }
}
final class GardenSizeSlider:NSSlider {
 var beginResize:(()->Void)?
 var endResize:(()->Void)?
 override func mouseDown(with event:NSEvent){beginResize?();super.mouseDown(with:event);endResize?()}
}
struct CustomRecord:Codable {let id:String;let title:String}
final class FlippedDocument:NSView {override var isFlipped:Bool{true}}
final class AppDelegate:NSObject,NSApplicationDelegate,NSSearchFieldDelegate {
 let builtins=["两棵小松树","禄根","龟背竹","粉色彩叶芋","铜钱草","捕蝇草","紫色酢浆草","佛珠吊兰","小金桔","蓝雪花","草莓","兔耳仙人掌","卷叶吊兰","迷你橄榄树","含羞草","猪笼草","生石花","弹簧草","龟甲龙","蘑菇小木桩","日式红枫","日式五针松","南天竹","山茶花","苔玉蕨","圆形小树桩","可爱树瘤","紫色石莲","熊童子","玉树","斑马十二卷","虹之玉","牡丹","荷花","春兰","桂花","红梅"]
 var custom:[CustomRecord]=[],stores:[Store]=[],views:[PlantView]=[],panels:[NSPanel]=[]
 var selected=Set<String>(),timer:Timer?,status:NSStatusItem!,library:NSWindow?,scroll:NSScrollView?,search:NSSearchField?,summary:NSTextField?
 let defaults:UserDefaults = {
  #if DEBUG
  if ProcessInfo.processInfo.environment["UNIFIED_QA_DIRECTORY"] != nil {let d=UserDefaults(suiteName:"local.clay.unifiedgarden.qa")!;d.removePersistentDomain(forName:"local.clay.unifiedgarden.qa");return d}
  #endif
  return .standard
 }()
 var plantScale:Double=1
 var baseWindowWidth:Double=70
 var sizeSlider:GardenSizeSlider?
 var sizeLabel:NSTextField?
 var sizeDragging=false
 var focus=GardenFocus()
 var focusTimer:Timer?
 var focusWindow:NSWindow?
 var focusClock:NSTextField?
 var focusSummary:NSTextField?
 var focusHint:NSTextField?
 var focusAction:NSButton?
 var desktopButton:NSButton?
 var audio=GardenAudio()
 var soundControl:NSButton?
 var sandWindow:NSWindow?
 var sandView:SandView?
 var falls:[Int:PlantFall]=[:]
 var fallTimer:Timer?
 var fallLastTime:Double=0
 var names:[String]{builtins+custom.map{$0.title}}
 var ids:[String]{(0..<builtins.count).map{"builtin-\($0)"}+custom.map{$0.id}}
 var root:URL {
  #if DEBUG
  if let p=ProcessInfo.processInfo.environment["UNIFIED_QA_DIRECTORY"]{return URL(fileURLWithPath:p).appendingPathComponent("library")}
  #endif
  return URL.applicationSupportDirectory.appendingPathComponent("UnifiedClayGarden")
 }
 func applicationDidFinishLaunching(_ notification:Notification){do{
  try FileManager.default.createDirectory(at:root.appendingPathComponent("images"),withIntermediateDirectories:true)
  let catalog=root.appendingPathComponent("custom-plants.json")
  if FileManager.default.fileExists(atPath:catalog.path){custom=try JSONDecoder().decode([CustomRecord].self,from:Data(contentsOf:catalog))
   guard Set(custom.map{$0.id}).count==custom.count && custom.allSatisfy({$0.id.hasPrefix("custom-") && UUID(uuidString:String($0.id.dropFirst(7))) != nil && !$0.title.isEmpty}) else{throw CocoaError(.fileReadCorruptFile)}
  }
  selected=Set(defaults.stringArray(forKey:"selectedPlants") ?? (0..<20).map{"builtin-\($0)"}).intersection(Set(ids))
  #if DEBUG
  if ProcessInfo.processInfo.environment["UNIFIED_QA_DIRECTORY"] != nil{selected=Set((0..<20).map{"builtin-\($0)"})}
  #endif
  configureAudio();configureFocus()
  for i in 0..<names.count{try addComponent(i)}
  status=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength);status.button?.title="🪴";status.menu=menu(nil)
  let main=NSMenu();let appItem=NSMenuItem();let appMenu=NSMenu()
  for(title,action,key) in [("打开植物库",#selector(showLibrary),"o"),("退出陶土桌面花园",#selector(quit),"q")]{let item=NSMenuItem(title:title,action:action,keyEquivalent:key);item.target=self;appMenu.addItem(item)}
  appItem.submenu=appMenu;main.addItem(appItem);NSApp.mainMenu=main
  plantScale=min(3,max(0.4,defaults.object(forKey:"desktopScale") as? Double ?? 1))
  if let saved=defaults.object(forKey:"desktopBaseWidth") as? Double {baseWindowWidth=max(1,saved)}
  else if let visible=NSScreen.main?.visibleFrame {baseWindowWidth=bottomFrames(in:visible,count:max(1,selected.count)).first!.width;defaults.set(baseWindowWidth,forKey:"desktopBaseWidth")}
  place();refresh();showLibrary()
  timer=Timer.scheduledTimer(withTimeInterval:60,repeats:true){[weak self] _ in self?.refresh()}
  NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(refresh),name:NSWorkspace.didWakeNotification,object:nil)
  NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(sleepFocus),name:NSWorkspace.willSleepNotification,object:nil)
  NotificationCenter.default.addObserver(self,selector:#selector(place),name:NSApplication.didChangeScreenParametersNotification,object:nil)
  #if DEBUG
  if ProcessInfo.processInfo.environment["UNIFIED_QA_DIRECTORY"] != nil{DispatchQueue.main.asyncAfter(deadline:.now()+0.3){self.qa()}}
  #endif
 }catch{alert(error);NSApp.terminate(nil)}}
 func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{showLibrary();return false}
 func addComponent(_ i:Int)throws{
  let support=URL.applicationSupportDirectory
  var directory:URL;var filename="plant.json"
  if i<4{directory=support.appendingPathComponent("TwoLittleTrees");filename=["garden.json","ginger.json","monstera.json","pink-flower.json"][i]}
  else if i<19{directory=support.appendingPathComponent("NewClayGarden/plant-\(i-4)")}
  else if i==19{directory=support.appendingPathComponent("ClayMushroomStump");filename="stump.json"}
  else{directory=root.appendingPathComponent("growth/\(ids[i])")}
  #if DEBUG
  if let p=ProcessInfo.processInfo.environment["UNIFIED_QA_DIRECTORY"]{
   directory=URL(fileURLWithPath:p).appendingPathComponent("plant-\(i)")
   if i<4{try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true);let fixture:[String:Any]=["plantedOn":"2026-10-01","wateredOn":["2026-11-20","2026-11-20"],"growthSchedule":["startedOn":"2026-11-01","durationDays":70],"customField":"preserve"];try JSONSerialization.data(withJSONObject:fixture).write(to:directory.appendingPathComponent(filename))}
  }
  #endif
  let store=try Store(directory:directory,filename:filename,isLegacy:i<4)
  let imageURL=i>=builtins.count ? root.appendingPathComponent("images/\(ids[i]).png"):nil
  let v=try PlantView(index:i,customURL:imageURL);v.setAccessibilityLabel("给\(names[i])浇水")
  let panel=NSPanel(contentRect:NSRect(x:0,y:0,width:100,height:110),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
  panel.isOpaque=false;panel.backgroundColor = .clear;panel.hasShadow=false;panel.hidesOnDeactivate=false;panel.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopIconWindow))+1)
  panel.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle,.fullScreenNone];panel.contentView=v;v.bounds=NSRect(x:0,y:0,width:140,height:150)
  stores.append(store);views.append(v);panels.append(panel)
  v.water={[weak self] in self?.water(i)};v.moved={[weak self] in guard let self else{return};self.startFall(i)};v.draggingTo={[weak self] p,t in self?.trackPlantDrag(i,to:p,time:t)};v.dragBegan={[weak self] t in self?.beginPlantDrag(i,at:t)};v.menu=menu(i)
 }
 func menu(_ index:Int?)->NSMenu{
  let m=NSMenu()
  if let i=index{
   m.addItem(NSMenuItem(title:names[i],action:nil,keyEquivalent:""))
   for(title,action) in [("浇水",#selector(clickedWater)),("生长记录",#selector(info)),("收回植物库",#selector(hideOne)),("这盆回到底边",#selector(resetOne))]{let item=NSMenuItem(title:title,action:action,keyEquivalent:"");item.tag=i;item.target=self;m.addItem(item)}
  }
  let soundToggle=NSMenuItem(title:"操作音效",action:#selector(toggleSound),keyEquivalent:"");soundToggle.target=self;soundToggle.state=audio.enabled ? .on:.off;m.addItem(soundToggle)
  for(title,action) in [("打开植物库",#selector(showLibrary)),("专注小花园",#selector(openFocus)),("暂时收起 / 恢复桌面植物",#selector(toggleDesktop)),("枯山水 · 耙沙",#selector(openSand)),("全部排回桌面底边",#selector(arrange)),("退出陶土桌面花园",#selector(quit))]{let item=NSMenuItem(title:title,action:action,keyEquivalent:"");item.target=self;m.addItem(item)}
  return m
 }
 @objc func place(){stopFalls();if desktopTucked{for panel in panels{panel.orderOut(nil)};return};guard let screen=NSScreen.main else{return}
  let active=panels.indices.filter{selected.contains(ids[$0])},frames=bottomFrames(in:screen.visibleFrame,count:active.count,scale:plantScale,baseWidth:baseWindowWidth)
  for i in panels.indices where !selected.contains(ids[i]){panels[i].orderOut(nil)}
  for(slot,i) in active.enumerated(){let panel=panels[i];panel.setContentSize(frames[slot].size);views[i].bounds=NSRect(x:0,y:0,width:140,height:150)
   let old=defaults.array(forKey:"position-\(i)") as? [Double],saved=defaults.array(forKey:"position-\(ids[i])") as? [Double]
   let position=saved ?? old
   let desired=position.flatMap{$0.count==2 ? NSPoint(x:$0[0],y:$0[1]):nil} ?? frames[slot].origin
   let center=NSPoint(x:desired.x+panel.frame.width/2,y:desired.y+panel.frame.height/2),target=NSScreen.screens.first{$0.frame.contains(center)} ?? screen
   panel.setFrameOrigin(clampedOrigin(desired,size:panel.frame.size,in:target.visibleFrame));panel.orderFrontRegardless()
  }
  resolvePlacedPots()
 }
 func savePosition(_ i:Int){guard let screen=panels[i].screen ?? NSScreen.main else{return};let point=clampedOrigin(panels[i].frame.origin,size:panels[i].frame.size,in:screen.visibleFrame);panels[i].setFrameOrigin(point);defaults.set([point.x,point.y],forKey:"position-\(ids[i])")}
 func persistSelection(){defaults.set(selected.sorted(),forKey:"selectedPlants");place();renderCards()}
 @objc func toggle(_ sender:NSButton){let id=ids[sender.tag];if sender.state == .on{defaults.set(false,forKey:"desktopTucked");desktopButton?.title="暂时收起植物";selected.insert(id)}else{selected.remove(id)};persistSelection()}
 @objc func hideOne(_ sender:NSMenuItem){selected.remove(ids[sender.tag]);persistSelection()}
 @objc func hideAll(){selected=[];persistSelection()}
 @objc func arrange(){for i in panels.indices{defaults.removeObject(forKey:"position-\(i)");defaults.removeObject(forKey:"position-\(ids[i])")};place()}
 @objc func resetOne(_ sender:NSMenuItem){let i=sender.tag;defaults.removeObject(forKey:"position-\(i)");defaults.removeObject(forKey:"position-\(ids[i])");place()}
 @objc func clickedWater(_ sender:NSMenuItem){water(sender.tag)}
 @objc func playMenu(_ sender:NSMenuItem){views[sender.tag].react()}
 @objc func playOne(_ sender:NSButton){}
 @objc func waterOne(_ sender:NSButton){water(sender.tag)}
 func water(_ i:Int){var s=stores[i].value;s.watering.append(Date());do{try stores[i].save(s);refresh();views[i].animateWater()}catch{alert(error)}}
 @objc func refresh(){for i in panels.indices{views[i].progress=stores[i].value.progress()}}
 @objc func info(_ sender:NSMenuItem){let i=sender.tag,a=NSAlert();a.messageText=names[i];let growth=(i==25 || i==26) ? "装饰摆件款，保留浇水互动。":"本轮生长 \(Int(stores[i].value.progress()*100))%。";a.informativeText="累计浇水 \(stores[i].value.watering.count) 次。\n\(growth)\n每天可多次浇水，同一天反复浇水不会立即催熟。";a.runModal()}
 func clearPositions(){for i in panels.indices{defaults.removeObject(forKey:"position-\(i)");defaults.removeObject(forKey:"position-\(ids[i])")}}
 @objc func resizePlants(_ sender:NSSlider){
  if !sizeDragging{clearPositions()}
  plantScale=min(3,max(0.4,sender.doubleValue));sizeLabel?.stringValue="\(Int((plantScale*100).rounded()))%"
  place()
  if !sizeDragging{defaults.set(plantScale,forKey:"desktopScale")}
 }
 @objc func resetSize(){clearPositions();plantScale=1;sizeSlider?.doubleValue=1;sizeLabel?.stringValue="100%";defaults.set(1.0,forKey:"desktopScale");place()}
 @objc func showLibrary(){
  if library == nil{
   let window=NSWindow(contentRect:NSRect(x:0,y:0,width:810,height:700),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false);window.title="陶土桌面花园 · 植物库";window.minSize=NSSize(width:810,height:500);window.isReleasedWhenClosed=false;window.center()
   let content=window.contentView!
   let title=NSTextField(labelWithString:"我的陶土小花园");title.font = .systemFont(ofSize:23,weight:.semibold);title.frame=NSRect(x:22,y:644,width:380,height:34);title.autoresizingMask=[.minYMargin];content.addSubview(title)
   let count=NSTextField(labelWithString:"");count.frame=NSRect(x:22,y:618,width:740,height:22);count.textColor = .secondaryLabelColor;count.autoresizingMask=[.minYMargin];content.addSubview(count);summary=count
   let field=NSSearchField(frame:NSRect(x:22,y:574,width:270,height:30));field.placeholderString="搜索植物";field.delegate=self;field.autoresizingMask=[.minYMargin];content.addSubview(field);search=field
   for(title,action,x,width) in [("添加植物 PNG",#selector(importPlant),306.0,142.0),("全部回到底边",#selector(arrange),460.0,145.0),("收起全部",#selector(hideAll),617.0,150.0)]{let b=NSButton(title:title,target:self,action:action);b.bezelStyle = .rounded;b.frame=NSRect(x:x,y:574,width:width,height:30);b.autoresizingMask=[.minYMargin];content.addSubview(b)}
   let sizeTitle=NSTextField(labelWithString:"桌面大小");sizeTitle.frame=NSRect(x:23,y:534,width:74,height:22);sizeTitle.autoresizingMask=[.minYMargin];content.addSubview(sizeTitle)
   let slider=GardenSizeSlider(value:plantScale,minValue:0.4,maxValue:3,target:self,action:#selector(resizePlants));slider.isContinuous=true;slider.frame=NSRect(x:102,y:529,width:285,height:30);slider.autoresizingMask=[.minYMargin];slider.setAccessibilityLabel("统一调整桌面植物大小")
   slider.beginResize={[weak self] in self?.sizeDragging=true;self?.clearPositions()}
   slider.endResize={[weak self] in guard let self else{return};self.sizeDragging=false;self.defaults.set(self.plantScale,forKey:"desktopScale")}
   content.addSubview(slider);sizeSlider=slider
   let percent=NSTextField(labelWithString:"\(Int((plantScale*100).rounded()))%");percent.frame=NSRect(x:397,y:534,width:55,height:23);percent.autoresizingMask=[.minYMargin];content.addSubview(percent);sizeLabel=percent
   let reset=NSButton(title:"恢复默认",target:self,action:#selector(resetSize));reset.bezelStyle = .rounded;reset.frame=NSRect(x:457,y:530,width:100,height:30);reset.autoresizingMask=[.minYMargin];content.addSubview(reset)

   let sandbox=NSButton(title:"枯山水 · 耙沙",target:self,action:#selector(openSand));sandbox.bezelStyle = .rounded;sandbox.frame=CGRect(x:170,y:478,width:140,height:30);sandbox.autoresizingMask=[.minYMargin];content.addSubview(sandbox)
   let sound=NSButton(checkboxWithTitle:"操作音效",target:self,action:#selector(toggleSound));sound.frame=CGRect(x:330,y:484,width:100,height:23);sound.autoresizingMask=[.minYMargin];sound.state=audio.enabled ? .on:.off;content.addSubview(sound);soundControl=sound
   let volume=NSSlider(value:Double(audio.volume),minValue:0,maxValue:1,target:self,action:#selector(changeVolume));volume.frame=CGRect(x:435,y:480,width:180,height:28);volume.autoresizingMask=[.minYMargin];volume.setAccessibilityLabel("音效音量");content.addSubview(volume)
   let listen=NSButton(title:"试听",target:self,action:#selector(testSound));listen.bezelStyle = .rounded;listen.frame=CGRect(x:625,y:478,width:70,height:30);listen.autoresizingMask=[.minYMargin];content.addSubview(listen)
   let focusButton=NSButton(title:"专注小花园",target:self,action:#selector(openFocus));focusButton.bezelStyle = .rounded;focusButton.frame=CGRect(x:22,y:437,width:145,height:30);focusButton.autoresizingMask=[.minYMargin];content.addSubview(focusButton)
   let tuck=NSButton(title:desktopTucked ? "恢复桌面植物":"暂时收起植物",target:self,action:#selector(toggleDesktop));tuck.bezelStyle = .rounded;tuck.frame=CGRect(x:180,y:437,width:160,height:30);tuck.autoresizingMask=[.minYMargin];content.addSubview(tuck);desktopButton=tuck
   let area=NSScrollView(frame:NSRect(x:10,y:12,width:790,height:410));area.hasVerticalScroller=true;area.drawsBackground=false;area.autoresizingMask=[.width,.height];content.addSubview(area);scroll=area;library=window
  }
  renderCards();library?.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
 }
 func controlTextDidChange(_ obj:Notification){renderCards()}
 func renderCards(){guard let scroll else{return};let query=search?.stringValue.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
  let indices=names.indices.filter{query.isEmpty || names[$0].localizedCaseInsensitiveContains(query)}
  summary?.stringValue=desktopTucked ? "\(names.count) 款收藏 · 植物已暂时收起，保留已选 \(selected.count) 款。":"\(names.count) 款收藏 · 桌面显示 \(selected.count) 款。勾选即摆上桌面，关闭这个窗口后植物仍在。"
  let doc=FlippedDocument(frame:NSRect(x:0,y:0,width:770,height:max(1,Double((indices.count+2)/3)*145+10)))
  for(slot,i) in indices.enumerated(){
   let card=NSView(frame:NSRect(x:10+Double(slot%3)*253,y:8+Double(slot/3)*145,width:242,height:132));card.wantsLayer=true;card.layer?.cornerRadius=12;card.layer?.borderWidth=1;card.layer?.borderColor=NSColor.separatorColor.cgColor;card.layer?.backgroundColor=NSColor.controlBackgroundColor.cgColor
   let thumbnail=PlantPreview(frame:NSRect(x:8,y:14,width:88,height:108),source:views[i]);views[i].reactionPreview=thumbnail;card.addSubview(thumbnail)
   let title=NSTextField(labelWithString:names[i]);title.font = .systemFont(ofSize:14,weight:.medium);title.frame=NSRect(x:102,y:96,width:132,height:23);card.addSubview(title)
   let check=NSButton(checkboxWithTitle:"摆到桌面",target:self,action:#selector(toggle));check.tag=i;check.state=selected.contains(ids[i]) ? .on:.off;check.frame=NSRect(x:102,y:65,width:130,height:26);check.setAccessibilityLabel("在桌面显示\(names[i])");card.addSubview(check)
   let text=NSTextField(labelWithString:"静态养护");text.font = .systemFont(ofSize:11);text.textColor = .secondaryLabelColor;text.frame=NSRect(x:104,y:39,width:133,height:20);card.addSubview(text)
   let play=NSButton(title:"浇水",target:self,action:#selector(waterOne));play.bezelStyle = .rounded;play.tag=i;play.frame=NSRect(x:102,y:8,width:126,height:25);play.setAccessibilityLabel("给"+names[i]+"浇水");card.addSubview(play)
   doc.addSubview(card)
  };scroll.documentView=doc
 }
 func installPNG(_ url:URL,title:String)throws->String {
  let data=try Data(contentsOf:url);guard data.count<=20*1024*1024,let source=CGImageSourceCreateWithData(data as CFData,nil),CGImageSourceGetType(source) as String? == "public.png",let props=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],let w=props[kCGImagePropertyPixelWidth] as? Int,let h=props[kCGImagePropertyPixelHeight] as? Int,w>0,h>0,w<=4096,h<=4096,CGImageSourceCreateImageAtIndex(source,0,nil) != nil else{throw NSError(domain:"PlantImport",code:1,userInfo:[NSLocalizedDescriptionKey:"请选择不超过 20 MB、边长不超过 4096 像素的 PNG 图片。建议使用透明背景。"])}
  let clean=String(title.trimmingCharacters(in:.whitespacesAndNewlines).prefix(40));guard !clean.isEmpty else{throw CocoaError(.validationMissingMandatoryProperty)}
  let id="custom-"+UUID().uuidString,destination=root.appendingPathComponent("images/\(id).png")
  try data.write(to:destination,options:.atomic)
  let item=CustomRecord(id:id,title:clean),next=custom+[item]
  do{try JSONEncoder().encode(next).write(to:root.appendingPathComponent("custom-plants.json"),options:.atomic)}catch{try? FileManager.default.removeItem(at:destination);throw error}
  custom=next
  try addComponent(names.count-1);renderCards();return id
 }
 @objc func importPlant(){
  let picker=NSOpenPanel();picker.allowedContentTypes=[.png];picker.canChooseDirectories=false;picker.allowsMultipleSelection=false;picker.prompt="加入植物库"
  guard picker.runModal() == .OK,let url=picker.url else{return}
  let ask=NSAlert();ask.messageText="给新植物起个名字";ask.addButton(withTitle:"加入");ask.addButton(withTitle:"取消")
  let name=NSTextField(string:url.deletingPathExtension().lastPathComponent);name.frame=NSRect(x:0,y:0,width:280,height:26);ask.accessoryView=name
  guard ask.runModal() == .alertFirstButtonReturn else{return}
  do{_ = try installPNG(url,title:name.stringValue);search?.stringValue="";renderCards()}catch{alert(error)}
 }
 func alert(_ error:Error){let a=NSAlert();a.messageText="陶土花园无法完成操作";a.informativeText=error.localizedDescription;a.runModal()}
 @objc func quit(){NSApp.terminate(nil)}
 #if DEBUG
 func qa(){do{
  assert(panels.count==37);assert(selected.count==20);assert(panels[20].isVisible==false)
  for visible in [NSRect(x:0,y:0,width:1440,height:820),NSRect(x:-1280,y:90,width:1280,height:700),NSRect(x:50,y:-850,width:800,height:600)]{
   for count in [0,1,20,27,40]{let frames=bottomFrames(in:visible,count:count);for i in frames.indices{assert(visible.contains(frames[i]));if i>0{assert(!frames[i].intersects(frames[i-1]))};let o=clampedOrigin(NSPoint(x:99999,y:-99999),size:frames[i].size,in:visible);assert(visible.contains(NSRect(origin:o,size:frames[i].size)))}}
  }
  for visible in [NSRect(x:0,y:0,width:1440,height:820),NSRect(x:-1280,y:80,width:800,height:600)] {
   for count in [1,20,27,40] {for factor in [0.4,1.0,1.5,2.0,3.0] {
    let frames=bottomFrames(in:visible,count:count,scale:factor,baseWidth:70)
    for i in frames.indices {assert(visible.contains(frames[i]));for j in 0..<i {assert(!frames[i].intersects(frames[j]))}}
   }}
  }
  func rendered(_ v:PlantView)->Data{let b=v.bitmapImageRepForCachingDisplay(in:v.bounds)!;v.cacheDisplay(in:v.bounds,to:b);return Data(bytes:b.bitmapData!,count:b.bytesPerRow*b.pixelsHigh)}
  for i in 0..<37 {
   let v=views[i],baseline=rendered(views[i]),count=stores[i].value.watering.count
   v.react();v.animateWater();v.forcedReactionAge=1
   assert(rendered(v)==baseline && v.timer==nil && v.reactionStart==nil && v.burst==nil,"all animations disabled")
   assert(stores[i].value.watering.count==count)
   assert(v.potCollisionRect.width>0 && v.potCollisionRect.height>0)
   v.forcedReactionAge=nil
  }
  collisionQA();relaxQA();focusQA()
  let slider=sizeSlider!,initial=panels[0].frame.width,waterCount=stores[0].value.watering.count
  slider.doubleValue=1.6;resizePlants(slider);assert(panels[0].frame.width>initial*1.5);assert(defaults.double(forKey:"desktopScale")==1.6);assert(stores[0].value.watering.count==waterCount)
  let reopened=UserDefaults(suiteName:"local.clay.unifiedgarden.qa")!;assert(reopened.double(forKey:"desktopScale")==1.6)
  resetSize();assert(sizeSlider?.doubleValue==1 && plantScale==1)
  let before=stores[0].legacy!;water(0);let after=try JSONSerialization.jsonObject(with:Data(contentsOf:stores[0].url)) as! [String:Any];assert(after["customField"] as? String == "preserve");assert(after["plantedOn"] as? String == before["plantedOn"] as? String);assert((after["wateredOn"] as! [String]).count==3)
  selected.insert(ids[20]);place();assert(panels[20].isVisible);selected.remove(ids[20]);place();assert(!panels[20].isVisible)
  let image=Bundle.main.url(forResource:"plant-0",withExtension:"png")!;let id=try installPNG(image,title:"测试导入");assert(custom.last?.id==id && panels.count==38);let saved=try JSONDecoder().decode([CustomRecord].self,from:Data(contentsOf:root.appendingPathComponent("custom-plants.json")));assert(saved.last?.id==id)
  let bad=root.appendingPathComponent("invalid.png");try Data("invalid".utf8).write(to:bad);do{_ = try installPNG(bad,title:"坏文件");assertionFailure("invalid PNG accepted")}catch{}
  selected=[];place();assert(panels.allSatisfy{!$0.isVisible});selected=Set((0..<20).map{"builtin-\($0)"});place();renderCards()
  if let window=library,let view=window.contentView{let b=view.bitmapImageRepForCachingDisplay(in:view.bounds)!;view.cacheDisplay(in:view.bounds,to:b);try b.representation(using:.png,properties:[:])!.write(to:root.appendingPathComponent("library-preview.png"))}
  defaults.removePersistentDomain(forName:"local.clay.unifiedgarden.qa")
  print("PASS: collision solving, fixed bounds, 37 static plants and no animation timers; live size slider, scaling persistence, reset, wrapping and all-pairs bounds; library 37; default 20; selection show/hide; validated PNG import persisted; invalid input rejected; legacy fields; multi-screen bounds; empty selection")
  NSApp.terminate(nil)
 }catch{fputs("FAIL: \(error)\n",stderr);exit(1)}}
 #endif
}
let app=NSApplication.shared
let delegate=AppDelegate();app.delegate=delegate;app.setActivationPolicy(.accessory);app.run()
