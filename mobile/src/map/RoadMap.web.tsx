import { useEffect, useRef, useState } from 'react';
import type { RoadMapProps } from './RoadMap.types';

const { html } = require('./page.json');

/** The map page in a frame. */
export function RoadMap({ message, onMessage }: RoadMapProps) {
  const frame = useRef<HTMLIFrameElement>(null);
  const [isReady, setReady] = useState(false);
  const listener = useRef(onMessage);
  listener.current = onMessage;

  useEffect(() => {
    const hear = (event: MessageEvent) => {
      if (event.source !== frame.current?.contentWindow || typeof event.data !== 'string') return;
      const heard = JSON.parse(event.data);
      if (heard.kind === 'ready') setReady(true); else listener.current(heard);
    };
    window.addEventListener('message', hear);
    return () => window.removeEventListener('message', hear);
  }, []);
  useEffect(() => {
    if (isReady) frame.current?.contentWindow?.postMessage(JSON.stringify(message), '*');
  }, [isReady, message]);

  return <iframe ref={frame} srcDoc={html} title="map" style={{ position: 'absolute', inset: 0, width: '100%', height: '100%', border: 0 }} />;
}
