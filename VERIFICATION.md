# What was verified, and what was not (2026-12-13)

Nothing in this package was compiled or run. `nitrogen`, Xcode and Gradle could not be
used where it was written (no access to the npm registry). The TypeScript API was
type-checked against stub declarations of the peer libraries.

## Read in source before writing against it

| Dependency                    | Version                                               | Where from        | What was read                                                                                                                                                                                 |
| ----------------------------- | ----------------------------------------------------- | ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| HaishinKit                    | 2.3.3 (tag, commit 18f8d72, 2026-11-30), BSD-3-Clause | GitHub            | `RTMPConnection`, `RTMPStream`, `SRTConnection`, `SRTStream` public methods, `append(_:)`, `VideoCodecSettings` and `AudioCodecSettings` initializers, `RTMPStatus`, `Package.swift` products |
| StreamPack                    | 3.2.1 (commit 04f9ba3, 2026-12-03), Apache-2.0        | GitHub            | `StreamerPipeline.createEncodingOutput`, output start/stop/close/release, `DynamicEndpoint` selection of RTMP and SRT, codec config classes                                                   |
| Nitro Modules                 | 0.37.2 (tag)                                          | GitHub            | `Promise` API in Swift and Kotlin                                                                                                                                                             |
| React Native `spm_dependency` | React Native 0.75 and later                           | Callstack article | Syntax and the dynamic-frameworks requirement                                                                                                                                                 |

## Not verified

- That any of it compiles.
- `spm_dependency` with `kind: 'exactVersion'` (the article shows `upToNextMajorVersion`).
- Dynamic frameworks together with Vision Camera, Nitro and Anvil.
- Swift 5 language mode code calling HaishinKit's Swift 6 actors (expect concurrency warnings).
- `streampack-rtmp` and `streampack-srt` being published at 3.2.1 on Maven Central (the version comes from the repository's changelog).
- Adding a StreamPack output while another output is already streaming.
- Every `devDependencies` version in `package.json` other than Nitro and Vision Camera.
