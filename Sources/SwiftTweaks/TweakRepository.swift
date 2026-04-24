//
//  TweakRepository.swift
//  Copyright © 2026 Jason Fieldman.
//

import Foundation
import SwiftAsyncEx

/// Contains the main internal management of all registered tweaks.
@MainActor
public final class TweakRepository {
    public static let shared = TweakRepository()

    /// The storage engine used to persist tweak state. Replace this *before*
    /// any `Tweak` is constructed to inject a test engine — once a `Tweak`
    /// has been registered its underlying `PersistentProperty` is already
    /// bound to whatever engine was in use at that point.
    public static var storageEngine: any PersistentPropertyStorageEngine = {
        // Documents directory is always available on Apple platforms.
        try! FileStorageEngine(rootDirectory: .documents, subpath: "_tweaks_")
    }()

    var nodes: [TweakCoordinate: any NodeProviding] = [:]

    @MainActor
    protocol NodeProviding<Output>: AnyObject {
        associatedtype Output: TweakOutputType
        var coordinate: TweakCoordinate { get }
        var tweakType: TweakType<Output> { get }
        var persistentProperty: PersistentProperty<TweakState<Output>> { get }
        var outputIdentifier: ObjectIdentifier { get }
        func reset()
    }

    @MainActor
    final class Node<Output: TweakOutputType>: NodeProviding {
        let coordinate: TweakCoordinate
        let tweakType: TweakType<Output>
        let persistentProperty: PersistentProperty<TweakState<Output>>
        let outputIdentifier = ObjectIdentifier(Output.self)

        init(
            coordinate: TweakCoordinate,
            tweakType: TweakType<Output>
        ) {
            self.coordinate = coordinate
            self.tweakType = tweakType
            self.persistentProperty = PersistentProperty(
                storageEngine: TweakRepository.storageEngine,
                key: coordinate.propertyKey,
                defaultValue: tweakType.defaultState()
            )
        }

        func reset() {
            persistentProperty.modify {
                if $0 != tweakType.defaultState() {
                    $0 = tweakType.defaultState()
                }
            }
        }
    }

    public func allCoordinates() -> [TweakCoordinate] {
        Array(nodes.keys)
    }

    func node(for coordinate: TweakCoordinate) -> (any NodeProviding)? {
        nodes[coordinate]
    }

    /// Resets all tweaks in the specified table. If the parameter is nil it will
    /// reset all tweaks.
    public func reset(table: TweakCoordinate.Table? = nil) {
        allCoordinates()
            .filter { coord in table.flatMap { $0 == coord.table } ?? true }
            .forEach { node(for: $0)?.reset() }
    }

    /// Remove every registered node from the repository. Intended for test
    /// isolation — production code has no reason to call this.
    public func _resetForTesting() {
        nodes.removeAll()
    }

    func register<Output: TweakOutputType>(
        coordinate: TweakCoordinate,
        tweakType: TweakType<Output>
    ) -> PersistentProperty<TweakState<Output>> {
        let outputIdentifier = ObjectIdentifier(Output.self)
        if let testNode = nodes[coordinate] {
            guard testNode.outputIdentifier == outputIdentifier, let existingNode = testNode as? Node<Output> else {
                fatalError("Attempting to re-register tweak with coordinate \(coordinate) of different type (was \(testNode.outputIdentifier), now \(outputIdentifier)")
            }
            return existingNode.persistentProperty
        }

        let newNode = Node<Output>(
            coordinate: coordinate,
            tweakType: tweakType
        )

        nodes[coordinate] = newNode
        return newNode.persistentProperty
    }
}
