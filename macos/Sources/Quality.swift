import Foundation
import AppKit

enum QualityChoice: String, CaseIterable {
    case automatic="Automatic (AC Ultra)"
    case balanced="Balanced"
    case ultra="Ultra"
}
enum RenderTier: String {
    case balanced="Balanced"
    case ultra="Ultra"
    case cooling="Cooling"
    var fps:Double {switch self{case .ultra:return 48;case .balanced:return 24;case .cooling:return 10}}
    var idleFps:Double {switch self{case .ultra:return 20;case .balanced:return 12;case .cooling:return 5}}
}
struct AdaptiveQuality {
    static var isHot: Bool {
        let t=ProcessInfo.processInfo.thermalState
        return t == .serious || t == .critical
    }
    static var thermalLabel:String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal:return "Normal"
        case .fair:return "Warm"
        case .serious:return "High"
        case .critical:return "Critical"
        @unknown default:return "Unknown"
        }
    }
    static var onAC:Bool {aster_on_ac_power() != 0}
    static func tier(_ pref:QualityChoice)->RenderTier{
        if isHot{return .cooling}
        if ProcessInfo.processInfo.isLowPowerModeEnabled{return .balanced}
        if pref == .balanced{return .balanced}
        if pref == .ultra{return .ultra}
        return onAC ? .ultra:.balanced
    }
}

// Deterministic bounded numeric arithmetic; no shell, JS, or general expression evaluation.
// Explicit "calc" / "calculate" accepts decimal numbers, parentheses, + - * / only.
struct ExactArithmetic {
    enum CalcError:Error{case invalid,divisionByZero,tooBig}
    private var chars:[Character]
    private var index=0
    private var depth=0
    init(_ s:String){chars=Array(s.filter{!$0.isWhitespace})}
    mutating func calculate()throws->Decimal{
        guard !chars.isEmpty && chars.count<=180 else{throw CalcError.invalid}
        let result=try expression()
        guard index==chars.count,!result.isNaN else{throw CalcError.invalid}
        return result
    }
    private mutating func expression()throws->Decimal{
        var value=try term()
        while index<chars.count,chars[index]=="+" || chars[index]=="-" {
            let op=chars[index];index+=1
            let next=try term()
            value=op=="+" ? value+next:value-next
            guard !value.isNaN else{throw CalcError.tooBig}
        }
        return value
    }
    private mutating func term()throws->Decimal{
        var value=try factor()
        while index<chars.count,chars[index]=="*" || chars[index]=="/" || chars[index]=="×" || chars[index]=="÷" {
            let op=chars[index];index+=1
            let next=try factor()
            if op=="/" || op=="÷" {guard next != 0 else{throw CalcError.divisionByZero};value=value/next}
            else{value=value*next}
            guard !value.isNaN else{throw CalcError.tooBig}
        }
        return value
    }
    private mutating func factor()throws->Decimal{
        depth+=1;defer{depth-=1}
        guard depth<=24,index<chars.count else{throw CalcError.invalid}
        if chars[index]=="-"{index+=1;return -(try factor())}
        if chars[index]=="+"{index+=1;return try factor()}
        if chars[index]=="("{
            index+=1;let value=try expression()
            guard index<chars.count,chars[index]==")" else{throw CalcError.invalid}
            index+=1;return value
        }
        let start=index
        while index<chars.count,("0123456789.".contains(chars[index])){index+=1}
        guard index>start,index-start<=35 else{throw CalcError.invalid}
        let raw=String(chars[start..<index])
        guard raw.filter({$0=="."}).count<=1,raw.contains(where:{"0123456789".contains($0)}),
              let number=Decimal(string:raw,locale:Locale(identifier:"en_US_POSIX")) else{throw CalcError.invalid}
        return number
    }
    static func answer(_ input:String)->String?{
        let low=input.lowercased()
        let prefix=low.hasPrefix("calculate ") ? 10:(low.hasPrefix("calc ") ? 5:0)
        guard prefix>0 else{return nil}
        let raw=String(input.dropFirst(prefix))
        var parser=ExactArithmetic(raw)
        do{let n=try parser.calculate();return raw+" = "+NSDecimalNumber(decimal:n).stringValue+" (local decimal calculation)."}
        catch CalcError.divisionByZero{return "Division by zero is undefined."}
        catch{return "Use a numeric expression with +, -, *, / and parentheses, for example calc (45+15)*2."}
    }
}

struct AvatarTravel {
    let start:NSPoint
    let destination:NSPoint
    let begun:Double
    let duration:Double
    func progress(_ now:Double)->Double {max(0,min(1,(now-begun)/duration))}
    func gaitPhase(_ now:Double)->Double{
        let p=progress(now)
        let u=MotionMath.smooth(max(0,min(1,(p-0.12)/0.76)))
        let distance=Double(hypot(destination.x-start.x,destination.y-start.y))
        // One complete left/right pair per roughly 88 desktop points, bounded for long travel.
        let cycles=max(1,min(14,(distance/88).rounded()))
        return u*cycles*2*Double.pi
    }
    func position(_ now:Double)->NSPoint {
        let p=progress(now)
        // Smooth rise, traverse, then settle.
        let u=max(0,min(1,(p-0.12)/0.76))
        let t=u*u*(3-2*u)
        return NSPoint(x:start.x+(destination.x-start.x)*CGFloat(t),y:start.y+(destination.y-start.y)*CGFloat(t))
    }
}
