import SkidKit
import SwiftUI

@main
struct SkidApp: App {
    var body: some Scene {
        WindowGroup {
            GameView()
                .tracksDevicePosture()
        }
    }
}
