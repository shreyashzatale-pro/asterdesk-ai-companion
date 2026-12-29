import AppKit
import CoreGraphics
import ScreenCaptureKit
import Vision
import Foundation

// One frame at a time, only after the user explicitly enables the selected display.
enum ScreenInsight {
    static func failure(_ message:String)->NSError {
        NSError(domain:"AsterDesk.Screen",code:1,userInfo:[NSLocalizedDescriptionKey:message])
    }
    @available(macOS 14.0, *)
    static func capture(displayID:CGDirectDisplayID,maxEdge:Int) async throws -> CGImage {
        try Task.checkCancellation()
        let content=try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
        guard let display=content.displays.first(where:{$0.displayID==displayID}) else {
            throw failure("The selected display is no longer available.")
        }
        try Task.checkCancellation()
        let apps=content.applications.filter{$0.processID==ProcessInfo.processInfo.processIdentifier}
        let filter=SCContentFilter(display:display,excludingApplications:apps,exceptingWindows:[])
        let config=SCStreamConfiguration()
        let width=CGDisplayPixelsWide(displayID),height=CGDisplayPixelsHigh(displayID)
        let scale=min(1.0,Double(maxEdge)/Double(max(1,max(width,height))))
        config.width=max(1,Int(Double(width)*scale));config.height=max(1,Int(Double(height)*scale))
        config.showsCursor=false
        config.capturesAudio=false
        let image=try await SCScreenshotManager.captureImage(contentFilter:filter,configuration:config)
        try Task.checkCancellation()
        return image
    }
    static func readText(_ image:CGImage,fast:Bool) async throws -> String {
        try await withCheckedThrowingContinuation { (continuation:CheckedContinuation<String,Error>) in
            DispatchQueue.global(qos:.utility).async {
                let request=VNRecognizeTextRequest()
                request.recognitionLevel=fast ? .fast:.accurate
                request.usesLanguageCorrection = !fast
                do {
                    try VNImageRequestHandler(cgImage:image,options:[:]).perform([request])
                    let text=(request.results ?? []).compactMap{$0.topCandidates(1).first?.string}.joined(separator:"\n")
                    continuation.resume(returning:String(text.prefix(8000)))
                } catch {continuation.resume(throwing:error)}
            }
        }
    }
    static func png(_ image:CGImage)->Data? {
        NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
    }
    static func jpeg(_ image:CGImage)->Data? {
        NSBitmapImageRep(cgImage:image).representation(using:.jpeg,properties:[.compressionFactor:0.82])
    }
}
