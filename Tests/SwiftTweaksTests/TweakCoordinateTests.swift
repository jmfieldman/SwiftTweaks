//
//  TweakCoordinateTests.swift
//  Copyright © 2026 Jason Fieldman.
//

import Foundation
import Testing
@testable import SwiftTweaks

@Suite(.timeLimit(.minutes(1)))
struct TweakCoordinateTests {
    @Test func componentsRoundTrip() {
        let coord = TweakCoordinate(.init("MyApp"), .init("Features"), "Enable")
        #expect(coord.table.table == "MyApp")
        #expect(coord.section.section == "Features")
        #expect(coord.row == "Enable")
    }

    @Test func hashableEquality() {
        let a = TweakCoordinate(.init("T"), .init("S"), "R")
        let b = TweakCoordinate(.init("T"), .init("S"), "R")
        let c = TweakCoordinate(.init("T"), .init("S"), "X")
        #expect(a == b)
        #expect(a != c)
        #expect(a.hashValue == b.hashValue)
    }

    @Test func propertyKeyFormat() {
        let coord = TweakCoordinate(.init("MyApp"), .init("Features"), "Enable")
        #expect(coord.propertyKey.key == "MyApp.Features.Enable")
        #expect(coord.propertyKey.subKey == nil)
    }

    @Test func propertyKeySanitizesIllegalChars() {
        // Space in row name → sanitized to underscore in the on-disk index.
        let coord = TweakCoordinate(.init("My App"), .init("Sec"), "Row/1")
        #expect(coord.propertyKey.key == "My App.Sec.Row/1")
        #expect(coord.propertyKey.sanitizedIndex == "My_App.Sec.Row_1")
    }

    // MARK: - ExpressibleByStringLiteral

    @Test func tableStringLiteralConstructs() {
        let t: TweakCoordinate.Table = "Onboarding"
        #expect(t == TweakCoordinate.Table("Onboarding"))
        #expect(t.table == "Onboarding")
    }

    @Test func sectionStringLiteralConstructs() {
        let s: TweakCoordinate.Section = "General"
        #expect(s == TweakCoordinate.Section("General"))
        #expect(s.section == "General")
    }

    @Test func coordinateAcceptsLiteralsInline() {
        // Both the typed-static and string-literal forms build the same
        // coordinate. The parameter types still prevent argument-order
        // mixups — `TweakCoordinate("Onboarding", "General", "Row")` is a
        // compile error if you swap positional args to a different labeled
        // init; here we verify the literal form produces the expected value.
        let coord = TweakCoordinate("Onboarding", "General", "Row")
        #expect(coord.table.table == "Onboarding")
        #expect(coord.section.section == "General")
        #expect(coord.row == "Row")
    }

    // MARK: - Typed-statics pattern

    @Test func typedStaticsPatternWorks() {
        let coord = TweakCoordinate(.onboarding, .general, "New User Autogen")
        #expect(coord.table == .onboarding)
        #expect(coord.section == .general)
    }
}

// MARK: - Example of typed-statics usage

private extension TweakCoordinate.Table {
    static var onboarding: TweakCoordinate.Table { .init("Onboarding") }
}

private extension TweakCoordinate.Section {
    static var general: TweakCoordinate.Section { .init("General") }
}
