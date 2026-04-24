//
//  TweakCoordinate.swift
//  Copyright © 2026 Jason Fieldman.
//

import SwiftAsyncEx

public struct TweakCoordinate: Hashable, Sendable {
    public struct Table: Hashable, Sendable, ExpressibleByStringLiteral {
        public let table: String

        public init(_ table: String) {
            self.table = table
        }

        public init(stringLiteral value: String) {
            self.init(value)
        }
    }

    public struct Section: Hashable, Sendable, ExpressibleByStringLiteral {
        public let section: String

        public init(_ section: String) {
            self.section = section
        }

        public init(stringLiteral value: String) {
            self.init(value)
        }
    }

    public let table: Table
    public let section: Section
    public let row: String

    public init(_ table: Table, _ section: Section, _ row: String) {
        self.table = table
        self.section = section
        self.row = row
    }

    public var propertyKey: PersistentPropertyKey {
        PersistentPropertyKey(key: "\(table.table).\(section.section).\(row)")
    }
}
