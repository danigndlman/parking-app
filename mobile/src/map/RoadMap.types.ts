import type { FromMap, ToMap } from './types';

export type RoadMapProps = { message: ToMap; onMessage: (message: FromMap) => void };
