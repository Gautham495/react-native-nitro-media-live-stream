import { useEffect, useMemo, useRef, useState } from 'react';
import {
  Button,
  Keyboard,
  Platform,
  Pressable,
  StatusBar,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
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
 * RTMP / RTMPS: put the server URL in the first field and the stream key in the second.
 * SRT: put the whole `srt://host:port?streamid=...&passphrase=...` URL in the first
 * field and leave the stream key empty.
 *
 * The inputs sit at the top of the screen so the keyboard never covers them.
 */
// Cloudflare Stream's RTMPS ingest. Create a live input in the Cloudflare dashboard
// (Images & Stream -> Live inputs) and paste its RTMPS key into the second field.
// For SRT, paste the input's whole srt:// URL into the first field instead.
const DEFAULT_URL = 'rtmps://live.cloudflare.com:443/live';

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
  const [url, setUrl] = useState(DEFAULT_URL);
  const [streamKey, setStreamKey] = useState('');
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
    Keyboard.dismiss();
    setMessage('');
    try {
      subscriptionsRef.current.forEach((subscription) => subscription.remove());
      const target = url.trim();
      const key = streamKey.trim();
      const isSrt = target.startsWith('srt://');
      const publisher = await MediaLiveStream.createPublisher(output, {
        url: target,
        // SRT carries its stream id in the URL; only RTMP uses a stream key.
        streamKey: isSrt || key === '' ? undefined : key,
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
    Keyboard.dismiss();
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
      <View style={styles.panel}>
        <TextInput
          style={styles.input}
          value={url}
          onChangeText={setUrl}
          editable={!busy}
          autoCapitalize="none"
          autoCorrect={false}
          keyboardType="url"
          returnKeyType="next"
          placeholder="rtmp(s)://host/app or srt://host:port?streamid=..."
          placeholderTextColor="#888"
        />
        <TextInput
          style={styles.input}
          value={streamKey}
          onChangeText={setStreamKey}
          editable={!busy}
          autoCapitalize="none"
          autoCorrect={false}
          returnKeyType="done"
          onSubmitEditing={Keyboard.dismiss}
          placeholder="Stream key (RTMPS key; leave empty for SRT)"
          placeholderTextColor="#888"
        />
        <View style={styles.row}>
          <Button title="Go live" onPress={goLive} disabled={busy} />
          <Button title="Stop" onPress={stop} disabled={!busy} />
        </View>
        <Text style={styles.text}>State: {state}</Text>
        {message !== '' && (
          <Text style={styles.text} numberOfLines={4}>
            {message}
          </Text>
        )}
      </View>
      {/* Tapping the camera closes the keyboard. */}
      <Pressable style={styles.camera} onPress={Keyboard.dismiss}>
        <Camera
          style={StyleSheet.absoluteFill}
          device={device}
          isActive={true}
          outputs={[output]}
        />
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#fff' },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  camera: { flex: 1 },
  panel: {
    // Clear the status bar / notch without an extra dependency.
    paddingTop:
      Platform.OS === 'ios' ? 60 : (StatusBar.currentHeight ?? 0) + 12,
    paddingHorizontal: 16,
    paddingBottom: 12,
    gap: 8,
  },
  input: {
    borderWidth: 1,
    borderColor: '#999',
    borderRadius: 6,
    padding: 8,
    color: '#000',
  },
  text: { color: '#000' },
  row: { flexDirection: 'row', justifyContent: 'space-around' },
});
