import * as Speech from 'expo-speech';
import type { Language } from '../i18n';

export function speak(text: string, language: Language) {
  // A new instruction is worth more than the end of the last one.
  Speech.stop();
  Speech.speak(text, { language: language === 'he' ? 'he-IL' : 'en-US' });
}
export const hush = () => { Speech.stop(); };
