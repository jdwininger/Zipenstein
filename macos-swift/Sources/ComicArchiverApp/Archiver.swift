import Foundation
import ZIPFoundation

enum ArchiverError: Error {
    case notZip
    case notFound(String)
    case rarRequired
    case processFailed(String)
}

struct ArchiveFileInfo {
    var name: String
    var size: Int
    var type: String
}

final class Archiver {
    static func listArchive(_ url: URL) async throws -> [ArchiveFileInfo] {
        let ext = url.pathExtension.lowercased()
        if ext == "zip" || ext == "cbz" {
            guard let archive = Archive(url: url, accessMode: .read) else { return [] }
            var res: [ArchiveFileInfo] = []
            for entry in archive {
                // skip directories
                if entry.type == .directory { continue }
                res.append(ArchiveFileInfo(name: entry.path, size: Int(entry.uncompressedSize), type: (entry.path as NSString).pathExtension))
            }
            return res
        }

        if ext == "rar" || ext == "cbr" {
            // rely on the `unrar` binary to produce a file list
            let out = try runProcessSync("unrar", ["lb", url.path])
            let names = out.split(separator: "\n").map { String($0) }
            // sizes unknown; return 0
            return names.map { ArchiveFileInfo(name: $0, size: 0, type: (URL(fileURLWithPath: $0).pathExtension)) }
        }

        return []
    }

    static func extractToTemp(_ url: URL) async throws -> URL {
        let tmp = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: url, create: true)
        let ext = url.pathExtension.lowercased()
        if ext == "zip" || ext == "cbz" {
            guard let archive = Archive(url: url, accessMode: .read) else { throw ArchiverError.notFound("Archive not found or bad zip") }
            try archive.extract(to: tmp)
            return tmp
        }

        if ext == "rar" || ext == "cbr" {
            // try unrar
            _ = try runProcessSync("which", ["unrar"]) // throws if not found
            _ = try runProcessSync("unrar", ["x", "-y", url.path, tmp.path])
            return tmp
        }

        throw ArchiverError.notFound("Unknown format")
    }

    static func createZipFromArchive(archiveURL: URL, outURL: URL, modifications: [ArchiveModification]) async throws {
        // extract
        let tmp = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: archiveURL, create: true)
        let ext = archiveURL.pathExtension.lowercased()
        if ext == "zip" || ext == "cbz" {
            guard let archive = Archive(url: archiveURL, accessMode: .read) else { throw ArchiverError.notFound("Cannot read archive") }
            try archive.extract(to: tmp)
        } else if ext == "rar" || ext == "cbr" {
            // use unrar
            _ = try runProcessSync("which", ["unrar"]) // throws if not found
            _ = try runProcessSync("unrar", ["x", "-y", archiveURL.path, tmp.path])
        } else {
            throw ArchiverError.notFound("Unsupported archive")
        }

        // apply modifications
        for m in modifications {
            let orig = tmp.appendingPathComponent(m.origName)
            if m.deleted {
                try? FileManager.default.removeItem(at: orig)
                continue
            }
            if m.newName != m.origName {
                let dest = tmp.appendingPathComponent(m.newName)
                try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? FileManager.default.moveItem(at: orig, to: dest)
            }
        }

        // create zip
        let outArchive = Archive(url: outURL, accessMode: .create)
        guard let created = outArchive else { throw ArchiverError.processFailed("Unable to create zip") }

        let fileManager = FileManager.default
        let enumerator = fileManager.enumerator(at: tmp, includingPropertiesForKeys: nil)
        while let file = enumerator?.nextObject() as? URL {
            var isDir: ObjCBool = false
            if fileManager.fileExists(atPath: file.path, isDirectory: &isDir), !isDir.boolValue {
                let relative = file.path.replacingOccurrences(of: tmp.path + "/", with: "")
                try created.addEntry(with: relative, fileURL: file)
            }
        }

        return
    }

    static func createRarFromArchive(archiveURL: URL, outURL: URL, modifications: [ArchiveModification]) async throws {
        // extract to temp
        let tmp = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: archiveURL, create: true)
        let ext = archiveURL.pathExtension.lowercased()
        if ext == "zip" || ext == "cbz" {
            guard let archive = Archive(url: archiveURL, accessMode: .read) else { throw ArchiverError.notFound("Cannot read archive") }
            try archive.extract(to: tmp)
        } else if ext == "rar" || ext == "cbr" {
            _ = try runProcessSync("which", ["unrar"]) // throws if not found
            _ = try runProcessSync("unrar", ["x", "-y", archiveURL.path, tmp.path])
        } else {
            throw ArchiverError.notFound("Unsupported archive")
        }

        for m in modifications {
            let orig = tmp.appendingPathComponent(m.origName)
            if m.deleted { try? FileManager.default.removeItem(at: orig); continue }
            if m.newName != m.origName {
                let dest = tmp.appendingPathComponent(m.newName)
                try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? FileManager.default.moveItem(at: orig, to: dest)
            }
        }

        // create rar using CLI
        _ = try runProcessSync("which", ["rar"]) // will throw if not found
        _ = try runProcessSync("rar", ["a", "-ep1", outURL.path, "."], currentDir: tmp.path)
    }

    // sync Process helper
    @discardableResult
    static func runProcessSync(_ executable: String, _ args: [String], currentDir: String? = nil) throws -> String {
        let task = Process()
        task.launchPath = "/usr/bin/env"
        task.arguments = [executable] + args
        if let cwd = currentDir { task.currentDirectoryURL = URL(fileURLWithPath: cwd) }

        let outPipe = Pipe()
        let errPipe = Pipe()
        task.standardOutput = outPipe
        task.standardError = errPipe
        task.launch()
        task.waitUntilExit()

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()

        if task.terminationStatus != 0 {
            let err = String(data: errData, encoding: .utf8) ?? "unknown"
            throw ArchiverError.processFailed(err)
        }

        return String(data: outData, encoding: .utf8) ?? ""
    }
}
