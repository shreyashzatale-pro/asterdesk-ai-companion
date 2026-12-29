import AppKit
import AVFoundation
import Vision
import NaturalLanguage
import Foundation
import CoreImage
import Speech

// Only voluntary, non-intimate interaction zones. No reaction to torso/pelvis.
enum SafeTouch: String, Equatable {
    case head, leftHand, rightHand, feet
    static func at(_ point: NSPoint, rect: NSRect) -> SafeTouch? {
        guard rect.contains(point), rect.width > 0, rect.height > 0 else { return nil }
        let x = (point.x-rect.minX)/rect.width
        let y = (point.y-rect.minY)/rect.height
        if y < 0.29 && x > 0.23 && x < 0.77 { return .head }
        if y >= 0.39 && y < 0.71 && x > 0.10 && x < 0.30 { return .leftHand }
        if y >= 0.39 && y < 0.71 && x > 0.70 && x < 0.90 { return .rightHand }
        if y > 0.78 && x > 0.25 && x < 0.75 { return .feet }
        return nil
    }
}

enum BodyPose: String, CaseIterable {
    case sit = "Sit", stand = "Stand", wave = "Wave", dance = "Dance", stretch = "Stretch", cheer = "Cheer", nod = "Nod", bow = "Bow", shrug = "Shrug", clap = "Clap"
}

// A local, low-frequency camera cue. Only an explicitly requested still can be saved.
// The lip landmark heuristic describes a visible shape, never a person's feelings.
struct FaceCue {
    let present: Bool
    let horizontal: Double
    let smileLike: Bool
}
final class FaceCueCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let queue = DispatchQueue(label:"com.shreyash.asterdesk.camera",qos:.utility)
    private var session: AVCaptureSession?
    private var handler: ((FaceCue)->Void)?
    private var lastFrame: TimeInterval = 0
    private var smileCount=0
    private var pendingStill:((CGImage?)->Void)?
    private var stillID=UUID()
    private lazy var stillContext=CIContext()
    func start(onCue: @escaping (FaceCue)->Void, completion: @escaping (Bool,String)->Void) {
        queue.async {
            self.endOnQueue()
            guard AVCaptureDevice.authorizationStatus(for:.video) == .authorized,
                  let device=AVCaptureDevice.default(for:.video),
                  let input=try? AVCaptureDeviceInput(device:device) else {
                DispatchQueue.main.async { completion(false,"Camera unavailable or permission not granted.") };return
            }
            let capture=AVCaptureSession()
            capture.beginConfiguration()
            if capture.canSetSessionPreset(.vga640x480) { capture.sessionPreset = .vga640x480 }
            let output=AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames=true
            guard capture.canAddInput(input), capture.canAddOutput(output) else {
                capture.commitConfiguration()
                DispatchQueue.main.async { completion(false,"Camera configuration unavailable.") };return
            }
            capture.addInput(input);capture.addOutput(output)
            output.setSampleBufferDelegate(self,queue:self.queue)
            capture.commitConfiguration()
            self.handler=onCue;self.session=capture
            self.lastFrame=0;self.smileCount=0
            capture.startRunning()
            let running=capture.isRunning
            if !running { self.endOnQueue() }
            DispatchQueue.main.async { completion(running,running ? "Camera on • local visual cues only.":"Camera could not start.") }
        }
    }
    private func endOnQueue() {
        handler=nil;stillID=UUID()
        if let callback=pendingStill{pendingStill=nil;DispatchQueue.main.async{callback(nil)}}
        session?.stopRunning()
        session=nil;smileCount=0
    }
    func stop() { queue.async { self.endOnQueue() } }
    func requestStill(_ completion:@escaping (CGImage?)->Void){
        queue.async{
            guard self.session?.isRunning==true,self.pendingStill==nil else{DispatchQueue.main.async{completion(nil)};return}
            let id=UUID();self.stillID=id;self.pendingStill=completion
            self.queue.asyncAfter(deadline:.now()+5){[weak self] in
                guard let self=self,self.stillID==id,let callback=self.pendingStill else{return}
                self.pendingStill=nil;DispatchQueue.main.async{callback(nil)}
            }
        }
    }
    func captureOutput(_ output: AVCaptureOutput,didOutput sampleBuffer: CMSampleBuffer,from connection: AVCaptureConnection) {
        guard handler != nil else{return}
        guard let buffer=CMSampleBufferGetImageBuffer(sampleBuffer) else{return}
        if let callback=pendingStill{
            pendingStill=nil
            let input=CIImage(cvPixelBuffer:buffer)
            let image=stillContext.createCGImage(input,from:input.extent)
            DispatchQueue.main.async{callback(image)}
        }
        let now=ProcessInfo.processInfo.systemUptime
        guard now-lastFrame >= 1.2 else{return}
        lastFrame=now
        let request=VNDetectFaceLandmarksRequest()
        do { try VNImageRequestHandler(cvPixelBuffer:buffer,options:[:]).perform([request]) } catch {return}
        // React only if exactly one face is detected; do not identify anyone.
        guard let faces=request.results,faces.count==1,let face=faces.first else{
            smileCount=0;emit(FaceCue(present:false,horizontal:0,smileLike:false));return
        }
        var smileLike=false
        if let points=face.landmarks?.outerLips?.normalizedPoints,points.count>=6 {
            let xs=points.map{$0.x},ys=points.map{$0.y}
            let w=(xs.max() ?? 0)-(xs.min() ?? 0),h=(ys.max() ?? 0)-(ys.min() ?? 0)
            let left=points.min{$0.x<$1.x},right=points.max{$0.x<$1.x}
            let center=ys.reduce(0,+)/CGFloat(points.count)
            if let l=left,let r=right,w>0.10,h>0.025 {
                smileLike = w/h>2.5 && (l.y+r.y)/2>center+h*0.04
            }
        }
        smileCount=smileLike ? min(3,smileCount+1):0
        emit(FaceCue(present:true,horizontal:Double(max(-1,min(1,(face.boundingBox.midX-0.5)*2))),smileLike:smileCount>=2))
    }
    private func emit(_ cue: FaceCue) {
        guard let h=handler else{return}
        DispatchQueue.main.async { h(cue) }
    }
}

struct VoiceLanguage {
    static func likelyListenLocale(_ text:String,current:String)->String? {
        guard text.count>=5 else{return nil}
        let recognizer=NLLanguageRecognizer();recognizer.processString(text)
        guard let guess=recognizer.languageHypotheses(withMaximum:1).first,guess.value>=0.76 else{return nil}
        let language=guess.key.rawValue.lowercased().split(separator:"-").first.map(String.init) ?? ""
        if current.lowercased().split(separator:"-").first.map(String.init)==language{return nil}
        let preferred=["hi":"hi-IN","mr":"mr-IN","te":"te-IN","en":"en-IN","ta":"ta-IN","bn":"bn-IN","gu":"gu-IN","ja":"ja-JP","ko":"ko-KR","fr":"fr-FR","de":"de-DE","es":"es-ES"]
        let available=SFSpeechRecognizer.supportedLocales().filter{$0.identifier.lowercased().replacingOccurrences(of:"_",with:"-").split(separator:"-").first.map(String.init)==language}
        let ordered=available.sorted{a,b in
            let p=preferred[language] ?? ""
            let aa=a.identifier.replacingOccurrences(of:"_",with:"-")==p,bb=b.identifier.replacingOccurrences(of:"_",with:"-")==p
            if aa != bb{return aa};return a.identifier<b.identifier
        }
        for locale in ordered {
            if let recognizer=SFSpeechRecognizer(locale:locale),recognizer.supportsOnDeviceRecognition{return locale.identifier}
        }
        return nil
    }
    static func code(_ text:String, suggested:String?=nil) -> String {
        // Model language hints are validated against installed speech voices.
        if let raw=suggested?.trimmingCharacters(in:.whitespacesAndNewlines),!raw.isEmpty {
            let normal=raw.replacingOccurrences(of:"_",with:"-")
            if normal.range(of:"^[a-zA-Z]{2,3}(-[a-zA-Z]{2,8}){0,2}$",options:.regularExpression) != nil {
                return normal
            }
        }
        let recognizer=NLLanguageRecognizer();recognizer.processString(text)
        return recognizer.dominantLanguage?.rawValue ?? "en"
    }
    static func clearSpeechText(_ text:String)->String {
        var spoken=text.replacingOccurrences(of:#"(?s)```.*?```"#,with:" The code is in the written response. ",options:.regularExpression)
        spoken=spoken.replacingOccurrences(of:#"\[([^\]]+)\]\(https?://[^)]+\)"#,with:"$1",options:.regularExpression)
        spoken=spoken.replacingOccurrences(of:#"https?://[^\s]+"#,with:" the link ",options:.regularExpression)
        spoken=spoken.replacingOccurrences(of:#"(?m)^[ \t]*#{1,6}[ \t]+"#,with:"",options:.regularExpression)
        spoken=spoken.replacingOccurrences(of:#"(?m)^[ \t]*[-*][ \t]+"#,with:" ",options:.regularExpression)
        spoken=spoken.replacingOccurrences(of:"**",with:"").replacingOccurrences(of:"__",with:"").replacingOccurrences(of:"`",with:"")
        return spoken.trimmingCharacters(in:.whitespacesAndNewlines)
    }
    static func voice(_ lang:String,preferred:String?,character:String) -> AVSpeechSynthesisVoice? {
        let base=lang.split(separator:"-").first.map(String.init)?.lowercased() ?? "en"
        if let id=preferred,let v=AVSpeechSynthesisVoice(identifier:id),
           v.language.lowercased().split(separator:"-").first.map(String.init)==base {return v}
        let options=AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().split(separator:"-").first.map(String.init)==base
        }
        // Prefer installed female voices and high quality, then exact locale; choose
        // different voices across characters when equally suitable voices exist.
        let female=options.filter{$0.gender == .female}
        let pool=female.isEmpty ? options:female
        let sorted=pool.sorted { a,b in
            if a.quality.rawValue != b.quality.rawValue { return a.quality.rawValue>b.quality.rawValue }
            let target=lang.contains("-") ? lang : (base=="en" ? "en-US" : lang)
            let am=a.language.caseInsensitiveCompare(target) == .orderedSame
            let bm=b.language.caseInsensitiveCompare(target) == .orderedSame
            if am != bm {return am}
            return a.name<b.name
        }
        guard let best=sorted.first else{return AVSpeechSynthesisVoice(language:lang)}
        let bestQuality=sorted.filter{$0.quality.rawValue==best.quality.rawValue}
        let sameAccent=bestQuality.filter{$0.language==best.language}
        let peers=sameAccent.isEmpty ? bestQuality:sameAccent
        let index=["aster":0,"nova":1,"mira":2,"lyra":3][character] ?? 0
        return peers[index % peers.count]
    }
}
