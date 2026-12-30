import PhoneKit
import PhoneUI
import SwiftUI
import UIKit

@main
struct FridayPhoneApp: App {
    @State private var phone = Self.phone
    private static let hands = Hands { await UIApplication.shared.open($0) }
    /// One for the app and for Siri.
    static let phone = Phone(hands: hands, ears: Hearing(), mouth: Speaking(), waker: Waker())

    /// The star on the Lock Screen.
    static let lockStar = LockStar(phone)

    init() {
        // Not made before somebody asks for it, so ask now.
        _ = Self.lockStar
        Self.hands.starIsThere = { Self.lockStar.isThere }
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
