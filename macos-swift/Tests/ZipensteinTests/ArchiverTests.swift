import XCTest
@testable import ComicArchiverApp
import Foundation
import ZIPFoundation

final class ArchiverTests: XCTestCase {

    func testZipRoundtripRenameDelete() async throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)

        let f1 = tmp.appendingPathComponent("page001.jpg")
        let f2 = tmp.appendingPathComponent("page002.jpg")
        try "one".data(using: .utf8)!.write(to: f1)
        try "two".data(using: .utf8)!.write(to: f2)

        let zip = tmp.appendingPathComponent("sample.cbz")
        if let archive = Archive(url: zip, accessMode: .create) {
            try archive.addEntry(with: "page001.jpg", fileURL: f1)
            try archive.addEntry(with: "page002.jpg", fileURL: f2)
        } else {
            XCTFail("Failed to create zip")
        }

        // list
        let list = try await Archiver.listArchive(zip)
        XCTAssertEqual(list.count, 2)

        // modify: rename page001.jpg -> page001a.jpg, delete page002.jpg
        let out = tmp.appendingPathComponent("edited.cbz")
        let mods = [ArchiveModification(origName: "page001.jpg", newName: "page001a.jpg", deleted: false), ArchiveModification(origName: "page002.jpg", newName: "page002.jpg", deleted: true)]

        try await Archiver.createZipFromArchive(archiveURL: zip, outURL: out, modifications: mods)
        let list2 = try await Archiver.listArchive(out)
        XCTAssertEqual(list2.count, 1)
        XCTAssertTrue(list2[0].name.contains("page001a.jpg"))
    }

    func testCreateRarIfAvailable() async throws {
        // skip the test if 'rar' CLI isn't available
        let which = Process()
        which.launchPath = "/usr/bin/which"
        which.arguments = ["rar"]
        let outPipe = Pipe()
        which.standardOutput = outPipe
        which.standardError = Pipe()
        which.launch()
        which.waitUntilExit()
        if which.terminationStatus != 0 {
            try XCTSkipIf(true, "'rar' CLI not present — skipping rar creation test")
        }

        // create two files and test rar creation
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        let f1 = tmp.appendingPathComponent("p1.jpg")
        let f2 = tmp.appendingPathComponent("p2.jpg")
        try "one".data(using: .utf8)!.write(to: f1)
        try "two".data(using: .utf8)!.write(to: f2)

        let zip = tmp.appendingPathComponent("sample.cbz")
        if let archive = Archive(url: zip, accessMode: .create) {
            try archive.addEntry(with: "p1.jpg", fileURL: f1)
            try archive.addEntry(with: "p2.jpg", fileURL: f2)
        }

        let rarOut = tmp.appendingPathComponent("sample.cbr")
        // create rar from the zip using our helper
        try await Archiver.createRarFromArchive(archiveURL: zip, outURL: rarOut, modifications: [])
        XCTAssertTrue(fm.fileExists(atPath: rarOut.path))
    }
}
