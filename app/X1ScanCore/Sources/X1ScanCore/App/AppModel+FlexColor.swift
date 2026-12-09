// SPDX-License-Identifier: MIT
import Foundation

/// Lot 4, step B: an old 3F re-opened with its FlexColor settings
/// (docs/decisions.md, "Lot 4: FlexColor heritage").
extension AppModel {
    /// What the opened 3F's current version gives, when it can be taken: a
    /// 3F with settings and no recipe of its own (a recipe next to the file
    /// already says how to render it); nil otherwise.
    static func flexColorReprise(for opened: OpenedImage) -> FlexColorReprise? {
        guard opened.format == .flexColor3F, !opened.recipeFound, let block = opened.flexColorSettings,
              let current = block.current else { return nil }
        return FlexColorReprise(current, version: block.currentIndex, width: opened.image.width,
                                height: opened.image.height, metadata: opened.flexColorMetadata)
    }

    /// After a 3F is shown: its settings taken, offered or left, as
    /// Settings › Develop says.
    func offerFlexColorReprise(_ opened: OpenedImage) {
        pendingFlexColorReprise = nil
        // Nothing to take: no question (x1-ui, 2026-12-06).
        guard let reprise = Self.flexColorReprise(for: opened), !reprise.taken.isEmpty else { return }
        switch settings.flexColorReprise {
        case .always: applyFlexColorReprise(reprise)
        case .ask: pendingFlexColorReprise = reprise
        case .never: break
        }
    }

    /// The pending settings taken (the user said yes); one Undo step.
    public func acceptFlexColorReprise() {
        guard let reprise = pendingFlexColorReprise else { return }
        pendingFlexColorReprise = nil
        applyFlexColorReprise(reprise)
    }

    /// The pending settings left (the user said no).
    public func declineFlexColorReprise() {
        pendingFlexColorReprise = nil
    }

    /// `reprise` put into the recipe, one Undo step (⌘Z gives the image
    /// without them back).
    func applyFlexColorReprise(_ reprise: FlexColorReprise) {
        setRecipeUndoably(reprise.applied(to: recipe), actionName: flexColorRepriseActionName)
        leavePipetteIfUnavailable()
    }

    /// What the recipe keeps of FlexColor; nil when nothing was taken.
    public var flexColorHeritage: FlexColorHeritage? { recipe.flexColor }

    /// FlexColor's levels in the recipe (on or off); nil when there are none.
    public var flexColorLevels: FlexColorLevels? { recipe.conversion?.flexColorLevels }

    /// Develop › Conversion › FlexColor levels switched: off, Auto's levels
    /// and the density window apply again; the values are kept.
    public func setFlexColorLevelsEnabled(_ enabled: Bool) {
        guard var conversion = recipe.conversion, var levels = conversion.flexColorLevels,
              levels.enabled != enabled else { return }
        levels.enabled = enabled
        conversion.flexColorLevels = levels
        var updated = recipe
        updated.conversion = conversion
        setRecipeUndoably(updated, actionName: nil)
    }

    /// Develop › Conversion › FlexColor levels › Reset: the levels removed,
    /// Auto's back. One Undo step.
    public func resetFlexColorLevels(actionName: String? = nil) {
        guard recipe.conversion?.flexColorLevels != nil else { return }
        var updated = recipe
        updated.conversion?.flexColorLevels = nil
        setRecipeUndoably(updated, actionName: actionName)
    }

    /// The template an export writes: the default one, with the creator,
    /// copyright and caption taken from FlexColor over it (lot 4).
    /// The film fields (lot 2c) of the recipe over the template's, the
    /// preset's film when none is given.
    /// Without the film fields: `export()` adds them off the main thread, with
    /// those of the file or its sidecar (`MetadataTemplate.withFilm`), which
    /// may mean reading a large 3F.
    var exportBaseTemplate: MetadataTemplate? {
        var base = metadataTemplates.defaultTemplate
        if openedImage != nil, let taken = recipe.flexColor?.metadata {
            base = ImageMetadata.merged(base ?? MetadataTemplate(id: "flexcolor", name: "FlexColor"), with: taken)
        }
        return base
    }
}

extension AppModel {
    /// The conversion shown uses FlexColor's levels (Develop › Tones: no range, no Density).
    public var usesFlexColorLevels: Bool { activeConversion?.activeFlexColorLevels != nil }
}
