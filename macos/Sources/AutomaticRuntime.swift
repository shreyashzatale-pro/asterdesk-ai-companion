import Foundation

// Automatic context uses only the user's message and the foreground application's
// broad category. It does not read windows, files, titles, browser URLs or history.
enum AutomaticContext {
    static func route(_ text:String,bundleID:String?)->SkillMode {
        let t=text.lowercased()
        let words=Set(t.components(separatedBy:CharacterSet.alphanumerics.inverted))
        func has(_ keys:[String])->Bool{keys.contains{words.contains($0)}}
        if has(["code","coding","debug","swift","python","java","javascript","program","compiler","algorithm","git","api"]){return .coding}
        if has(["exam","study","syllabus","marks","homework","semester","derivation","physics","math","theorem"]){return .study}
        if has(["macos","macbook","terminal","finder","battery","storage","permission","accessibility"]){return .mac}
        if has(["browse","browser","website","webpage","search","safari","chrome"]){return .browsing}
        if has(["story","poem","draw","design","creative"]){return .creative}
        if has(["plan","strategy","compare","roadmap"]){return .strategy}
        if StyleDecision.route(text).style == .warm && StyleDecision.route(text).strong{return .assistant}
        let app=(bundleID ?? "").lowercased()
        if app.contains("xcode") || app.contains("vscode") || app.contains("visualstudiocode") || app.contains("jetbrains") || app.contains("cursor"){return .coding}
        if app=="com.apple.safari" || app.contains("chrome") || app.contains("firefox") || app.contains("brave") || app.contains("edge"){return .browsing}
        if app=="com.apple.preview" || app.contains("ibooks") || app.contains("books"){return .study}
        return .assistant
    }
}

// Start only a locally installed Ollama executable when a user asks a question.
// A server started by this app is stopped on sleep/quit; external servers are untouched.
final class AutomaticOfflineRuntime {
    private var process:Process?
    static func installedExecutable()->URL? {
        let paths=["/opt/homebrew/bin/ollama","/usr/local/bin/ollama","/Applications/Ollama.app/Contents/Resources/ollama",NSHomeDirectory()+"/Applications/Ollama.app/Contents/Resources/ollama"]
        guard let path=paths.first(where:{FileManager.default.isExecutableFile(atPath:$0)}) else{return nil}
        return URL(fileURLWithPath:path)
    }
    static func selectModel(_ rows:[[String:Any]],preferred:String)->String? {
        let candidates=rows.compactMap{row -> (String,Int64)? in
            guard let name=row["name"] as? String,let size=(row["size"] as? NSNumber)?.int64Value,
                  size>0,size<=6_000_000_000,!name.lowercased().contains("cloud"),!name.contains("/") else{return nil}
            return(name,size)
        }
        if candidates.contains(where:{$0.0==preferred}){return preferred}
        return candidates.sorted{$0.1 == $1.1 ? $0.0<$1.0 : $0.1<$1.1}.first?.0
    }
    func prepare(session:URLSession,preferred:String,active:@escaping()->Bool,completion:@escaping(String?)->Void){
        func check(_ attempt:Int){
            guard active() else{return}
            var request=URLRequest(url:URL(string:"http://127.0.0.1:11434/api/tags")!)
            request.timeoutInterval=1.5
            session.dataTask(with:request){[weak self] data,response,error in
                DispatchQueue.main.async{
                    guard let self=self,active() else{return}
                    if error==nil,let http=response as? HTTPURLResponse,http.statusCode==200,
                       let data=data,let obj=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],
                       let rows=obj["models"] as? [[String:Any]] {
                        completion(Self.selectModel(rows,preferred:preferred));return
                    }
                    if attempt==0 {
                        if self.process?.isRunning != true {
                            guard let exe=Self.installedExecutable() else{completion(nil);return}
                            let p=Process();p.executableURL=exe;p.arguments=["serve"]
                            var env=ProcessInfo.processInfo.environment;env["OLLAMA_HOST"]="127.0.0.1:11434";env["OLLAMA_KEEP_ALIVE"]="0"
                            p.environment=env;p.standardOutput=FileHandle.nullDevice;p.standardError=FileHandle.nullDevice
                            do{try p.run();self.process=p}catch{completion(nil);return}
                        }
                    }
                    guard attempt<7 else{completion(nil);return}
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.5){check(attempt+1)}
                }
            }.resume()
        }
        check(0)
    }
    func stop(){ if let process=process,process.isRunning{process.terminate()};process=nil }
}
