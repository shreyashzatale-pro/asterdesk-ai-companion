import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif
@main struct Brain {
    static func main() async {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else {exit(2)}
            do {
                let data=FileHandle.standardInput.readDataToEndOfFile()
                guard let obj=try JSONSerialization.jsonObject(with:data) as? [String:String],
                      let instructions=obj["instructions"],let prompt=obj["prompt"] else{exit(3)}
                let session=LanguageModelSession(instructions:instructions)
                let result=try await session.respond(to:prompt)
                print(result.content)
                return
            } catch {exit(4)}
        }
        #endif
        exit(2)
    }
}
