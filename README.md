<a href="https://gauthamvijay.com">
  <picture>
    <img alt="react-native-nitro-media-live-stream" src="./docs/img/banner.png" />
  </picture>
</a>

# react-native-nitro-media-live-stream

**React Native Nitro Module** for **RTMP and SRT live streaming** from a [react-native-vision-camera](https://github.com/mrousavy/react-native-vision-camera) v5 camera — a publisher you attach to the camera output of [react-native-nitro-vision-camera-anvil](https://github.com/Gautham495/react-native-nitro-vision-camera-anvil), so one camera can record crash-safe HLS to disk and push a live stream at the same time.

---

> [!WARNING]
>
> **Beta.** RTMPS and SRT publishing both work on iOS and Android (tested against Cloudflare Stream). The library needs more testing across devices, streaming servers and network conditions before a stable release, so expect rough edges and please report what you find.

> [!NOTE]
>
> - This library captures nothing itself. The Anvil output is the shared capture core: one camera, one microphone, any number of consumers. Anvil's recorder is one consumer (HLS segments on disk, crash recovery). This library adds another (a live connection). They run together or alone.
> - It does **not** implement a protocol or an encoder. iOS uses [HaishinKit](https://github.com/HaishinKit/HaishinKit.swift) (`RTMPStream` / `SRTStream`). Android uses [StreamPack](https://github.com/ThibaultBee/StreamPack)'s RTMP and SRT endpoints.
> - The live stream has its own encoder on both platforms. Its bit rate is independent of the recording, and stopping one does not touch the other.
>
> **What you get out of the box:**
>
> - `MediaLiveStream.createPublisher(output, { url, streamKey, videoBitRate, audioBitRate })`
> - `rtmp://`, `rtmps://` and `srt://`
> - `idle → connecting → live → failed` state with listeners
> - Recording and streaming from the same camera at once
>
> **What this library does NOT do** (by design):
>
> - **No recording and no recovery.** That is the Anvil package.
> - **No automatic reconnect.** On `failed`, call `start()` again with your own policy.
> - **No connect timeout yet.** A wrong address stays at `connecting` until the operating system gives up; call `stop()` to leave sooner.
> - **No adaptive bit rate.**
> - **No playback or ingest server.**

---

## 📦 Installation

```bash
yarn add react-native-nitro-media-live-stream react-native-nitro-vision-camera-anvil react-native-vision-camera react-native-nitro-image react-native-nitro-modules
```

`ios/Podfile`:

```ruby
use_frameworks! :linkage => :dynamic
```

```bash
cd ios && pod install
```

> [!IMPORTANT]
>
> - **iOS**: in beta 🧪
>   - HaishinKit 2.x ships only as a Swift package. The podspec pulls it in with React Native's `spm_dependency`, which requires **`use_frameworks! :linkage => :dynamic`** in your Podfile. Whether Vision Camera, Nitro and Anvil all build as dynamic frameworks in your app is the first thing to check.
>   - SRT needs OpenSSL, which comes as a prebuilt framework. The library embeds it in your app during `pod install` (`ios/live_spm_embed.rb`); there is no manual Xcode step.
>   - Apps that use **static** frameworks (for example React Native Firebase in CocoaPods mode with `use_frameworks! :linkage => :static`) cannot install this library as it stands, because a Podfile has one linkage for the whole app. React Native Firebase's SPM mode uses dynamic linkage and is compatible.
>   - iOS 15.1+
> - **Android**: in beta 🧪
>   - A second StreamPack encoding output on the Anvil pipeline, with the RTMP or SRT endpoint
>   - `INTERNET` permission is declared by this library and merged automatically
>   - Android 7.0+ (API 24+)
> - React Native 0.75+ with the New Architecture, plus everything the Anvil package requires.

---

## 🧠 Overview

|         | Capture (from the Anvil output)                   | Encode and send                                                   |
| ------- | ------------------------------------------------- | ----------------------------------------------------------------- |
| iOS     | Camera frames and microphone buffers on one clock | HaishinKit 2.3.3 (`RTMPStream` / `SRTStream`)                     |
| Android | The output's StreamPack pipeline                  | A second StreamPack encoding output with the RTMP or SRT endpoint |

---

## ⚙️ Basic Usage

```tsx
import { useMemo } from 'react';
import { Camera, useCameraDevice } from 'react-native-vision-camera';
import { VisionCameraAnvil } from 'react-native-nitro-vision-camera-anvil';
import { MediaLiveStream } from 'react-native-nitro-media-live-stream';

function Screen() {
  const device = useCameraDevice('back');
  const output = useMemo(
    () =>
      VisionCameraAnvil.createOutput({
        targetWidth: 1280,
        targetHeight: 720,
        enableAudio: true,
      }),
    []
  );

  async function goLive() {
    const publisher = await MediaLiveStream.createPublisher(output, {
      url: 'rtmp://live.example.com/app',
      streamKey: 'my-stream-key',
      videoBitRate: 2_500_000,
    });
    publisher.addStateListener((state) => console.log('live state', state));
    publisher.addErrorListener((error) => console.warn(error.message));
    await publisher.start(); // resolves when the server accepted the stream
    // ...
    await publisher.stop();
  }

  return (
    <Camera
      device={device}
      isActive={true}
      outputs={[output]}
      style={{ flex: 1 }}
    />
  );
}
```

SRT: `url: 'srt://host:9998?streamid=...'`, no `streamKey`.

### Recording at the same time

```ts
const recorder = await VisionCameraAnvil.createRecorder(output, recorderConfig);
await recorder.start();
```

Same output, nothing else to wire.

---

## 🧪 Testing with Cloudflare Stream

The quickest way to see a stream end to end is a Cloudflare Stream live input. It accepts both RTMPS and SRT, and the dashboard shows a live preview, so you need no local server and no player.

1. In the Cloudflare dashboard, open **Images & Stream → Live inputs** and create a live input.
2. Open it. Under **Start Broadcasting** you will find the connection details for each protocol.

**RTMPS**

| Field in the dashboard | Where it goes                                                             |
| ---------------------- | ------------------------------------------------------------------------- |
| RTMPS URL              | `url`, without the trailing slash: `rtmps://live.cloudflare.com:443/live` |
| RTMPS Key              | `streamKey`                                                               |

**SRT**

Pass the whole SRT URL as `url` and leave `streamKey` out:

```
srt://live.cloudflare.com:778?passphrase=<passphrase>&streamid=<stream id>
```

3. Call `publisher.start()` (in the example app: fill in the fields and tap **Go live**). The state goes to `live` and the live input's page shows the preview a few seconds later.

Notes:

- Use a real device or the Android emulator. The iOS Simulator has no camera, so there are no frames to send.
- The key and the passphrase are credentials. Do not commit them, and regenerate them if they leak.
- SRT uses UDP. If it stays at `connecting` on one network, try another before suspecting the app.
- **Stuck at `connecting`?** Nothing is answering at that address. There is no connect timeout yet, so the state stays `connecting` until the operating system gives up or you call `stop()`.

Any other RTMP, RTMPS or SRT ingest (YouTube, Twitch, your own server) works the same way: its URL goes in `url` and its key in `streamKey`.

---

## 🧾 API

### `MediaLiveStream.createPublisher(output, config)`

| Config field   | Default |                                                                    |
| -------------- | ------- | ------------------------------------------------------------------ |
| `url`          |         | `rtmp://`, `rtmps://` or `srt://`                                  |
| `streamKey`    |         | RTMP only. Without it, the last path component of `url` is the key |
| `videoBitRate` | 2500000 |                                                                    |
| `audioBitRate` | 128000  |                                                                    |

Resolution, frame rate and audio on/off come from the Anvil output.

## 📡 Events

| Member             |                                              |
| ------------------ | -------------------------------------------- |
| `state`            | `idle`, `connecting`, `live`, `failed`       |
| `start()`          | Resolves when the server accepted the stream |
| `stop()`           |                                              |
| `addStateListener` | Every state change                           |
| `addErrorListener` | Connection or pipeline failure               |

---

## 🔐 Permissions

Camera and microphone are declared by your app, as for Vision Camera. On Android this library adds `android.permission.INTERNET`.

---

## 🧱 Platform notes

**iOS**

- The live stream is always H.264 (High profile), whatever codec the Anvil output records with.
- When the network is slow, waiting buffers are dropped oldest first (at most 120 are queued), so the stream stays live instead of falling behind.
- A lost RTMP connection is detected from HaishinKit's connection status. A lost SRT connection is not detected; the state stays `live`.

**Android**

- The live output uses the same resolution, frame rate and codec as the Anvil output; only the bit rate differs.
- A lost connection is detected from the output's error flow.

---

## 🧩 Supported Platforms

| Platform             | Status                 |
| -------------------- | ---------------------- |
| **iOS**              | 🧪 Beta                |
| **Android**          | 🧪 Beta                |
| **iOS Simulator**    | ❌ No camera           |
| **Android Emulator** | ⚠️ Virtual camera only |

---

## 🔧 Building the library

```sh
yarn install
yarn nitrogen        # generates nitrogen/generated from src/specs/*.nitro.ts
yarn typecheck
```

`nitrogen/generated/` must be committed and shipped in the npm package.

This library takes Vision Camera's `CameraOutput` in its Nitro spec and uses Anvil's native classes. That needs:

1. **`react-native-vision-camera` installed in the library root** (`devDependencies`). Without it Nitrogen fails with `The TypeScript type "CameraOutput" resolved to any`.
2. **Gradle**: `project(":react-native-vision-camera")` and `project(":react-native-nitro-vision-camera-anvil")`, plus `streampack-core`, `streampack-rtmp` and `streampack-srt`.
3. **CMake**: `find_package(react-native-vision-camera REQUIRED)` and link `react-native-vision-camera::VisionCamera`.
4. **Podspec**: `s.dependency 'VisionCamera'`, `s.dependency 'NitroVisionCameraAnvil'` and the HaishinKit `spm_dependency`.

The example app must depend on `react-native-nitro-vision-camera-anvil`, `react-native-vision-camera`, `react-native-nitro-image` and `react-native-nitro-modules` itself, so that autolinking creates those Gradle projects and pods.

---

## 🤝 Contributing

Contributions are welcome!

- [Development Workflow](CONTRIBUTING.md#development-workflow)
- [Sending a Pull Request](CONTRIBUTING.md#sending-a-pull-request)
- [Code of Conduct](CODE_OF_CONDUCT.md)

---

## 🪪 License

MIT © [**Gautham Vijayan**](https://gauthamvijay.com)

---

Made with ❤️ and [**Nitro Modules**](https://nitro.margelo.com)
