import Foundation
import Security

// Optional official OpenAI Responses endpoint, no redirects, no arbitrary URLs.
// Only a new ordinary user message + character instructions are sent.
enum OnlineAI {
    static let endpoint=URL(string:"https://api.openai.com/v1/responses")!
    private static let service="com.shreyash.asterdesk.online"
    private static var identity:[String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:"OpenAI"]
    }
    static func key()->String? {
        var query=identity
        query[kSecReturnData as String]=true
        query[kSecMatchLimit as String]=kSecMatchLimitOne
        var value:CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary,&value)==errSecSuccess,
              let bytes=value as? Data,let token=String(data:bytes,encoding:.utf8),!token.isEmpty else{return nil}
        return token
    }
    static func save(_ key:String)->Bool {
        let value=[kSecValueData as String:Data(key.utf8)]
        let status=SecItemUpdate(identity as CFDictionary,value as CFDictionary)
        if status==errSecSuccess{return true}
        guard status==errSecItemNotFound else{return false}
        var item=identity;item[kSecValueData as String]=Data(key.utf8)
        return SecItemAdd(item as CFDictionary,nil)==errSecSuccess
    }
    static func erase()->Bool {
        let status=SecItemDelete(identity as CFDictionary)
        return status==errSecSuccess || status==errSecItemNotFound
    }
    static func validModel(_ model:String)->Bool {
        !model.isEmpty && model.count<=100 && model.utf8.allSatisfy{(65...90).contains($0)||(97...122).contains($0)||(48...57).contains($0)||$0==45||$0==95||$0==46||$0==58}
    }
    static func request(key:String,model:String,instructions:String,message:String)->URLRequest? {
        guard validModel(model),!key.isEmpty,!message.isEmpty,message.count<=12000 else{return nil}
        let payload:[String:Any]=["model":model,"instructions":instructions,"input":message,"store":false,"max_output_tokens":4096]
        guard let body=try? JSONSerialization.data(withJSONObject:payload) else{return nil}
        var req=URLRequest(url:endpoint)
        req.httpMethod="POST";req.httpBody=body;req.timeoutInterval=25
        req.setValue("Bearer "+key,forHTTPHeaderField:"Authorization")
        req.setValue("application/json",forHTTPHeaderField:"Content-Type")
        return req
    }
    static func decode(_ data:Data)->String? {
        guard let obj=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],
              obj["status"] as? String == "completed",let output=obj["output"] as? [[String:Any]] else{return nil}
        let parts=output.filter{($0["type"] as? String)=="message"}.flatMap{($0["content"] as? [[String:Any]]) ?? []}
        let text=parts.filter{($0["type"] as? String)=="output_text"}.compactMap{$0["text"] as? String}.joined(separator:"\n")
        return text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? nil:text
    }
    static func failure()->NSError {
        NSError(domain:"AsterDesk.Online",code:1,userInfo:[NSLocalizedDescriptionKey:"Online AI unavailable or incomplete. Trying the local engine."])
    }
}
