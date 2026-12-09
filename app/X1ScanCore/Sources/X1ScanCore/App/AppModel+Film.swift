// SPDX-License-Identifier: MIT
import Foundation

/// Lot 2c, step B: the film fields of the image shown (Metadata › Film).
extension AppModel {
    /// The film fields the Metadata tool starts from: `read` (the file's
    /// XMP), else the recipe's, and the FlexColor preset's film when no
    /// film is named.
    public func filmFields(startingFrom read: FilmFields) -> FilmFields {
        let base = read.isEmpty ? (recipe.film ?? FilmFields()) : read
        return base.prefilled(stock: recipe.flexColor?.filmStock, brand: flexColorPresetBrand)
    }
}

/// Lot 2c, step B: the film fields applied to a roll of files
/// (File › Edit Metadata of Files…), the frame numbered in the files' order.
public struct RollNumbering: Sendable, Hashable {
    /// Number the frames; off: the frame is left as the template has it.
    public var enabled = true
    public var start = 1

    public init(enabled: Bool = true, start: Int = 1) {
        self.enabled = enabled
        self.start = start
    }

    /// The template for the frame at `index` (0 for the first, in name order).
    public func template(_ template: MetadataTemplate, at index: Int) -> MetadataTemplate {
        guard enabled else { return template }
        var out = template
        out.film.frame = String(start + index)
        return out
    }

    /// The frame index of each of `files` (sorted by name): files of the same
    /// name but their extension (a master and its raw TIFF, a DNG and a TIFF
    /// export) are one frame and share a number.
    public static func frameIndices(_ files: [URL]) -> [Int] {
        var indices: [Int] = []
        var seen: [String: Int] = [:]
        for file in files {
            let stem = file.deletingPathExtension().lastPathComponent.lowercased()
            if let index = seen[stem] {
                indices.append(index)
            } else {
                let index = seen.count
                seen[stem] = index
                indices.append(index)
            }
        }
        return indices
    }
}
