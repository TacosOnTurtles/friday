import AppKit
import StarUI

let words = Array(CommandLine.arguments.dropFirst())
switch words.first {
case "pictures" where words.count >= 4:
    try Film.pictures(words[3...].compactMap(Double.init), to: words[1], light: words[2].hasPrefix("light"), calm: words[2].hasSuffix("calm"))
case "face" where words.count >= 4:
    // face PICTURE.png light|dark FACE FACE: the last one is what you see.
    try Film.picture(of: words[3...].compactMap { faces[$0] }, to: words[1], light: words[2] == "light")
case "frames" where words.count == 4:
    Film.frames(part: Int(words[1]) ?? 0, of: Int(words[2]) ?? 1, light: words[3] == "light")
case "check":
    showLive(nil, unseen: true)
case nil:
    showLive(nil)
case let face? where faces[face] != nil:
    showLive(face)
default:
    print("Faces: " + faces.keys.sorted().joined(separator: ", "))
    exit(2)
}
