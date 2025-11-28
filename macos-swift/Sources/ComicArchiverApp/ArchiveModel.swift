import Foundation
import SwiftUI

final class ArchiveModel: ObservableObject {
    @Published var entries: [ArchiveEntry] = []
    var currentArchiveURL: URL?

    func openArchive() {
        let panel = NSOpenPanel()
        panel.allowedFileTypes = ["cbz","cbr","zip","rar"]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task {
            await loadArchive(url)
        }
    }

    func saveEditedArchiveAs() {
        guard let archive = currentArchiveURL else { return }
        let save = NSSavePanel()
        save.nameFieldStringValue = archive.deletingPathExtension().lastPathComponent + ".edited.cbz"
        save.allowedFileTypes = ["cbz","zip","cbr","rar"]
        guard save.runModal() == .OK, let out = save.url else { return }
        Task {
            await saveArchive(to: out)
        }
    }

    @MainActor
    func renameEntry(at index: Int) {
        guard entries.indices.contains(index) else { return }
        let old = entries[index].name
        let newName = askForString(title: "Rename", prompt: "New name:", defaultValue: old)
        if let n = newName, !n.isEmpty {
            entries[index].name = n
        }
    }

    @MainActor
    func deleteEntry(at index: Int) {
        guard entries.indices.contains(index) else { return }
        let name = entries[index].name
        if confirm(title: "Delete", message: "Delete \(name)?") {
            entries[index].deleted = true
        }
    }

    func loadArchive(_ url: URL) async {
        self.currentArchiveURL = url
        do {
            let list = try await Archiver.listArchive(url)
            DispatchQueue.main.async {
                self.entries = list.map { ArchiveEntry(name: $0.name, size: $0.size, type: $0.type) }
            }
        } catch {
            print("Error listing archive:", error)
        }
    }

    func saveArchive(to outURL: URL) async {
        guard let loaded = currentArchiveURL else { return }
        let mods = entries.map { e in
            ArchiveModification(origName: e.origName ?? e.name, newName: e.name, deleted: e.deleted)
        }
        let ext = loaded.pathExtension.lowercased()
        do {
            if ext == "zip" || ext == "cbz" {
                try await Archiver.createZipFromArchive(archiveURL: loaded, outURL: outURL, modifications: mods)
            } else {
                try await Archiver.createRarFromArchive(archiveURL: loaded, outURL: outURL, modifications: mods)
            }
        } catch {
            await MainActor.run {
                NSAlert(error: error).runModal()
            }
        }
    }

    // simple helpers for modal prompts
    private func askForString(title: String, prompt: String, defaultValue: String) -> String? {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = prompt
        let input = NSTextField(string: defaultValue)
        input.frame = NSRect(x: 0, y: 0, width: 300, height: 24)
        alert.accessoryView = input
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        let resp = alert.runModal()
        if resp == .alertFirstButtonReturn { return input.stringValue }
        return nil
    }

    private func confirm(title: String, message: String) -> Bool {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = message
        a.addButton(withTitle: "OK")
        a.addButton(withTitle: "Cancel")
        return a.runModal() == .alertFirstButtonReturn
    }
}

struct ArchiveEntry: Identifiable, Codable {
    var id = UUID()
    var name: String
    var size: Int = 0
    var type: String = ""
    var deleted: Bool = false
    var origName: String? = nil

    var sizeText: String {
        if size == 0 { return "" }
        if size < 1024 { return "\(size) B" }
        var d = Double(size) / 1024.0
        var s = "KB"
        if d >= 1024 { d /= 1024.0; s = "MB" }
        return String(format: "%.1f %@", d, s)
    }
}

struct ArchiveModification: Codable {
    var origName: String
    var newName: String
    var deleted: Bool
}
