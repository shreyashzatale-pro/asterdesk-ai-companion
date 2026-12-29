import Foundation

// Approximate visual mouth cues from the current spoken word. No phoneme/audio
// alignment is available through AVSpeechSynthesizer's word-range callback.
struct SpeechMouth {
    let width:Double
    let opening:Double
    static let neutral=SpeechMouth(width:0.94,opening:0.47)
    // Word-range callback supplies a timing anchor. Transliteration gives approximate
    // mouth cues for multiple scripts; it is not true phoneme-level audio alignment.
    static func sequence(_ word:String)->[SpeechMouth]{
        let ascii=word.applyingTransform(.toLatin,reverse:false)?.folding(options:.diacriticInsensitive,locale:nil).lowercased() ?? word.lowercased()
        var shapes:[SpeechMouth]=[]
        for ch in ascii where ch.isLetter {
            if "mbp".contains(ch){shapes.append(SpeechMouth(width:0.90,opening:0.08))}
            else if "ouqw".contains(ch){shapes.append(SpeechMouth(width:0.66,opening:0.74))}
            else if "a".contains(ch){shapes.append(SpeechMouth(width:1.02,opening:0.93))}
            else if "eiy".contains(ch){shapes.append(SpeechMouth(width:1.16,opening:0.42))}
            else if "fv".contains(ch){shapes.append(SpeechMouth(width:1.08,opening:0.19))}
            else{shapes.append(SpeechMouth(width:0.94,opening:0.34))}
            if shapes.count>=14{break}
        }
        return shapes.isEmpty ? [neutral]:shapes
    }
    static func sample(_ cues:[SpeechMouth],progress:Double)->SpeechMouth {
        guard !cues.isEmpty else{return neutral}
        let x=max(0,min(1,progress))*Double(cues.count-1)
        let i=min(Int(x),cues.count-1),j=min(i+1,cues.count-1),f=x-Double(i)
        return SpeechMouth(width:MotionMath.mix(cues[i].width,cues[j].width,f),opening:MotionMath.mix(cues[i].opening,cues[j].opening,f))
    }
    static func shape(_ word:String)->SpeechMouth{
        let letters=word.filter{$0.isLetter}
        guard let first=letters.first else{return neutral}
        if "mbp".contains(first){return SpeechMouth(width:0.94,opening:0.22)}
        if letters.contains("o") || letters.contains("u"){return SpeechMouth(width:0.69,opening:0.78)}
        if letters.contains("a"){return SpeechMouth(width:1.03,opening:0.95)}
        if letters.contains("e") || letters.contains("i"){return SpeechMouth(width:1.18,opening:0.46)}
        return neutral
    }
}
enum MotionMath {
    static func smooth(_ v:Double)->Double{
        let x=max(0,min(1,v));return x*x*(3-2*x)
    }
    static func mix(_ a:Double,_ b:Double,_ w:Double)->Double{a+(b-a)*w}
    static func spring(_ old:Double,_ target:Double,_ dt:Double,rate:Double=10)->Double{
        mix(old,target,1-exp(-max(0,dt)*rate))
    }
}
