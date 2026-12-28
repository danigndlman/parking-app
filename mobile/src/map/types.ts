import type { Coordinate } from '../core/geo';
import type { Level } from '../core/parking';
export type { Coordinate, Level };

export type Pin = { id: string; at: Coordinate; isCarPark: boolean; level?: Level; isTaken: boolean; isChosen: boolean; text?: string; label: string };
export type Kerb = { level?: Level; path: Coordinate[] };
export type Tag = { index: number; at: Coordinate; text: string; isChosen: boolean };

/** Everything the map shows. The page keeps what did not change. */
export type MapContents = {
  pins: Pin[];
  kerbs: Kerb[];
  way?: Coordinate[];
  otherWays?: Coordinate[][];
  tags?: Tag[];
  destination?: Coordinate;
  parkedCar?: Coordinate;
  /** The waves of a search. */
  waves?: Coordinate;
  car?: { at: Coordinate; heading: number };
  carColour: string;
  isNight: boolean;
  language: 'he' | 'en';
};

export type Camera =
  | { kind: 'frame'; points: Coordinate[]; key: string }
  /** Behind the car, for the drive. */
  | { kind: 'follow'; at: Coordinate; heading: number; speed: number };

export type Insets = { top: number; bottom: number };
export type ToMap = { contents?: MapContents; camera?: Camera; insets?: Insets };
export type FromMap =
  | { kind: 'ready' }
  | { kind: 'pin'; id: string }
  | { kind: 'way'; index: number }
  | { kind: 'moved'; centre: Coordinate }
  | { kind: 'error'; text: string };
