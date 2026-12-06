import SwiftUI

@main
struct PKGExtractorApp: App {
    @StateObject private var engine = ExtractEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(engine)
                .preferredColorScheme(.dark)
        }
    }
}
