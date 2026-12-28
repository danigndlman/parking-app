import * as Speech from 'expo-speech';
import { Platform } from 'react-native';
import type { Language } from '../i18n';

const isIPhone = Platform.OS === 'ios';
/** `left`: texts not yet read to the end. `quietSince`: texts before this one are not read any more. */
let left = 0, turn = 0, quietSince = 0;

/** An iPhone whose ring switch is off would say nothing, so the voice needs an audio mode of its own: like music, and over it. */
async function prepare() {
  const { setAudioModeAsync, setIsAudioActiveAsync } = await import('expo-audio');
  await setAudioModeAsync({ playsInSilentMode: true, interruptionMode: 'duckOthers', allowsRecording: false, shouldPlayInBackground: false });
  await setIsAudioActiveAsync(true);
}

/** After the last word the driver's music gets its volume back. */
function ended() {
  left = Math.max(0, left - 1);
  if (isIPhone && !left) import('expo-audio').then(audio => audio.setIsAudioActiveAsync(false)).catch(() => {});
}

/** A new instruction is worth more than the end of the last one, unless it `waits` for it. */
export async function speak(text: string, language: Language, waits = false) {
  const mine = ++turn;
  if (!waits) Speech.stop();
  left++;
  if (isIPhone) {
    await prepare().catch(() => {});
    if (mine < quietSince) return ended();
  }
  Speech.speak(text, {
    // Android knows a language only without its country: with it, Hebrew is read by the voice of the phone's own language.
    language: isIPhone || Platform.OS === 'web' ? (language === 'he' ? 'he-IL' : 'en-US') : language,
    onDone: ended, onStopped: ended, onError: ended,
  });
}

export function hush() {
  quietSince = turn + 1;
  Speech.stop();
}
