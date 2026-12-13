import Foundation

enum FileItemOperations {
    static func create(in folder: URL, name: String, directory: Bool) throws -> URL {
        var leaf = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !leaf.isEmpty, leaf != ".", leaf != "..", !leaf.contains("/"), !leaf.contains("\0") else {
            throw OperationError.invalidName
        }
        if !directory && !leaf.lowercased().hasSuffix(".txt") { leaf += ".txt" }
        let item = folder.appendingPathComponent(leaf, isDirectory: directory)
        if directory {
            try FileManager.default.createDirectory(at: item, withIntermediateDirectories: false)
        } else {
            try Data().write(to: item, options: .withoutOverwriting)
        }
        return item
    }

    static func rename(_ item: URL, to name: String) throws -> URL {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              name != ".", name != "..", !name.contains("/"), !name.contains("\0") else {
            throw OperationError.invalidName
        }
        if name == item.lastPathComponent { return item }
        let destination = item.deletingLastPathComponent().appendingPathComponent(name)
        try move(item, to: destination)
        return destination
    }

    static func move(_ source: URL, to destination: URL) throws {
        // An exclusive rename keeps the move atomic and never replaces an existing item.
        let errorCode = source.withUnsafeFileSystemRepresentation { from in
            destination.withUnsafeFileSystemRepresentation { to in
                renamex_np(from, to, UInt32(RENAME_EXCL)) == 0 ? 0 : errno
            }
        }
        switch errorCode {
        case 0: return
        case EEXIST: throw OperationError.nameConflict
        case EXDEV, ENOTSUP:
            do {
                try FileManager.default.moveItem(at: source, to: destination)
            } catch let error as CocoaError where error.code == .fileWriteFileExists {
                throw OperationError.nameConflict
            }
        default: throw NSError(domain: NSPOSIXErrorDomain, code: Int(errorCode))
        }
    }

    private enum OperationError: LocalizedError {
        case nameConflict, invalidName

        var errorDescription: String? {
            switch self {
            case .nameConflict: return "An item with that name already exists in this folder."
            case .invalidName: return "Enter a file or folder name without a slash."
            }
        }
    }
}
