import { useEffect, useMemo, useRef } from 'react';
import { FlatList, Linking, Platform, ScrollView, StyleSheet, useWindowDimensions, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { distance } from '../core/geo';
import { hasRoom, isTaken, Spot } from '../core/parking';
import { metres, minutes, Say } from '../i18n';
import { choose, chooseWay, find, goTo, locate, open, sift, spotOf, startDrive, useStore, visible } from '../store';
import { colours, levelColour, levelInk } from '../theme';
import { Action, BayMeter, Chip, Icon, levelIcon, RoadButton, RoundButton, Tap, Txt, useSay } from './kit';

/** The sign of the level, and who says so and when. */
export const sourceText = (say: Say, spot: Spot, now: number) => {
  if (!spot.reading) return say('level.unknown');
  const old = Math.floor((now - spot.reading.at) / 60_000);
  const age = old < 1 ? say('level.now') : say('level.ago', old);
  return say(spot.reading.source === 'city' ? 'level.fromCity' : 'level.fromDriver', age);
};
export const levelText = (say: Say, spot: Spot) =>
  spot.kind === 'leaving' ? say('spot.leaving') : spot.reading ? say(`level.${spot.reading.level}`) : say('level.unknown');
export const kindText = (say: Say, spot: Spot, withAddress = true) => {
  if (spot.kind === 'allowed') return say(spot.isPaid ? 'spot.allowedPaid' : 'spot.allowed');
  if (spot.kind !== 'carPark') return say('spot.unverified');
  const { spaces, isPaid, address } = spot.facts ?? {};
  return [spaces && say('carPark.spaces', spaces), isPaid !== undefined && say(isPaid ? 'carPark.paid' : 'carPark.noFee')].filter(Boolean).join(', ')
    || (withAddress && address && address !== spot.name ? address : say('carPark.unnamed'));
};

export function LobbyTop({ onHeight }: { onHeight: (height: number) => void }) {
  const say = useSay(), insets = useSafeAreaInsets();
  const { destination, home, work, favourites, parked, isMapArea } = useStore();
  return (
    <View style={[styles.top, { paddingTop: insets.top + 10 }]} onLayout={event => onHeight(event.nativeEvent.layout.height)}>
      <View style={styles.line}>
        <Tap onPress={() => open('search')} style={styles.search} accessibilityLabel={say('home.search')}>
          <Icon name="magnify" color={colours.curb} size={26} />
          <Txt size={18} weight="semibold" color={colours.ink} numberOfLines={1} style={{ flexShrink: 1, alignSelf: 'center' }}>
            {destination?.name ?? (isMapArea ? say('home.area') : say('home.search'))}
          </Txt>
        </Tap>
        {(destination || isMapArea) && <RoundButton icon="crosshairs-gps" label={say('home.nearMe')} color={colours.fill} onPress={() => {
          const { here } = useStore.getState();
          if (here) find(here); else locate();
        }} />}
        <RoundButton icon="cog" label={say('home.settings')} color={colours.fill} onPress={() => open('settings')} />
      </View>
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.shortcuts} style={{ marginHorizontal: -14 }}>
        {parked && <Shortcut icon="car" title={say('home.parkedCar')} onPress={() => open('car')} isStrong />}
        <Shortcut icon="home" title={say('lobby.home')} onPress={() => (home ? goTo(home) : open('home'))} />
        <Shortcut icon="briefcase" title={say('lobby.work')} onPress={() => (work ? goTo(work) : open('work'))} />
        {favourites.map(place => <Shortcut key={`${place.at.latitude}${place.at.longitude}`} icon="star" title={place.name} onPress={() => goTo(place)} />)}
        <Shortcut icon="plus" title={say('lobby.add')} onPress={() => open('favourite')} />
      </ScrollView>
    </View>
  );
}

const Shortcut = ({ icon, title, onPress, isStrong }: { icon: 'home' | 'briefcase' | 'star' | 'plus' | 'car'; title: string; onPress: () => void; isStrong?: boolean }) => (
  <Tap onPress={onPress} style={[styles.shortcut, isStrong && { backgroundColor: colours.pin }]}>
    <Icon name={icon} size={18} color={isStrong ? colours.ink : colours.paint} />
    <Txt size={15} weight="semibold" numberOfLines={1} color={isStrong ? colours.ink : colours.paint} style={{ maxWidth: 150, alignSelf: 'center' }}>{title}</Txt>
  </Tap>
);

export function LobbyBottom({ onHeight }: { onHeight: (height: number) => void }) {
  const say = useSay(), insets = useSafeAreaInsets();
  const state = useStore();
  const { filter, onlyRoom, movedTo, ways, way, isSearching, centre, isDenied, isLocating, here } = state;
  const list = useMemo(() => visible(state).slice(0, 14), [state.spots, filter, onlyRoom]);
  const chosen = spotOf(state);
  const place = list.find(spot => spot.id === chosen?.id) ?? list[0];
  return (
    <View style={styles.bottom} onLayout={event => onHeight(event.nativeEvent.layout.height)} pointerEvents="box-none">
      <View style={styles.floating} pointerEvents="box-none">
        {movedTo && <Chip icon="magnify" title={say('home.searchHere')} isOn onPress={() => find(movedTo, undefined, true)} />}
        {ways.length > 1 && !movedTo && <Chip icon="directions-fork" title={say('ways.choose', ways.length)} onPress={() => chooseWay((way + 1) % ways.length)} />}
        <View style={{ flex: 1 }} pointerEvents="none" />
        <Chip icon="bullhorn" title={say('report.button')} onPress={() => open('report')} />
      </View>
      <View style={[styles.panel, { paddingBottom: Math.max(16, insets.bottom + 8) }]}>
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.filters}>
          {(['all', 'streets', 'carParks'] as const).map(kind =>
            <FilterChip key={kind} title={say(`filter.${kind}`)} isOn={filter === kind} onPress={() => sift({ filter: kind })} />)}
          <FilterChip title={say('filter.room')} isOn={onlyRoom} dot onPress={() => sift({ onlyRoom: !onlyRoom })} />
        </ScrollView>
        {place ? (
          <>
            <Cards list={list} chosen={place.id} />
            <View style={styles.actions}>
              <View style={{ flex: 1 }}><RoadButton title={say('lobby.go')} disabled={!here} onPress={() => startDrive(place)} /></View>
              <RoundButton icon="format-list-bulleted" label={say('lobby.seeAll')} color={colours.fill} size={58} onPress={() => open('list')} />
            </View>
          </>
        ) : <Empty />}
      </View>
    </View>
  );

  function Empty() {
    if (isSearching || (!centre && isLocating)) {
      return <View style={styles.empty}><BayMeter width={170} /><Txt weight="semibold" center>{say(centre ? 'home.searching' : 'home.locating')}</Txt></View>;
    }
    const [title, text, button, act] = !centre
      ? isDenied
        ? [say('home.denied.title'), say('home.denied.text'), Platform.OS === 'web' ? say('common.retry') : say('common.openSettings'), () => (Platform.OS === 'web' ? locate() : Linking.openSettings())] as const
        : [say('home.noLocation'), say('home.noLocation.text'), say('common.retry'), locate] as const
      : onlyRoom
        ? [say('home.noRoom.title'), say('home.noRoom.text'), say('home.showAll'), () => sift({ onlyRoom: false })] as const
        : [say('home.empty.title'), say('home.empty.text'), say('home.search'), () => open('search')] as const;
    return (
      <View style={styles.empty}>
        <Txt weight="bold" size={19} center>{title}</Txt>
        <Txt size={15} color={colours.soft} center>{text}</Txt>
        <Action title={button} look="main" onPress={act} style={{ alignSelf: 'stretch' }} />
      </View>
    );
  }
}

const FilterChip = ({ title, isOn, dot, onPress }: { title: string; isOn: boolean; dot?: boolean; onPress: () => void }) => (
  <Tap onPress={onPress} accessibilityState={{ selected: isOn }} hitSlop={{ top: 4, bottom: 4 }} style={[styles.filter, isOn && { backgroundColor: colours.paint }]}>
    {dot && <View style={[styles.dot, { backgroundColor: colours.open }]} />}
    <Txt size={15} weight="semibold" color={isOn ? colours.ink : colours.paint} style={{ alignSelf: 'center' }}>{title}</Txt>
  </Tap>
);

/** One card at a time, in the order of the list. Turning to a card chooses its pin. */
function Cards({ list, chosen }: { list: Spot[]; chosen: string }) {
  const { width } = useWindowDimensions();
  const step = Math.min(width, 560) - 46;
  const cards = useRef<FlatList<Spot>>(null);
  const index = Math.max(0, list.findIndex(spot => spot.id === chosen));
  const at = useRef(0);
  useEffect(() => {
    if (at.current === index) return;
    at.current = index;
    cards.current?.scrollToOffset({ offset: index * step, animated: true });
  }, [index, step]);
  // After the finger rests, also where the end of the movement is never told (the web).
  const rest = useRef<ReturnType<typeof setTimeout>>(undefined);
  const touched = useRef(false);
  const settle = (offset: number) => {
    const next = Math.min(list.length - 1, Math.max(0, Math.round(offset / step)));
    if (!touched.current || next === at.current) return;
    at.current = next;
    choose(list[next].id);
  };
  return (
    <FlatList
      ref={cards}
      data={list}
      horizontal
      keyExtractor={spot => spot.id}
      showsHorizontalScrollIndicator={false}
      snapToInterval={step}
      decelerationRate="fast"
      disableIntervalMomentum
      getItemLayout={(_, i) => ({ index: i, length: step, offset: i * step })}
      contentContainerStyle={{ paddingHorizontal: 18 }}
      onTouchStart={() => { touched.current = true; }}
      onScrollBeginDrag={() => { touched.current = true; }}
      onScroll={({ nativeEvent }) => {
        const offset = Math.abs(nativeEvent.contentOffset.x);
        clearTimeout(rest.current);
        rest.current = setTimeout(() => { settle(offset); touched.current = false; }, 160);
      }}
      scrollEventThrottle={32}
      renderItem={({ item }) => <View style={{ width: step, paddingEnd: 10 }}><Card spot={item} /></View>}
    />
  );
}

function Card({ spot }: { spot: Spot }) {
  const say = useSay();
  const { here, times, taken, destination } = useStore();
  const now = Date.now(), level = spot.reading?.level;
  const far = here && distance(here, spot.at);
  const facts = [
    times[spot.id] !== undefined && say('fact.drive', minutes(say, times[spot.id])),
    destination ? say('fact.walk', minutes(say, (distance(destination.at, spot.at) * 1.3) / 1.35)) : far !== undefined && metres(say, far),
  ].filter(Boolean).join(', ');
  return (
    <Tap onPress={() => { choose(spot.id); open('details'); }} style={styles.card}
      accessibilityLabel={[spot.name, levelText(say, spot), sourceText(say, spot, now), facts].join(', ')}>
      <View style={[styles.banner, { backgroundColor: levelColour(level) }]}>
        <Icon name={levelIcon(level)} size={20} color={levelInk(level)} />
        <Txt weight="heavy" size={18} color={levelInk(level)} numberOfLines={1} style={{ flexShrink: 1, alignSelf: 'center' }}>{levelText(say, spot)}</Txt>
      </View>
      <View style={styles.cardBody}>
        <View style={{ flex: 1, gap: 2 }}>
          <Txt weight="bold" size={20} numberOfLines={1}>{spot.name}</Txt>
          <Txt size={15} color={colours.soft} numberOfLines={1}>{isTaken(taken, spot.id, now) ? say('spot.taken') : kindText(say, spot)}</Txt>
          <Txt size={15} weight="semibold" numberOfLines={1}>{facts || ' '}</Txt>
        </View>
        <View style={{ alignItems: 'flex-end', justifyContent: 'center', gap: 5 }}>
          <BayMeter level={level} width={112} />
          {hasRoom(spot) || level ? <Txt size={12} color={colours.soft} style={{ alignSelf: 'flex-end' }}>{sourceText(say, spot, now)}</Txt> : null}
        </View>
      </View>
    </Tap>
  );
}

const styles = StyleSheet.create({
  top: { position: 'absolute', top: 0, left: 0, right: 0, backgroundColor: colours.panel, borderBottomLeftRadius: 26, borderBottomRightRadius: 26, paddingHorizontal: 14, paddingBottom: 12, gap: 10 },
  line: { flexDirection: 'row', gap: 8, alignItems: 'center' },
  search: { flex: 1, height: 52, borderRadius: 17, backgroundColor: colours.paint, flexDirection: 'row', alignItems: 'center', gap: 9, paddingHorizontal: 14 },
  shortcuts: { gap: 8, paddingHorizontal: 14 },
  shortcut: { height: 44, borderRadius: 14, backgroundColor: colours.fill, paddingHorizontal: 13, flexDirection: 'row', alignItems: 'center', gap: 7 },
  bottom: { position: 'absolute', left: 0, right: 0, bottom: 0 },
  floating: { flexDirection: 'row', flexWrap: 'wrap', gap: 8, paddingHorizontal: 14, paddingBottom: 10 },
  panel: { backgroundColor: colours.panel, borderTopLeftRadius: 28, borderTopRightRadius: 28, paddingTop: 14, gap: 12 },
  filters: { gap: 8, paddingHorizontal: 18 },
  filter: { height: 38, borderRadius: 13, paddingHorizontal: 14, backgroundColor: colours.fill, flexDirection: 'row', alignItems: 'center', gap: 7 },
  dot: { width: 11, height: 11, borderRadius: 6, borderWidth: 1.5, borderColor: colours.paint },
  actions: { flexDirection: 'row', gap: 10, paddingHorizontal: 18 },
  empty: { paddingHorizontal: 18, paddingVertical: 8, gap: 10, alignItems: 'center' },
  card: { borderRadius: 20, backgroundColor: colours.fill, overflow: 'hidden' },
  banner: { height: 38, paddingHorizontal: 14, flexDirection: 'row', alignItems: 'center', gap: 8 },
  cardBody: { flexDirection: 'row', gap: 10, paddingHorizontal: 14, paddingVertical: 10 },
});
