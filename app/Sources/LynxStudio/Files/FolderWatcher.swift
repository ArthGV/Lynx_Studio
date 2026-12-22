import CoreServices
import Foundation

/// Calls back on the main thread when anything inside a folder changes.
final class FolderWatcher {
    static let delay: CFTimeInterval = 0.3

    private var stream: FSEventStreamRef?
    private let onChange: @MainActor () -> Void

    init(_ folder: URL, onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
        var context = FSEventStreamContext()
        context.info = Unmanaged.passUnretained(self).toOpaque()
        let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
            let onChange = Unmanaged<FolderWatcher>.fromOpaque(info!).takeUnretainedValue().onChange
            MainActor.assumeIsolated { onChange() }  // the stream runs on the main queue, see below
        }
        stream = FSEventStreamCreate(
            nil, callback, &context, [folder.path] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            Self.delay, FSEventStreamCreateFlags(kFSEventStreamCreateFlagNone)
        )
        guard let stream else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
    }

    deinit {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }
}
