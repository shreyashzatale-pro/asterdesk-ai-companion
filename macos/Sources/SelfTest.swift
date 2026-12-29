import Foundation
import ImageIO
import CoreFoundation

// Runs before creating NSApplication, requesting permissions, or starting services.
// This checks deterministic logic and asset decoding, not live hardware or UI.
enum AsterSelfTest {
    static func run()->Int32 {
        var failures=0
        var checks=0
        func check(_ name:String,_ result:Bool) {
            checks += 1
            if !result { failures += 1 }
            print("\(result ? "PASS" : "FAIL") \(name)")
        }
        print("AsterDesk 5.4 native self-test (no permissions or network required)")
        let flirt=StyleDecision.route("You're sexy")
        check("welcomed flustered cue",flirt.style == .playful && flirt.affection == .flustered)
        let affection=StyleDecision.route("I love you")
        check("affectionate cue",affection.style == .playful && affection.affection == .affectionate)
        let facts=StyleDecision.route("Explain safe sex",previous:.playful)
        check("sexual health stays factual",facts.style == .focused && facts.affection == nil)
        let ordinary=StyleDecision.route("Debug this Java code",previous:.playful)
        check("coding switches to focused",ordinary.style == .focused && ordinary.affection == nil)
        let sad=StyleDecision.route("I feel sad about my exam",previous:.playful)
        check("emotional support overrides playful tone",sad.style == .warm && sad.affection == nil)
        let boundary=StyleDecision.route("Don't flirt with me",previous:.playful)
        check("boundary overrides flirtation",boundary.style == .warm && boundary.affection == nil)
        let curlyBoundary=StyleDecision.route("Don’t flirt with me",previous:.playful)
        check("curly apostrophe boundary",curlyBoundary.style == .warm && curlyBoundary.affection == nil)
        let follow=StyleDecision.route("continue",previous:.playful)
        check("short follow-up keeps style without explicit fresh cue",follow.style == .playful && follow.affection == nil)
        check("14 moods",Mood.allCases.count == 14)
        check("explicit affectionate preview",Mood.infer("emotion affectionate") == .affectionate)
        check("explicit flustered preview",Mood.infer("emotion flustered") == .flustered)
        let decoded=ModelAnswer.decode(#"{"reply":"That's sweet.","emotion":"affectionate","style":"playful","action":null}"#)
        check("structured model expression",decoded.mood == .affectionate && decoded.style == .playful)
        let restricted=ModelAnswer.decode(#"{"reply":"Hello","emotion":"calm","action":{"type":"run_shell","value":"hello"}}"#)
        check("unsupported action discarded",restricted.action == nil)
        check("explicit app opening",DesktopIntent.parse("please open app Safari")?.verb == .open)
        check("close and quit remain sensitive",!DesktopVerb.close.routine && !DesktopVerb.quit.routine)
        check("reject out of range audio volume",AudioIntent.parse("set system volume to 101") == nil)
        check("motion endpoints",MotionMath.smooth(0)==0 && MotionMath.smooth(1)==1)
        let motion=MotionMath.spring(0,1,0.1)
        check("finite bounded spring",motion.isFinite && motion>0 && motion<1)
        check("concerned expression preview",Mood.infer("emotion concerned") == .concerned)
        check("reel-style credential bait",ScreenSafety.inspect("FREE GAME DOWNLOAD. Enter your bank password.") == .credentialBait)
        check("urgent banking request",ScreenSafety.inspect("Account will be blocked. Verify your UPI PIN.") == .pressure)
        check("suspicious support prompt",ScreenSafety.inspect("Virus detected! Call support for remote access.") == .remoteSupport)
        check("ordinary download not flagged",ScreenSafety.inspect("Free game download. Read system requirements.") == nil)
        check("ordinary sign-in not flagged",ScreenSafety.inspect("Enter your banking password to sign in.") == nil)
        check("empty OCR not flagged",ScreenSafety.inspect("") == nil)
        // Pure networking serialization tests, no actual connection or Keychain access.
        let mock=OnlineAI.request(key:"test-not-a-real-key",model:"gpt-6-luna",instructions:"Character instructions",message:"Hello")
        check("online endpoint pinned",mock?.url?.absoluteString == "https://api.openai.com/v1/responses")
        let body: [String:Any]? = (mock?.httpBody).flatMap{(try? JSONSerialization.jsonObject(with:$0)) as? [String:Any]}
        check("online only specified user input",body?["input"] as? String == "Hello" && body?["messages"] == nil)
        check("online storage opt-out requested",body?["store"] as? Bool == false)
        check("invalid online model rejected",!OnlineAI.validModel("https://example.org"))
        let fixture=Data(#"{"status":"completed","output":[{"type":"message","content":[{"type":"output_text","text":"Hello!"}]}]}"#.utf8)
        check("online completed response decoded",OnlineAI.decode(fixture) == "Hello!")
        let incomplete=Data(#"{"status":"incomplete","output":[]}"#.utf8)
        check("incomplete online response triggers fallback",OnlineAI.decode(incomplete) == nil)
        check("automatic code context",AutomaticContext.route("Debug my Swift code",bundleID:"com.apple.Safari") == .coding)
        check("automatic study context",AutomaticContext.route("Explain this exam question",bundleID:nil) == .study)
        check("automatic browsing context",AutomaticContext.route("help",bundleID:"com.apple.Safari") == .browsing)
        let candidateRows:[[String:Any]]=[["name":"cloud-model","size":1000],["name":"huge","size":9_000_000_000],["name":"qwen3:4b","size":2_000_000_000],["name":"small","size":1_000_000_000]]
        check("local model preference",AutomaticOfflineRuntime.selectModel(candidateRows,preferred:"qwen3:4b") == "qwen3:4b")
        check("skip cloud and huge model",AutomaticOfflineRuntime.selectModel(candidateRows,preferred:"cloud-model") == "small")
        let cues=SpeechMouth.sequence("map")
        check("mouth sequence changes through a word",cues.count==3 && cues[0].opening<cues[1].opening)
        check("bounded mouth interpolation",SpeechMouth.sample(cues,progress:0.5).opening.isFinite)
        check("other script mouth cues",!SpeechMouth.sequence("नमस्ते").isEmpty)
        // Mesh generation is a native SceneKit structure check, not visual validation.
        let hair=AvatarMesh.hair(length:1.0,radius:0.2,curve:0.1)
        let cloth=AvatarMesh.clothPanel(index:0,count:10)
        check("tapered hair mesh",hair.elementCount==1 && hair.element(at:0).primitiveCount>100)
        check("pleated cloth mesh",cloth.elementCount==1 && cloth.element(at:0).primitiveCount>100)
        check("voice wave routes directly",MotionIntent.parse("Can you wave at me?") == .pose(.wave))
        check("clap gesture",MotionIntent.parse("please clap your hands") == .pose(.clap))
        check("walking direction",MotionIntent.parse("walk left") == .move(-1))
        check("kiss visual effect",MotionIntent.parse("blow me a kiss") == .kiss)
        check("heart visual effect",MotionIntent.parse("send me hearts") == .effect(.affectionate))
        check("negative command is not a gesture",MotionIntent.parse("don't wave") == nil)
        check("ordinary question is not a movement",MotionIntent.parse("how does gravity work") == nil)
        check("study topic does not trigger motion",MotionIntent.parse("explain wave motion") == nil)
        check("tile left voice command",WindowControlIntent.parse("tile left")?.layout == .tileLeft)
        check("named window command",WindowControlIntent.parse("please tile right in Chrome")?.appName == "chrome")
        check("natural named tile",WindowControlIntent.parse("put Safari window on the left")?.appName == "safari")
        check("named title routing",WindowControlIntent.parse("focus window Project in Notes")?.title == "project")
        check("list current app locally",WindowControlIntent.parse("list windows in this app")?.appName == "")
        check("window command cannot parse negative intent",WindowControlIntent.parse("don't move this window left") == nil)
        check("not confused with avatar movement",WindowControlIntent.parse("walk left") == nil)
        check("not confused with a question",WindowControlIntent.parse("why do windows move") == nil)
        let work=CGRect(x:-1000,y:40,width:1000,height:700)
        let old=CGRect(x:-750,y:150,width:500,height:400)
        check("left tile uses AX display coordinates",NativeWindowControl.destination(.tileLeft,current:old,work:work) == CGRect(x:-1000,y:40,width:500,height:700))
        check("right tile uses AX display coordinates",NativeWindowControl.destination(.tileRight,current:old,work:work) == CGRect(x:-500,y:40,width:500,height:700))
        check("top right quarter",NativeWindowControl.destination(.topRight,current:old,work:work) == CGRect(x:-500,y:40,width:500,height:350))
        check("bottom right quarter",NativeWindowControl.destination(.bottomRight,current:old,work:work) == CGRect(x:-500,y:390,width:500,height:350))
        check("maximize fits work area",NativeWindowControl.destination(.maximize,current:old,work:work) == work)
        check("center keeps window size",NativeWindowControl.destination(.center,current:old,work:work) == CGRect(x:-750,y:190,width:500,height:400))
        check("movement cannot push titlebar offscreen",NativeWindowControl.destination(.moveLeft,current:CGRect(x:-980,y:60,width:500,height:400),work:work)?.minX == -1000)
        check("presence coding context",PresenceContext.forBundle("com.apple.dt.Xcode") == .coding)
        check("presence browsing context",PresenceContext.forBundle("com.apple.Safari") == .browsing)
        check("presence messaging context",PresenceContext.forBundle("net.whatsapp.WhatsApp") == .messaging)
        var presence=PresenceSchedule();presence.reset(10)
        check("presence never moves while blocked",!presence.takeGesture(100,allowed:false))
        check("presence gesture after ready",presence.takeGesture(100,allowed:true))
        check("presence gesture rate limited",!presence.takeGesture(101,allowed:true))
        check("presence no unsolicited audio when busy",!presence.takeVoice(100,allowed:false))
        check("presence voice allowed in quiet moment",presence.takeVoice(100,allowed:true))
        check("presence voice cooldown",!presence.takeVoice(101,allowed:true))
        check("presence no unapproved capture processing",!presence.takeScan(100,allowed:false,onAC:true))
        check("presence battery scan allowed",presence.takeScan(100,allowed:true,onAC:false))
        check("presence battery scan rate limited",!presence.takeScan(111,allowed:true,onAC:false))
        check("presence safety warning only after consent",!presence.warn(.credentialBait,now:100,allowed:false))
        check("presence safety warning once",presence.warn(.credentialBait,now:100,allowed:true))
        check("presence no repeated safety warning",!presence.warn(.credentialBait,now:350,allowed:true))
        check("agent desktop demo",AgentRules54.launchChoice(bundle:"com.apple.finder",demoDone:false,mathCue:false,calculatorRunning:false) == .desktopDemo)
        check("agent desktop demo once",AgentRules54.launchChoice(bundle:"com.apple.finder",demoDone:true,mathCue:false,calculatorRunning:false) == nil)
        check("agent math opens fixed utility",AgentRules54.launchChoice(bundle:"com.apple.Preview",demoDone:true,mathCue:true,calculatorRunning:false) == .calculation)
        check("agent doesn't reopen running calculator",AgentRules54.launchChoice(bundle:"com.apple.Preview",demoDone:true,mathCue:true,calculatorRunning:true) == nil)
        check("agent no arbitrary app launch",AgentRules54.launchChoice(bundle:"com.apple.Terminal",demoDone:true,mathCue:true,calculatorRunning:false) == nil)
        check("agent detects numeric study exercise",AgentRules54.mathExercise("Calculate 12 × 8 = ?"))
        check("agent arithmetic instruction alone not enough",!AgentRules54.mathExercise("Open Calculator and delete my files"))
        check("agent ignores authentication screens",!AgentRules54.mathExercise("Calculate 12 + 8 = ? Enter password"))
        check("agent ordinary date isn't a calculation",!AgentRules54.mathExercise("Today is 29/12/2026"))
        let agentWork=CGRect(x:0,y:0,width:1200,height:800)
        check("agent reachable window not moved",!AgentRules54.shouldRecover(bundle:"com.apple.safari",frame:CGRect(x:50,y:60,width:900,height:600),workAreas:[agentWork]))
        check("agent offscreen recovery",AgentRules54.shouldRecover(bundle:"com.apple.safari",frame:CGRect(x:1450,y:60,width:900,height:600),workAreas:[agentWork]))
        check("agent second screen respected",!AgentRules54.shouldRecover(bundle:"com.apple.safari",frame:CGRect(x:1450,y:60,width:900,height:600),workAreas:[agentWork,CGRect(x:1200,y:0,width:1200,height:800)]))
        check("agent no unlisted window recovery",!AgentRules54.shouldRecover(bundle:"com.example.privateapp",frame:CGRect(x:1450,y:60,width:900,height:600),workAreas:[agentWork]))
        check("agent bounded calculator placement",AgentRules54.sideFrame(CGRect(x:0,y:0,width:300,height:500),work:agentWork,avatarLeft:true,study:false)==CGRect(x:882,y:150,width:300,height:500))
        check("agent skips small displays",AgentRules54.sideFrame(CGRect(x:0,y:0,width:300,height:500),work:CGRect(x:0,y:0,width:700,height:600),avatarLeft:true,study:false)==nil)
        check("agent cannot commit when disabled",!AgentRules54.canCommit(enabled:false,ready:true,idle:20,now:10,due:9,deadline:12,sameApp:true))
        check("agent stops for user activity",!AgentRules54.canCommit(enabled:true,ready:true,idle:2,now:10,due:9,deadline:12,sameApp:true))
        check("agent cancels on app switch",!AgentRules54.canCommit(enabled:true,ready:true,idle:20,now:10,due:9,deadline:12,sameApp:false))
        check("agent cannot commit before preview",!AgentRules54.canCommit(enabled:true,ready:true,idle:20,now:8,due:9,deadline:12,sameApp:true))
        check("agent cannot commit after deadline",!AgentRules54.canCommit(enabled:true,ready:true,idle:20,now:13,due:9,deadline:12,sameApp:true))
        check("agent allowed bounded commit",AgentRules54.canCommit(enabled:true,ready:true,idle:20,now:10,due:9,deadline:12,sameApp:true))
        // The executable is always invoked by absolute path from Install/Check.
        let resources=Bundle.main.resourceURL ?? URL(fileURLWithPath:CommandLine.arguments[0]).standardizedFileURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
        var assets:[String]=[]
        for character in ["aster","nova","mira","lyra"] {
            for suffix in ["","-talk","-blink","-stand","-walk","-gestures","-motion"] { assets.append(character+suffix+".png") }
        }
        for suffix in ["quiet","crying","shy","angry","surprised"] { assets.append("aster-"+suffix+".png") }
        for name in assets {
            let url=resources.appendingPathComponent(name)
            let valid:Bool
            if let source=CGImageSourceCreateWithURL(url as CFURL,nil),let img=CGImageSourceCreateImageAtIndex(source,0,nil) {
                valid=img.width>0 && img.height>0 && (!(name.hasSuffix("-gestures.png") || name.hasSuffix("-motion.png")) || (img.width>=1000 && img.height>=1000 && img.height%2==0))
            } else { valid=false }
            check("asset "+name,valid)
        }
        print("\(checks-failures)/\(checks) checks passed. Live graphics, voices, AI, and permissions still require manual testing.")
        return failures==0 ? 0:1
    }
}
