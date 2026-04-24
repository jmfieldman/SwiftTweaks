//
//  TweaksIntegrationTests.swift
//  Copyright © 2026 Jason Fieldman.
//
//  All tests that touch `TweakRepository.shared` live under this serialized
//  suite — repo state is global, so parallel execution would race.
//

import Foundation
import SwiftAsyncEx
import Testing
@testable import SwiftTweaks

@MainActor
@Suite(.serialized, .timeLimit(.minutes(1)))
struct TweaksIntegrationTests {
    init() {
        TweakRepository.storageEngine = InMemoryStorageEngine()
        TweakRepository.shared._resetForTesting()
    }

    // MARK: - TweakRepository

    @MainActor
    @Suite(.serialized)
    struct RepositoryTests {
        init() {
            TweakRepository.storageEngine = InMemoryStorageEngine()
            TweakRepository.shared._resetForTesting()
        }

        @Test func registerReturnsStableProperty() {
            let coord = TweakCoordinate(.init("T"), .init("S"), "R")
            let first = TweakRepository.shared.register(coordinate: coord, tweakType: .boolToggle())
            let second = TweakRepository.shared.register(coordinate: coord, tweakType: .boolToggle())
            #expect(first === second)
        }

        @Test func registerPopulatesAllCoordinates() {
            let c1 = TweakCoordinate(.init("A"), .init("S"), "R1")
            let c2 = TweakCoordinate(.init("A"), .init("S"), "R2")
            _ = TweakRepository.shared.register(coordinate: c1, tweakType: .boolToggle())
            _ = TweakRepository.shared.register(coordinate: c2, tweakType: .boolToggle())
            let all = Set(TweakRepository.shared.allCoordinates())
            #expect(all == [c1, c2])
        }

        @Test func nodeLookup() {
            let coord = TweakCoordinate(.init("T"), .init("S"), "R")
            _ = TweakRepository.shared.register(coordinate: coord, tweakType: .boolToggle())
            #expect(TweakRepository.shared.node(for: coord) != nil)
            let missing = TweakCoordinate(.init("X"), .init("S"), "R")
            #expect(TweakRepository.shared.node(for: missing) == nil)
        }

        @Test func resetTableScopedAffectsOnlyThatTable() {
            let tableA = TweakCoordinate.Table("A")
            let tableB = TweakCoordinate.Table("B")
            let a = TweakCoordinate(tableA, .init("S"), "R")
            let b = TweakCoordinate(tableB, .init("S"), "R")
            let pa = TweakRepository.shared.register(coordinate: a, tweakType: .boolToggle(defaultOn: false))
            let pb = TweakRepository.shared.register(coordinate: b, tweakType: .boolToggle(defaultOn: false))

            pa.value = TweakState(value: true, enabled: true)
            pb.value = TweakState(value: true, enabled: true)

            TweakRepository.shared.reset(table: tableA)

            #expect(pa.value == TweakState(value: false, enabled: true))
            #expect(pb.value == TweakState(value: true, enabled: true))
        }

        @Test func resetAllAffectsEverything() {
            let a = TweakCoordinate(.init("A"), .init("S"), "R")
            let b = TweakCoordinate(.init("B"), .init("S"), "R")
            let pa = TweakRepository.shared.register(coordinate: a, tweakType: .boolToggle())
            let pb = TweakRepository.shared.register(coordinate: b, tweakType: .boolToggle())

            pa.value = TweakState(value: true, enabled: true)
            pb.value = TweakState(value: true, enabled: true)

            TweakRepository.shared.reset()

            #expect(pa.value == TweakState(value: false, enabled: true))
            #expect(pb.value == TweakState(value: false, enabled: true))
        }

        @Test func resetOnDisableableTweakReturnsToDisabled() {
            let coord = TweakCoordinate(.init("T"), .init("S"), "R")
            let p = TweakRepository.shared.register(
                coordinate: coord,
                tweakType: TweakType<String>.freeformString(default: "d")
            )
            p.value = TweakState(value: "custom", enabled: true)
            TweakRepository.shared.reset()
            #expect(p.value == TweakState(value: "d", enabled: false))
        }
    }

    // MARK: - Tweak

    @MainActor
    @Suite(.serialized)
    struct TweakTests {
        init() {
            TweakRepository.storageEngine = InMemoryStorageEngine()
            TweakRepository.shared._resetForTesting()
        }

        @Test func tweakInitRegistersWithRepository() {
            let tweak = Tweak("T", "S", "R", type: .boolToggle())
            #expect(TweakRepository.shared.node(for: tweak.coordinate) != nil)
            #expect(tweak.coordinate == TweakCoordinate("T", "S", "R"))
        }

        @Test func tweakReturnsSharedPersistentProperty() {
            let first = Tweak("T", "S", "R", type: .boolToggle())
            let second = Tweak("T", "S", "R", type: .boolToggle())
            #expect(first.internalProperty === second.internalProperty)
        }

        @Test func tweakStartsWithDefaultState() {
            let tweak = Tweak("T", "S", "R", type: .freeformString(default: "hello"))
            #expect(tweak.internalProperty.value == TweakState(value: "hello", enabled: false))
        }

        @Test func persistentPropertyRoundTripsThroughEngine() async throws {
            let tweak = Tweak("T", "S", "R", type: .freeformString(default: "d"))
            tweak.internalProperty.value = TweakState(value: "new", enabled: true)
            await tweak.internalProperty.awaitPendingFlush()

            let stored: TweakState<String>? = try TweakRepository.storageEngine.retrieve(
                key: tweak.coordinate.propertyKey
            )
            #expect(stored == TweakState(value: "new", enabled: true))
        }

        @Test func tweakAcceptsTypedStatics() {
            let tweak = Tweak(.onboarding, .general, "Some Row", type: .boolToggle())
            #expect(tweak.coordinate.table == .onboarding)
            #expect(tweak.coordinate.section == .general)
            #expect(tweak.coordinate.row == "Some Row")
        }
    }

    // MARK: - ConfigItem

    @MainActor
    @Suite(.serialized)
    struct ConfigItemTests {
        struct TestConfig: Sendable, Equatable {
            let endpoint: String?
            let retry: Int?
        }

        init() {
            TweakRepository.storageEngine = InMemoryStorageEngine()
            TweakRepository.shared._resetForTesting()
        }

        private func registerMock(_ item: any ConfigInputIngesting<TestConfig>, configProperty: any PropertyProtocol<TestConfig?>) {
            item.registerConfigItemProperty(
                itemName: "item",
                parentPath: "Root",
                fullPath: "Root.item",
                configProperty: configProperty
            )
        }

        @Test func usesDefaultWhenTweakOffAndConfigNil() {
            let cfg = MutableProperty<TestConfig?>(nil)
            let item = ConfigItem<String, TestConfig>(
                default: "D",
                config: { $0.endpoint }
            )
            registerMock(item, configProperty: cfg)

            #expect(item.value == "D")
            #expect(item.exposedResolution?.type == .default)
            #expect(item.exposedResolution?.value == "D")
        }

        @Test func usesConfigWhenTweakOffAndConfigProvides() {
            let cfg = MutableProperty<TestConfig?>(TestConfig(endpoint: "https://api", retry: nil))
            let item = ConfigItem<String, TestConfig>(
                default: "D",
                config: { $0.endpoint }
            )
            registerMock(item, configProperty: cfg)

            #expect(item.value == "https://api")
            #expect(item.exposedResolution?.type == .config)
        }

        @Test func fallsBackToDefaultWhenConfigReturnsNil() {
            let cfg = MutableProperty<TestConfig?>(TestConfig(endpoint: nil, retry: nil))
            let item = ConfigItem<String, TestConfig>(
                default: "D",
                config: { $0.endpoint }
            )
            registerMock(item, configProperty: cfg)

            #expect(item.value == "D")
            #expect(item.exposedResolution?.type == .default)
        }

        @Test func usesTweakWhenEnabled() {
            let tweak = Tweak("T", "S", "R", type: .freeformString(default: "td"))
            tweak.internalProperty.value = TweakState(value: "tweakVal", enabled: true)

            let cfg = MutableProperty<TestConfig?>(TestConfig(endpoint: "config", retry: nil))
            let item = ConfigItem<String, TestConfig>(
                default: "D",
                tweak: tweak,
                config: { $0.endpoint }
            )
            registerMock(item, configProperty: cfg)

            #expect(item.value == "tweakVal")
            #expect(item.exposedResolution?.type == .tweak)
        }

        @Test func tweakOffFallsThroughToConfig() {
            let tweak = Tweak("T", "S", "R", type: .freeformString(default: "td"))
            // Default state for freeform is enabled=false
            let cfg = MutableProperty<TestConfig?>(TestConfig(endpoint: "config", retry: nil))
            let item = ConfigItem<String, TestConfig>(
                default: "D",
                tweak: tweak,
                config: { $0.endpoint }
            )
            registerMock(item, configProperty: cfg)

            #expect(item.value == "config")
            #expect(item.exposedResolution?.type == .config)
        }

        @Test func exposedResolutionNilBeforeFirstRead() {
            let cfg = MutableProperty<TestConfig?>(nil)
            let item = ConfigItem<String, TestConfig>(
                default: "D",
                config: { $0.endpoint }
            )
            registerMock(item, configProperty: cfg)

            #expect(item.exposedResolution == nil)
            _ = item.value
            #expect(item.exposedResolution != nil)
        }

        @Test func updatesWhenTweakValueChanges() async {
            let tweak = Tweak("T", "S", "R", type: .freeformString(default: "td"))
            let cfg = MutableProperty<TestConfig?>(nil)
            let item = ConfigItem<String, TestConfig>(
                default: "D",
                tweak: tweak,
                config: { $0.endpoint }
            )
            registerMock(item, configProperty: cfg)

            #expect(item.value == "D")

            tweak.internalProperty.value = TweakState(value: "enabled", enabled: true)
            // Observation pump lags by one runloop tick.
            try? await Task.sleep(nanoseconds: 50_000_000)

            #expect(item.value == "enabled")
        }

        @Test func updatesWhenConfigInputChanges() async {
            let cfg = MutableProperty<TestConfig?>(nil)
            let item = ConfigItem<String, TestConfig>(
                default: "D",
                config: { $0.endpoint }
            )
            registerMock(item, configProperty: cfg)

            #expect(item.value == "D")

            cfg.value = TestConfig(endpoint: "server", retry: nil)
            try? await Task.sleep(nanoseconds: 50_000_000)

            #expect(item.value == "server")
        }
    }

    // MARK: - ConfigContainer

    @MainActor
    @Suite(.serialized)
    struct ConfigContainerTests {
        struct TestConfig: Sendable {
            let endpoint: String?
        }

        @MainActor
        final class Leaf: ConfigContainer {
            typealias ConfigInput = TestConfig
            let item = ConfigItem<String, TestConfig>(
                default: "D",
                config: { $0.endpoint }
            )
        }

        @MainActor
        final class Root: ConfigContainer {
            typealias ConfigInput = TestConfig
            let direct = ConfigItem<String, TestConfig>(
                default: "D",
                config: { $0.endpoint }
            )
            let sub = Leaf()
        }

        init() {
            TweakRepository.storageEngine = InMemoryStorageEngine()
            TweakRepository.shared._resetForTesting()
        }

        @Test func registerPopulatesPathsOnDirectChildren() {
            let root = Root()
            let cfg = MutableProperty<TestConfig?>(nil)
            root.registerContainer(pathComponent: "RootPath", configProperty: cfg)

            #expect(root.direct.itemName == "direct")
            #expect(root.direct.parentPath == "RootPath")
            #expect(root.direct.fullPath == "RootPath.direct")
        }

        @Test func registerRecursesIntoSubcontainers() {
            let root = Root()
            let cfg = MutableProperty<TestConfig?>(nil)
            root.registerContainer(pathComponent: "RootPath", configProperty: cfg)

            #expect(root.sub.item.itemName == "item")
            #expect(root.sub.item.parentPath == "RootPath.sub")
            #expect(root.sub.item.fullPath == "RootPath.sub.item")
        }

        @Test func registeredChildResolvesFromConfigInput() {
            let root = Root()
            let cfg = MutableProperty<TestConfig?>(TestConfig(endpoint: "api"))
            root.registerContainer(pathComponent: "Root", configProperty: cfg)

            #expect(root.direct.value == "api")
            #expect(root.sub.item.value == "api")
        }
    }
}

// MARK: - Typed statics used by `TweakTests.tweakAcceptsTypedStatics`

private extension TweakCoordinate.Table {
    static var onboarding: TweakCoordinate.Table { .init("Onboarding") }
}

private extension TweakCoordinate.Section {
    static var general: TweakCoordinate.Section { .init("General") }
}
