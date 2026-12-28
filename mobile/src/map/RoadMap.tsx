import { useEffect, useRef, useState } from 'react';
import { Linking, StyleSheet } from 'react-native';
import { WebView } from 'react-native-webview';
import type { RoadMapProps } from './RoadMap.types';

const { html } = require('./page.json');
const address = 'https://map.parkandride.invalid/';

/** The map page in a web view. It is made anew when the system throws it away to save memory. */
export function RoadMap({ message, onMessage }: RoadMapProps) {
  const view = useRef<WebView<{}>>(null);
  const [isReady, setReady] = useState(false);
  const [life, setLife] = useState(0);
  const again = () => { setReady(false); setLife(count => count + 1); };

  useEffect(() => {
    if (!isReady) return;
    // Text in text, so that no name of a place can become code.
    const text = JSON.stringify(JSON.stringify(message)).replace(/[\u2028\u2029]/g, '');
    view.current?.injectJavaScript(`window.receive(${text});true;`);
  }, [isReady, message]);

  return (
    <WebView<{}>
      key={life}
      ref={view}
      style={StyleSheet.absoluteFill}
      source={{ html, baseUrl: address }}
      originWhitelist={['*']}
      onMessage={({ nativeEvent }) => {
        const heard = JSON.parse(nativeEvent.data);
        if (heard.kind === 'ready') setReady(true); else onMessage(heard);
      }}
      // The credits open in the browser, not over the map.
      onShouldStartLoadWithRequest={({ url }) => {
        if (url.startsWith(address) || url.startsWith('about:')) return true;
        if (url.startsWith('https://')) Linking.openURL(url).catch(() => {});
        return false;
      }}
      onContentProcessDidTerminate={again}
      onRenderProcessGone={again}
      scrollEnabled={false}
      bounces={false}
      overScrollMode="never"
      setBuiltInZoomControls={false}
      textZoom={100}
      allowsLinkPreview={false}
      setSupportMultipleWindows={false}
      // Only in the build that the emulator visits, so that the test can ask the page what went wrong.
      webviewDebuggingEnabled={process.env.EXPO_PUBLIC_DEMO === '1'}
    />
  );
}
