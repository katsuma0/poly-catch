import SwiftUI
import SwiftData

@main
struct PolyCatchApp: App {
    var body: some Scene {
        WindowGroup {
            ShelfView()
                .tint(Theme.accent)
        }
        .modelContainer(for: CatchRecord.self)
    }
}
