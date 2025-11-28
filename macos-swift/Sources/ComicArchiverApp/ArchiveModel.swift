import Foundation
import SwiftUI

final class ArchiveModel: ObservableObject {
    @Published var entries: [ArchiveEntry] = []
    @Published var isSaving: Bool = false
    var currentArchiveURL: URL?
    // Location where the archive was extracted for UI previews and modification
    var extractionTempURL: URL?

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
            // ensure origName remains consistent if not set
            if entries[index].origName == nil { entries[index].origName = n }
        }
    }

    @MainActor
    func updateEntryName(at index: Int, to newName: String) {
        guard entries.indices.contains(index) else { return }
        entries[index].name = newName
        if entries[index].origName == nil { entries[index].origName = newName }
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
            // Extract to a temp directory so we can preview files and know sizes
            let tmp = try await Archiver.extractToTemp(url)
            self.extractionTempURL = tmp

            var entriesBuilt: [ArchiveEntry] = []
            let fm = FileManager.default
            let enumerator = fm.enumerator(at: tmp, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey], options: [], errorHandler: nil)
            while let f = enumerator?.nextObject() as? URL {
                let resource = try f.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
                if resource.isDirectory == true { continue }
                let rel = f.path.replacingOccurrences(of: tmp.path + "/", with: "")
                let size = resource.fileSize ?? 0
                let t = (f.path as NSString).pathExtension
                entriesBuilt.append(ArchiveEntry(name: rel, size: size, type: t, deleted: false, origName: rel, localURL: f))
            }

            DispatchQueue.main.async {
                // sort entries by name (common for comic pages)
                self.entries = entriesBuilt.sorted { $0.name.lowercased() < $1.name.lowercased() }
            }
        } catch {
            print("Error extracting/listing archive:", error)
        }
    }

    func saveArchive(to outURL: URL) async {
        guard let loaded = currentArchiveURL else { return }
        await MainActor.run { self.isSaving = true }
        let mods = entries.map { e in
            ArchiveModification(origName: e.origName ?? e.name, newName: e.name, deleted: e.deleted)
        }
        let ext = loaded.pathExtension.lowercased()
        do {
            // perform save and catch errors to show clearer alerts
            if ext == "zip" || ext == "cbz" {
                try await Archiver.createZipFromArchive(archiveURL: loaded, outURL: outURL, modifications: mods)
            } else {
                do {
                    try await Archiver.createRarFromArchive(archiveURL: loaded, outURL: outURL, modifications: mods)
                } catch {
                    // rar creation often fails when 'rar' isn't installed — show a helpful message
                    throw NSError(domain: "Zipenstein", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create RAR archive. Ensure the 'rar' CLI is installed and available on PATH. Original error: \(error.localizedDescription)"])
                }
            }
        } catch {
            await MainActor.run {
                let alert = NSAlert(error: error)
                alert.messageText = "Save failed"
                alert.runModal()
            }
            await MainActor.run { self.isSaving = false }
            return
        }

        // success
        await MainActor.run {
            let a = NSAlert()
            a.messageText = "Saved"
            a.informativeText = "Archive saved to \(outURL.path)"
            a.addButton(withTitle: "OK")
            a.runModal()
            // notify UI to clear selection / update state
            NotificationCenter.default.post(name: .zipensteinDidSave, object: outURL)
            self.isSaving = false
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
    var localURL: URL? = nil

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
