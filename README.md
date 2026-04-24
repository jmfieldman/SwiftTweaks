# SwiftTweaks

SwiftTweaks is a runtime configuration and feature-toggle library for iOS apps. It lets you expose any value — a boolean flag, a text field, a set of options — behind a built-in settings screen that developers and QA can flip at runtime without a rebuild. Values persist across launches, and the same values can layer on top of server-delivered config with a consistent resolution order.

It is built on [SwiftAsyncEx](https://github.com/jmfieldman/SwiftAsyncEx); tweak state is held in `PersistentProperty` and the reactive glue uses Swift's `Observation` framework throughout. No Combine, no reactive operators, no scheduler.

## Why this exists

Apps accumulate a long tail of values that are "not quite a real setting and not quite a build flag":

- Feature flags gated behind server-side flags that QA needs to override locally.
- Debug endpoints — staging API URLs, mock-server toggles, timeout overrides.
- Experiment knobs engineers want to flip while triaging.
- Simple "turn this on for my build" switches that would otherwise live as hardcoded constants behind `#if DEBUG`.

Each one wants the same three things: somewhere to live in a UI, a default, and a way to forward through to real config in production. The library provides that uniformly so you stop reinventing it per-value.

The two pieces — a **Tweak** (the local override) and a **ConfigItem** (the resolved value a consumer reads) — compose so that production code reads one typed, observable value and doesn't care whether the current answer came from the tweak panel, the server, or the default.

## Core concepts

### `Tweak<Output>`

A single overridable value, addressed by a three-part coordinate: **table**, **section**, and **row**. The type parameter is any `Codable & Equatable & Sendable` value.

```swift
let endpoint = Tweak(
    "MyApp", "Network", "API Endpoint",
    type: .freeformString(default: "https://api.example.com")
)
```

`Table` and `Section` are distinct types — the positional parameters won't accept them in the wrong order — but both conform to `ExpressibleByStringLiteral`, so one-off tweaks stay terse. When a table or section is reused, promote it to a typed static and the call site picks it up with no syntactic change:

```swift
extension TweakCoordinate.Table {
    static var myApp: Self { .init("MyApp") }
}
extension TweakCoordinate.Section {
    static var network: Self { .init("Network") }
}

let endpoint = Tweak(
    .myApp, .network, "API Endpoint",
    type: .freeformString(default: "https://api.example.com")
)
```

State is held in a `PersistentProperty<TweakState<Output>>` backed by `FileStorageEngine` under `Documents/_tweaks_/`. It survives relaunches automatically.

### `TweakType<Output>`

The shape of the control. Four cases cover the common inputs:

- `.toggle(off:on:toggleDefaultOn:)` — a two-state switch between any two values of the same type.
- `.freeform(fromString:toString:default:)` — a text field with custom parse / render.
- `.selection(options:required:defaultIndex:)` — pick one from a list of values.
- `.namedSelection(options:required:defaultIndex:)` — pick one from a list of `(label, value)` pairs.

Convenience factories collapse the common shapes to a single call:

```swift
TweakType<Bool>.boolToggle(defaultOn: false)
TweakType<Bool>.tristateBool()                   // True / False / No override
TweakType<String>.freeformString(default: "…")
TweakType<String?>.freeformString(default: nil)
TweakType<Int>.freeformInt(default: 0)
TweakType<Int?>.freeformInt(default: nil)
```

`.freeform`, and non-required `.selection` / `.namedSelection`, have a "No Override" disabled state distinct from any specific value. `.toggle` and required selections are always enabled.

### `ConfigItem<Output, ConfigInput>`

The value your application actually reads. A `ConfigItem` composes three inputs, in order of precedence:

1. **Tweak** — if one is attached and currently enabled, its value wins.
2. **External config** — a resolver closure that maps server-delivered config to an `Output?`. Used when no tweak override is active and the resolver returns non-nil.
3. **Default** — the hardcoded fallback.

```swift
let apiEndpoint = ConfigItem<String, ServerConfig>(
    default: "https://api.example.com",
    tweak: endpointTweak,
    config: { serverConfig in serverConfig.apiEndpoint }
)
```

`ConfigItem` conforms to `PropertyProtocol<Output>` from SwiftAsyncEx, so consumers observe it via `.value`, `asAsyncSequence()`, or `withObservationTracking`. They do not need to know about the tweak, the server config, or the default — just that they are reading a typed, observable value.

Resolution is lazy: a `ConfigItem` does not subscribe to its sources until something reads `.value`. This matters when the server-config resolver has observable side effects (exposure logging, experiment assignment) — they fire when the value is actually consumed, not at registration time.

For visibility into *why* a consumer is getting a particular value, `exposedResolution` returns the `(type, value)` pair — `.default`, `.tweak`, or `.config` — where `type` identifies which source won.

### `ConfigContainer`

A protocol for grouping `ConfigItem`s (and nested containers) into a tree. `registerContainer(pathComponent:configProperty:)` walks the container via `Mirror`, assigns each `ConfigItem` its `itemName` / `parentPath` / `fullPath`, and hands each item the shared `configProperty` that delivers your server-side config.

```swift
@MainActor
final class NetworkConfigs: ConfigContainer {
    typealias ConfigInput = ServerConfig

    let apiEndpoint = ConfigItem<String, ServerConfig>(
        default: "https://api.example.com",
        config: { $0.apiEndpoint }
    )
    let timeout = ConfigItem<Int, ServerConfig>(
        default: 30,
        config: { $0.requestTimeout }
    )
}

@MainActor
final class AppConfigs: ConfigContainer {
    typealias ConfigInput = ServerConfig

    let network = NetworkConfigs()
    let featureFlags = FeatureFlagConfigs()
}

let configs = AppConfigs()
configs.registerContainer(pathComponent: "App", configProperty: serverConfigProperty)
```

`serverConfigProperty` is any `PropertyProtocol<ServerConfig?>` you vend from your server-config layer — typically a `Property(mirroring:)` around a `MutableProperty` or `PersistentProperty`. The container walk wires it into every `ConfigItem`, including deeply nested ones, so consumers read the resolved value with no awareness of the plumbing.

Expose the container through a protocol so consumers depend on the shape, not the implementation:

```swift
protocol NetworkConfiguring {
    var apiEndpoint: any PropertyProtocol<String> { get }
    var timeout: any PropertyProtocol<Int> { get }
}

extension NetworkConfigs: NetworkConfiguring {}
```

## UI integration

Present the built-in tweak panel:

```swift
let nav = UINavigationController(rootViewController: TweakViewController())
present(nav, animated: true)
```

`TweakViewController` lists every registered tweak grouped by table, with a per-table drill-down (`TweakFeaturesViewController`) that renders the appropriate control — switch, text field, or menu — for each tweak's type. A reset-all (and reset-one-table) affordance is included.

## Requirements

- Swift 5.9+
- iOS 17 / macOS 14 / tvOS 17 / watchOS 10

The UI controllers require UIKit and are compiled out on platforms where it is unavailable; the core library builds everywhere SwiftAsyncEx does.

## Installation

Add via Swift Package Manager:

```swift
.package(url: "https://github.com/jmfieldman/SwiftTweaks.git", from: "1.0.0")
```

and depend on the `SwiftTweaks` product from your target.

## License

MIT.
