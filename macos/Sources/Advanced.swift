import AppKit
import SceneKit
import CoreGraphics
import ApplicationServices
import Foundation

enum Mood: String, CaseIterable {
    case calm, happy, excited, sad, crying, shy, affectionate, flustered, concerned, angry, surprised, thinking, sleepy, quiet
    var symbol: String {
        switch self {
        case .calm: return "✦"
        case .happy: return "♥"
        case .excited: return "✧"
        case .sad: return "…"
        case .crying: return "💧"
        case .shy, .affectionate, .flustered: return "♥"
        case .concerned: return "!"
        case .angry: return "✦"
        case .surprised: return "!"
        case .thinking: return "⋯"
        case .sleepy: return "zZ"
        case .quiet: return "♪"
        }
    }
    var tint: NSColor {
        switch self {
        case .happy, .excited: return NSColor.systemYellow
        case .shy, .affectionate, .flustered: return NSColor.systemPink
        case .sad, .crying: return NSColor.cyan
        case .concerned: return NSColor.systemOrange
        case .angry: return NSColor.systemRed
        case .surprised: return NSColor.systemOrange
        case .thinking: return NSColor.systemPurple
        case .sleepy, .quiet: return NSColor.systemIndigo
        case .calm: return NSColor.systemTeal
        }
    }
    static func infer(_ text: String) -> Mood {
        let s = text.lowercased()
        if s.hasPrefix("emotion "), let explicit = Mood(rawValue:String(s.dropFirst(8))) {return explicit}
        if s.contains("cry") || s.contains("tears") || s.contains("heartbroken") { return .crying }
        if s.contains("angry") || s.contains("furious") || s.contains("frustrat") { return .angry }
        if s.contains("sad") || s.contains("upset") || s.contains("sorry") || s.contains("fail") || s.contains("lonely") { return .sad }
        if s.contains("shy") || s.contains("blush") || s.contains("cute") || s.contains("beautiful") { return .shy }
        if s.contains("sleep") || s.contains("tired") || s.contains("good night") { return .sleepy }
        if s.contains("wow") || s.contains("amazing") || s.contains("excited") { return .excited }
        if s.contains("surpris") || s.contains("oh!") { return .surprised }
        if s.contains("thank") || s.contains("happy") || s.contains("great") || s.contains("congrat") || s.contains("hello") || s.contains("welcome") { return .happy }
        if s.contains("?") || s.contains("think") || s.contains("explain") || s.contains("solve") { return .thinking }
        return .calm
    }
}

struct CharacterProfile {
    let key: String
    let name: String
    let style: String
    let persona: String
    let hair: NSColor
    let accent: NSColor
    let eyes: NSColor
    let pitch: Float
    let hairLength: CGFloat
    let ears: Bool
    static let builtIn: [CharacterProfile] = [
        .init(key:"aster", name:"Aster", style:"Violet • warm guide", persona:"Warm, witty and encouraging, explains difficult things patiently.",
              hair:NSColor(calibratedRed:0.30,green:0.16,blue:0.49,alpha:1),
              accent:NSColor(calibratedRed:0.12,green:0.51,blue:0.54,alpha:1),
              eyes:NSColor(calibratedRed:0.18,green:0.75,blue:0.72,alpha:1),pitch:1.12,hairLength:1.35,ears:true),
        .init(key:"nova", name:"Nova", style:"Silver • strategist", persona:"Confident, curious, focused on strategy, planning and technology.",
              hair:NSColor(calibratedRed:0.66,green:0.77,blue:0.88,alpha:1),
              accent:NSColor(calibratedRed:0.28,green:0.35,blue:0.74,alpha:1),
              eyes:NSColor(calibratedRed:0.20,green:0.44,blue:0.94,alpha:1),pitch:1.03,hairLength:0.58,ears:false),
        .init(key:"mira", name:"Mira", style:"Copper • creative tutor", persona:"Playful, creative, empathetic, loves teaching with examples.",
              hair:NSColor(calibratedRed:0.68,green:0.22,blue:0.16,alpha:1),
              accent:NSColor(calibratedRed:0.54,green:0.12,blue:0.29,alpha:1),
              eyes:NSColor(calibratedRed:0.18,green:0.62,blue:0.35,alpha:1),pitch:1.17,hairLength:1.3,ears:false),
        .init(key:"lyra", name:"Lyra", style:"Midnight • analytical", persona:"Calm, analytical and precise, gives useful practical next steps.",
              hair:NSColor(calibratedRed:0.10,green:0.15,blue:0.25,alpha:1),
              accent:NSColor(calibratedRed:0.06,green:0.53,blue:0.56,alpha:1),
              eyes:NSColor(calibratedRed:0.68,green:0.34,blue:0.91,alpha:1),pitch:0.97,hairLength:1.45,ears:false)
    ]
    static var all: [CharacterProfile] {
        builtIn + (UserDefaults.standard.array(forKey:"customCharacters") as? [[String:String]] ?? []).compactMap { item in
            guard let key=item["key"],let name=item["name"],key.hasPrefix("custom-"),
                  let url=customArt(key),FileManager.default.fileExists(atPath:url.path) else {return nil}
            let base=builtIn[max(0,Int(item["palette"] ?? "0") ?? 0) % builtIn.count]
            return CharacterProfile(key:key,name:name,style:"Custom portrait",persona:"Friendly, thoughtful and helpful.",
                hair:base.hair,accent:base.accent,eyes:base.eyes,pitch:base.pitch,hairLength:base.hairLength,ears:false)
        }
    }
    static func customArt(_ key:String) -> URL? {
        guard key.range(of:"^custom-[A-Fa-f0-9-]{36}$",options:.regularExpression) != nil,
              let folder=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask).first else{return nil}
        return folder.appendingPathComponent("AsterDesk/Characters",isDirectory:true).appendingPathComponent(key+".png")
    }
    func artURL(_ kind:String?=nil) -> URL? {
        if key.hasPrefix("custom-") {return kind == nil ? Self.customArt(key):nil}
        return Bundle.main.url(forResource:key+(kind.map{"-"+$0} ?? ""),withExtension:"png")
    }
    static func selected(_ key: String?) -> CharacterProfile { all.first { $0.key == key } ?? builtIn[0] }
}

enum SkillMode: String, CaseIterable {
    case assistant = "Everyday"
    case study = "Study tutor"
    case coding = "Coding"
    case strategy = "Strategy"
    case creative = "Creative"
    case mac = "Mac assistant"
    case browsing = "Browsing assistant"
    var instruction: String {
        switch self {
        case .assistant: return "Be practical and conversational; answer directly, explain uncertainty."
        case .study: return "Teach step-by-step at the student's level. Give examples, practice questions, and concise exam-ready answers when requested."
        case .coding: return "Debug methodically, explain assumptions, provide working code and tests, flag destructive commands."
        case .strategy: return "Develop an actionable plan, compare options and tradeoffs, suggest next steps and checkpoints."
        case .creative: return "Brainstorm original creative work with distinct options, then refine the chosen idea."
        case .browsing: return "Help with browsing and evaluating sources; never pretend to see the current webpage unless the user explicitly provides its content."
        case .mac: return "Help with macOS and local apps. Explain app actions; request confirmation for anything that changes external state."
        }
    }
}

struct ModelAnswer {
    let reply: String
    let mood: Mood
    let action: [String:String]?
    var subtitle: String? = nil
    var language: String? = nil
    var pose: BodyPose? = nil
    var style: ConversationStyle? = nil
    static func hasStructuredReply(_ raw:String)->Bool{
        guard let first=raw.firstIndex(of:"{"),let last=raw.lastIndex(of:"}"),first<=last,
              let data=String(raw[first...last]).data(using:.utf8),
              let obj=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],
              let reply=obj["reply"] as? String else{return false}
        return !reply.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
    }
    static func decode(_ raw: String) -> ModelAnswer {
        // Models not supporting structured output still get a readable response.
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var candidate = clean
        if let first = clean.firstIndex(of: "{"), let last = clean.lastIndex(of: "}"), first <= last {
            candidate = String(clean[first...last])
        }
        if let d = candidate.data(using: .utf8),
           let obj = (try? JSONSerialization.jsonObject(with:d)) as? [String:Any],
           let reply = obj["reply"] as? String, !reply.isEmpty {
            let mood = Mood(rawValue:(obj["emotion"] as? String ?? "").lowercased()) ?? Mood.infer(reply)
            // Only the explicitly defined capability names can reach the action dispatcher.
            let a = obj["action"] as? [String:String]
            let allowed = ["open_app", "save_note", "show_running_apps"]
            let action = a.flatMap { allowed.contains($0["type"] ?? "") ? $0 : nil }
            return ModelAnswer(reply:reply,mood:mood,action:action,
                subtitle:(obj["subtitle"] as? String).flatMap{$0.isEmpty ? nil:$0},
                language:obj["language"] as? String,
                pose:(obj["pose"] as? String).flatMap{BodyPose(rawValue:$0.capitalized)},
                style:ConversationStyle.fromModel(obj["style"] as? String))
        }
        return ModelAnswer(reply:clean.isEmpty ? "I couldn't produce a response." : clean,mood:Mood.infer(clean),action:nil)
    }
}

// Scoped local capabilities. No general shell execution; no hidden screen capture.
struct MacCapabilities {
    static func runningApps() -> String {
        let names = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
            .compactMap { $0.localizedName }.sorted()
        return names.isEmpty ? "No regular applications found." : names.joined(separator:", ")
    }
    static func appCandidates(_ query: String) -> [URL] {
        let q = query.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
        guard !q.isEmpty, !q.contains("/"), q.count <= 120 else { return [] }
        let search = ["/Applications", "/System/Applications", "/System/Applications/Utilities", "/System/Library/CoreServices", NSHomeDirectory()+"/Applications"]
        var candidates = [URL]()
        for root in search {
            let u = URL(fileURLWithPath:root, isDirectory:true)
            if let items = try? FileManager.default.contentsOfDirectory(at:u, includingPropertiesForKeys:nil, options:.skipsHiddenFiles) {
                for i in items where i.pathExtension.lowercased() == "app" { candidates.append(i) }
            }
        }
        let exact = candidates.filter { $0.deletingPathExtension().lastPathComponent.lowercased() == q }
        if !exact.isEmpty { return exact }
        return candidates.filter { $0.deletingPathExtension().lastPathComponent.lowercased().contains(q) }
    }
    static func openApp(_ name: String) -> String {
        let candidates = appCandidates(name)
        guard !candidates.isEmpty else { return "I couldn't find that installed app. Try its exact Finder name." }
        guard candidates.count == 1 else {
            return "Several apps match. Try one exact name: " + candidates.map{$0.deletingPathExtension().lastPathComponent}.joined(separator:", ")
        }
        let app = candidates[0]
        NSWorkspace.shared.openApplication(at:app, configuration:NSWorkspace.OpenConfiguration(), completionHandler:nil)
        return "Requested macOS to open " + app.deletingPathExtension().lastPathComponent + "."
    }
    static func requestAccessibility() -> Bool {
        // Explicit user-invoked prompt; not called silently.
        let options = ["AXTrustedCheckOptionPrompt":true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
    static func selectedText(pid: pid_t) -> String? {
        guard AXIsProcessTrusted(), pid > 0, pid != ProcessInfo.processInfo.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app,kAXFocusedUIElementAttribute as CFString,&focused) == .success,
              let raw = focused, CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
        let element = raw as! AXUIElement
        var subrole: CFTypeRef?
        _ = AXUIElementCopyAttributeValue(element,kAXSubroleAttribute as CFString,&subrole)
        if let subrole = subrole as? String, subrole.lowercased().contains("secure") { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element,kAXSelectedTextAttribute as CFString,&value) == .success,
              let text = value as? String, !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }
}

private func vec(_ x: Double, _ y: Double, _ z: Double) -> SCNVector3 { SCNVector3Make(CGFloat(x),CGFloat(y),CGFloat(z)) }

// True, lightweight procedural 3D geometry with movable head, limb joints and facial nodes.
// This is a stylized chibi rig, not a rigged version of the full-detail 2D artwork.
final class AvatarSceneView: SCNView {
    private var figure=SCNNode()
    private var torso=SCNNode()
    private var pupilL=SCNNode(),pupilR=SCNNode()
    private var fingers:[SCNNode]=[],fingertips:[SCNNode]=[],thumbs:[SCNNode]=[],hairLocks:[SCNNode]=[],lipCurve:[SCNNode]=[]
    private var hairTips:[SCNNode]=[], clothPanels:[SCNNode]=[]
    private var hairSway:Double=0,clothSway:Double=0,handFlow:Double=0
    private var weights:[Mood:Double]=[.calm:1]
    private var lastUpdate:Double=0
    private var gaze:Double=0
    private var mouthOpening:Double=0.1
    private var sitBlend:Double=0
    private var strideWeight:Double=0
    var travelDirection:Double=1
    var travelProgress:Double?
    var gaitPhase:Double?
    var speechShape=SpeechMouth.neutral
    private var head=SCNNode()
    private var armL=SCNNode(), armR=SCNNode()
    private var legL=SCNNode(), legR=SCNNode()
    private var elbowL=SCNNode(), elbowR=SCNNode()
    private var kneeL=SCNNode(), kneeR=SCNNode()
    private var wristL=SCNNode(), wristR=SCNNode()
    private var ankleL=SCNNode(), ankleR=SCNNode()
    var bodyPose:BodyPose = .stand
    var walking=false
    var touch:SafeTouch?
    private var eyeL=SCNNode(), eyeR=SCNNode()
    private var browL=SCNNode(), browR=SCNNode()
    private var mouth=SCNNode()
    private var blushL=SCNNode(), blushR=SCNNode()
    private var tearL=SCNNode(), tearR=SCNNode()
    private var tail=SCNNode()
    var gestureUntil: Double=0
    private var currentProfile: CharacterProfile?
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    func touchZone(at point:NSPoint)->SafeTouch?{
        guard bounds.contains(point),!isHidden else{return nil}
        guard let hit=hitTest(point,options:nil).first else{return nil}
        var node:SCNNode?=hit.node
        while let current=node{
            switch current.name{
            case "touch-head":return .head
            case "touch-left-hand":return .leftHand
            case "touch-right-hand":return .rightHand
            case "touch-feet":return .feet
            default:node=current.parent
            }
        }
        return nil
    }

    init(profile:CharacterProfile) {
        super.init(frame:.zero,options:nil)
        backgroundColor = .clear
        wantsLayer = true
        layer?.isOpaque = false
        autoenablesDefaultLighting=false
        allowsCameraControl=false
        antialiasingMode = .multisampling2X
        preferredFramesPerSecond=24
        rendersContinuously=false
        isPlaying=false
        configure(profile)
    }
    required init?(coder:NSCoder) { fatalError("Use AvatarSceneView()") }
    private func material(_ color:NSColor, metal:CGFloat=0) -> SCNMaterial {
        let m=SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents=color
        m.roughness.contents=0.72
        m.metalness.contents=metal
        return m
    }
    private func node(_ geometry:SCNGeometry,_ material:SCNMaterial,_ p:SCNVector3,_ parent:SCNNode) -> SCNNode {
        geometry.materials=[material]
        let n=SCNNode(geometry:geometry); n.position=p; parent.addChildNode(n); return n
    }
    private func sphere(_ radius:CGFloat,_ material:SCNMaterial,_ p:SCNVector3,_ scale:SCNVector3,_ parent:SCNNode)->SCNNode {
        let g=SCNSphere(radius:radius); g.segmentCount=radius<0.09 ? 12:40
        let n=node(g,material,p,parent); n.scale=scale; return n
    }
    private func capsule(_ r:CGFloat,_ h:CGFloat,_ m:SCNMaterial,_ p:SCNVector3,_ parent:SCNNode)->SCNNode {
        let g=SCNCapsule(capRadius:r,height:h); g.radialSegmentCount=r<0.09 ? 10:16
        return node(g,m,p,parent)
    }
    private func joint(_ p:SCNVector3,_ parent:SCNNode)->SCNNode {
        let n=SCNNode(); n.position=p; parent.addChildNode(n); return n
    }
    private func light(_ type:SCNLight.LightType,_ color:NSColor,_ intensity:CGFloat,_ position:SCNVector3,_ root:SCNNode) {
        let n=SCNNode(); let l=SCNLight(); l.type=type; l.color=color; l.intensity=intensity
        n.light=l;n.position=position; n.look(at:vec(0,0.7,0)); root.addChildNode(n)
    }
    func configure(_ profile:CharacterProfile) {
        currentProfile=profile
        let world=SCNScene(); world.background.contents=NSColor.clear
        let root=world.rootNode
        let camera=SCNNode(); camera.camera=SCNCamera()
        camera.camera?.usesOrthographicProjection=true;camera.camera?.orthographicScale=5.5
        camera.camera?.zNear=0.1; camera.camera?.zFar=30
        camera.position=vec(0,0.6,8);camera.look(at:vec(0,0.6,0))
        root.addChildNode(camera)
        light(.ambient,NSColor(calibratedWhite:0.78,alpha:1),650,vec(0,0,0),root)
        light(.omni,.white,1200,vec(-3,5,5),root)
        light(.omni,NSColor(calibratedRed:0.70,green:0.79,blue:1,alpha:1),700,vec(4,1,3),root)

        figure=joint(vec(0,0,0),root)
        torso=joint(vec(0,0,0),figure)
        fingers=[];fingertips=[];thumbs=[];hairLocks=[];lipCurve=[];hairTips=[];clothPanels=[];hairSway=0;clothSway=0;handFlow=0
        weights=[.calm:1];lastUpdate=0;gaze=0;mouthOpening=0.1;sitBlend=0;strideWeight=0
        let skin=material(NSColor(calibratedRed:0.97,green:0.77,blue:0.65,alpha:1))
        let hair=material(profile.hair)
        hair.roughness.contents=0.46
        let hairAccent=material(profile.hair.blended(withFraction:0.16,of:.white) ?? profile.hair)
        hairAccent.roughness.contents=0.45
        hair.isDoubleSided=true;hairAccent.isDoubleSided=true
        let outfit=material(profile.accent)
        let cloth=material(profile.accent.blended(withFraction:0.10,of:.white) ?? profile.accent)
        cloth.isDoubleSided=true;cloth.roughness.contents=0.85
        let cream=material(NSColor(calibratedRed:0.96,green:0.94,blue:0.89,alpha:1))
        let dark=material(NSColor(calibratedRed:0.075,green:0.09,blue:0.16,alpha:1))
        let gold=material(NSColor(calibratedRed:0.94,green:0.70,blue:0.28,alpha:1),metal:0.25)
        let white=material(.white), iris=material(profile.eyes)
        let black=material(NSColor(calibratedWhite:0.055,alpha:1))
        let mouthMat=material(NSColor(calibratedRed:0.41,green:0.10,blue:0.18,alpha:1))
        let pink=material(NSColor(calibratedRed:1,green:0.42,blue:0.53,alpha:0.70))
        let blue=material(NSColor(calibratedRed:0.27,green:0.75,blue:1,alpha:0.88))
        // Torso, high-waisted seated skirt and cape.
        _=sphere(0.48,outfit,vec(0,0.35,0),vec(0.96,1.18,0.58),torso)
        _=sphere(0.40,cream,vec(0,0.55,0.18),vec(0.70,0.85,0.34),torso)
        _=capsule(0.18,0.43,skin,vec(0,0.96,0),torso)
        _=node(SCNCone(topRadius:0.36,bottomRadius:0.70,height:0.65),outfit,vec(0,-0.20,0),figure)
        for i in 0..<10 {
            let panel=joint(vec(0,0.125,0),figure)
            _=node(AvatarMesh.clothPanel(index:i,count:10),i.isMultiple(of:2) ? cloth:outfit,vec(0,0,0),panel)
            clothPanels.append(panel)
        }
        _=sphere(0.12,gold,vec(0,0.64,0.42),vec(1,1,0.4),torso)
        _=node(SCNBox(width:0.73,height:0.095,length:0.56,chamferRadius:0.03),dark,vec(0,0.03,0),figure)
        _=node(SCNBox(width:0.16,height:0.13,length:0.08,chamferRadius:0.02),gold,vec(0,0.03,0.31),figure)
        // Hierarchical shoulder, elbow, wrist, hip, knee, ankle joints.
        armL=joint(vec(-0.44,0.63,0),torso); armR=joint(vec(0.44,0.63,0),torso)
        elbowL=joint(vec(0,-0.50,0),armL);elbowR=joint(vec(0,-0.50,0),armR)
        wristL=joint(vec(0,-0.43,0),elbowL);wristR=joint(vec(0,-0.43,0),elbowR)
        wristL.name="touch-left-hand";wristR.name="touch-right-hand"
        for (arm,elbow,wrist) in [(armL,elbowL,wristL),(armR,elbowR,wristR)] {
            _=capsule(0.14,0.55,cream,vec(0,-0.24,0),arm)
            _=capsule(0.12,0.45,skin,vec(0,-0.21,0),elbow)
            _=node(SCNCylinder(radius:0.14,height:0.09),gold,vec(0,-0.34,0),elbow)
            _=sphere(0.15,skin,vec(0,-0.10,0),vec(0.84,1.10,0.66),wrist)
            // Four two-joint fingers and a thumb on each hand; stylized, not anatomical.
            for f in 0..<4 {
                let x=Double(f-1)*0.052-0.026
                let finger=joint(vec(x,-0.19,0.015),wrist)
                _=capsule(0.026,0.105,skin,vec(0,-0.041,0),finger)
                let tip=joint(vec(0,-0.079,0),finger)
                _=capsule(0.023,0.074,skin,vec(0,-0.030,0),tip)
                fingers.append(finger);fingertips.append(tip)
            }
            let thumb=joint(vec(0.10,-0.08,0.03),wrist)
            thumb.eulerAngles=vec(-0.13,0,-0.46);thumbs.append(thumb)
            _=capsule(0.037,0.125,skin,vec(0,-0.048,0),thumb)
        }
        legL=joint(vec(-0.27,-0.43,0.04),figure); legR=joint(vec(0.27,-0.43,0.04),figure)
        kneeL=joint(vec(0,-0.53,0),legL);kneeR=joint(vec(0,-0.53,0),legR)
        ankleL=joint(vec(0,-0.54,0),kneeL);ankleR=joint(vec(0,-0.54,0),kneeR)
        ankleL.name="touch-feet";ankleR.name="touch-feet"
        for (leg,knee,ankle) in [(legL,kneeL,ankleL),(legR,kneeR,ankleR)] {
            _=capsule(0.17,0.57,dark,vec(0,-0.23,0),leg)
            _=capsule(0.15,0.58,dark,vec(0,-0.25,0),knee)
            _=node(SCNCylinder(radius:0.17,height:0.08),gold,vec(0,-0.47,0),knee)
            _=sphere(0.22,outfit,vec(0,-0.10,0.12),vec(0.87,0.64,1.36),ankle)
        }
        // Oversized sculpted anime-chibi head, hair shell and layered locks.
        head=joint(vec(0,1.34,0),torso);head.name="touch-head"
        _=sphere(0.78,hair,vec(0,0.08,-0.13),vec(1.10,1.05,0.90),head)
        _=sphere(0.69,skin,vec(0,-0.03,0.09),vec(1.0,1.02,0.88),head)
        for side in [-1.0,1.0] {
            let lock=joint(vec(side*0.55,0.10,-0.14),head)
            let length=Double(profile.hairLength)
            _=node(AvatarMesh.hair(length:length*0.60,radius:0.25,curve:side*0.08),hair,vec(0,0,0),lock)
            let tip=joint(vec(side*0.06,-length*0.48,0.02),lock)
            _=node(AvatarMesh.hair(length:length*0.58,radius:0.18,curve:side*0.13),hair,vec(0,0,0),tip)
            for i in 0..<3 {
                _=node(AvatarMesh.hair(length:length*(0.72+Double(i)*0.08),radius:0.075,curve:side*0.11),i==1 ? hairAccent:hair,vec(side*Double(i-1)*0.10,0,0.14+Double(i)*0.028),lock)
            }
            hairTips.append(tip)
            lock.eulerAngles=vec(0,0,side*0.21);hairLocks.append(lock)
            _=sphere(0.18,skin,vec(side*0.65,-0.10,0.06),vec(0.65,0.93,0.65),head)
            _=sphere(0.055,gold,vec(side*0.68,-0.19,0.18),vec(0.85,1.2,0.85),head)
        }
        for i in 0..<5 {
            let x=Double(i-2)*0.19
            let bang=node(AvatarMesh.hair(length:0.50+0.06*Double(i%2),radius:0.14,curve:Double(i-2)*0.04),i%2==0 ? hair:hairAccent,vec(x,0.66,0.48),head)
            bang.eulerAngles=vec(0,0,Double(i-2)*(-0.12))
        }
        if profile.ears {
            for side in [-1.0,1.0] {
                let e=node(SCNCone(topRadius:0.03,bottomRadius:0.25,height:0.60),hair,vec(side*0.47,0.79,-0.05),head)
                e.eulerAngles=vec(0,0,side*(-0.32))
                let inner=node(SCNCone(topRadius:0.01,bottomRadius:0.12,height:0.36),pink,vec(side*0.48,0.84,0.12),head)
                inner.eulerAngles=e.eulerAngles
            }
        } else {
            let clip=node(SCNBox(width:0.23,height:0.09,length:0.07,chamferRadius:0.035),gold,vec(0.48,0.38,0.46),head)
            clip.eulerAngles=vec(0,0,-0.5)
        }
        eyeL=joint(vec(-0.28,0.015,0.635),head); eyeR=joint(vec(0.28,0.015,0.635),head)
        pupilL=joint(vec(0,0,0),eyeL);pupilR=joint(vec(0,0,0),eyeR)
        for (e,pupil) in [(eyeL,pupilL),(eyeR,pupilR)] {
            _=sphere(0.20,white,vec(0,0,0),vec(1.12,0.76,0.23),e)
            _=sphere(0.135,iris,vec(0,0,0.046),vec(0.88,1.0,0.30),pupil)
            _=sphere(0.087,black,vec(0,0,0.090),vec(0.74,1.04,0.33),pupil)
            _=sphere(0.038,white,vec(-0.032,0.046,0.116),vec(1,1,0.50),pupil)
        }
        browL=capsule(0.036,0.35,hair,vec(-0.28,0.23,0.655),head)
        browR=capsule(0.036,0.35,hair,vec(0.28,0.23,0.655),head)
        browL.eulerAngles=vec(0,0,Double.pi/2);browR.eulerAngles=vec(0,0,Double.pi/2)
        _=sphere(0.095,skin,vec(0,-0.15,0.688),vec(0.80,0.68,0.56),head)
        mouth=sphere(0.125,mouthMat,vec(0,-0.34,0.64),vec(0.95,0.22,0.22),head)
        for i in 0..<11{
            lipCurve.append(sphere(0.014,mouthMat,vec(Double(i-5)*0.023,-0.34,0.655),vec(1.05,0.8,0.5),head))
        }
        blushL=sphere(0.14,pink,vec(-0.43,-0.21,0.57),vec(1,0.40,0.14),head)
        blushR=sphere(0.14,pink,vec(0.43,-0.21,0.57),vec(1,0.40,0.14),head)
        tearL=sphere(0.095,blue,vec(-0.31,-0.16,0.68),vec(0.53,1.36,0.45),head)
        tearR=sphere(0.095,blue,vec(0.31,-0.16,0.68),vec(0.53,1.36,0.45),head)
        tail=joint(vec(0.34,-0.25,-0.24),figure)
        if profile.ears {
            let t=capsule(0.24,1.20,hair,vec(0.38,0.32,-0.10),tail);t.eulerAngles=vec(0,0,-0.82)
        }
        scene=world; pointOfView=camera; scene?.isPaused=false
        update(time:0,mood:.calm,talking:false,motion:false,look:0)
    }
    func setQuality(_ quality:RenderTier){
        antialiasingMode=quality == .ultra ? .multisampling4X:(quality == .balanced ? .multisampling2X:.none)
        preferredFramesPerSecond=Int(quality.fps)
    }
    func setActive(_ active:Bool) {
        isPlaying=active
        rendersContinuously=false
        scene?.isPaused = !active
    }
    func update(time t:Double,mood:Mood,talking:Bool,motion:Bool,look:Double) {
        guard scene != nil else{return}
        let dt=lastUpdate>0 && t>=lastUpdate ? min(0.2,t-lastUpdate):0.12
        lastUpdate=t
        let phase=motion ? t:0
        let breathe=motion ? sin(phase*1.65):0
        let drift=motion ? sin(phase*0.88+0.7):0
        // Independent continuous channels blend between expressions rather than snapping.
        for m in Mood.allCases {
            let target=m==mood ? 1.0:0.0
            weights[m]=motion ? MotionMath.spring(weights[m] ?? 0,target,dt,rate:7):target
        }
        func w(_ m:Mood)->Double{weights[m] ?? 0}
        let affectionate=w(.affectionate), flustered=w(.flustered)
        let delight=w(.happy)+w(.excited)*0.85+affectionate*0.62+flustered*0.25
        let sorrow=w(.sad)+w(.crying)
        let bashful=w(.shy)+flustered*0.90+affectionate*0.30
        let anger=w(.angry), surprise=w(.surprised), thought=w(.thinking)
        let concern=w(.concerned)
        let drowsy=w(.sleepy)+w(.quiet)*0.65
        let progress=travelProgress ?? 0
        let traveling=travelProgress != nil
        let traverse=traveling ? MotionMath.smooth(min(progress/0.12,(1-progress)/0.12)):0
        let moving=walking && motion
        strideWeight=MotionMath.spring(strideWeight,moving ? 1:0,dt,rate:12)
        let sitTarget=bodyPose == .sit ? 1-traverse:0
        sitBlend=motion ? MotionMath.spring(sitBlend,sitTarget,dt,rate:9):sitTarget
        let sit=sitBlend
        let step=motion ? (gaitPhase ?? phase*7.4):0
        let walk=strideWeight
        let swing=sin(step),leftLift=max(0,sin(step)),rightLift=max(0,-sin(step))
        let dance=bodyPose == .dance && motion ? 1.0:0
        let cheer=(bodyPose == .cheer && motion ? 1.0:0)+w(.excited)*0.35
        let stretch=bodyPose == .stretch ? 1.0:0
        let wave=bodyPose == .wave || touch == .rightHand ? 1.0:0
        let nod=bodyPose == .nod ? 1.0:0
        let bow=bodyPose == .bow ? 1.0:0
        let shrug=bodyPose == .shrug ? 1.0:0
        let clap=bodyPose == .clap ? 1.0:0
        let targetGesture=talking && motion ? (0.30+0.70*pow(max(0,sin(phase*2.1)),2)):0
        handFlow=motion ? MotionMath.spring(handFlow,targetGesture,dt,rate:7):0
        let speakingGesture=handFlow
        let gestureWeight=1-walk
        let happyNod=motion ? (delight*sin(phase*3.2)*0.035+affectionate*sin(phase*1.6)*0.025):0
        let sob=motion ? w(.crying)*sin(phase*6.2)*0.018:0
        let gazeTarget=look*0.62-bashful*0.25+thought*0.16+affectionate*0.10
        gaze=MotionMath.spring(gaze,gazeTarget,dt,rate:8)
        SCNTransaction.begin();SCNTransaction.animationDuration=0
        figure.position=vec(0,0.025*breathe+walk*abs(swing)*0.042+cheer*abs(sin(phase*4))*0.065,0)
        figure.eulerAngles=vec(0,walk*travelDirection*0.48+dance*sin(phase*3)*0.18,walk*sin(step)*0.024+dance*sin(phase*3)*0.08)
        torso.eulerAngles=vec(sorrow*0.13+bashful*0.045+bow*0.30+sob,walk * (-swing)*0.09+drift*0.014,dance*sin(phase*3)*0.075+bashful*drift*0.04)
        torso.scale=vec(1+0.008*breathe,1+0.009*breathe,1+0.008*breathe)
        let faceTilt = sorrow*0.17+bashful*0.12+thought*0.045+happyNod+concern*0.07
        let gestureTilt = nod*sin(phase*4.2)*0.16+bow*0.15+(touch == .head ? 0.08:0)
        head.eulerAngles=vec(faceTilt+gestureTilt,gaze*0.24+drift*0.025-anger*0.035,bashful*0.13+thought*0.09+drift*0.025)
        let inward = bashful*0.18 - anger*0.06 + shrug*0.48
        let raised = stretch*1.70 + cheer*1.45 + clap*0.35 + speakingGesture*0.16
        let leftDance = dance*(0.55+sin(phase*3)*0.28)
        let leftZ = (-0.27-inward-leftDance-raised)*gestureWeight
        let rightDance = dance*(0.55-sin(phase*3)*0.28)
        let rightZ = (0.27+inward+rightDance+raised+wave*1.48+concern*0.70)*gestureWeight
        // Shoulder/forearm gestures: slight inward curl for shyness, lowered head and
        // hand near face for sadness, open hands for joy and surprise.
        let armLForward = -0.09-bashful*0.58-sorrow*0.38-surprise*0.45
        let leftSpeech = clap*0.69+speakingGesture*0.34*(0.7+0.3*sin(phase*1.2))
        armL.eulerAngles=vec(walk*swing*0.42+gestureWeight*(armLForward-leftSpeech),-0.05*walk*swing,leftZ-walk*0.15)
        let armRForward = -0.09-bashful*0.36-surprise*0.55-concern*0.35
        let rightSpeech = clap*0.69+speakingGesture*0.36*(0.7-0.3*sin(phase*1.2))
        armR.eulerAngles=vec(-walk*swing*0.42+gestureWeight*(armRForward-rightSpeech),0.05*walk*swing,rightZ+walk*0.15)
        let clapOpen=clap*(0.5+0.5*sin(phase*7.5))
        let leftBend = bashful*0.43+sorrow*0.68+surprise*0.75
        let bothBend = shrug*0.52+clap*0.75
        let leftHandBend = speakingGesture*0.33+(touch == .leftHand ? 0.52:0)
        elbowL.eulerAngles=vec(-0.15-gestureWeight*(leftBend+bothBend+leftHandBend),0,gestureWeight*(bashful*0.35+clap*(0.28+0.30*clapOpen)))
        let rightBend = wave*0.65+bashful*0.54+surprise*0.52+concern*0.55
        elbowR.eulerAngles=vec(-0.15-gestureWeight*(rightBend+bothBend+speakingGesture*0.25),0,gestureWeight*(-bashful*0.35-clap*(0.28+0.30*clapOpen)))
        wristL.eulerAngles=vec(gestureWeight*(-0.07-shrug*0.18+bashful*0.1),gestureWeight*speakingGesture*0.16,gestureWeight*(dance*sin(phase*5)*0.22+surprise*0.16))
        wristR.eulerAngles=vec(gestureWeight*(-0.07-shrug*0.18+bashful*0.1),gestureWeight*(-speakingGesture*0.16),gestureWeight*(wave*sin(phase*8.4)*0.28-dance*sin(phase*5)*0.22))
        let curl=max(0,min(1,0.20+anger*0.46+bashful*0.30+sorrow*0.1-surprise*0.20-delight*0.13))
        for (i,finger) in fingers.enumerated(){
            let flex=curl*0.69+speakingGesture*0.06+(motion ? sin(phase*1.8+Double(i)*0.7)*0.046:0)
            finger.eulerAngles=vec(flex,0,Double(i%4-1)*0.034*(1-curl))
        }
        for tip in fingertips{tip.eulerAngles=vec(curl*0.42,0,0)}
        for thumb in thumbs{thumb.eulerAngles=vec(-0.13+curl*0.38,0,-0.46+curl*0.19)}
        let idleLeg=motion ? sin(phase*1.25)*0.065:0
        let hipL=MotionMath.mix(walk*(-swing*0.56)+dance*sin(phase*3)*0.18,-1.05+idleLeg,sit)
        let hipR=MotionMath.mix(walk*(swing*0.56)-dance*sin(phase*3)*0.18,-1.13-idleLeg*0.7,sit)
        legL.eulerAngles=vec(hipL,0,-0.06-walk*0.025)
        legR.eulerAngles=vec(hipR,0,0.06+walk*0.025)
        kneeL.eulerAngles=vec(MotionMath.mix(0.035+walk*leftLift*0.66,1.10-idleLeg,sit),0,0)
        kneeR.eulerAngles=vec(MotionMath.mix(0.035+walk*rightLift*0.66,1.16+idleLeg*0.7,sit),0,0)
        ankleL.eulerAngles=vec(walk*(-leftLift*0.30+max(0,-swing)*0.12)*(1-sit),0,0)
        ankleR.eulerAngles=vec(walk*(-rightLift*0.30+max(0,swing)*0.12)*(1-sit),0,0)
        let hairTarget=motion ? walk*sin(step-0.35)*0.16+drift*0.055+gaze*0.045:0
        hairSway=motion ? MotionMath.spring(hairSway,hairTarget,dt,rate:5):0
        let clothTarget=motion ? walk*sin(step-0.7)*0.08+drift*0.020:0
        clothSway=motion ? MotionMath.spring(clothSway,clothTarget,dt,rate:6):0
        for (i,panel) in clothPanels.enumerated(){
            let a=Double(i)*2*Double.pi/Double(max(1,clothPanels.count))
            panel.eulerAngles=vec(clothSway*cos(a)+sit*0.045*sin(a),0,clothSway*sin(a))
        }
        for (i,lock) in hairLocks.enumerated(){
            let side=i==0 ? -1.0:1.0
            lock.eulerAngles=vec(walk*0.12+hairSway*0.30,walk*swing*0.07,side*0.21+hairSway*0.54)
            if hairTips.indices.contains(i){hairTips[i].eulerAngles=vec(-hairSway*0.40,0,hairSway*0.66+side*0.055)}
        }
        tail.eulerAngles=vec(0,breathe*0.18+walk*swing*0.16,drift*0.1)
        // Smooth asymmetrical blink curve, lids and eye/gaze expression.
        let blinkPhase=phase.truncatingRemainder(dividingBy:4.6)
        let blink=motion && blinkPhase<0.23 ? pow(sin(Double.pi*blinkPhase/0.23),2):0
        let eyeOpen=max(0.12,min(1.22,1+surprise*0.20-anger*0.22-sorrow*0.14-bashful*0.22-drowsy*0.63-delight*0.10))
        let opened=max(0.055,eyeOpen*(1-blink*0.94))
        // Brief asymmetric wink during welcomed flustered/affectionate expressions.
        let winkPhase=(phase+0.75).truncatingRemainder(dividingBy:6.7)
        let winkEnvelope=motion && winkPhase<0.30 ? pow(sin(Double.pi*winkPhase/0.30),2):0
        let wink=min(1,flustered+affectionate*0.7)*winkEnvelope
        eyeL.scale=vec(1,max(0.055,opened*(1-wink*0.94)),1)
        eyeR.scale=vec(1,max(0.055,opened*(1-thought*0.10)),1)
        let gazeX=gaze*0.075
        let gazeY = -bashful*0.047-sorrow*0.03+thought*0.022+affectionate*0.012
        pupilL.position=vec(gazeX,gazeY,0);pupilR.position=vec(gazeX,gazeY,0)
        browL.position=vec(-0.28,0.23+surprise*0.065+sorrow*0.021-anger*0.028+concern*0.040,0.655)
        browR.position=vec(0.28,0.23+surprise*0.065+sorrow*0.021-anger*0.028+thought*0.025+concern*0.042,0.655)
        let slant=anger*0.36-sorrow*0.28+bashful*0.10-concern*0.14
        browL.eulerAngles=vec(0,0,Double.pi/2+slant);browR.eulerAngles=vec(0,0,Double.pi/2-slant+thought*0.13)
        let curve=delight*0.065+bashful*0.035-sorrow*0.052-anger*0.024+affectionate*0.022-concern*0.015
        let speakingOpen=talking ? speechShape.opening:0
        let o=MotionMath.spring(mouthOpening,talking ? speakingOpen:0.08+surprise*0.76+w(.crying)*0.24,dt,rate:16);mouthOpening=o
        mouth.scale=vec(talking ? speechShape.width:0.9+delight*0.16-surprise*0.25,max(0.09,o),0.25)
        mouth.position=vec(0,-0.345-sorrow*0.018,0.64)
        mouth.opacity=CGFloat(min(1,max(0,(o-0.12)*4)))
        // A genuine curved contour rather than only scaling an oval mouth.
        for (i,lip) in lipCurve.enumerated(){
            let x=Double(i-5)/5
            lip.position=vec(x*0.116*(1-surprise*0.25),-0.34+curve*x*x-sorrow*0.018,0.655)
            lip.opacity=CGFloat(max(0,1-o*1.3))
        }
        let blushIntensity=bashful*0.8+delight*0.35+flustered*0.16+affectionate*0.20
        let blush=CGFloat(min(0.90,blushIntensity))
        blushL.opacity=blush;blushR.opacity=blush
        let tears=CGFloat(w(.crying)*0.94)
        tearL.opacity=tears;tearR.opacity=tears
        let fall=motion ? (phase*0.68).truncatingRemainder(dividingBy:0.30):0
        tearL.position=vec(-0.31,-0.14-fall,0.68);tearR.position=vec(0.31,-0.14-fall,0.68)
        SCNTransaction.commit()
    }
}

// Apple's system-managed on-device model is an optional zero-extra-model-download path
// when Apple Intelligence is already installed. Older SDKs compile the fallback.
#if canImport(FoundationModels)
import FoundationModels
#endif
enum AppleLocalModel {
    static var available:Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability {return true}
        }
        #endif
        return false
    }
    static func generate(instructions:String,prompt:String) async throws->String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session=LanguageModelSession(instructions:instructions)
            let response=try await session.respond(to:prompt)
            return response.content
        }
        #endif
        throw NSError(domain:"AsterDesk.AppleModel",code:1,userInfo:[NSLocalizedDescriptionKey:"Apple Intelligence on-device model isn't available in this OS, SDK or configuration."])
    }
}
