import { useState } from 'react';
import { StyleSheet, TextInput } from 'react-native';
import { clerk, hasAccounts } from '../services/account';
import { open, tell } from '../store';
import { colours } from '../theme';
import { Action, SheetPage, Txt, useSay } from './kit';

export function SignIn() {
  const say = useSay();
  return (
    <SheetPage title={say('signIn.title')} onClose={() => open(undefined)}>
      <Txt color={colours.soft}>{say('signIn.text')}</Txt>
      {hasAccounts ? <Code /> : <Txt weight="bold">{say('signIn.failed')}</Txt>}
    </SheetPage>
  );
}

/** A code by email, and no password. Someone new gets an account in the same two steps. */
function Code() {
  const say = useSay();
  const { signIn } = clerk().useSignIn();
  const { signUp } = clerk().useSignUp();
  const [email, setEmail] = useState('');
  const [code, setCode] = useState('');
  const [isSent, setSent] = useState(false);
  const [isBusy, setBusy] = useState(false);
  const [hasFailed, setFailed] = useState(false);

  const attempt = async (steps: () => Promise<boolean>) => {
    setBusy(true);
    setFailed(false);
    const worked = await steps().catch(() => false);
    setFailed(!worked);
    setBusy(false);
    return worked;
  };
  const send = () => attempt(async () => {
    const made = await signIn.create({ identifier: email.trim(), signUpIfMissing: true });
    if (made.error || (await signIn.emailCode.sendCode()).error) return false;
    setSent(true);
    return true;
  });
  const enter = async () => {
    const worked = await attempt(async () => {
      const { error } = await signIn.emailCode.verifyCode({ code: code.trim() });
      if (signIn.status === 'complete') return !(await signIn.finalize()).error;
      if (error && !signIn.isTransferable) return false;
      if ((await signUp.create({ transfer: true })).error || signUp.status !== 'complete') return false;
      return !(await signUp.finalize()).error;
    });
    if (worked) { open(undefined); tell(say('signIn.done')); }
  };

  return (
    <>
      <TextInput value={email} onChangeText={setEmail} editable={!isSent} placeholder={say('signIn.email')} accessibilityLabel={say('signIn.email')}
        placeholderTextColor="#5B7299" keyboardType="email-address" autoCapitalize="none" autoComplete="email" autoCorrect={false} style={styles.field} />
      {isSent && <TextInput value={code} onChangeText={setCode} autoFocus placeholder={say('signIn.code')} accessibilityLabel={say('signIn.code')}
        placeholderTextColor="#5B7299" keyboardType="number-pad" autoComplete="one-time-code" maxLength={8} style={styles.field} />}
      {hasFailed && <Txt weight="semibold" color={colours.few}>{say('signIn.failed')}</Txt>}
      <Action look="main" title={say(isSent ? 'signIn.enter' : 'signIn.send')} disabled={isBusy || (isSent ? code.length < 4 : !email.includes('@'))} onPress={isSent ? enter : send} />
    </>
  );
}

const styles = StyleSheet.create({
  // An address and a code are read from left to right in Hebrew too.
  field: { minHeight: 54, borderRadius: 17, backgroundColor: colours.paint, paddingHorizontal: 16, fontFamily: 'Rubik-Medium', fontSize: 18, color: colours.ink, writingDirection: 'ltr' },
});
