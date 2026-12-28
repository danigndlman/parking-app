import MaterialCommunityIcons from '@expo/vector-icons/MaterialCommunityIcons';
import { useFonts } from 'expo-font';
import * as SplashScreen from 'expo-splash-screen';
import { StatusBar } from 'expo-status-bar';
import { useEffect, useMemo, useState } from 'react';
import { AppState, StyleSheet, useColorScheme, View } from 'react-native';
import { SafeAreaProvider, useSafeAreaInsets } from 'react-native-safe-area-context';
import { distance } from './src/core/geo';
import { apart, ahead } from './src/core/route';
import { isTaken, spread } from './src/core/parking';
import { minutes, speaker } from './src/i18n';
import { RoadMap } from './src/map/RoadMap';
import type { FromMap, MapContents, ToMap } from './src/map/types';
import { Accounts } from './src/services/account';
import { choose, chooseWay, languageOf, levelOn, load, locate, mapMoved, resume, simulate, spotOf, tick, useStore, visible } from './src/store';
import { carColours, colours } from './src/theme';
import { DriveScreen } from './src/ui/Drive';
import { InLanguage, Txt } from './src/ui/kit';
import { LobbyBottom, LobbyTop, levelText } from './src/ui/Lobby';
import { Sheets } from './src/ui/sheets';
import { Welcome } from './src/ui/Welcome';

SplashScreen.preventAutoHideAsync().catch(() => {});

export default function App() {
  const [hasFonts, failed] = useFonts({
    ...MaterialCommunityIcons.font,
    'Rubik-Regular': require('./assets/fonts/Rubik-Regular.ttf'), 'Rubik-Medium': require('./assets/fonts/Rubik-Medium.ttf'),
    'Rubik-SemiBold': require('./assets/fonts/Rubik-SemiBold.ttf'), 'Rubik-Bold': require('./assets/fonts/Rubik-Bold.ttf'),
    'Rubik-ExtraBold': require('./assets/fonts/Rubik-ExtraBold.ttf'),
  });
  const { isLoaded, isWelcomed } = useStore();
  const language = useStore(languageOf);
  const isReady = isLoaded && (hasFonts || !!failed);

  useEffect(() => { load(); }, []);
  useEffect(() => { if (isReady) SplashScreen.hideAsync().catch(() => {}); }, [isReady]);
  useEffect(() => { if (isReady && process.env.EXPO_PUBLIC_WALK === '1') require('./src/walk').walk(); }, [isReady]);
  useEffect(() => {
    if (!isReady || !isWelcomed) return;
    locate();
    const timer = setInterval(() => { if (AppState.currentState === 'active') tick(); }, 20_000);
    const back = AppState.addEventListener('change', state => { if (state === 'active') resume(); });
    return () => { clearInterval(timer); back.remove(); };
  }, [isReady, isWelcomed]);

  if (!isReady) return <View style={{ flex: 1, backgroundColor: colours.paint }} />;
  return (
    <SafeAreaProvider>
      <Accounts>
        <InLanguage language={language} style={{ flex: 1, backgroundColor: colours.panel }}>
          <StatusBar style="light" />
          {isWelcomed ? <Main /> : <Welcome />}
        </InLanguage>
      </Accounts>
    </SafeAreaProvider>
  );
}

function Main() {
  const state = useStore();
  const { drive, notice } = state;
  const language = languageOf(state);
  const insets = useSafeAreaInsets();
  const [top, setTop] = useState(0);
  const [bottom, setBottom] = useState(0);
  const isNight = useNight();

  // In development, for pictures and tests: `simulateDrive()` in the console.
  useEffect(() => { (globalThis as any).simulateDrive = simulate; }, []);

  const contents = useMemo(() => {
    const { spots, kerbs, board, chosen, here, heading, taken, ways, way, destination, parked, car, isSearching, centre } = state;
    const now = Date.now(), say = speaker(language);
    const spot = drive ? spots.find(other => other.id === drive.spot.id) ?? drive.spot : spotOf(state);
    // Places with a level come first, or a full one, last in the order, would have no pin.
    const seen = visible(state);
    const shown = drive ? [spot!] : spread([...seen.filter(place => place.reading), ...seen.filter(place => !place.reading)], spot, 70, 26);
    const time = spot && state.times[spot.id];
    const made: MapContents = {
      pins: shown.map(({ id, at, kind, reading, name }) => {
        const isChosen = id === spot?.id;
        return {
          id, at, isCarPark: kind === 'carPark', level: reading?.level, isTaken: isTaken(taken, id, now), isChosen,
          text: isChosen && !drive && time !== undefined ? minutes(say, time) : undefined,
          label: `${name}, ${levelText(say, { id, at, kind, reading, name })}`,
        };
      }),
      kerbs: kerbs.map(stretch => ({ level: levelOn(stretch, board, now), path: stretch.path })),
      way: drive ? drive.route && drive.progress && !drive.hasArrived ? ahead(drive.route, drive.progress) : undefined : ways[way]?.path,
      otherWays: drive ? [] : ways.filter((_, i) => i !== way).map(route => route.path),
      tags: drive || ways.length < 2 ? [] : ways.map((route, index) => ({
        index, isChosen: index === way, text: minutes(say, route.time), at: apart(route.path, ways.filter(other => other !== route).map(other => other.path)),
      })),
      destination: destination?.at,
      // Not on top of the driver, who has only just parked.
      parkedCar: parked && !(here && distance(here, parked.at) < 25) ? parked.at : undefined,
      waves: isSearching && !drive ? centre : undefined,
      car: here && { at: drive?.progress && drive.progress.offset < 45 ? drive.progress.onRoad : here, heading },
      carColour: carColours[car],
      isNight, language,
    };
    return made;
  }, [state, language, isNight]);

  const camera = useMemo((): ToMap['camera'] => {
    const { here, isFollowing, heading, centre, ways, way, frame, chosen } = state;
    if (drive?.progress && here) {
      if (!isFollowing) return undefined;
      return { kind: 'follow', at: drive.progress.offset < 45 ? drive.progress.onRoad : here, heading, speed: drive.speed * 3.6 };
    }
    if (drive || !centre) return undefined;
    const spot = spotOf(state);
    const way0 = ways[way]?.path;
    return { kind: 'frame', key: `${frame}|${chosen ?? ''}|${way0 ? way : '-'}|${Math.round(top)}|${Math.round(bottom)}`, points: way0 ?? (spot ? [centre, spot.at] : [centre]) };
  }, [state, top, bottom]);

  const message = useMemo((): ToMap => ({ contents, camera, insets: { top, bottom } }), [contents, camera, top, bottom]);
  const hear = (heard: FromMap) => {
    if (heard.kind === 'pin') { if (!drive) choose(heard.id); }
    else if (heard.kind === 'way') chooseWay(heard.index);
    else if (heard.kind === 'moved') mapMoved(heard.centre);
    else if (heard.kind === 'error' && __DEV__) console.warn(heard.text);
  };

  return (
    <View style={{ flex: 1 }}>
      <RoadMap message={message} onMessage={hear} />
      {drive ? <DriveScreen drive={drive} onTop={setTop} onBottom={setBottom} /> : (
        <>
          <LobbyTop onHeight={setTop} />
          <LobbyBottom onHeight={setBottom} />
        </>
      )}
      <Sheets />
      {notice && (
        <View style={[styles.notice, state.sheet ? { bottom: insets.bottom + 24 } : { top: Math.max(top, insets.top) + 12 }]} pointerEvents="none" accessibilityLiveRegion="polite">
          <Txt weight="bold" color={colours.ink} center>{notice}</Txt>
        </View>
      )}
    </View>
  );
}

/** The dark map follows the phone's look, and comes by itself when it is late. */
function useNight() {
  const scheme = useColorScheme();
  const hour = new Date().getHours();
  return scheme === 'dark' || hour >= 19 || hour < 6;
}

const styles = StyleSheet.create({
  notice: { position: 'absolute', alignSelf: 'center', maxWidth: '88%', backgroundColor: colours.paint, borderRadius: 18, paddingHorizontal: 20, paddingVertical: 13 },
});
