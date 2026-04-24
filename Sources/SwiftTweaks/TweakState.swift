//
//  TweakState.swift
//  Copyright © 2026 Jason Fieldman.
//

struct TweakState<Output: TweakOutputType>: Codable, Equatable, Sendable {
    let value: Output
    let enabled: Bool
}
