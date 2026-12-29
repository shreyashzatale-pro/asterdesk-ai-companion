import Foundation
import Network

// A small, transparent text heuristic. Not a malware detector or URL reputation service.
// Never return any captured text, credential, URL, or account information.
enum ScreenRisk:String,CaseIterable,Hashable {
    case credentialBait,pressure,remoteSupport
    var warning:String {
        switch self {
        case .credentialBait:return "Careful! This offer may be asking for sensitive details. Verify the source first."
        case .pressure:return "This urgent request may be suspicious. Verify it before sharing sensitive details."
        case .remoteSupport:return "Possible tech-support scam. Check before calling or installing remote-access software."
        }
    }
}
enum ScreenSafety {
    static func inspect(_ text:String)->ScreenRisk? {
        // No history, no network lookup, no storage, no credential extraction.
        let folded=text.folding(options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"en_US_POSIX")).lowercased()
        let tokens=folded.components(separatedBy:CharacterSet.alphanumerics.inverted).filter{!$0.isEmpty}
        let words=Set(tokens)
        let normalized=" "+tokens.joined(separator:" ")+" "
        func phrase(_ values:[String])->Bool { values.contains{normalized.contains(" "+$0+" ")} }
        func any(_ values:[String])->Bool { values.contains{words.contains($0)} }
        let sensitive=phrase(["bank password","banking password","net banking password","netbanking password","atm pin","upi pin","card pin","credit card number","debit card number","one time password","security code"]) || any(["otp","cvv"])
        let request=any(["enter","share","send","provide","verify","type","submit","confirm"])
        let lure=any(["free","download","reward","prize","giveaway","gift","unlock","claim","win","winner"])
        if sensitive && request && lure { return .credentialBait }
        let urgency=phrase(["account suspended","account will be blocked","account blocked","act now","verify immediately","urgent verification","limited time"])
        if urgency && sensitive && request { return .pressure }
        let scary=phrase(["computer is infected","mac is infected","device is infected","virus detected","security warning","computer has been blocked"])
        let support=phrase(["call support","call now","remote access","remote support","contact support","install anydesk","install teamviewer"])
        if scary && support { return .remoteSupport }
        return nil
    }
}

// A read-only, one-shot path check. No external probe or traffic is generated.
// A path being available does not prove that an internet site is reachable.
enum NetworkStatus {
    static func read(_ result:@escaping (String)->Void) {
        let monitor=NWPathMonitor()
        let queue=DispatchQueue(label:"AsterDesk.NetworkStatus")
        var completed=false
        func finish(_ message:String){
            guard !completed else{return}
            completed=true
            monitor.pathUpdateHandler=nil
            monitor.cancel()
            DispatchQueue.main.async{result(message)}
        }
        monitor.pathUpdateHandler={ path in
            if path.status == .satisfied {
                let interface=path.usesInterfaceType(.wifi) ? "Wi-Fi":(path.usesInterfaceType(.wiredEthernet) ? "Ethernet":(path.usesInterfaceType(.cellular) ? "cellular":"another interface"))
                finish("A network route is available via "+interface+". This doesn't confirm that an internet site is reachable.")
            } else {
                finish("No active network route is reported. Check Wi-Fi or other network settings.")
            }
        }
        monitor.start(queue:queue)
        queue.asyncAfter(deadline:.now()+2){finish("The network status check timed out. Check macOS network settings.")}
    }
}
