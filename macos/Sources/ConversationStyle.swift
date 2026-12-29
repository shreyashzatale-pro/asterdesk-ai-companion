import Foundation

enum ConversationStyle:String,CaseIterable {
    case warm="Warm & friendly"
    case playful="Playful & charming"
    case focused="Focused & practical"
    var modelKey:String{
        switch self{case .warm:return "warm";case .playful:return "playful";case .focused:return "focused"}
    }
    static func fromModel(_ value:String?)->ConversationStyle?{
        guard let key=value?.trimmingCharacters(in:.whitespacesAndNewlines).lowercased() else{return nil}
        return allCases.first{$0.modelKey==key}
    }
    var instruction:String {
        switch self{
        case .warm:return "Use gentle warmth, relaxed conversational rhythm and occasional encouraging humor."
        case .playful:return "Use a soft, charming, lightly flirtatious style when the adult user welcomes it: playful teasing, occasional compliments, bashful smiles, and gentle humor. Keep it non-explicit, respectful, and optional. Never claim real romantic attachment, consciousness, needs, or exclusivity. Do not sexualize touch. When the user asks for practical or serious help, answer that normally."
        case .focused:return "Use concise, friendly but task-focused speech; skip teasing or personal compliments."
        }
    }
    var pitch:Float{self == .playful ? 1.018:1}
    var rate:Float{self == .focused ? 1.045:(self == .playful ? 0.965:1)}
    var volume:Float{self == .playful ? 0.92:1}
    func greeting(_ name:String)->String{
        switch self{
        case .playful:return "Hey! Nice to see you. What's on your mind?"
        case .warm:return "Hello. How can I help today?"
        case .focused:return "Hi. What shall we work on?"
        }
    }
    var compliment:String{
        switch self{
        case .playful:return "Oh, you're making me blush a little. That's sweet of you!"
        case .warm:return "That's very kind of you. Thank you!"
        case .focused:return "Thank you! How can I help?"
        }
    }
}

// No settings or persistent mode: infer the conversational tone every turn.
// The local language model can resolve ambiguous and multilingual requests in
// its existing reply, rather than running a separate classifier model.
enum AffectionCue:String { case affectionate,flustered }

struct StyleDecision {
    let style:ConversationStyle
    let strong:Bool
    var affection:AffectionCue?=nil
    static func route(_ text:String,previous:ConversationStyle = .warm,hasAttachment:Bool=false)->StyleDecision{
        let normalized=text.folding(options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"en_US_POSIX")).lowercased().replacingOccurrences(of:"’",with:"'")
        let words=Set(normalized.components(separatedBy:CharacterSet.alphanumerics.inverted).filter{!$0.isEmpty})
        func word(_ values:[String])->Bool{values.contains{words.contains($0)}}
        func phrase(_ values:[String])->Bool{values.contains{normalized.contains($0)}}
        // Urgent/safety-critical questions are calm and practical, never playful.
        if phrase(["emergency","chest pain","urgent help","medical advice","legal advice","bank account","sex education","sexual health","sexual safety","sexual attraction","safe sex","sexual consent","birth control","sexual abuse","sexual assault","sexual harassment"]) || word(["contraception","pregnancy","sti","hiv","condom","sex","consent","puberty","abuse","assault"]){
            return StyleDecision(style:.focused,strong:true)
        }
        // A clear first-person emotional disclosure takes priority over an unrelated
        // keyword such as "exam" or "coding" in the same sentence.
        if phrase(["i feel sad","i am sad","i'm sad","i am upset","i'm upset","i feel lonely","i am lonely","i'm lonely","i need support","please listen","not feeling well","i am worried","i'm worried","i am stressed","i feel anxious","i'm scared","don't flirt","do not flirt","stop flirting","don't be romantic","do not be romantic","stop being romantic","don't want you to be romantic","do not want you to be romantic","not romantic","no flirting","no romance","not interested","don't call me cute","do not call me cute","talk gently","be comforting","मुझे दुख","मन उदास","मला वाईट","मला दुःख","मला चिंता","నాకు బాధ","నాకు భయం"]){
            return StyleDecision(style:.warm,strong:true)
        }
        // A factual/practical request takes priority over an incidental compliment.
        if hasAttachment || phrase(["system settings","privacy settings","what is","how do i","how to","explain","define","meaning of","step by step","solve this","explain this","fix this","not flirting","be professional","be serious","serious answer","stop joking"]) ||
            word(["exam","study","coding","code","debug","error","program","formula","calculate","derivation","installation","install","macos","terminal","safari","chrome","whatsapp","storage","battery","permission","permissions","screen","screenshot","camera","document","report","math","physics","algorithm","java","python","swift","excel","pdf","notes","assignment","आवेदन","परीक्षा","अभ्यास","गणित","कोड","कंप्यूटर","సమాధానం","పరీక్ష","కోడ్"]) {
            return StyleDecision(style:.focused,strong:true)
        }
        // Emotional support and explicit discomfort override light teasing.
        if word(["sad","lonely","heartbroken","depressed","anxious","upset","worried","crying","grief","stressed","scared","दुखी","उदास","चिंता","బాధ","ఒంటరిగా"]) {
            return StyleDecision(style:.warm,strong:true)
        }
        // Only explicit, welcomed, non-graphic romantic cues get new expressive channels.
        if phrase(["you're sexy","you are sexy","you are attractive","you're attractive","you make me blush","flirt with me","flirt a little"]){
            return StyleDecision(style:.playful,strong:true,affection:.flustered)
        }
        if phrase(["i love you","i like you","you are lovely","you're lovely","talk romantically","be romantic","you're my crush","you are my crush"]){
            return StyleDecision(style:.playful,strong:true,affection:.affectionate)
        }
        if phrase(["talk playfully","be playful","flirt a little","flirt with me","tease me","you're cute","you are cute","you're pretty","you are beautiful","hey beautiful","tell me a joke","make me laugh","talk sweetly","तुम प्यारी","तू खूप गोड","నువ్వు చాలా cute"]) ||
            word(["flirty","playful","cute","beautiful","bashful","joke","teasing","charming","sweetheart"]) {
            return StyleDecision(style:.playful,strong:true)
        }
        // Greetings are warm; short follow-up requests can keep the previous tone.
        if phrase(["good morning","good night","good evening","how are you","thank you","namaste","नमस्ते","नमस्कार","నమస్కారం"]) ||
            word(["hello","hi","hey","thanks"]){
            return StyleDecision(style:.warm,strong:false)
        }
        if phrase(["continue","tell me more","what next","one more","again","next step","और बताओ","पुढे सांग","ఇంకా చెప్పు"]) || words.count<=3{
            return StyleDecision(style:previous,strong:false)
        }
        return StyleDecision(style:.warm,strong:false)
    }
    // A clear user request wins. Otherwise use only a validated enum from the model.
    func resolving(_ suggested:ConversationStyle?)->ConversationStyle{
        strong ? style:(suggested ?? style)
    }
}

// Narrow, deterministic audio commands. No generic command execution.
enum AudioIntent {
    case read,change(Float),raise,lower,mute,unmute
    static func parse(_ text:String)->AudioIntent?{
        let s=DesktopIntent.normalized(text).lowercased()
        switch s{
        case "system volume","what is the system volume":return .read
        case "raise system volume","volume up","turn volume up":return .raise
        case "lower system volume","volume down","turn volume down":return .lower
        case "mute system audio","mute mac","mute system":return .mute
        case "unmute system audio","unmute mac","unmute system":return .unmute
        default:break
        }
        for prefix in ["set system volume to ","set volume to "] where s.hasPrefix(prefix){
            var value=String(s.dropFirst(prefix.count)).trimmingCharacters(in:.whitespacesAndNewlines)
            if value.hasSuffix(" percent"){value=String(value.dropLast(8))}
            if value.hasSuffix("%"){value=String(value.dropLast())}
            guard let n=Int(value),n>=0,n<=100 else{return nil}
            return .change(Float(n)/100)
        }
        return nil
    }
}
