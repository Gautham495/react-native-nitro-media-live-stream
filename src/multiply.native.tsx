import { NitroModules } from 'react-native-nitro-modules';
import type { NitroMediaLiveStream } from './NitroMediaLiveStream.nitro';

const NitroMediaLiveStreamHybridObject =
  NitroModules.createHybridObject<NitroMediaLiveStream>('NitroMediaLiveStream');

export function multiply(a: number, b: number): number {
  return NitroMediaLiveStreamHybridObject.multiply(a, b);
}
