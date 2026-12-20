import AppKit

// Continuous height-dependent motion keeps the soil junction fixed. These are
// small deformations of the existing painting, not independently rigged leaves.
struct FinePlantMotion {
    static let amplitudes:[Double]=[1.0,1.5,2.2,1.7,2.0,0,1.6,2.4,1.0,1.8,1.25,2.1,2.5,1.3,0.8]
    static let cycles:[Double]=[3.6,1.2,1.05,0.85,1.7,0,1.0,1.6,2.5,1.1,1.45,1.15,1.4,0.75,0.85]
    static func offset(index:Int,height:Double,age:Double,duration:Double,reduced:Bool=false)->Double {
        guard amplitudes.indices.contains(index),age>0,age<duration,!reduced else{return 0}
        let t=age/duration,h=max(0,min(1,height))
        let envelope=pow(sin(.pi*t),2)*exp(-1.2*t)
        let primary=sin(2 * .pi*cycles[index]*t-h*1.25)
        let tip=sin(2 * .pi*(cycles[index]+1.2)*t-h*2.4)*0.18*h
        return amplitudes[index]*pow(h,1.7)*(primary+tip)*envelope
    }
    static func closure(age:Double,duration:Double)->Double {
        guard age>0,age<duration else{return 0}
        let t=age/duration
        func smooth(_ x:Double)->Double{let v=max(0,min(1,x));return v*v*(3-2*v)}
        return smooth(t/0.26)*(1-smooth((t-0.56)/0.44))
    }
}
extension PlantView {
    func drawRefinedCanopy(_ rect:NSRect,soil:Double,age:Double)->Bool {
        guard (0..<15).contains(speciesIndex),speciesIndex != 5 else{return false}
        guard let c=NSGraphicsContext.current?.cgContext else{return false}
        let reduced=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard age>0,age<reaction.duration,!reduced else{sprites[0].draw(rect);return true}
        let top=max(0,rect.minY-4),height=max(1,soil-top),bands=80
        for i in 0..<bands {
            let y=top+height*Double(i)/Double(bands),h=height/Double(bands)
            let relative=(soil-y-h/2)/height
            let dx=FinePlantMotion.offset(index:speciesIndex,height:relative,age:age,duration:reaction.duration)
            c.saveGState();c.clip(to:NSRect(x:0,y:y,width:140,height:h))
            c.translateBy(x:dx,y:0)
            // Caladium unfolds a little at the tips; all other silhouettes retain width.
            if speciesIndex==3 {
                let spread=1+0.025*relative*relative*pow(sin(.pi*age/reaction.duration),2)
                c.translateBy(x:70,y:0);c.scaleBy(x:spread,y:1);c.translateBy(x:-70,y:0)
            }
            if speciesIndex==14 {
                // A restrained closure wave: tips respond first; the soil anchor never moves.
                let fold=FinePlantMotion.closure(age:age,duration:reaction.duration)*relative*relative
                c.translateBy(x:70,y:0);c.scaleBy(x:1-0.12*fold,y:1);c.translateBy(x:-70,y:0)
            }
            sprites[0].draw(rect);c.restoreGState()
        }
        return true
    }
}
