//
//  TweakTypeTests.swift
//  Copyright © 2026 Jason Fieldman.
//

import Foundation
import Testing
@testable import SwiftTweaks

@Suite(.timeLimit(.minutes(1)))
struct TweakTypeTests {
    // MARK: - toggle

    @Test func toggleDefaultOff() {
        let type: TweakType<Bool> = .toggle(off: false, on: true, toggleDefaultOn: false)
        #expect(type.defaultValue() == false)
        #expect(type.hasDisableState() == false)
        #expect(type.defaultState() == TweakState(value: false, enabled: true))
    }

    @Test func toggleDefaultOn() {
        let type: TweakType<Bool> = .toggle(off: false, on: true, toggleDefaultOn: true)
        #expect(type.defaultValue() == true)
        #expect(type.defaultState() == TweakState(value: true, enabled: true))
    }

    @Test func toggleWithNonBoolValues() {
        let type: TweakType<Int> = .toggle(off: 0, on: 99, toggleDefaultOn: true)
        #expect(type.defaultValue() == 99)
    }

    // MARK: - freeform

    @Test func freeformDefaults() {
        let type: TweakType<String> = .freeform(
            fromString: { $0 },
            toString: { $0 },
            default: "hello"
        )
        #expect(type.defaultValue() == "hello")
        #expect(type.hasDisableState() == true)
        #expect(type.defaultState() == TweakState(value: "hello", enabled: false))
    }

    // MARK: - selection

    @Test func selectionDefaultsToFirstIndexWhenUnspecified() {
        let type: TweakType<String> = .selection(options: ["a", "b", "c"])
        #expect(type.defaultValue() == "a")
        #expect(type.hasDisableState() == true)
        #expect(type.defaultState() == TweakState(value: "a", enabled: false))
    }

    @Test func selectionExplicitDefaultIndex() {
        let type: TweakType<String> = .selection(options: ["a", "b", "c"], defaultIndex: 2)
        #expect(type.defaultValue() == "c")
    }

    @Test func selectionRequiredHasNoDisableState() {
        let type: TweakType<String> = .selection(options: ["a"], required: true)
        #expect(type.hasDisableState() == false)
        #expect(type.defaultState() == TweakState(value: "a", enabled: true))
    }

    // MARK: - namedSelection

    @Test func namedSelectionDefaults() {
        let type: TweakType<Int> = .namedSelection(
            options: [("one", 1), ("two", 2), ("three", 3)]
        )
        #expect(type.defaultValue() == 1)
        #expect(type.hasDisableState() == true)
    }

    @Test func namedSelectionExplicitDefaultIndex() {
        let type: TweakType<Int> = .namedSelection(
            options: [("one", 1), ("two", 2), ("three", 3)],
            defaultIndex: 2
        )
        #expect(type.defaultValue() == 3)
    }

    @Test func namedSelectionRequiredHasNoDisableState() {
        let type: TweakType<Int> = .namedSelection(options: [("a", 1)], required: true)
        #expect(type.hasDisableState() == false)
    }

    // MARK: - convenience factories

    @Test func boolToggleDefaultOff() {
        let type = TweakType<Bool>.boolToggle()
        #expect(type.defaultValue() == false)
    }

    @Test func boolToggleDefaultOn() {
        let type = TweakType<Bool>.boolToggle(defaultOn: true)
        #expect(type.defaultValue() == true)
    }

    @Test func tristateBool() {
        let type = TweakType<Bool>.tristateBool()
        // Default is first option when no explicit index → true
        #expect(type.defaultValue() == true)
        // tristate is namedSelection, not required → has disable state
        #expect(type.hasDisableState() == true)
    }

    @Test func freeformStringWithDefault() {
        let type = TweakType<String>.freeformString(default: "x")
        #expect(type.defaultValue() == "x")
        switch type {
        case let .freeform(from, to, _):
            #expect(from("abc") == "abc")
            #expect(to("abc") == "abc")
        default:
            Issue.record("unexpected case")
        }
    }

    @Test func freeformOptionalString() {
        let type = TweakType<String?>.freeformString(default: nil)
        #expect(type.defaultValue() == nil)
        switch type {
        case let .freeform(from, _, _):
            #expect(from("abc") == "abc")
        default:
            Issue.record("unexpected case")
        }
    }

    @Test func freeformInt() {
        let type = TweakType<Int>.freeformInt(default: 42)
        #expect(type.defaultValue() == 42)
        switch type {
        case let .freeform(from, to, _):
            #expect(from("5") == 5)
            #expect(from("not a number") == 42) // fallback to default
            #expect(to(7) == "7")
        default:
            Issue.record("unexpected case")
        }
    }

    @Test func freeformOptionalInt() {
        let type = TweakType<Int?>.freeformInt(default: nil)
        #expect(type.defaultValue() == nil)
    }
}
