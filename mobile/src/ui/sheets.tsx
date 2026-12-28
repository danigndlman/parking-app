import Constants from 'expo-constants';
import { useEffect, useMemo, useState } from 'react';
import { FlatList, Image, Linking, Platform, Share, StyleSheet, Switch, TextInput, View } from 'react-native';
import { distance } from '../core/geo';
import { isCarPark, isTaken } from '../core/parking';
import type { Entry } from '../core/search';
import { clock, metres, minutes, walkTime } from '../i18n';
import { places } from '../services/data';
import { canRemind } from '../services/reminder';
import { isShared } from '../services/reports';
import {
  change, choose, find, goTo, note, open, park, Place, remindIn, report, samePlace, Sheet, sift, spotOf, startDrive,
  toggleFavourite, toggleTaken, unpark, useStore, visible,
} from '../store';
import { CarColour, carColours, colours, levelColour, levelInk } from '../theme';
import { SignIn } from './SignIn';
import { Action, BayMeter, Chip, Icon, IconName, levelIcon, RoadButton, Row, Rows, SheetPage, Tap, Txt, useLanguage, useSay } from './kit';
import { kindText, levelText, sourceText } from './Lobby';

const openLink = (address: string) => Linking.openURL(address).catch(() => {});

export function Sheets() {
  const { sheet } = useStore();
  if (!sheet) return null;
  const pages: Record<Sheet, () => React.JSX.Element> = {
    search: () => <Search />, home: () => <Search saveAs="home" />, work: () => <Search saveAs="work" />, favourite: () => <Search saveAs="favourite" />,
    list: () => <List />, details: () => <Details />, report: () => <ReportSheet />, car: () => <MyCar />, garage: () => <Garage />,
    settings: () => <Settings />, privacy: () => <Privacy />, signIn: () => <SignIn />,
  };
  // A new key for each sheet, so that one that follows another rises too.
  return <View key={sheet} style={StyleSheet.absoluteFill}>{pages[sheet]()}</View>;
}
const close = () => open(undefined);

// Search

function Search({ saveAs }: { saveAs?: 'home' | 'work' | 'favourite' }) {
  const say = useSay(), language = useLanguage();
  const { here, recent, home, work, favourites } = useStore();
  const [text, setText] = useState('');
  const [asked, setAsked] = useState('');
  useEffect(() => {
    const timer = setTimeout(() => setAsked(text), 140);
    return () => clearTimeout(timer);
  }, [text]);
  // The list is read while the sheet rises, not at the first letter.
  useEffect(() => { const timer = setTimeout(places, 400); return () => clearTimeout(timer); }, []);
  const found = useMemo(() => (asked.trim().length > 1 ? places().find(asked, here) : []), [asked]);
  const nameOf = (entry: Entry) => (language === 'en' && entry.english) || entry.name;
  const townOf = (entry: Entry) => (language === 'en' && entry.townEnglish) || entry.town;
  const take = (place: Place) => {
    if (!saveAs) return goTo(place);
    if (saveAs === 'favourite') { if (!favourites.some(old => samePlace(old, place))) toggleFavourite(place); } else change({ [saveAs]: place });
    close();
  };
  const title = say(saveAs === 'home' ? 'place.setHome' : saveAs === 'work' ? 'place.setWork' : saveAs ? 'place.addFavourite' : 'search.title');
  const icons: Record<Entry['kind'], IconName> = { t: 'city', s: 'road-variant', p: 'map-marker' };
  const known: { icon: IconName; title: string; place: Place }[] = saveAs ? [] : [
    ...(home ? [{ icon: 'home' as const, title: say('lobby.home'), place: home }] : []),
    ...(work ? [{ icon: 'briefcase' as const, title: say('lobby.work'), place: work }] : []),
    ...favourites.map(place => ({ icon: 'star' as const, title: place.name, place })),
    ...recent.map(place => ({ icon: 'history' as const, title: place.name, place })),
  ];
  return (
    <SheetPage title={title} onClose={close} isTall scrolls={false}>
      <View style={styles.field}>
        <Icon name="magnify" color={colours.curb} />
        <TextInput
          value={text} onChangeText={setText} autoFocus placeholder={say('search.prompt')} placeholderTextColor="#5B7299"
          autoCorrect={false} returnKeyType="search" accessibilityLabel={title}
          onSubmitEditing={() => { const first = places().find(text, here, 1)[0]; if (first) take({ name: nameOf(first), at: first.at }); }}
          style={[styles.input, { textAlign: language === 'he' ? 'right' : 'left' }]}
        />
        {!!text && <Tap onPress={() => setText('')} accessibilityLabel={say('lobby.recent.clear')} hitSlop={12}><Icon name="close-circle" color="#5B7299" /></Tap>}
      </View>
      {asked.trim().length > 1 ? (
        <FlatList
          data={found} keyExtractor={(entry, i) => `${i}${entry.name}`} keyboardShouldPersistTaps="handled" contentContainerStyle={{ paddingBottom: 40 }}
          ListEmptyComponent={<View style={{ paddingVertical: 24, gap: 6 }}><Txt weight="bold" center>{say('search.noResults')}</Txt><Txt size={15} color={colours.soft} center>{say('home.pickOnMap')}</Txt></View>}
          renderItem={({ item }) => (
            <Row icon={icons[item.kind]} title={nameOf(item)}
              text={[townOf(item), here && metres(say, distance(here, item.at))].filter(Boolean).join(', ')}
              onPress={() => take({ name: [nameOf(item), item.kind === 's' && townOf(item)].filter(Boolean).join(', '), at: item.at })} />
          )}
        />
      ) : known.length ? (
        <FlatList data={known} keyExtractor={(item, i) => `${i}${item.title}`} keyboardShouldPersistTaps="handled"
          renderItem={({ item }) => <Row icon={item.icon} title={item.title} text={item.title === item.place.name ? undefined : item.place.name} onPress={() => take(item.place)} />} />
      ) : <Txt color={colours.soft} center style={{ paddingVertical: 24 }}>{say(saveAs ? 'home.pickOnMap' : 'search.empty')}</Txt>}
    </SheetPage>
  );
}

// Places

function List() {
  const say = useSay(), state = useStore(), now = Date.now();
  const list = visible(state).slice(0, 40);
  return (
    <SheetPage title={say('list.title')} onClose={close} isTall scrolls={false}>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        {(['distance', 'driveTime'] as const).map(order =>
          <Choice key={order} title={say(`list.sort.${order}`)} isOn={state.order === order} onPress={() => sift({ order })} />)}
      </View>
      <FlatList data={list} keyExtractor={spot => spot.id} contentContainerStyle={{ paddingBottom: 40, gap: 8 }} renderItem={({ item }) => {
        const level = item.reading?.level;
        return (
          <Tap onPress={() => { choose(item.id); open('details'); }} style={styles.listRow}
            accessibilityLabel={[item.name, levelText(say, item), state.here && metres(say, distance(state.here, item.at))].filter(Boolean).join(', ')}>
            <View style={[styles.sign, { backgroundColor: levelColour(level) }]}><Icon name={levelIcon(level)} color={levelInk(level)} /></View>
            <View style={{ flex: 1 }}>
              <Txt weight="bold" numberOfLines={1}>{item.name}</Txt>
              <Txt size={14} color={colours.soft} numberOfLines={1}>{isTaken(state.taken, item.id, now) ? say('spot.taken') : item.reading ? levelText(say, item) : kindText(say, item)}</Txt>
            </View>
            <View style={{ alignItems: 'flex-end' }}>
              {state.here && <Txt weight="semibold" size={15}>{metres(say, distance(state.here, item.at))}</Txt>}
              {state.times[item.id] !== undefined && <Txt size={14} color={colours.soft}>{minutes(say, state.times[item.id])}</Txt>}
            </View>
          </Tap>
        );
      }} />
    </SheetPage>
  );
}

const Choice = ({ title, isOn, onPress }: { title: string; isOn: boolean; onPress: () => void }) => (
  <Tap onPress={onPress} accessibilityState={{ selected: isOn }} style={[styles.choice, isOn && { backgroundColor: colours.paint }]}>
    <Txt weight="semibold" size={15} color={isOn ? colours.ink : colours.paint} center>{title}</Txt>
  </Tap>
);

function Details() {
  const say = useSay(), state = useStore(), now = Date.now();
  const { here, destination, favourites, times, taken } = state;
  const spot = spotOf(state);
  useEffect(() => { if (!spot) close(); }, [!spot]);
  if (!spot) return <View />;
  const level = spot.reading?.level, { facts } = spot;
  const { latitude, longitude } = spot.at;
  const place = { name: spot.name, at: spot.at };
  const isFavourite = favourites.some(old => samePlace(old, place));
  const structure = facts && facts.structure !== 'plain' && say(`carPark.${facts.structure}`);
  return (
    <SheetPage title={spot.name} onClose={close}>
      <View style={[styles.levelCard, { backgroundColor: levelColour(level) }]}>
        <View style={{ flex: 1, gap: 2 }}>
          <Txt weight="heavy" size={21} color={levelInk(level)}>{levelText(say, spot)}</Txt>
          {level && <Txt size={15} color={levelInk(level)}>{sourceText(say, spot, now)}</Txt>}
        </View>
        <BayMeter level={level} width={130} line={levelInk(level)} />
      </View>
      <Rows>
        <Row icon="parking" title={kindText(say, spot, false)} text={structure || undefined} />
        {!!facts?.address && facts.address !== spot.name && <Row icon="map-marker" title={facts.address} text={say('spot.address')} />}
        {!!facts?.disabledSpaces && <Row icon="wheelchair-accessibility" title={say('carPark.disabled.count', facts.disabledSpaces)} />}
        {!!spot.zone && <Row icon="card-account-details" title={spot.zone} text={say('spot.zone')} />}
        {here && <Row icon="car" title={[times[spot.id] !== undefined && minutes(say, times[spot.id]), metres(say, distance(here, spot.at))].filter(Boolean).join(', ')} text={say(times[spot.id] === undefined ? 'spot.distance' : 'spot.driveTime')} />}
        {destination && <Row icon="walk" title={minutes(say, walkTime(distance(destination.at, spot.at)))} text={say('spot.walk')} />}
      </Rows>
      <RoadButton title={say('lobby.go')} disabled={!here} onPress={() => startDrive(spot)} />
      <Txt weight="bold" style={{ marginTop: 6 }}>{say('report.button')}</Txt>
      <LevelButtons onPress={kind => report(kind, spot)} />
      <Action icon={isTaken(taken, spot.id, now) ? 'undo' : 'close-octagon'} title={say(isTaken(taken, spot.id, now) ? 'spot.unmarkTaken' : 'spot.markTaken')} onPress={() => { toggleTaken(spot.id); close(); }} />
      <Action icon={isFavourite ? 'star-off' : 'star'} title={say(isFavourite ? 'spot.unfavourite' : 'spot.favourite')} onPress={() => toggleFavourite(place)} />
      <Txt weight="bold" style={{ marginTop: 6 }}>{say('spot.openIn')}</Txt>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        <Action style={{ flex: 1 }} title="Waze" onPress={() => openLink(`https://waze.com/ul?ll=${latitude},${longitude}&navigate=yes`)} />
        <Action style={{ flex: 1 }} title="Google Maps" onPress={() => openLink(`https://www.google.com/maps/dir/?api=1&destination=${latitude},${longitude}`)} />
      </View>
      <Txt size={14} color={colours.soft}>{say('spot.disclaimer')}</Txt>
    </SheetPage>
  );
}

// Reports

export function LevelButtons({ onPress }: { onPress: (level: 'open' | 'few' | 'full') => void }) {
  const say = useSay();
  return (
    <View style={{ flexDirection: 'row', gap: 8 }}>
      {(['open', 'few', 'full'] as const).map(level => (
        <Tap key={level} onPress={() => onPress(level)} style={[styles.bay, { backgroundColor: levelColour(level) }]}>
          <Icon name={levelIcon(level)} size={30} color={levelInk(level)} />
          <Txt weight="bold" size={15} color={levelInk(level)} center>{say(`level.${level}`)}</Txt>
        </Tap>
      ))}
    </View>
  );
}

function ReportSheet() {
  const say = useSay(), state = useStore(), chosen = spotOf(state);
  // Beside the chosen car park, the report is about it. Otherwise about the street under the wheels.
  const isBeside = !!chosen && !!state.here && distance(chosen.at, state.here) < 80;
  return (
    <SheetPage title={say('report.title')} onClose={close}>
      <Row icon={isBeside && isCarPark(chosen) ? 'parking' : 'road-variant'} title={isBeside ? chosen.name : say('report.here')} />
      <LevelButtons onPress={kind => report(kind, isBeside ? chosen : undefined)} />
      <Rows><Row icon="car-arrow-right" title={say('report.leaving')} text={say('report.leaving.text')} onPress={() => report('leaving')} /></Rows>
      <Txt size={14} color={colours.soft}>{say(isShared ? 'report.note.shared' : 'report.note')}</Txt>
    </SheetPage>
  );
}

// The driver's car

function MyCar() {
  const say = useSay(), { parked, here } = useStore();
  const [isSure, setSure] = useState(false);
  if (!parked) {
    return (
      <SheetPage title={say('car.title')} onClose={close}>
        <Txt weight="bold" size={19}>{say('car.empty.title')}</Txt>
        <Txt color={colours.soft}>{say('car.empty.text')}</Txt>
        <Action look="main" icon="map-marker-check" title={say('home.saveHere')} onPress={() => park()} />
      </SheetPage>
    );
  }
  const { latitude, longitude } = parked.at;
  const link = `https://www.google.com/maps/search/?api=1&query=${latitude},${longitude}`;
  const walk = Platform.OS === 'ios' ? `https://maps.apple.com/?daddr=${latitude},${longitude}&dirflg=w`
    : `https://www.google.com/maps/dir/?api=1&destination=${latitude},${longitude}&travelmode=walking`;
  const leave = () => { report('leaving', { id: '', kind: 'reported', name: parked.street ?? say('report.unnamed'), at: parked.at }); unpark(); };
  const waits = [30, 60, 120, 180];
  return (
    <SheetPage title={say('car.title')} onClose={close}>
      <Rows>
        {!!parked.street && <Row icon="map-marker" title={parked.street} text={say('car.place')} />}
        <Row icon="clock-outline" title={clock(parked.time)} text={say('car.parkedAt')} />
        {here && <Row icon="walk" title={`${minutes(say, walkTime(distance(here, parked.at)))}, ${metres(say, distance(here, parked.at))}`} text={say('car.walk')} />}
      </Rows>
      <TextInput defaultValue={parked.note} onChangeText={note} placeholder={say('car.note')} placeholderTextColor="#5B7299" maxLength={200}
        accessibilityLabel={say('car.note')} style={[styles.field, styles.input, { flex: 0, textAlign: useLanguage() === 'he' ? 'right' : 'left' }]} />
      <Action look="main" icon="walk" title={say('car.walk')} onPress={() => openLink(walk)} />
      {canRemind && (
        <>
          <Txt weight="bold" style={{ marginTop: 4 }}>{say('car.reminder')}</Txt>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
            <Chip icon="bell-off" title={say('car.reminder.none')} isOn={!parked.remindAt} onPress={() => remindIn()} />
            {waits.map(wait => <Chip key={wait} title={wait < 60 ? say('car.reminder.minutes', wait) : wait === 60 ? say('car.reminder.hours.one') : say('car.reminder.hours', wait / 60)} onPress={() => remindIn(wait)} />)}
          </View>
          {!!parked.remindAt && <Txt size={15} color={colours.soft}>{say('car.reminder.set', clock(parked.remindAt))}</Txt>}
        </>
      )}
      <Action icon="share-variant" title={say('car.share')} onPress={() => { Share.share({ message: `${say('car.share.text')} ${link}` }).catch(() => {}); }} />
      <Action icon="car-arrow-right" title={say('car.leave')} onPress={leave} />
      <Action icon="trash-can-outline" look={isSure ? 'danger' : 'quiet'} title={say(isSure ? 'car.clear.confirm' : 'car.clear')} onPress={() => (isSure ? unpark() : setSure(true))} />
    </SheetPage>
  );
}

const pictures: Record<CarColour, number> = {
  sun: require('../../assets/cars/car-side-sun.png'), coral: require('../../assets/cars/car-side-coral.png'), mint: require('../../assets/cars/car-side-mint.png'),
  sky: require('../../assets/cars/car-side-sky.png'), pearl: require('../../assets/cars/car-side-pearl.png'),
};

function Garage() {
  const say = useSay(), { car } = useStore();
  return (
    <SheetPage title={say('garage.title')} onClose={close}>
      <Txt color={colours.soft}>{say('garage.text')}</Txt>
      <View style={styles.bayBig}><Image source={pictures[car]} style={{ width: '88%', height: 150 }} resizeMode="contain" accessibilityIgnoresInvertColors /></View>
      <View style={{ flexDirection: 'row', justifyContent: 'center', gap: 12 }}>
        {(Object.keys(carColours) as CarColour[]).map(colour => (
          <Tap key={colour} onPress={() => change({ car: colour })} accessibilityLabel={say(`garage.${colour}`)} accessibilityState={{ selected: car === colour }}
            style={[styles.paint, { backgroundColor: carColours[colour] }, car === colour && { borderColor: colours.paint }]}>
            {car === colour && <Icon name="check-bold" color={colours.ink} />}
          </Tap>
        ))}
      </View>
    </SheetPage>
  );
}

// Settings

function Settings() {
  const say = useSay(), state = useStore(), { language, voice, home, work, favourites, car, centre, destination } = state;
  const speakIn = (next?: 'he' | 'en') => {
    change({ language: next });
    // The names of the streets change with the language.
    if (centre) find(centre, destination, state.isMapArea);
  };
  return (
    <SheetPage title={say('settings.title')} onClose={close}>
      <Txt weight="bold">{say('settings.language')}</Txt>
      <View style={{ flexDirection: 'row', gap: 8 }}>
        <Choice title={say('settings.language.system')} isOn={!language} onPress={() => speakIn(undefined)} />
        <Choice title="עברית" isOn={language === 'he'} onPress={() => speakIn('he')} />
        <Choice title="English" isOn={language === 'en'} onPress={() => speakIn('en')} />
      </View>
      <Rows>
        <Row icon="volume-high" title={say('settings.voice')}>
          <Switch value={voice} onValueChange={next => change({ voice: next })} accessibilityLabel={say('settings.voice')} trackColor={{ true: colours.pin, false: colours.panel }} thumbColor={colours.paint}
            {...(Platform.OS === 'web' && { activeThumbColor: colours.paint })} />
        </Row>
        <Row icon="car" title={say('garage.title')} text={say(`garage.${car}`)} onPress={() => open('garage')} />
        <Row icon="map-marker-radius" title={say('home.parkedCar')} onPress={() => open('car')} />
      </Rows>
      <Rows>
        <Row icon="home" title={say('lobby.home')} text={home?.name ?? say('lobby.add')} onPress={() => open('home')} onRemove={home && { label: say('place.remove'), act: () => change({ home: undefined }) }} />
        <Row icon="briefcase" title={say('lobby.work')} text={work?.name ?? say('lobby.add')} onPress={() => open('work')} onRemove={work && { label: say('place.remove'), act: () => change({ work: undefined }) }} />
        {favourites.map(place => <Row key={`${place.at.latitude}${place.at.longitude}`} icon="star" title={place.name} onRemove={{ label: say('place.remove'), act: () => toggleFavourite(place) }} />)}
      </Rows>
      <Rows><Row icon="shield-lock" title={say('settings.privacy')} onPress={() => open('privacy')} /></Rows>
      <Txt weight="bold" style={{ marginTop: 6 }}>{say('settings.about')}</Txt>
      <Txt size={14} color={colours.soft}>{say('settings.about.text')}</Txt>
      <Txt size={14} color={colours.soft}>{`${say('settings.version')} ${Constants.expoConfig?.version ?? ''}`}</Txt>
    </SheetPage>
  );
}

function Privacy() {
  const say = useSay();
  return (
    <SheetPage title={say('settings.privacy')} onClose={() => open('settings')}>
      <Txt weight="regular">{say('privacy.text')}</Txt>
      <Txt weight="regular">{say(isShared ? 'privacy.reports.shared' : 'privacy.reports')}</Txt>
    </SheetPage>
  );
}

const styles = StyleSheet.create({
  field: { minHeight: 54, borderRadius: 17, backgroundColor: colours.paint, flexDirection: 'row', alignItems: 'center', gap: 10, paddingHorizontal: 14 },
  input: { flex: 1, minHeight: 54, fontFamily: 'Rubik-Medium', fontSize: 18, color: colours.ink, ...(Platform.OS === 'web' && { outlineWidth: 0 }) },
  listRow: { minHeight: 66, borderRadius: 18, backgroundColor: colours.fill, padding: 11, flexDirection: 'row', alignItems: 'center', gap: 12 },
  sign: { width: 44, height: 44, borderRadius: 14, alignItems: 'center', justifyContent: 'center' },
  choice: { flex: 1, minHeight: 46, borderRadius: 14, paddingHorizontal: 8, backgroundColor: colours.fill, justifyContent: 'center' },
  levelCard: { borderRadius: 20, padding: 16, flexDirection: 'row', alignItems: 'center', gap: 12 },
  bay: { flex: 1, minHeight: 104, borderRadius: 18, alignItems: 'center', justifyContent: 'center', gap: 8, paddingHorizontal: 4 },
  bayBig: { height: 190, borderRadius: 22, backgroundColor: colours.fill, alignItems: 'center', justifyContent: 'center' },
  paint: { width: 52, height: 52, borderRadius: 26, borderWidth: 3, borderColor: 'transparent', alignItems: 'center', justifyContent: 'center' },
});
