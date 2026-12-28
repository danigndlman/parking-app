import MaterialCommunityIcons from '@expo/vector-icons/MaterialCommunityIcons';
import * as Haptics from 'expo-haptics';
import { createContext, ReactNode, useContext, useEffect, useRef, useState } from 'react';
import {
  AccessibilityInfo, Animated, BackHandler, Easing, Platform, Pressable, PressableProps, ScrollView, StyleProp, StyleSheet, Text, TextProps, View, ViewStyle,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Svg, { Path, Rect } from 'react-native-svg';
import type { Level } from '../core/parking';
import { Language, Say, speaker } from '../i18n';
import { colours, levelColour } from '../theme';

export type IconName = keyof typeof MaterialCommunityIcons.glyphMap;

// Language and reading direction

const LanguageContext = createContext<Language>('he');
export const useLanguage = () => useContext(LanguageContext);
export const useSay = (): Say => speaker(useLanguage());

/** Everything inside reads in the direction of the language, whatever the phone's own language is. */
export function InLanguage({ language, style, children }: { language: Language; style?: StyleProp<ViewStyle>; children: ReactNode }) {
  const direction = language === 'he' ? 'rtl' : 'ltr';
  // On the web the direction is a property of the element, elsewhere a style.
  const web = Platform.OS === 'web' ? { dir: direction, lang: language } as object : undefined;
  return (
    <LanguageContext.Provider value={language}>
      <View {...web} style={[style, Platform.OS !== 'web' && { direction }]}>{children}</View>
    </LanguageContext.Provider>
  );
}

// Letters

const weights = { regular: 'Rubik-Regular', medium: 'Rubik-Medium', semibold: 'Rubik-SemiBold', bold: 'Rubik-Bold', heavy: 'Rubik-ExtraBold' };
type TxtProps = TextProps & { size?: number; weight?: keyof typeof weights; color?: string; center?: boolean };

export function Txt({ size = 16, weight = 'medium', color = colours.paint, center, style, ...rest }: TxtProps) {
  return (
    <Text
      maxFontSizeMultiplier={1.35}
      {...rest}
      // The box is as wide as its text, so it stands on the right side in both directions.
      style={[{ fontFamily: weights[weight], fontSize: size, lineHeight: Math.round(size * 1.28), color, alignSelf: 'flex-start' },
        center && { textAlign: 'center', alignSelf: 'center' }, style]}
    />
  );
}

export const Icon = ({ name, size = 22, color = colours.paint }: { name: IconName; size?: number; color?: string }) =>
  <MaterialCommunityIcons name={name} size={size} color={color} accessible={false} />;

export const tap = () => { if (Platform.OS !== 'web') Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light).catch(() => {}); };

/** Anything that can be tapped. It gives way a little under the finger. */
export function Tap({ onPress, style, children, ...rest }: Omit<PressableProps, 'style' | 'children'> & { style?: StyleProp<ViewStyle>; children?: ReactNode }) {
  return (
    <Pressable
      accessibilityRole="button"
      {...rest}
      onPress={event => { tap(); onPress?.(event); }}
      style={({ pressed }) => [style, pressed && { opacity: 0.75, transform: [{ scale: 0.98 }] }, rest.disabled && { opacity: 0.45 }]}
    >
      {children}
    </Pressable>
  );
}

export function RoundButton({ icon, label, onPress, color = colours.panel, ink = colours.paint, size = 48 }:
  { icon: IconName; label: string; onPress: () => void; color?: string; ink?: string; size?: number }) {
  return (
    <Tap onPress={onPress} accessibilityLabel={label}
      style={[styles.round, { width: size, height: size, borderRadius: size / 2, backgroundColor: color }]}>
      <Icon name={icon} color={ink} size={size * 0.5} />
    </Tap>
  );
}

type ActionLook = 'main' | 'quiet' | 'danger';
export function Action({ icon, title, onPress, look = 'quiet', disabled, style }:
  { icon?: IconName; title: string; onPress: () => void; look?: ActionLook; disabled?: boolean; style?: StyleProp<ViewStyle> }) {
  const [back, ink] = { main: [colours.paint, colours.ink], quiet: [colours.fill, colours.paint], danger: [colours.full, colours.paint] }[look];
  return (
    <Tap onPress={onPress} disabled={disabled} style={[styles.action, { backgroundColor: back }, style]}>
      {icon && <Icon name={icon} color={ink} />}
      <Txt weight="bold" size={17} color={ink} style={{ flexShrink: 1, alignSelf: 'center' }}>{title}</Txt>
    </Tap>
  );
}

/** The one main action: a stretch of the logo's road with its orange dashes. */
export function RoadButton({ title, onPress, disabled }: { title: string; onPress: () => void; disabled?: boolean }) {
  const isHebrew = useLanguage() === 'he';
  return (
    <Tap onPress={onPress} disabled={disabled} accessibilityLabel={title} style={styles.road}>
      <Txt weight="heavy" size={21} color={colours.ink} style={{ alignSelf: 'center' }}>{title}</Txt>
      <View style={styles.dashes}>
        {[0, 1, 2, 3].map(i => <View key={i} style={styles.dash} />)}
      </View>
      <Icon name={isHebrew ? 'arrow-left' : 'arrow-right'} color={colours.pin} size={28} />
    </Tap>
  );
}

export const Chip = ({ icon, title, isOn, onPress }: { icon?: IconName; title: string; isOn?: boolean; onPress: () => void }) => (
  <Tap onPress={onPress} accessibilityState={{ selected: !!isOn }} style={[styles.chip, isOn && { backgroundColor: colours.paint }]}>
    {icon && <Icon name={icon} size={18} color={isOn ? colours.ink : colours.paint} />}
    <Txt size={15} weight="semibold" color={isOn ? colours.ink : colours.paint} style={{ alignSelf: 'center' }} numberOfLines={1}>{title}</Txt>
  </Tap>
);

// Levels

const levelIcons = { open: 'check-bold', few: 'exclamation-thick', full: 'close-thick' } as const;
export const levelIcon = (level?: Level): IconName => (level ? levelIcons[level] : 'parking');
const occupied = (level?: Level) => (level === 'open' ? [1] : level === 'few' ? [0, 1, 3, 4] : level === 'full' ? [0, 1, 2, 3, 4] : []);
const parkedColours = ['#E8432E', '#FFB400', '#E9EDF2', '#1F6FE0', '#17A67F'];

/** A row of five bays seen from above: how full a place is, at a glance. */
export function BayMeter({ level, width = 150, line = colours.paint }: { level?: Level; width?: number; line?: string }) {
  const full = occupied(level);
  return (
    <Svg width={width} height={width * 0.31} viewBox="0 0 155 48" accessible={false}>
      {[0, 1, 2, 3, 4, 5].map(i => <Rect key={i} x={1 + i * 30} y={4} width={3} height={42} rx={1.5} fill={line} />)}
      <Rect x={1} y={2} width={153} height={3} rx={1.5} fill={line} />
      {[0, 1, 2, 3, 4].map(i => {
        const x = 8.500 + i * 30;
        if (!full.includes(i)) {
          return level ? <Path key={i} d={`M${x + 5} 22l3.500 3.500 6-7`} stroke={levelColour(level)} strokeWidth={4} strokeLinecap="round" strokeLinejoin="round" fill="none" />
            : <Rect key={i} x={x + 5} y={21} width={8} height={3} rx={1.5} fill={line} opacity={0.6} />;
        }
        return [
          <Rect key={`${i}a`} x={x} y={9} width={18} height={34} rx={6} fill={parkedColours[i]} />,
          <Path key={`${i}b`} d={`M${x + 3} 20q6-4 12 0l-1.500 5h-9zM${x + 4} 35h10l1 3.500q-6 2-12 0z`} fill={colours.ink} />,
        ];
      })}
    </Svg>
  );
}

// Sheets

export function useCalm() {
  const [isCalm, setCalm] = useState(false);
  useEffect(() => {
    AccessibilityInfo.isReduceMotionEnabled().then(setCalm).catch(() => {});
    const listener = AccessibilityInfo.addEventListener('reduceMotionChanged', setCalm);
    return () => listener.remove();
  }, []);
  return isCalm;
}

/** A panel that rises over the map. The whole app has one window, so the reading direction holds in it too. */
export function SheetPage({ title, onClose, children, isTall, scrolls = true }:
  { title: string; onClose: () => void; children: ReactNode; isTall?: boolean; scrolls?: boolean }) {
  const say = useSay(), insets = useSafeAreaInsets(), isCalm = useCalm();
  const rise = useRef(new Animated.Value(0)).current;
  const isLeaving = useRef(false);
  const leave = () => {
    if (isLeaving.current) return;
    isLeaving.current = true;
    Animated.timing(rise, { toValue: 0, duration: isCalm ? 0 : 190, easing: Easing.in(Easing.quad), useNativeDriver: Platform.OS !== 'web' }).start(onClose);
  };
  useEffect(() => {
    Animated.timing(rise, { toValue: 1, duration: isCalm ? 0 : 300, easing: Easing.out(Easing.cubic), useNativeDriver: Platform.OS !== 'web' }).start();
    const back = BackHandler.addEventListener('hardwareBackPress', () => { leave(); return true; });
    return () => back.remove();
  }, []);
  const body = { paddingHorizontal: 18, paddingBottom: Math.max(24, insets.bottom + 12), gap: 12 };
  return (
    <View style={StyleSheet.absoluteFill} accessibilityViewIsModal>
      <Animated.View style={[StyleSheet.absoluteFill, { backgroundColor: '#000A1E', opacity: rise.interpolate({ inputRange: [0, 1], outputRange: [0, 0.55] }) }]}>
        <Pressable style={{ flex: 1 }} onPress={leave} accessibilityLabel={say('common.close')} />
      </Animated.View>
      <Animated.View style={[styles.sheet, isTall ? { top: insets.top + 12 } : { maxHeight: '88%' },
        { transform: [{ translateY: rise.interpolate({ inputRange: [0, 1], outputRange: [700, 0] }) }] }]}>
        <View style={styles.sheetTop}>
          <Txt weight="heavy" size={24} accessibilityRole="header" style={{ flexShrink: 1 }}>{title}</Txt>
          <RoundButton icon="close" label={say('common.close')} onPress={leave} color={colours.fill} size={44} />
        </View>
        {scrolls
          ? <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={body} style={{ flexShrink: 1 }}>{children}</ScrollView>
          : <View style={[body, { flex: 1, paddingBottom: 0 }]}>{children}</View>}
      </Animated.View>
    </View>
  );
}

export const Rows = ({ children }: { children: ReactNode }) => <View style={styles.rows}>{children}</View>;

export function Row({ icon, title, text, onPress, children, onRemove }:
  { icon?: IconName; title: string; text?: string; onPress?: () => void; children?: ReactNode; onRemove?: { label: string; act: () => void } }) {
  const inside = (
    <>
      {icon && <View style={styles.rowIcon}><Icon name={icon} size={20} /></View>}
      <View style={{ flex: 1, gap: 1 }}>
        <Txt weight="semibold">{title}</Txt>
        {!!text && <Txt size={14} color={colours.soft}>{text}</Txt>}
      </View>
      {children}
      {onRemove && <RoundButton icon="trash-can-outline" label={onRemove.label} onPress={onRemove.act} color="transparent" ink={colours.soft} size={44} />}
    </>
  );
  return onPress ? <Tap onPress={onPress} style={styles.row}>{inside}</Tap> : <View style={styles.row}>{inside}</View>;
}

const styles = StyleSheet.create({
  round: { alignItems: 'center', justifyContent: 'center' },
  action: { minHeight: 52, borderRadius: 16, paddingHorizontal: 18, paddingVertical: 10, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 10 },
  road: { height: 58, borderRadius: 18, paddingHorizontal: 20, backgroundColor: colours.paint, flexDirection: 'row', alignItems: 'center', gap: 14 },
  dashes: { flex: 1, flexDirection: 'row', gap: 12, height: 5 },
  dash: { flex: 1, borderRadius: 3, backgroundColor: colours.pin },
  chip: { minHeight: 44, borderRadius: 22, paddingHorizontal: 15, flexDirection: 'row', alignItems: 'center', gap: 7, backgroundColor: colours.panel, borderWidth: 1.5, borderColor: colours.fill },
  sheet: { position: 'absolute', left: 0, right: 0, bottom: 0, backgroundColor: colours.panel, borderTopLeftRadius: 28, borderTopRightRadius: 28, overflow: 'hidden' },
  sheetTop: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', gap: 12, paddingHorizontal: 18, paddingTop: 18, paddingBottom: 14 },
  rows: { backgroundColor: colours.fill, borderRadius: 18, paddingVertical: 4 },
  row: { minHeight: 56, paddingHorizontal: 14, paddingVertical: 9, flexDirection: 'row', alignItems: 'center', gap: 12 },
  rowIcon: { width: 36, height: 36, borderRadius: 12, backgroundColor: colours.panel, alignItems: 'center', justifyContent: 'center' },
});
