import PhoneKit
import PhoneUI
import SwiftUI
import UIKit

@main
struct FridayPhoneApp: App {
    @State private var phone = Self.phone
    /// One for the app and for Siri.
    static let phone = Phone(hands: Hands { await UIApplication.shared.open($0) }, ears: Hearing(), mouth: Speaking(), waker: Waker())

    /// The star on the Lock Screen.
    static let lockStar = LockStar(phone)

    init() {
        _ = Self.lockStar
        TalkIntent.act = { Self.phone.settings.welcomed = true; if !Self.phone.isListening { Self.phone.listen() } }
    }

    var body: some Scene {
        WindowGroup {
            PhoneRoom(phone)
                .onOpenURL { url in
                    // A widget or a link: friday://listen. It can only start listening, never do something by itself.
                    if url.scheme == "friday", url.host() == "listen" { TalkIntent.act?() }
                    // The Claude app's answer, through Shortcuts.
                    Self.phone.cameBack(with: url)
                }
        }
    }
}
