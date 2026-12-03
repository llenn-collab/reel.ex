import Foundation
import CryptoKit
import WhisperKit
import CactusRuntime

/// The Cactus C API owns a process-wide engine. An actor serializes access and
/// keeps the loaded model's bytes alive for the lifetime of that engine.
private actor ShrutiEngine {
    static let shared = ShrutiEngine()
    private var loadedWeights: Data?

    func transcribe(audioURL: URL, modelURL: URL) throws -> String {
        if loadedWeights == nil {
            let weights = try ShrutiSpeechTranscriber.verifiedWeights(at: modelURL)
            let result = weights.withUnsafeBytes { bytes in
                cactus_load(bytes.bindMemory(to: UInt8.self).baseAddress, UInt64(bytes.count))
            }
            guard result >= 0 else { throw engineError() }
            loadedWeights = weights
            cactus_set_threads(2)
        }
        // Reuse the app's existing 16 kHz mono Float32 audio conversion,
        // without loading any Whisper model.
        let samples = try AudioProcessor.loadAudioAsFloatArray(fromPath: audioURL.path)
        guard !samples.isEmpty else { return "" }
        guard let count = Int32(exactly: samples.count) else {
            throw ModelStoreError.transcriptionFailed("Audio is too long.")
        }

        // Cactus handles long audio internally in 30-second windows.
        var output = [CChar](repeating: 0, count: 1 << 20)
        let capacity = Int32(output.count)
        let result = samples.withUnsafeBufferPointer { pcm in
            output.withUnsafeMutableBufferPointer { json in
                cactus_transcribe(pcm.baseAddress, count, nil, nil, 0, json.baseAddress, capacity)
            }
        }
        guard result >= 0 else { throw engineError() }
        guard let end = output.firstIndex(of: 0), end > 0 else {
            throw ModelStoreError.transcriptionFailed("Invalid response from Shruti.")
        }
        let data = Data(output[..<end].map { UInt8(bitPattern: $0) })
        let decoded = try JSONDecoder().decode(Transcript.self, from: data)
        return decoded.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private struct Transcript: Decodable { let text: String }

    private func engineError() -> ModelStoreError {
        let message = cactus_last_error().map { String(cString: $0) } ?? "Unknown Cactus error"
        return .transcriptionFailed(message)
    }
}

struct ShrutiSpeechTranscriber {
    static let filename = "shruti.cact"
    private static let byteCount = 29_546_527
    private static let sha256 = "b189e954aaed4a9fd41acbad3ac05e486381e96325b22a4c695b9ea5153d7065"
    private static let downloadURL = URL(string: "https://huggingface.co/udgamlabs/Shruti/resolve/11f26f7ccdc0324d623937601fe497efceca6e6e/shruti.cact")!

    private var modelURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MediaDLSpeech/Shruti", isDirectory: true)
            .appendingPathComponent(Self.filename)
    }

    func isModelInstalled() -> Bool {
        (try? modelURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]))
            .map { $0.isRegularFile == true && $0.fileSize == Self.byteCount } ?? false
    }

    func downloadModel() async throws {
        let (temporary, response) = try await URLSession.shared.download(from: Self.downloadURL)
        defer { try? FileManager.default.removeItem(at: temporary) }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw ModelStoreError.incompleteDownload
        }
        try install(from: temporary)
    }

    func importModel(from source: URL) throws {
        let isDirectory = try source.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
        try install(from: isDirectory ? source.appendingPathComponent(Self.filename) : source)
    }

    private func install(from source: URL) throws {
        let weights = try Self.verifiedWeights(at: source)
        let manager = FileManager.default
        let directory = modelURL.deletingLastPathComponent()
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        // Atomic replacement preserves an already valid installation if writing fails.
        try weights.write(to: modelURL, options: .atomic)
        var backupExcluded = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? backupExcluded.setResourceValues(values)
    }

    static func verifiedWeights(at url: URL) throws -> Data {
        let weights = try Data(contentsOf: url, options: .mappedIfSafe)
        guard weights.count == byteCount,
              SHA256.hash(data: weights).map({ String(format: "%02x", $0) }).joined() == sha256 else {
            throw ModelStoreError.incompatibleModel
        }
        return weights
    }

    func deleteModel() throws {
        if FileManager.default.fileExists(atPath: modelURL.path) {
            try FileManager.default.removeItem(at: modelURL)
        }
        // The C API has no model-unload function. Cached weights are released
        // when the app process exits; subsequent calls require an installed file.
    }

    func transcribe(audioURL: URL) async throws -> String {
        guard isModelInstalled() else { throw ModelStoreError.hindiModelMissing }
        return try await ShrutiEngine.shared.transcribe(audioURL: audioURL, modelURL: modelURL)
    }
}
