import { Platform } from 'react-native';

export const canRemind = Platform.OS !== 'web';
const id = 'parking-ends';

/** False when the person does not allow notifications. */
export async function remind(at: number, title: string, body: string): Promise<boolean> {
  if (!canRemind) return false;
  const Notifications = await import('expo-notifications');
  // Android needs a channel before it even asks for the permission.
  if (Platform.OS === 'android') {
    await Notifications.setNotificationChannelAsync('parking', { name: title, importance: Notifications.AndroidImportance.HIGH });
  }
  if (!(await Notifications.requestPermissionsAsync()).granted) return false;
  await Notifications.scheduleNotificationAsync({
    identifier: id, content: { title, body, sound: true },
    trigger: { type: Notifications.SchedulableTriggerInputTypes.DATE, date: at, channelId: 'parking' },
  });
  return true;
}

export async function forgetReminder() {
  if (!canRemind) return;
  const Notifications = await import('expo-notifications');
  await Notifications.cancelScheduledNotificationAsync(id).catch(() => {});
}
