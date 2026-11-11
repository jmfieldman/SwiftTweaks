//
//  ConfigItem.swift
//  Copyright © 2026 Jason Fieldman.
//

import Foundation
import Observation
import SwiftAsyncEx

public struct ConfigItemDynamicResolution<Output: TweakOutputType>: Equatable, Sendable {
    public enum `Type`: String, Equatable, Sendable {
        case `default`
        case tweak
        case config
    }

    public let type: `Type`
    public let value: Output

    public init(type: Type, value: Output) {
        self.type = type
        self.value = value
    }
}

public protocol ConfigProviding<Output>: PropertyProtocol {
    associatedtype Output
}

protocol ConfigInputIngesting<ConfigInput> {
    associatedtype ConfigInput: Sendable
    @MainActor
    func registerConfigItemProperty(
        itemName: String,
        parentPath: String,
        fullPath: String,
        configProperty: any PropertyProtocol<ConfigInput?>
    )
}

@MainActor
@Observable
public final class ConfigItem<Output: TweakOutputType, ConfigInput: Sendable>: ConfigProviding, ConfigInputIngesting {
    @ObservationIgnored private var internalProperty: LazyContainer<MutableProperty<ConfigItemDynamicResolution<Output>>>!

    @ObservationIgnored private let defaultValue: Output
    @ObservationIgnored private let tweak: Tweak<Output>?
    @ObservationIgnored private let config: (@Sendable (ConfigInput) -> Output?)?
    @ObservationIgnored private var configProperty: (any PropertyProtocol<ConfigInput?>)?
    @ObservationIgnored private var observeTask: Task<Void, Never>?

    @ObservationIgnored public var itemName: String!
    @ObservationIgnored public var parentPath: String!
    @ObservationIgnored public var fullPath: String!

    public init(
        default: Output,
        tweak: Tweak<Output>? = nil,
        config: (@Sendable (ConfigInput) -> Output?)? = nil
    ) {
        self.defaultValue = `default`
        self.tweak = tweak
        self.config = config
        self.internalProperty = LazyContainer { [unowned self] in
            self.makeInternalProperty()
        }
    }

    func registerConfigItemProperty(
        itemName: String,
        parentPath: String,
        fullPath: String,
        configProperty: any PropertyProtocol<ConfigInput?>
    ) {
        self.itemName = itemName
        self.parentPath = parentPath
        self.fullPath = fullPath
        self.configProperty = configProperty
    }

    /// Returns the immediate resolution -- returns nil if the value has not
    /// been exposed/read by the user yet.
    public var exposedResolution: ConfigItemDynamicResolution<Output>? {
        guard internalProperty.resolved != nil else {
            return nil
        }
        return internalProperty.target.value
    }

    private func makeInternalProperty() -> MutableProperty<ConfigItemDynamicResolution<Output>> {
        guard let configProperty else {
            fatalError("Cannot access ConfigItem value before registering the config property")
        }

        let tweak = self.tweak
        let config = self.config
        let defaultValue = self.defaultValue

        let compute: @MainActor @Sendable () -> ConfigItemDynamicResolution<Output> = {
            let tweakState: TweakState<Output> = tweak?.internalProperty.value
                ?? TweakState(value: defaultValue, enabled: false)
            let configInput = configProperty.value
            if tweakState.enabled {
                return ConfigItemDynamicResolution(type: .tweak, value: tweakState.value)
            }
            if let configInput, let resolved = config?(configInput) {
                return ConfigItemDynamicResolution(type: .config, value: resolved)
            }
            return ConfigItemDynamicResolution(type: .default, value: defaultValue)
        }

        let mutable = MutableProperty(compute())

        observeTask = Task.observe(
            emitInitial: true,
            removeDuplicates: true,
            bindTo: mutable,
            expression: compute
        ) { [weak mutable] new in
            mutable?.value = new
        }

        return mutable
    }
}

// MARK: PropertyProtocol

public extension ConfigItem {
    var value: Output {
        internalProperty.target.value.value
    }
}

// MARK: Lazy

private final class LazyContainer<T> {
    private let build: () -> T
    private var resolvedValue: T?

    init(_ build: @escaping () -> T) {
        self.build = build
    }

    var target: T {
        if let resolvedValue {
            return resolvedValue
        }
        let built = build()
        resolvedValue = built
        return built
    }

    var resolved: T? { resolvedValue }
}
