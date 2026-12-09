// SPDX-License-Identifier: MIT
import Foundation
import X1ScanCore

/// Texts of lot 2c, step B: the film fields of the metadata.
extension Strings {
    static var filmFieldsSection: String {
        String(localized: "film.section", defaultValue: "Film", comment: "Title of the film fields (Metadata tool, Settings › Metadata, Edit Metadata of Files…): film stock, camera, roll")
    }
    static var filmFieldsSectionHelp: String {
        String(localized: "film.section.help", defaultValue: "The film, camera and roll of the picture, written in X1 Scan’s XMP fields and, where they exist, in the standard ones Lightroom shows.", comment: "Tooltip of the film fields' title")
    }
    static var filmFieldFilm: String {
        String(localized: "film.film", defaultValue: "Film stock", comment: "Film fields: label of the film's brand and name")
    }
    static var filmFieldFilmHelp: String {
        String(localized: "film.film.help", defaultValue: "The film’s brand and name, also written as a keyword Film › brand › film. In the Metadata tool, the FlexColor preset chosen fills them when they are empty.", comment: "Tooltip of the film stock row; “Film › brand › film” is the keyword's hierarchy, its root word is translated")
    }
    static var filmFieldBrand: String {
        String(localized: "film.brand", defaultValue: "Brand", comment: "Film fields: placeholder of the film's brand")
    }
    static var filmFieldStock: String {
        String(localized: "film.stock", defaultValue: "Film", comment: "Film fields: placeholder of the film's name")
    }
    static var filmFieldFilmBrandAccessibility: String {
        String(localized: "film.brand.accessibility", defaultValue: "Film brand", comment: "VoiceOver label of the film's brand field")
    }
    static var filmFieldStockAccessibility: String {
        String(localized: "film.stock.accessibility", defaultValue: "Film name", comment: "VoiceOver label of the film's name field")
    }
    static var filmFieldISO: String {
        String(localized: "film.iso", defaultValue: "ISO", comment: "Film fields: label of the box speed and exposure index")
    }
    static var filmFieldISOHelp: String {
        String(localized: "film.iso.help", defaultValue: "The film’s box speed, then the speed it was exposed at; the exposed one (or the box speed) is written as the ISO Lightroom shows.", comment: "Tooltip of the ISO row of the film fields")
    }
    static var filmFieldBoxSpeed: String {
        String(localized: "film.boxSpeed", defaultValue: "Box", comment: "Film fields: placeholder and VoiceOver label of the box speed (nominal ISO)")
    }
    static var filmFieldExposureIndex: String {
        String(localized: "film.exposureIndex", defaultValue: "Exposed", comment: "Film fields: placeholder and VoiceOver label of the exposure index (ISO the film was shot at)")
    }
    static var filmFieldBoxSpeedAccessibility: String {
        String(localized: "film.boxSpeed.accessibility", defaultValue: "Box speed (ISO)", comment: "VoiceOver label of the box speed field of the film fields")
    }
    static var filmFieldExposureIndexAccessibility: String {
        String(localized: "film.exposureIndex.accessibility", defaultValue: "Exposure index (ISO)", comment: "VoiceOver label of the exposure index field of the film fields")
    }
    static var filmFieldNotGiven: String {
        String(localized: "film.notGiven", defaultValue: "Not given", comment: "VoiceOver label of “—” in the push/pull menu of the film fields")
    }
    static var rollTemplateHelp: String {
        String(localized: "film.batch.template.help", defaultValue: "The template whose filled fields are written; No Template: the film fields alone.", comment: "Tooltip of the template menu of Edit Metadata of Files…")
    }
    static var rollButtonHelp: String {
        String(localized: "film.batch.button.help", defaultValue: "Writes a template and film fields into files or a folder, frames numbered if you wish: inside TIFF and DNG files that already have XMP metadata, in a sidecar .xmp for masters and the others.", comment: "Tooltip of the Edit Metadata of Files… button, Settings › Metadata")
    }
    static var filmFieldDeveloper: String {
        String(localized: "film.developer", defaultValue: "Developer", comment: "Film fields: label of the developer (chemistry) and push/pull")
    }
    static var filmFieldDeveloperPrompt: String {
        String(localized: "film.developer.prompt", defaultValue: "Chemistry", comment: "Film fields: placeholder of the developer field, e.g. C-41, D-76")
    }
    static var filmFieldDeveloperHelp: String {
        String(localized: "film.developer.help", defaultValue: "The developer (C-41, D-76…), then the push (+) or pull (−) in stops.", comment: "Tooltip of the developer row of the film fields")
    }
    static var filmFieldPushPull: String {
        String(localized: "film.pushPull", defaultValue: "Push or pull", comment: "VoiceOver label of the push/pull menu of the film fields")
    }
    static var filmFieldPushPullHelp: String {
        String(localized: "film.pushPull.help", defaultValue: "Push (+) or pull (−) at development, in stops; — : not given.", comment: "Tooltip of the push/pull menu of the film fields")
    }
    static func filmFieldStops(_ stops: Int) -> String {
        stops > 0 ? "+\(stops)" : stops < 0 ? "−\(-stops)" : "0"
    }
    static var filmFieldCamera: String {
        String(localized: "film.camera", defaultValue: "Camera", comment: "Film fields: label of the camera's make and model")
    }
    static var filmFieldCameraHelp: String {
        String(localized: "film.camera.help", defaultValue: "The camera that took the picture: given, it replaces the scanner as the make and model of the exports (the scanner is kept in X1 Scan’s fields).", comment: "Tooltip of the camera row of the film fields")
    }
    static var filmFieldMake: String {
        String(localized: "film.make", defaultValue: "Make", comment: "Film fields: placeholder of the camera's make")
    }
    static var filmFieldModel: String {
        String(localized: "film.model", defaultValue: "Model", comment: "Film fields: placeholder of the camera's model")
    }
    static var filmFieldCameraMakeAccessibility: String {
        String(localized: "film.make.accessibility", defaultValue: "Camera make", comment: "VoiceOver label of the camera's make field")
    }
    static var filmFieldCameraModelAccessibility: String {
        String(localized: "film.model.accessibility", defaultValue: "Camera model", comment: "VoiceOver label of the camera's model field")
    }
    static var filmFieldLens: String {
        String(localized: "film.lens", defaultValue: "Lens", comment: "Film fields: label of the camera's lens")
    }
    static var filmFieldLensHelp: String {
        String(localized: "film.lens.help", defaultValue: "The camera’s lens: given, it replaces the holder as the lens of the exports (the holder is kept in X1 Scan’s fields).", comment: "Tooltip of the lens row of the film fields")
    }
    static var filmFieldRoll: String {
        String(localized: "film.roll", defaultValue: "Roll", comment: "Film fields: label of the roll number")
    }
    static var filmFieldRollHelp: String {
        String(localized: "film.roll.help", defaultValue: "The roll’s number, also written as the IPTC job identifier (Job in Lightroom), then the frame’s number.", comment: "Tooltip of the roll row of the film fields")
    }
    static var filmFieldFrame: String {
        String(localized: "film.frame", defaultValue: "Frame", comment: "Film fields: label of the frame number, next to the roll")
    }
    static var filmFieldFrameHelp: String {
        String(localized: "film.frame.help", defaultValue: "The frame’s number on the roll.", comment: "Tooltip of the frame field of the film fields")
    }
    static var filmFieldShotDate: String {
        String(localized: "film.shotDate", defaultValue: "Shot on", comment: "Film fields: label of the day the picture was taken")
    }
    static var filmFieldShotDateHelp: String {
        String(localized: "film.shotDate.help", defaultValue: "The day the picture was taken, written as the capture date Lightroom shows and sorts by.", comment: "Tooltip of the shot date row of the film fields")
    }
    static var filmFieldShotDateAdd: String {
        String(localized: "film.shotDate.add", defaultValue: "Add Date", comment: "Film fields: button that gives the shot date (today first, then editable)")
    }
    static var filmFieldShotDateAddHelp: String {
        String(localized: "film.shotDate.add.help", defaultValue: "Gives the day of the shot, today first: change it in the field.", comment: "Tooltip of Add Date, film fields")
    }
    static var filmFieldShotDateClear: String {
        String(localized: "film.shotDate.clear", defaultValue: "Remove the Date", comment: "Film fields: VoiceOver label and tooltip of × next to the shot date")
    }

    // MARK: File › Edit Metadata of Files…

    static func rollTitle(_ count: Int) -> String {
        String(localized: "film.batch.title", defaultValue: "Edit the metadata of \(count) files?", comment: "Confirmation of Edit Metadata of Files…; the number of files (plural forms in the catalog)")
    }
    static var rollMessage: String {
        String(localized: "film.batch.message", defaultValue: "The fields filled (the template’s, then the film fields below) replace those of the files. Pixels are never rewritten. TIFF and DNG files that already have XMP metadata are changed inside; masters, Hasselblad files and the others get a sidecar .xmp.", comment: "Confirmation of Edit Metadata of Files…")
    }
    static var rollTemplateNone: String {
        String(localized: "film.batch.noTemplate", defaultValue: "No Template", comment: "Edit Metadata of Files…: the template menu's item for the film fields alone")
    }
    static var rollNumbering: String {
        String(localized: "film.batch.numbering", defaultValue: "Number the frames from", comment: "Edit Metadata of Files…: checkbox, followed by the first frame number")
    }
    static var rollNumberingHelp: String {
        String(localized: "film.batch.numbering.help", defaultValue: "Gives each file its frame number, in the order of their names, from this number (0 to 9999); off: the files’ frame numbers do not change.", comment: "Tooltip of the frame numbering of Edit Metadata of Files…")
    }
    static var rollNumberingStart: String {
        String(localized: "film.batch.start", defaultValue: "First frame number", comment: "VoiceOver label of the first frame number, Edit Metadata of Files…")
    }
    static var rollNothingToWrite: String {
        String(localized: "film.batch.nothing", defaultValue: "Nothing to write: choose a template or fill in film fields.", comment: "Result of Edit Metadata of Files… with no template, no film field and no numbering")
    }
}
