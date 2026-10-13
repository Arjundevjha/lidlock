# Graph Report - /Users/abc/Desktop/lidlock  (2026-10-13)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 186 nodes · 406 edges · 11 communities (9 shown, 2 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 54 edges (avg confidence: 0.8)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `89c09906`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- LidLockCoordinator
- BatteryState
- HermesAlertPayload
- MockPowerController
- MockWebhookSession
- PreferencesManager
- assertTrue
- Foundation
- LocalControlServer
- Package.swift
- package.sh

## God Nodes (most connected - your core abstractions)
1. `LidLockCoordinator` - 28 edges
2. `BatteryState` - 19 edges
3. `LocalControlServer` - 17 edges
4. `Foundation` - 14 edges
5. `MockBatteryMonitor` - 14 edges
6. `IOKitBatteryMonitor` - 14 edges
7. `HermesAlertPayload` - 14 edges
8. `runLidLockCoordinatorTests()` - 14 edges
9. `PowerControllerProtocol` - 12 edges
10. `PreferencesManager` - 12 edges

## Surprising Connections (you probably didn't know these)
- `runLidLockCoordinatorTests()` --calls--> `BatteryState`  [INFERRED]
  Tests/LidLockTests/LidLockCoordinatorTests.swift → Sources/LidLockLib/BatteryMonitor.swift
- `runLocalControlServerTests()` --calls--> `BatteryState`  [INFERRED]
  Tests/LidLockTests/LocalControlServerTests.swift → Sources/LidLockLib/BatteryMonitor.swift
- `runBatteryThresholdTests()` --calls--> `MockBatteryMonitor`  [INFERRED]
  Tests/LidLockTests/BatteryThresholdTests.swift → Sources/LidLockLib/BatteryMonitor.swift
- `runLidLockCoordinatorTests()` --calls--> `MockBatteryMonitor`  [INFERRED]
  Tests/LidLockTests/LidLockCoordinatorTests.swift → Sources/LidLockLib/BatteryMonitor.swift
- `runLocalControlServerTests()` --calls--> `MockBatteryMonitor`  [INFERRED]
  Tests/LidLockTests/LocalControlServerTests.swift → Sources/LidLockLib/BatteryMonitor.swift

## Import Cycles
- None detected.

## Communities (11 total, 2 thin omitted)

### Community 0 - "LidLockCoordinator"
Cohesion: 0.13
Nodes (16): AnyObject, App, AppKit, Date, Notification, NSApplicationDelegate, NSObject, Scene (+8 more)

### Community 1 - "BatteryState"
Cohesion: 0.19
Nodes (11): CFRunLoopSource, IOKit.ps, Sendable, BatteryMonitorDelegate, BatteryState, BatteryStateMachine, IOKitBatteryMonitor, MockBatteryMonitor (+3 more)

### Community 2 - "HermesAlertPayload"
Cohesion: 0.14
Nodes (19): Codable, CodingKey, Equatable, CodingKeys, batteryLevel, clamshellActive, device, event (+11 more)

### Community 3 - "MockPowerController"
Cohesion: 0.16
Nodes (12): Int32, LocalizedError, MockPowerController, PowerControllerError, helperExecutionFailed, helperNotInstalled, sleepFailed, Bool (+4 more)

### Community 4 - "MockWebhookSession"
Cohesion: 0.17
Nodes (12): Data, Error, HTTPURLResponse, DefaultWebhookSession, HermesWebhookClient, networkError, MockWebhookSession, WebhookSessionProtocol (+4 more)

### Community 5 - "PreferencesManager"
Cohesion: 0.12
Nodes (13): ObservableObject, AppView, Bool, String, Keys, PreferencesManager, Bool, Double (+5 more)

### Community 6 - "assertTrue"
Cohesion: 0.31
Nodes (14): StaticString, T, runBatteryThresholdTests(), runHermesWebhookTests(), runLocalControlServerTests(), assertEqual(), assertFalse(), assertNotNil() (+6 more)

### Community 7 - "Foundation"
Cohesion: 0.19
Nodes (5): Darwin, Foundation, LidLockLib, executeHttp(), String

### Community 8 - "LocalControlServer"
Cohesion: 0.22
Nodes (7): Network, NWConnection, NWListener, LocalControlServer, Bool, UInt16, Void

## Knowledge Gaps
- **14 isolated node(s):** `PackageDescription`, `AppKit`, `Darwin`, `IOKit.ps`, `event` (+9 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **2 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `LidLockCoordinator` connect `LidLockCoordinator` to `BatteryState`, `HermesAlertPayload`, `MockWebhookSession`, `PreferencesManager`, `Foundation`, `LocalControlServer`?**
  _High betweenness centrality (0.278) - this node is a cross-community bridge._
- **Why does `Foundation` connect `Foundation` to `BatteryState`, `MockPowerController`, `MockWebhookSession`, `PreferencesManager`, `assertTrue`, `LocalControlServer`?**
  _High betweenness centrality (0.132) - this node is a cross-community bridge._
- **Why does `runLidLockCoordinatorTests()` connect `LidLockCoordinator` to `BatteryState`, `MockPowerController`, `MockWebhookSession`, `assertTrue`, `Foundation`?**
  _High betweenness centrality (0.130) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `BatteryState` (e.g. with `runLidLockCoordinatorTests()` and `runLocalControlServerTests()`) actually correct?**
  _`BatteryState` has 2 INFERRED edges - model-reasoned connections that need verification._
- **Are the 3 inferred relationships involving `MockBatteryMonitor` (e.g. with `runBatteryThresholdTests()` and `runLidLockCoordinatorTests()`) actually correct?**
  _`MockBatteryMonitor` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `PackageDescription`, `AppKit`, `Darwin` to the rest of the system?**
  _14 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `LidLockCoordinator` be split into smaller, more focused modules?**
  _Cohesion score 0.1339031339031339 - nodes in this community are weakly interconnected._