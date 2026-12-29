import Foundation

// Shared history is stored locally, with a bounded event journal. Not camera/screen data.
enum SharedMemory {
    private static var root:URL {
        FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask).first!.appendingPathComponent("AsterDesk/Continuity",isDirectory:true)
    }
    private static var eventRoot:URL {root.appendingPathComponent("Events",isDirectory:true)}
    private static func ensure() {
        try? FileManager.default.createDirectory(at:eventRoot,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        try? FileManager.default.setAttributes([.posixPermissions:0o700],ofItemAtPath:root.path)
        try? FileManager.default.setAttributes([.posixPermissions:0o700],ofItemAtPath:eventRoot.path)
        let g=root.appendingPathComponent("generation")
        if !FileManager.default.fileExists(atPath:g.path) {
            let value=UUID().uuidString.lowercased()
            try? value.write(to:g,atomically:true,encoding:.utf8)
            try? FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:g.path)
        }
    }
    static var generation:String {
        ensure()
        return (try? String(contentsOf:root.appendingPathComponent("generation"),encoding:.utf8).trimmingCharacters(in:.whitespacesAndNewlines)) ?? ""
    }
    static func record(_ role:String,_ text:String){
        guard ["user","assistant"].contains(role),!text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{return}
        ensure();let id=UUID().uuidString.lowercased()
        let content:[String:Any]=["id":id,"role":role,"text":String(text.prefix(8000)),"device":"mac","created":Int64(Date().timeIntervalSince1970*1000),"generation":generation]
        guard let bytes=try? JSONSerialization.data(withJSONObject:content) else{return}
        let dst=eventRoot.appendingPathComponent(id+".json")
        do {
            try bytes.write(to:dst,options:.atomic)
            try? FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:dst.path)
        }catch{return}
        if let files=try? FileManager.default.contentsOfDirectory(at:eventRoot,includingPropertiesForKeys:[.contentModificationDateKey],options:.skipsHiddenFiles){
            func modified(_ url:URL)->Date{
                let values=try? url.resourceValues(forKeys:[.contentModificationDateKey])
                return values?.contentModificationDate ?? Date.distantPast
            }
            let ordered=files.filter{$0.pathExtension=="json"}.sorted{modified($0)<modified($1)}
            if ordered.count>1600 {for f in ordered.prefix(ordered.count-1600){try? FileManager.default.removeItem(at:f)}}
        }
    }
    static func context(_ question:String)->String{
        ensure()
        let g=generation
        let files=(try? FileManager.default.contentsOfDirectory(at:eventRoot,includingPropertiesForKeys:[.contentModificationDateKey],options:.skipsHiddenFiles)) ?? []
        let rows=files.filter{$0.pathExtension=="json"}.compactMap{url -> [String:Any]? in
            guard let data=try? Data(contentsOf:url),data.count<60000,let obj=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],obj["generation"] as? String==g,obj["text"] is String else{return nil}
            return obj
        }.sorted{(($0["created"] as? NSNumber)?.int64Value ?? 0)<(($1["created"] as? NSNumber)?.int64Value ?? 0)}
        let latest=Array(rows.suffix(10))
        let keys=Set(question.lowercased().components(separatedBy:.alphanumerics.inverted).filter{$0.count>=3})
        func score(_ row:[String:Any])->Int{
            let t=(row["text"] as? String ?? "").lowercased()
            let words=Set(t.components(separatedBy:.alphanumerics.inverted))
            return keys.intersection(words).count+(t.hasPrefix("remember:") || t.hasPrefix("remember that ") ? 8:0)
        }
        let matches=rows.dropLast(min(rows.count,10)).filter{score($0)>0}.sorted{score($0)>score($1)}.prefix(5)
        let result=(Array(matches)+latest).map{r in
            (r["device"] as? String ?? "device")+" "+(r["role"] as? String ?? "")+": "+String((r["text"] as? String ?? "").prefix(450))
        }.joined(separator:"\n")
        return String(result.suffix(3500))
    }
    static func recentTranscript()->String{
        ensure()
        let g=generation
        let rows=((try? FileManager.default.contentsOfDirectory(at:eventRoot,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)) ?? []).compactMap { url -> [String:Any]? in
            guard url.pathExtension=="json",let data=try? Data(contentsOf:url),data.count<60000,
                  let obj=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],obj["generation"] as? String==g else{return nil}
            return obj
        }.sorted{(($0["created"] as? NSNumber)?.int64Value ?? 0)<(($1["created"] as? NSNumber)?.int64Value ?? 0)}
        return rows.suffix(30).map{($0["device"] as? String ?? "device")+" • "+($0["role"] as? String ?? "")+"\n"+String(($0["text"] as? String ?? "").prefix(1000))}.joined(separator:"\n\n")
    }
    static func clear(){
        ensure()
        let value=UUID().uuidString.lowercased()
        try? value.write(to:root.appendingPathComponent("generation"),atomically:true,encoding:.utf8)
        let f=(try? FileManager.default.contentsOfDirectory(at:eventRoot,includingPropertiesForKeys:nil)) ?? []
        for p in f where p.pathExtension=="json" {try? FileManager.default.removeItem(at:p)}
    }
}
