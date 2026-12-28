import { ReactNode, useEffect } from 'react';
import { signReportsWith } from './reports';

const key = process.env.EXPO_PUBLIC_CLERK_KEY;
/** Without a key there are no accounts, and nothing of Clerk is loaded. */
export const hasAccounts = !!key;
type Clerk = typeof import('@clerk/expo');
export const clerk = (): Clerk => require('@clerk/expo');

/** Clerk signs drivers in, and only for reporting: finding parking never needs an account. */
export function Accounts({ children }: { children: ReactNode }) {
  if (!key) return children;
  const { ClerkProvider } = clerk();
  const { tokenCache } = require('@clerk/expo/token-cache') as typeof import('@clerk/expo/token-cache');
  return <ClerkProvider publishableKey={key} tokenCache={tokenCache}><Pass />{children}</ClerkProvider>;
}

function Pass() {
  const { getToken, isSignedIn } = clerk().useAuth();
  useEffect(() => signReportsWith(async () => (isSignedIn ? getToken() : null)), [getToken, isSignedIn]);
  return null;
}
