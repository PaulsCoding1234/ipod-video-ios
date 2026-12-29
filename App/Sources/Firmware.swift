// SPDX-License-Identifier: GPL-2.0-or-later
import Compression
import CryptoKit
import Foundation

/// Apple's software for the iPod video. The app does not contain it: it comes
/// from Apple's server or from a file, and stays on this device.
enum Firmware {
    static let sourceURL = URL(string: "http://appldnld.apple.com/iPod/SBML/osx/bundles/061-2965.20080313.R45jT/iPod_13.1.3.ipsw")!
    private static let archiveSHA256 = "66aad071f960061dcfbdfe69773a698a59b9635c18ba9cb4478f57fd69306cb7"
    private static let imageSHA256 = "0bcb7219a9a7c05fa1e742ac070b9e2ad5c58745fdd9ed67e58182be07d0ca47"
    private static let imageName = "Firmware-13.6.3"
    /// Where the operating system lies in the image, from its directory.
    private static let osos = 0x4600 ..< 0x4600 + 0x735a00

    enum SetupError: LocalizedError {
        case wrongFile, damaged, download
        var errorDescription: String? {
            switch self {
            case .wrongFile: return "This is not the file iPod_13.1.3.ipsw. Other iPod software does not work."
            case .damaged: return "The file could not be unpacked."
            case .download: return "Apple's server did not send the file. Try again later, or choose the file yourself."
            }
        }
    }

    private static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("iPod", isDirectory: true)
    }
    static var system: URL { folder.appendingPathComponent("osos.img") }
    static var disk: URL { folder.appendingPathComponent("ipod.img") }

    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: system.path) && FileManager.default.fileExists(atPath: disk.path)
    }

    static func download() async throws {
        let (data, response) = try await URLSession.shared.data(from: sourceURL)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw SetupError.download }
        try await install(archive: data)
    }

    static func install(file: URL) async throws {
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        // The right file has 6.5 MB. Do not load a huge one to find out it is wrong.
        let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size < 20_000_000 else { throw SetupError.wrongFile }
        try await install(archive: Data(contentsOf: file))
    }

    private static func install(archive: Data) async throws {
        try await Task.detached(priority: .userInitiated) {
            guard sha256(archive) == archiveSHA256 else { throw SetupError.wrongFile }
            guard let image = unzip(imageName, from: archive), sha256(image) == imageSHA256 else {
                throw SetupError.damaged
            }
            let files = FileManager.default
            try? files.removeItem(at: folder)
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            var excluded = folder
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? excluded.setResourceValues(values)
            try DiskImage.write(firmware: image, to: disk)
            // Written last: isInstalled needs both files.
            try image.subdata(in: osos).write(to: system, options: .atomic)
        }.value
    }

    private static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Extracts one deflated file from a zip archive whose checksum is known.
    private static func unzip(_ name: String, from zip: Data) -> Data? {
        let bytes = [UInt8](zip)
        func u16(_ i: Int) -> Int { Int(bytes[i]) | Int(bytes[i + 1]) << 8 }
        func u32(_ i: Int) -> Int { u16(i) | u16(i + 2) << 16 }
        guard bytes.count > 22,
              let end = stride(from: bytes.count - 22, through: 0, by: -1).first(where: { u32($0) == 0x06054b50 })
        else { return nil }
        var entry = u32(end + 16)
        for _ in 0 ..< u16(end + 10) {
            guard entry + 46 <= bytes.count, u32(entry) == 0x02014b50 else { return nil }
            let nameLength = u16(entry + 28)
            let packed = u32(entry + 20), size = u32(entry + 24), local = u32(entry + 42)
            if String(decoding: bytes[entry + 46 ..< entry + 46 + nameLength], as: UTF8.self) == name {
                let start = local + 30 + u16(local + 26) + u16(local + 28)
                guard u16(entry + 10) == 8, start + packed <= bytes.count else { return nil }
                var out = Data(count: size)
                let written = out.withUnsafeMutableBytes { target in
                    bytes.withUnsafeBufferPointer { source in
                        compression_decode_buffer(target.bindMemory(to: UInt8.self).baseAddress!, size,
                                                  source.baseAddress! + start, packed, nil, COMPRESSION_ZLIB)
                    }
                }
                return written == size ? out : nil
            }
            entry += 46 + nameLength + u16(entry + 30) + u16(entry + 32)
        }
        return nil
    }
}

/// The disk of an iPod: a partition table, Apple's firmware partition and an
/// empty FAT32 volume.
enum DiskImage {
    private static let sector = 512
    private static let firmwareStart = 63
    private static let volumeSectors = 98_304       // 48 MB
    private static let fatSectors = 756
    private static let reserved = 32

    static func write(firmware: Data, to url: URL) throws {
        let volumeStart = (firmwareStart + (firmware.count + sector - 1) / sector + 2047) / 2048 * 2048

        var table = Data(count: sector)
        table.put(partition(type: 0x00, active: true, start: firmwareStart, count: volumeStart - firmwareStart), at: 0x1be)
        table.put(partition(type: 0x0b, active: false, start: volumeStart, count: volumeSectors), at: 0x1ce)
        table.put([0x55, 0xaa], at: 510)

        var boot = Data(count: sector)
        boot.put([0xeb, 0x58, 0x90], at: 0)
        boot.put(Array("MSDOS5.0".utf8), at: 3)
        boot.put(le16(sector) + [1] + le16(reserved) + [2] + le16(0) + le16(0) + [0xf8] + le16(0), at: 11)
        boot.put(le16(32) + le16(8) + le32(volumeStart) + le32(volumeSectors), at: 24)
        boot.put(le32(fatSectors) + le16(0) + le16(0) + le32(2) + le16(1) + le16(6), at: 36)
        boot.put([0x80, 0, 0x29] + le32(0x69506f64) + Array("IPOD       FAT32   ".utf8), at: 64)
        boot.put([0x55, 0xaa], at: 510)

        var info = Data(count: sector)
        info.put(le32(0x41615252), at: 0)
        let clusters = volumeSectors - reserved - 2 * fatSectors
        info.put(le32(0x61417272) + le32(clusters - 1) + le32(2), at: 484)
        info.put([0x55, 0xaa], at: 510)

        let fat = Data(le32(0x0ffffff8) + le32(0x0fffffff) + le32(0x0ffffff8))
        var label = Data(count: 32)
        label.put(Array("IPOD       ".utf8) + [0x08], at: 0)

        FileManager.default.createFile(atPath: url.path, contents: nil)
        let file = try FileHandle(forWritingTo: url)
        defer { try? file.close() }
        func write(_ data: Data, sector number: Int) throws {
            try file.seek(toOffset: UInt64(number * sector))
            try file.write(contentsOf: data)
        }
        try file.truncate(atOffset: UInt64((volumeStart + volumeSectors) * sector))
        try write(table, sector: 0)
        try write(firmware, sector: firmwareStart)
        for copy in [0, 6] {
            try write(boot, sector: volumeStart + copy)
            try write(info, sector: volumeStart + copy + 1)
        }
        for copy in 0 ..< 2 { try write(fat, sector: volumeStart + reserved + copy * fatSectors) }
        try write(label, sector: volumeStart + reserved + 2 * fatSectors)
    }

    private static func partition(type: UInt8, active: Bool, start: Int, count: Int) -> [UInt8] {
        [active ? 0x80 : 0, 0, 0, 0, type, 0, 0, 0] + le32(start) + le32(count)
    }

    private static func le16(_ v: Int) -> [UInt8] { [UInt8(v & 255), UInt8(v >> 8 & 255)] }
    private static func le32(_ v: Int) -> [UInt8] { le16(v & 0xffff) + le16(v >> 16) }
}

private extension Data {
    mutating func put(_ bytes: [UInt8], at offset: Int) {
        replaceSubrange(offset ..< offset + bytes.count, with: bytes)
    }
}
