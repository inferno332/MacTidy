// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import UniformTypeIdentifiers

/// The broad kind of a file, told by its extension only, so nothing is opened.
public enum FileKind: CaseIterable, Sendable {
    case video, audio, image, archive, diskImage, model, document, other

    private static let models: Set = ["gguf", "ggml", "safetensors", "mlmodel", "mlpackage", "onnx", "pt", "pth", "ckpt"]
    private static let diskImages: Set = ["dmg", "iso", "img", "raw", "qcow2", "vmdk", "vdi", "sparseimage", "sparsebundle", "ipsw"]

    public init(path: String) {
        let ending = (path as NSString).pathExtension.lowercased()
        if Self.models.contains(ending) { self = .model; return }
        if Self.diskImages.contains(ending) { self = .diskImage; return }
        guard let type = ending.isEmpty ? nil : UTType(filenameExtension: ending) else { self = .other; return }
        let kinds: [(UTType, FileKind)] = [(.movie, .video), (.audio, .audio), (.image, .image), (.archive, .archive), (.content, .document)]
        self = kinds.first { type.conforms(to: $0.0) }?.1 ?? .other
    }

    /// Total size per kind, largest first. Kinds without files are left out.
    public static func summary(_ files: [DiskReport.Entry]) -> [(kind: FileKind, size: Int64)] {
        Dictionary(grouping: files) { FileKind(path: $0.path) }
            .map { (kind: $0.key, size: $0.value.reduce(0) { $0 + $1.size }) }
            .sorted { $0.size > $1.size }
    }
}
