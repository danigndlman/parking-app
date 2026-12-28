import { ScrollView, StyleSheet, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { change, locate } from '../store';
import { colours } from '../theme';
import { BayMeter, Icon, RoadButton, Txt, useSay } from './kit';
import { Logo } from './Logo';

/** Seen once: what the colours mean, and why the app asks for the location. */
export function Welcome() {
  const say = useSay(), insets = useSafeAreaInsets();
  return (
    <View style={[StyleSheet.absoluteFill, { backgroundColor: colours.panel }]}>
      <ScrollView contentContainerStyle={{ flexGrow: 1, paddingTop: insets.top + 28, paddingBottom: insets.bottom + 20, paddingHorizontal: 24, gap: 24 }}>
        <View style={{ alignItems: 'center', gap: 16 }}>
          <View style={styles.plate}><Logo size={104} /></View>
          <Txt weight="heavy" size={31} center accessibilityRole="header">{say('onboarding.title')}</Txt>
        </View>
        <View style={{ gap: 22 }}>
          <View style={{ gap: 8 }}>
            <View style={{ flexDirection: 'row', gap: 10 }}>
              {(['open', 'few', 'full'] as const).map(level => (
                <View key={level} style={[styles.level, { backgroundColor: colours[level] }]}>
                  <BayMeter level={level} width={78} line={level === 'few' ? colours.ink : colours.paint} />
                  <Txt weight="bold" size={14} center color={level === 'few' ? colours.ink : colours.paint}>{say(`level.${level}`)}</Txt>
                </View>
              ))}
            </View>
            <Txt size={15} color={colours.soft}>{say('onboarding.find.text')}</Txt>
          </View>
          <Point icon="skip-next" title={say('onboarding.next.title')} text={say('onboarding.next.text')} />
          <Point icon="map-marker-check" title={say('onboarding.car.title')} text={say('onboarding.car.text')} />
        </View>
        <View style={{ flex: 1 }} />
        <Txt size={14} color={colours.soft} center>{say('onboarding.location')}</Txt>
        <RoadButton title={say('onboarding.continue')} onPress={() => { change({ isWelcomed: true }); locate(); }} />
      </ScrollView>
    </View>
  );
}

const Point = ({ icon, title, text }: { icon: 'skip-next' | 'map-marker-check'; title: string; text: string }) => (
  <View style={{ flexDirection: 'row', gap: 14 }}>
    <View style={styles.icon}><Icon name={icon} size={28} color={colours.ink} /></View>
    <View style={{ flex: 1, gap: 2 }}>
      <Txt weight="bold" size={18}>{title}</Txt>
      <Txt size={15} color={colours.soft}>{text}</Txt>
    </View>
  </View>
);

const styles = StyleSheet.create({
  plate: { width: 148, height: 148, borderRadius: 38, backgroundColor: colours.paint, alignItems: 'center', justifyContent: 'center' },
  level: { flex: 1, borderRadius: 18, paddingVertical: 14, alignItems: 'center', gap: 8 },
  icon: { width: 50, height: 50, borderRadius: 16, backgroundColor: colours.paint, alignItems: 'center', justifyContent: 'center' },
});
