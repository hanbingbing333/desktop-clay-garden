import AppKit

extension AppDelegate {
    func beginPlantDrag(_ i:Int,at time:Double){
        falls.removeValue(forKey:i)
        if falls.isEmpty{fallTimer?.invalidate();fallTimer=nil}
    }
    func trackPlantDrag(_ i:Int,to point:CGPoint,time:Double){
        movePlant(i,to:point,settle:false)
    }
}
