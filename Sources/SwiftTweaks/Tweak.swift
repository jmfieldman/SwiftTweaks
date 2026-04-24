//
//  Tweak.swift
//  Copyright © 2026 Jason Fieldman.
//

import SwiftAsyncEx

@MainActor
public final class Tweak<Output: TweakOutputType> {
    let internalProperty: PersistentProperty<TweakState<Output>>
    let coordinate: TweakCoordinate
    let type: TweakType<Output>

    public init(
        _ table: TweakCoordinate.Table,
        _ section: TweakCoordinate.Section,
        _ row: String,
        type: TweakType<Output>
    ) {
        self.coordinate = TweakCoordinate(table, section, row)
        self.type = type
        self.internalProperty = TweakRepository.shared.register(
            coordinate: coordinate,
            tweakType: type
        )
    }
}
