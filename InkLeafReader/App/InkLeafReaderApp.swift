import SwiftUI

@main
struct InkLeafReaderApp: App {
    @StateObject private var library = LibraryStore()
    @StateObject private var settings = ReaderSettings()
    @StateObject private var speech = SpeechManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(library)
                .environmentObject(settings)
                .environmentObject(speech)
                .onOpenURL { url in
                    Task {
                        await library.importBook(from: url)
                    }
                }
        }
    }
}
