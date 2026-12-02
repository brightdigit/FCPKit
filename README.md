# FCPKit

A Swift package for reading, mutating, and generating Final Cut Pro FCPXML
through typed Codable models (XMLCoder).

## Features

- **Typed FCPXML model**: Schema-shaped Swift types for the explicitly tested
  vocabulary (evidenced against checked-in FCPXML 1.13 and 1.14 fixtures),
  with ordered spine/anchored content and strong value types (`FCPTime`,
  `ResourceID`, …)
- **Create-first DSL** (`FCPKitDSL`): `Document` + result builders for
  authoring cuts from scratch — clips, cross dissolves, titles, anchored
  lanes — exported through the typed model (see ADR 0002)
- **Best-effort editing**: Supported content round-trips; unsupported XML may be
  omitted on encode (see [ADR 0001](docs/adr/0001-supported-schema-and-best-effort-editing.md))
- **Loss diagnostics**: `fcpxml-diff` reports dropped elements, attributes, and
  text after decode/re-encode
- **Typed generation**: Public initializers and `MulticamXMLBuilder` construct
  documents without raw XML templates
- **Scripting inspector** (`FCPKitScripting`, macOS): read-only ScriptingBridge
  view of a running Final Cut Pro
- **Version inspection**: Callers can classify declared versions as supported,
  older, newer, or malformed without treating a version string as full coverage

## Installation

Add FCPKit to your Swift package dependencies in `Package.swift`:

```swift
dependencies: [
    .package(url: "path/to/FCPKit", from: "0.1.0")
]
```

## Usage

### Basic Parsing

```swift
import FCPKit

let parser = FCPXMLParser()

// Parse from file
let fcpxml = try parser.parse(fileURL: URL(fileURLWithPath: "project.fcpxml"))

// Inspect declared version compatibility (does not imply full schema coverage)
print(fcpxml.versionCompatibility) // .supported, .older, .newer, ...

// Parse from string
let xmlString = "<?xml version=\"1.0\"?>..."
let fromString = try parser.parse(xmlString: xmlString)

// Parse from data
let data = try Data(contentsOf: url)
let fromData = try parser.parse(data: data)
```

### Accessing Data

```swift
print("FCPXML Version: \(fcpxml.version)")

if let resources = fcpxml.resources {
    print("Assets: \(resources.assets?.count ?? 0)")
    print("Formats: \(resources.formats?.count ?? 0)")
    print("Media: \(resources.media?.count ?? 0)")
}

if let library = fcpxml.library {
    print("Library location: \(library.location ?? "Unknown")")
    print("Events: \(library.events?.count ?? 0)")
}
```

### Typed Construction

```swift
import FCPKit

let document = FCPXML(
    version: FCPXMLVersion.supportedGenerationVersion.rawValue,
    resources: Resources(
        formats: [
            Format(
                id: "r1",
                name: "FFVideoFormat1920x1080p24",
                frameDuration: "1/24s",
                width: "1920",
                height: "1080",
                colorSpace: "1-1-1 (Rec. 709)"
            )
        ]
    ),
    library: Library(
        location: "file:///Users/Shared/Generated.fcpbundle/",
        events: [
            Event(name: "Typed Event", uid: "EVENT-UID")
        ]
    )
)

let parser = FCPXMLParser()
try parser.write(document, to: URL(fileURLWithPath: "output.fcpxml"))
```

Mutate an existing spine `asset-clip` with the FeaturePairs-shaped helpers:

```swift
var clip: AssetClip = /* from document */
clip.addMarker(name: "Cue", at: "5s")
clip.assignMusicRole()
try clip.setConstantSpeed(percent: 50, mediaDuration: "10s")
// Update parent sequence.duration when timeline length must change.
```

Multicam split-screen documents can also be built from two `VideoMetadata`
values via `FCPKitMediaTools.MulticamXMLBuilder` (typed encode; no smart
collections).

### Authoring with FCPKitDSL

`FCPKitDSL` is the create-first authoring surface: declare a `Document` with
result builders and export it through the typed model.

```swift
import FCPKit
import FCPKitDSL

struct TransitionsCut: Document {
    var body: some DocumentContent {
        Project(name: "DSL Transitions") {
            Sequence(format: .p1080p24) {
                AssetClip(leftURL)
                    .duration(FCPTime(numerator: 240, denominator: 24))
                    .audioRole("dialogue")
                Transition(.crossDissolve)
                AssetClip(rightURL)
                    .duration(FCPTime(numerator: 216, denominator: 24))
                    .audioRole("dialogue")
            }
        }
    }
}

let model = try TransitionsCut().export()   // -> FCPXML Codable model
try FCPXMLParser().write(model, to: URL(fileURLWithPath: "cut.fcpxml"))
```

Offsets pack automatically and transitions overlap the adjacent clips;
anchored content (titles, connected clips) attaches with
`.anchor(lane:)`. The `fcpxml-dsl` executable exports two smoke-test cuts
(`swift run fcpxml-dsl export`) and can send them to a running Final Cut Pro
(`swift run fcpxml-dsl verify-import`). Import verification evidence lives in
[`docs/manual/typed-generation-gate.md`](docs/manual/typed-generation-gate.md).

### Presentation demo

`FCPKitDemo` ships `PresentationDocument`, a starter deck of titled color
slides, transitions, and a bundled still image. Edit its `body` to author your
own cut, then export it:

```sh
swift run fcpxml-dsl export presentation
```

By default the command then imports the file into a **new Final Cut Pro
library** (see below). Pass `--no-open` to write the `.fcpxml` only, which needs
no library template: `swift run fcpxml-dsl export presentation --no-open`.

With no output path, the file goes to `presentation-export/presentation.fcpxml`
at the package root, located from the source file's path, so Xcode's Run writes
to the same place as `swift run`. Pass a path to write elsewhere:
`swift run fcpxml-dsl export presentation presentation.fcpxml`. The command
prints every absolute path it writes.

The bundled still is copied to `presentation-media/` beside the output, and the
`.fcpxml` references that copy, so keep the two together. A `.build` clean
doesn't break the export.

The project goes in a timestamped event, `FCPKit Presentation <timestamp>`.

Final Cut Pro can't create a library from an FCPXML `<library location>`; when
the location doesn't exist, it asks which open library to import into. So the
import starts from an **empty library template** you make once: in Final Cut
Pro choose File > New > Library, quit Final Cut Pro, and copy the `.fcpbundle`
to `presentation-export/Template.fcpbundle` (or pass
`--library-template <path>`). On each export the command:

1. copies the template to `presentation-export/FCPKit Presentation <timestamp>.fcpbundle`,
   skipping Final Cut's `.lock`, `.lock-dir`, `.lock-info`, `__Sync__`, and
   `__Temp` entries;
2. writes that copy as the `.fcpxml`'s `<library location>`
   (`PresentationDocument(libraryURL:eventName:)` from code);
3. opens the copy in Final Cut Pro and waits for it to be listed;
4. imports the `.fcpxml` and waits for the project to appear in that library's
   timestamped event.

Your other libraries are left alone. It prints the `.fcpxml`, media, template,
and library copy paths. The copies pile up in `presentation-export/`
(gitignored): close them in Final Cut Pro and delete them when you're done.

To import an existing file and confirm Final Cut Pro accepts it:

```sh
swift run fcpxml-dsl verify-import presentation.fcpxml
```

`verify-import` needs Automation permission, plus Accessibility for the
rejection-alert check. It passes once the project appears in any open library.
A file with no `<library location>` (such as the other `export` kinds) imports
into your **active library**, so remove that project by hand afterwards.

### Scripting inspector (macOS)

`FCPKitScripting` is a read-only ScriptingBridge inspector for the running Final
Cut Pro application (libraries → events → projects/sequences). It shares
`FCPTime` with the Codable model and does not automate export.

```swift
import FCPKitScripting

if FCPApplication.isFinalCutRunning() {
    let inspector = FCPLibraryInspector()
    let libraries = try inspector.libraries()
    for library in libraries {
        print(library.name, library.events.count)
    }
}
```

macOS apps that call into `FCPKitScripting` must declare
`NSAppleEventsUsageDescription` in `Info.plist` (explaining why the app needs to
control Final Cut Pro) and enable the
`com.apple.security.automation.apple-events` entitlement in the app target's
entitlements file. Without both, ScriptingBridge calls fail at runtime with a
sandbox/TCC error.

### Encoding Back to XML

```swift
let xmlString = try parser.encodeToString(fcpxml)
let data = try parser.encode(fcpxml)
try parser.write(fcpxml, to: URL(fileURLWithPath: "output.fcpxml"))
```

## Supported Vocabulary

FCPKit models the elements exercised by the checked-in fixtures and generation
tests, including resources, library/event/project/sequence, multicam,
transforms, crop, titles, transitions, parameters, and related timeline
structures. Decode success alone is not complete support; prefer
schema-completeness and focused round-trip tests.

`smart-collection` remains decodable when present in real exports. Generators
do not emit smart collections.

## Error Handling

```swift
do {
    let fcpxml = try parser.parse(fileURL: url)
    // Process FCPXML
} catch FCPXMLError.invalidXMLString {
    print("Invalid XML string provided")
} catch FCPXMLError.encodingFailed {
    print("Failed to encode FCPXML")
} catch FCPXMLError.unsupportedVersion(let version) {
    print("Malformed version declaration: \(version)")
} catch FCPXMLError.fileNotFound {
    print("FCPXML file not found")
} catch {
    print("Parsing error: \(error)")
}
```

## Requirements

- Swift 6.4+
- macOS 13+, iOS 16+, tvOS 16+, watchOS 9+
- XMLCoder 0.17.0+

## Testing

Run:

```bash
swift test
swift run fcpxml-diff schema-completeness Tests/FCPKitTests/TestData \
  --fail-if-total-exceeds 0
```

Checked-in real exports live under `Tests/FCPKitTests/TestData/` (FCPXML 1.13
and 1.14).
A zero-loss report is a regression signal for those fixtures, not proof of
complete schema coverage. Roadmap and remaining human evidence work are in
[`docs/NEXT_STEPS.md`](docs/NEXT_STEPS.md).

## License

This package is provided as-is for educational and development purposes.
