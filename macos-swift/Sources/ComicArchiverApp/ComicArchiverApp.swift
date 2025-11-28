import SwiftUI

@main
struct ZipensteinApp: App {
    @StateObject private var model = ArchiveModel()

    var body: some Scene {
        WindowGroup("Zipenstein") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 800, minHeight: 540)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("File") {
                Button("Open…") {
                    model.openArchive()
                }.keyboardShortcut("O", modifiers: [.command])

                Button("Save As…") {
                    model.saveEditedArchiveAs()
                }.keyboardShortcut("S", modifiers: [.command])
            }
        }
    }
}
