import AppKit

struct PlantFall {
    var y:Double
    var speed:Double=0
    mutating func step(dt:Double,floor:Double)->Bool {
        let t=max(0,min(0.05,dt)),acceleration=1800.0,limit=900.0
        let next=min(limit,speed+acceleration*t)
        y -= (speed+next)*0.5*t;speed=next
        if y<=floor{y=floor;speed=0;return false};return true
    }
}
extension AppDelegate {
    func startFall(_ i:Int){
        guard selected.contains(ids[i]) else{return}
        falls[i]=PlantFall(y:panels[i].frame.minY)
        if fallTimer==nil {
            fallLastTime=ProcessInfo.processInfo.systemUptime
            let t=Timer(timeInterval:1/60,repeats:true){[weak self] _ in
                guard let self else{return};let now=ProcessInfo.processInfo.systemUptime
                self.advanceFalls(dt:now-self.fallLastTime);self.fallLastTime=now
            };fallTimer=t;RunLoop.main.add(t,forMode:.common)
        }
    }
    func stopFalls(){for i in falls.keys{savePosition(i)};falls.removeAll();fallTimer?.invalidate();fallTimer=nil}
    func advanceFalls(dt:Double){
        for i in Array(falls.keys).sorted() {
            guard var state=falls[i],selected.contains(ids[i]) else{falls.removeValue(forKey:i);continue}
            let frame=panels[i].frame,screen=panels[i].screen ?? NSScreen.main!
            var landing=screen.visibleFrame.minY+2
            let body=PotCollision.body(frame,views[i].potCollisionRect)
            let offset=body.minY-frame.minY
            for j in panels.indices where j != i && selected.contains(ids[j]) {
                let other=PotCollision.body(panels[j].frame,views[j].potCollisionRect)
                if body.maxX>other.minX && body.minX<other.maxX {
                    let surface=other.maxY+2-offset
                    if surface<=state.y+0.5 && surface>landing{landing=surface}
                }
            }
            let impact=min(900,state.speed+1800*max(0,min(0.05,dt)))
            let running=state.step(dt:dt,floor:landing)
            panels[i].setFrameOrigin(CGPoint(x:frame.minX,y:state.y))
            if running{falls[i]=state}else{
                falls.removeValue(forKey:i);if impact>40{audio.play("land")}
                savePosition(i)
            }
        }
        if falls.isEmpty{fallTimer?.invalidate();fallTimer=nil}
    }
    func applicationWillTerminate(_ notification:Notification){pauseForQuit();stopFalls()}
}
