import { useKeepAwake } from 'expo-keep-awake';
import { useEffect, useState } from 'react';
import { BackHandler, Linking, StyleSheet, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import type { Turn } from '../core/route';
import { metres, minutes } from '../i18n';
import { arrivalTime, Drive, endDrive, park, recentre, report, reroute, setVoice, takenNext, useStore } from '../store';
import { colours, levelColour, levelInk } from '../theme';
import { Action, Icon, IconName, levelIcon, RoundButton, Tap, Txt, useSay } from './kit';
import { levelText } from './Lobby';
import { LevelButtons } from './sheets';

const signs: Record<Turn, IconName> = {
  straight: 'arrow-up-thick', slightLeft: 'arrow-top-left-thick', slightRight: 'arrow-top-right-thick', left: 'arrow-left-top-bold', right: 'arrow-right-top-bold',
  uTurn: 'arrow-u-down-left-bold', roundabout: 'rotate-left', arrive: 'parking',
};

export function DriveScreen({ drive, onTop, onBottom }: { drive: Drive; onTop: (height: number) => void; onBottom: (height: number) => void }) {
  useKeepAwake();
  const say = useSay(), insets = useSafeAreaInsets();
  const { voice, isFollowing, spots } = useStore();
  const [isReporting, setReporting] = useState(false);
  const { route, progress, speed, hasFailed, hasArrived } = drive;
  // The level may have changed since the drive began.
  const spot = spots.find(other => other.id === drive.spot.id) ?? drive.spot;
  const level = spot.reading?.level;
  const next = route && progress?.next !== undefined ? route.maneuvers[progress.next] : undefined;
  const then = route && progress?.next !== undefined ? route.maneuvers[progress.next + 1] : undefined;
  const isSoon = next && then && then.position - next.position < 220;

  useEffect(() => {
    // The back button never ends a drive by accident.
    const back = BackHandler.addEventListener('hardwareBackPress', () => { setReporting(false); return true; });
    return () => back.remove();
  }, []);
  // A forgotten arrival screen must not keep the phone awake in the driver's pocket.
  useEffect(() => {
    if (!hasArrived) return;
    const timer = setTimeout(endDrive, 600_000);
    return () => clearTimeout(timer);
  }, [hasArrived]);

  return (
    <View style={StyleSheet.absoluteFill} pointerEvents="box-none">
      <View style={[styles.top, { paddingTop: insets.top + 12 }]} onLayout={event => onTop(event.nativeEvent.layout.height)} accessibilityLiveRegion="polite">
        {hasArrived ? (
          <View style={styles.turn}><Icon name="flag-checkered" size={46} /><Txt weight="heavy" size={28} style={{ flex: 1 }}>{say('nav.arrived')}</Txt></View>
        ) : hasFailed ? (
          <View style={{ gap: 4 }}><Txt weight="heavy" size={22}>{say('nav.failed.title')}</Txt><Txt color={colours.soft}>{say('nav.failed.text')}</Txt></View>
        ) : !route || !progress ? (
          <View style={styles.turn}><Icon name="road-variant" size={42} /><Txt weight="bold" size={20} style={{ flex: 1 }}>{say('nav.calculating')}</Txt></View>
        ) : (
          <>
            <View style={styles.turn}>
              <Icon name={signs[next?.turn ?? 'straight']} size={58} />
              <View style={{ flex: 1, gap: 1 }}>
                <Txt weight="heavy" size={31}>{metres(say, progress.toManeuver)}</Txt>
                <Txt weight="semibold" size={18} numberOfLines={2}>{next?.text ?? say('nav.continue')}</Txt>
              </View>
            </View>
            {isSoon && <View style={styles.then}><Icon name={signs[then.turn]} size={20} color={colours.soft} /><Txt size={15} color={colours.soft} numberOfLines={1} style={{ flexShrink: 1 }}>{say('nav.then', then.text)}</Txt></View>}
          </>
        )}
      </View>

      <View style={{ flex: 1 }} pointerEvents="none" />

      <View onLayout={event => onBottom(event.nativeEvent.layout.height)} pointerEvents="box-none">
        <View style={styles.side} pointerEvents="box-none">
          <View style={styles.speed} accessibilityLabel={`${Math.round(speed * 3.6)} ${say('nav.speedUnit')}`}>
            <Txt weight="heavy" size={24} center color={colours.ink}>{Math.round(speed * 3.6)}</Txt>
            <Txt size={11} center color={colours.ink} style={{ marginTop: -5 }}>{say('nav.speedUnit')}</Txt>
          </View>
          <View style={{ flex: 1 }} pointerEvents="none" />
          {!isFollowing && <RoundButton icon="crosshairs-gps" size={54} color={colours.paint} ink={colours.curb} label={say('nav.recenter')} onPress={recentre} />}
          <RoundButton icon={voice ? 'volume-high' : 'volume-off'} size={54} label={say(voice ? 'nav.mute' : 'nav.unmute')} onPress={() => setVoice(!voice)} />
          <RoundButton icon="bullhorn" size={54} label={say('report.quick')} onPress={() => setReporting(!isReporting)} />
        </View>
        <View style={[styles.bottom, { paddingBottom: Math.max(16, insets.bottom + 8) }]}>
          {isReporting && <LevelButtons onPress={kind => { setReporting(false); report(kind, hasArrived ? spot : undefined); }} />}
          <View style={styles.goal}>
            <View style={[styles.sign, { backgroundColor: levelColour(level) }]}><Icon name={levelIcon(level)} color={levelInk(level)} size={26} /></View>
            <View style={{ flex: 1 }}>
              <Txt weight="bold" size={19} numberOfLines={1}>{spot.name}</Txt>
              <Txt size={15} color={colours.soft} numberOfLines={1}>{levelText(say, spot)}</Txt>
            </View>
            {!hasArrived && route && progress && (
              <View style={{ alignItems: 'flex-end' }}>
                <Txt weight="heavy" size={21}>{minutes(say, route.time * (1 - progress.fraction))}</Txt>
                <Txt size={14} color={colours.soft}>{`${metres(say, progress.remaining)}, ${arrivalTime(drive)}`}</Txt>
              </View>
            )}
          </View>
          {!hasArrived && progress && <View style={styles.trip}><View style={[styles.done, { width: `${progress.fraction * 100}%` }]} /></View>}
          {hasArrived && <Txt color={colours.soft}>{say('nav.arrived.text')}</Txt>}
          {hasArrived && <Action look="main" icon="map-marker-check" title={say('nav.savePark')} onPress={() => { park(spot); endDrive(); }} />}
          {hasFailed && <Action look="main" icon="refresh" title={say('common.retry')} onPress={() => reroute()} />}
          {hasFailed && <Action icon="open-in-new" title="Waze" onPress={() => { Linking.openURL(`https://waze.com/ul?ll=${spot.at.latitude},${spot.at.longitude}&navigate=yes`).catch(() => {}); }} />}
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <Action style={{ flex: 1 }} icon="skip-next" title={say('nav.taken')} onPress={takenNext} look={hasArrived || hasFailed ? 'quiet' : 'main'} />
            <Tap onPress={endDrive} accessibilityLabel={say('nav.end')} style={styles.end}><Icon name="close-thick" size={26} /></Tap>
          </View>
        </View>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  top: { backgroundColor: colours.panel, borderBottomLeftRadius: 26, borderBottomRightRadius: 26, paddingHorizontal: 18, paddingBottom: 16, gap: 8 },
  turn: { flexDirection: 'row', alignItems: 'center', gap: 14 },
  then: { flexDirection: 'row', alignItems: 'center', gap: 8, paddingTop: 8, borderTopWidth: 1, borderTopColor: colours.fill },
  side: { flexDirection: 'row', alignItems: 'flex-end', gap: 10, paddingHorizontal: 14, paddingBottom: 12 },
  speed: { width: 64, height: 64, borderRadius: 32, backgroundColor: colours.paint, borderWidth: 4, borderColor: colours.curb, justifyContent: 'center' },
  bottom: { backgroundColor: colours.panel, borderTopLeftRadius: 28, borderTopRightRadius: 28, paddingHorizontal: 18, paddingTop: 16, gap: 12 },
  goal: { flexDirection: 'row', alignItems: 'center', gap: 12 },
  sign: { width: 48, height: 48, borderRadius: 15, alignItems: 'center', justifyContent: 'center' },
  trip: { height: 7, borderRadius: 4, backgroundColor: colours.fill, overflow: 'hidden' },
  done: { height: 7, borderRadius: 4, backgroundColor: colours.pin },
  end: { width: 58, minHeight: 52, borderRadius: 16, backgroundColor: colours.full, alignItems: 'center', justifyContent: 'center' },
});
