import AppKit
import ApplicationServices
import Foundation

// Explicit commands only. No synthetic arbitrary mouse clicks or keystrokes.
enum DesktopVerb:String,CaseIterable {
    case open="Open app",hide="Hide app",show="Show app",quit="Quit app"
    case minimize="Minimize window",close="Close window",restore="Restore last window"
    var needsWindow:Bool{self == .minimize || self == .close || self == .restore}
    var routine:Bool{self == .open || self == .hide || self == .show || self == .minimize || self == .restore}
}
struct DesktopIntent {
    let verb:DesktopVerb
    let name:String
    static func normalized(_ text:String)->String{
        var s=text.trimmingCharacters(in:CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
        for prefix in ["can you ","could you ","would you "] {
            if s.lowercased().hasPrefix(prefix){s=String(s.dropFirst(prefix.count))}
        }
        if s.lowercased().hasPrefix("please "){s=String(s.dropFirst(7)).trimmingCharacters(in:.whitespacesAndNewlines)}
        if s.lowercased().hasSuffix(" please"){s=String(s.dropLast(7)).trimmingCharacters(in:.whitespacesAndNewlines)}
        return s
    }
    static func parse(_ text:String)->DesktopIntent?{
        let s=normalized(text)
        let lower=s.lowercased()
        let exact:[String:DesktopVerb]=[
          "minimize window":.minimize,"minimise window":.minimize,"minimize this window":.minimize,"minimize":.minimize,
          "close window":.close,"close this window":.close,"restore last window":.restore,"restore window":.restore,
          "hide current app":.hide,"hide app":.hide,"quit current app":.quit,"quit app":.quit,"show current app":.show
        ]
        if let verb=exact[lower]{return DesktopIntent(verb:verb,name:"")}
        for (prefix,verb) in [("open app ",DesktopVerb.open),("hide app ",.hide),("show app ",.show),("quit app ",.quit),("minimize window in ",.minimize),("close window in ",.close)]{
            if lower.hasPrefix(prefix){
                let name=String(s.dropFirst(prefix.count)).trimmingCharacters(in:.whitespacesAndNewlines)
                guard !name.isEmpty,name.count<=100,!name.contains("/") else{return nil}
                return DesktopIntent(verb:verb,name:name)
            }
        }
        let known=["safari","chrome","google chrome","finder","notes","calculator","calendar","textedit","whatsapp"]
        if lower.hasPrefix("open "),known.contains(String(lower.dropFirst(5))){
            // Actual bundle is called Google Chrome.
            let name=String(s.dropFirst(5))
            return DesktopIntent(verb:.open,name:name.lowercased()=="chrome" ? "Google Chrome":name)
        }
        if lower.hasPrefix("switch to "){
            let q=String(s.dropFirst(10))
            if !q.isEmpty,DesktopActions.target(q,lastPID:0) != nil{return DesktopIntent(verb:.show,name:q)}
        }
        // Explicit additional installed and running app names only.
        if lower.hasPrefix("open "){
            let q=String(s.dropFirst(5))
            let matches=MacCapabilities.appCandidates(q).filter{$0.deletingPathExtension().lastPathComponent.lowercased()==q.lowercased()}
            if matches.count==1{return DesktopIntent(verb:.open,name:q)}
        }
        for (prefix,verb) in [("hide ",DesktopVerb.hide),("show ",.show),("minimize ",.minimize),("quit ",.quit),("close ",.close)]{
            if lower.hasPrefix(prefix){
                let q=String(s.dropFirst(prefix.count))
                if !q.isEmpty,DesktopActions.target(q,lastPID:0) != nil{return DesktopIntent(verb:verb,name:q)}
            }
        }
        return nil
    }
}
struct DesktopTarget {
    let app:NSRunningApplication
    let window:AXUIElement?
    let windowTitle:String
}
enum DesktopActions {
    static func regular(_ app:NSRunningApplication)->Bool{
        app.activationPolicy == .regular && !app.isTerminated && app.processIdentifier != ProcessInfo.processInfo.processIdentifier
    }
    static func target(_ name:String,lastPID:pid_t)->NSRunningApplication?{
        if name.isEmpty {
            if let app=NSWorkspace.shared.frontmostApplication,regular(app){return app}
            if lastPID>0,let app=NSRunningApplication(processIdentifier:lastPID),regular(app){return app}
            return nil
        }
        let q=name.lowercased()=="chrome" ? "google chrome":name.lowercased()
        let matches=NSWorkspace.shared.runningApplications.filter{
            regular($0) && ($0.localizedName?.lowercased()==q || $0.bundleURL?.deletingPathExtension().lastPathComponent.lowercased()==q)
        }
        return matches.count==1 ? matches[0]:nil
    }
    static func focusedWindow(_ app:NSRunningApplication)->DesktopTarget?{
        guard AXIsProcessTrusted(),regular(app) else{return nil}
        let ax=AXUIElementCreateApplication(app.processIdentifier)
        _=AXUIElementSetMessagingTimeout(ax,0.8)
        var value:CFTypeRef?
        if AXUIElementCopyAttributeValue(ax,kAXFocusedWindowAttribute as CFString,&value) != .success || value==nil{
            value=nil
            _=AXUIElementCopyAttributeValue(ax,kAXMainWindowAttribute as CFString,&value)
        }
        guard let raw=value,CFGetTypeID(raw)==AXUIElementGetTypeID() else{return nil}
        let window=raw as! AXUIElement
        var title:CFTypeRef?
        _=AXUIElementCopyAttributeValue(window,kAXTitleAttribute as CFString,&title)
        return DesktopTarget(app:app,window:window,windowTitle:(title as? String) ?? "Focused window")
    }
    static func apply(_ verb:DesktopVerb,to target:DesktopTarget)->Bool{
        guard regular(target.app) else{return false}
        switch verb {
        case .hide:return target.app.hide()
        case .show:
            let unhidden = !target.app.isHidden || target.app.unhide()
            return unhidden && target.app.activate(options:[])
        case .quit:
            // Normal quit request only: the target app retains its save/confirmation dialogs.
            guard target.app.bundleIdentifier != "com.apple.finder" else{return false}
            return target.app.terminate()
        case .minimize,.restore:
            guard AXIsProcessTrusted(),let window=target.window else{return false}
            let flag=NSNumber(value:verb == .minimize)
            let success=AXUIElementSetAttributeValue(window,kAXMinimizedAttribute as CFString,flag) == .success
            if success && verb == .restore {
                _=target.app.activate(options:[])
                _=AXUIElementPerformAction(window,kAXRaiseAction as CFString)
            }
            return success
        case .close:
            guard AXIsProcessTrusted(),let window=target.window else{return false}
            var value:CFTypeRef?
            guard AXUIElementCopyAttributeValue(window,kAXCloseButtonAttribute as CFString,&value) == .success,
                  let raw=value,CFGetTypeID(raw)==AXUIElementGetTypeID() else{return false}
            return AXUIElementPerformAction(raw as! AXUIElement,kAXPressAction as CFString) == .success
        case .open:return false
        }
    }
}
