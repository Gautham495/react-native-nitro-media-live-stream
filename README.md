# react-native-nitro-media-live-stream

RTMP and SRT live streaming from a [react-native-vision-camera](https://github.com/mrousavy/react-native-vision-camera) v5 camera.

It does not capture anything itself. It attaches a publisher to the camera output of
[react-native-nitro-vision-camera-anvil](https://github.com/Gautham495/react-native-nitro-vision-camera-anvil),
which is the shared capture core: one camera, one microphone, and any number of
consumers. Anvil's recorder is one consumer (HLS segments on disk, crash recovery).
This library adds another (a live connection). They run together or alone.

> **Status: not compiled yet.** The native code was written against the sources of
> HaishinKit 2.3.3, StreamPack 3.2.1, Vision Camera 5.2.5 and Nitro Modules 0.37.2. It
> has not been built or run. See [Testing checklist](#testing-checklist).

## How it works

|         | Capture (from the Anvil output)                   | Encode and send                                                                                 |
| ------- | ------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| iOS     | Camera frames and microphone buffers on one clock | [HaishinKit](https://github.com/HaishinKit/HaishinKit.swift) 2.3.3 (`RTMPStream` / `SRTStream`) |
| Android | The output's StreamPack pipeline                  | A second StreamPack encoding output with the RTMP or SRT endpoint                               |

The live stream has its own encoder on both platforms. Its bit rate is independent of
the recording, and stopping one does not touch the other.

## Requirements

- Everything `react-native-nitro-vision-camera-anvil` requires
- React Native 0.75 or newer (for `spm_dependency` in the podspec)
- iOS: HaishinKit 2.x ships only as a Swift package. React Native's Swift-package
  support for pods requires **`use_frameworks! :linkage => :dynamic`** in your Podfile.
  Whether Vision Camera and Nitro build cleanly as dynamic frameworks in your app is
  the first thing to check.
- Android: `INTERNET` permission (declared by this library)

## Installation

```sh
yarn add react-native-nitro-media-live-stream react-native-nitro-vision-camera-anvil react-native-vision-camera react-native-nitro-modules
```

`ios/Podfile`:

```ruby
use_frameworks! :linkage => :dynamic
```

```sh
cd ios && pod install
```

## Usage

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
    await publisher.start();
    // later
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

Recording at the same time is just `VisionCameraAnvil.createRecorder(output, ...)` on
the same output.

## API

### `MediaLiveStream.createPublisher(output, config)`

| Config field   | Default |                                                                     |
| -------------- | ------- | ------------------------------------------------------------------- |
| `url`          |         | `rtmp://`, `rtmps://` or `srt://`                                   |
| `streamKey`    |         | RTMP only. Without it, the last path component of `url` is the key. |
| `videoBitRate` | 2500000 |                                                                     |
| `audioBitRate` | 128000  |                                                                     |

Resolution, frame rate and audio on/off come from the Anvil output.

### Publisher

- `state`: `idle`, `connecting`, `live`, `failed`
- `start()`: resolves when the server accepted the stream
- `stop()`
- `addStateListener`, `addErrorListener`

There is no automatic reconnect. On `failed`, call `start()` again.

## Platform notes

**iOS**

- The live stream is always H.264 (High profile), whatever codec the Anvil output
  records with.
- When the network is slow, waiting buffers are dropped oldest first (at most 120 are
  queued), so the stream stays live instead of falling behind.
- A lost RTMP connection is detected from HaishinKit's connection status. HaishinKit's
  SRT connection has no status stream, so a lost SRT connection is not detected; the
  state stays `live`.

**Android**

- The live output uses the same resolution, frame rate and codec as the Anvil output.
  StreamPack cannot change the source configuration while another output is encoding,
  so only the bit rate differs.
- A lost connection is detected from the output's error flow.
- No adaptive bit rate is configured. StreamPack has bit rate regulators for SRT; they
  are not wired up here.

## Testing checklist

Nothing below has been verified on a device.

1. iOS: `pod install` with dynamic frameworks. Confirm HaishinKit resolves and that
   Vision Camera, Nitro and Anvil still build.
2. `yarn nitrogen`, build both platforms. Expect compile errors to fix.
3. Publish RTMP to a local server (`ffplay -listen 1 -i rtmp://0.0.0.0:1935/s/key`) and
   SRT (`ffplay 'srt://0.0.0.0:9998?mode=listener'`). Check picture, sound and sync.
4. Record with Anvil and publish at the same time. Stop each independently.
5. Start the publisher while a recording is already running, on Android in particular
   (a second output joins a pipeline that is streaming).
6. Kill the server mid-stream. Expect `failed` and an error event (not for SRT on iOS).
7. Background the app while live.
8. Front camera and landscape: check orientation on the receiving side.

## License

MIT
