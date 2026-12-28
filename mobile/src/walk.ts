import { places } from './services/data';
import { change, choose, endDrive, find, goTo, locate, open, park, report, simulate, spotOf, startDrive, useStore, visible } from './store';

/** A visit without fingers, for pictures on a simulated iPhone. Only in a build made with EXPO_PUBLIC_WALK=1. */
export async function walk() {
  const rest = (seconds: number) => new Promise(done => setTimeout(done, seconds * 1000));
  const step = async (name: string, seconds: number, act: () => void) => { console.log(`WALK ${name}`); act(); await rest(seconds); };
  await rest(8);
  await step('lobby', 24, () => { change({ isWelcomed: true }); locate(); });
  if (!useStore.getState().here) useStore.setState({ here: { latitude: 32.0704, longitude: 34.7737 } });
  const { here } = useStore.getState();
  if (!useStore.getState().centre && here) await step('found', 16, () => { find(here); });
  await step('report', 8, () => open('report'));
  await step('reported', 8, () => { report('open'); });
  await step('details', 8, () => { choose(visible(useStore.getState())[0]?.id); open('details'); });
  await step('search', 8, () => open('search'));
  const dizengoff = places().find('דיזנגוף', here)[0];
  await step('destination', 20, () => goTo({ name: dizengoff.name, at: dizengoff.at }));
  await step('settings', 8, () => open('settings'));
  await step('garage', 8, () => open('garage'));
  await step('drive', 24, () => {
    open(undefined);
    const spot = spotOf(useStore.getState());
    if (spot) startDrive(spot).then(() => simulate(11));
  });
  await step('car', 8, () => { park(); endDrive(); });
  await step('english', 12, () => { open(undefined); change({ language: 'en' }); });
  console.log('WALK end');
}
