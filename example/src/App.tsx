import { useEffect, useMemo, useRef, useState } from 'react';
import { Button, StyleSheet, Text, TextInput, View } from 'react-native';
import { Camera, useCameraDevice } from 'react-native-vision-camera';
import { VisionCameraAnvil } from 'react-native-nitro-vision-camera-anvil';
import {
  MediaLiveStream,
  type LiveListenerSubscription,
  type LivePublisher,
  type LivePublisherState,
} from 'react-native-nitro-media-live-stream';

/**
 * 1. Ask for camera and microphone permission.
 * 2. Show the camera through the Anvil output (the shared capture core).
 * 3. Publish it to an RTMP or SRT server.
 *
 * For a local test, run MediaMTX on your computer and publish to
 * `rtmp://<computer-ip>:1935/live` with the stream key `test`.
 */
export default function App() {
  const device = useCameraDevice('back');
  // The Anvil output owns the capture pipeline. Create it once.
  const output = useMemo(
    () =>
      VisionCameraAnvil.createOutput({
        targetWidth: 1280,
        targetHeight: 720,
        frameRate: 30,
        enableAudio: true,
      }),
    []
  );

  const [hasPermission, setHasPermission] = useState(false);
  const [url, setUrl] = useState('rtmp://192.168.1.10:1935/live');
  const [streamKey, setStreamKey] = useState('test');
  const [state, setState] = useState<LivePublisherState>('idle');
  const [message, setMessage] = useState('');
  const publisherRef = useRef<LivePublisher | null>(null);
  const subscriptionsRef = useRef<LiveListenerSubscription[]>([]);

  useEffect(() => {
    (async () => {
      const camera = await VisionCameraAnvil.requestCameraPermission();
      const microphone = await VisionCameraAnvil.requestMicrophonePermission();
      setHasPermission(camera === 'granted' && microphone === 'granted');
    })().catch((error) => setMessage(String(error)));
    return () => {
      subscriptionsRef.current.forEach((subscription) => subscription.remove());
      publisherRef.current?.stop().catch(() => {});
    };
  }, []);

  async function goLive() {
    setMessage('');
    try {
      subscriptionsRef.current.forEach((subscription) => subscription.remove());
      const isSrt = url.startsWith('srt://');
      const publisher = await MediaLiveStream.createPublisher(output, {
        url,
        // SRT carries its stream id in the URL; only RTMP uses a stream key.
        streamKey: isSrt || streamKey === '' ? undefined : streamKey,
        videoBitRate: 2_500_000,
        audioBitRate: 128_000,
      });
      publisherRef.current = publisher;
      subscriptionsRef.current = [
        publisher.addStateListener(setState),
        publisher.addErrorListener((error) => setMessage(error.message)),
      ];
      // Resolves when the server accepted the stream.
      await publisher.start();
    } catch (error) {
      setMessage(String(error));
    }
  }

  async function stop() {
    try {
      await publisherRef.current?.stop();
    } catch (error) {
      setMessage(String(error));
    }
  }

  if (!hasPermission || device == null) {
    return (
      <View style={styles.center}>
        <Text>
          {device == null
            ? 'No camera found'
            : 'Camera and microphone permission are required'}
        </Text>
        {message !== '' && <Text>{message}</Text>}
      </View>
    );
  }

  const busy = state === 'connecting' || state === 'live';

  return (
    <View style={styles.container}>
      <Camera
        style={styles.camera}
        device={device}
        isActive={true}
        outputs={[output]}
      />
      <View style={styles.panel}>
        <TextInput
          style={styles.input}
          value={url}
          onChangeText={setUrl}
          editable={!busy}
          autoCapitalize="none"
          autoCorrect={false}
          placeholder="rtmp://host:1935/app or srt://host:port?streamid=..."
        />
        <TextInput
          style={styles.input}
          value={streamKey}
          onChangeText={setStreamKey}
          editable={!busy}
          autoCapitalize="none"
          autoCorrect={false}
          placeholder="Stream key (RTMP only)"
        />
        <Text>State: {state}</Text>
        {message !== '' && <Text>{message}</Text>}
        <View style={styles.row}>
          <Button title="Go live" onPress={goLive} disabled={busy} />
          <Button title="Stop" onPress={stop} disabled={!busy} />
        </View>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1 },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  camera: { flex: 1 },
  panel: { padding: 16, gap: 8 },
  input: { borderWidth: 1, borderColor: '#999', borderRadius: 6, padding: 8 },
  row: { flexDirection: 'row', justifyContent: 'space-around' },
});
