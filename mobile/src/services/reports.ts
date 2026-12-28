import { createClient, SupabaseClient } from '@supabase/supabase-js';
import type { Coordinate } from '../core/geo';
import { cellsAround, readShared, Report } from '../core/parking';

// Both are public by design. What a phone may do is decided by the rules in `supabase/migrations`.
const url = process.env.EXPO_PUBLIC_SUPABASE_URL;
const key = process.env.EXPO_PUBLIC_SUPABASE_KEY;

/** Without a database the reports stay on this phone, and the texts say so. */
export const isShared = !!url && !!key;

let token: () => Promise<string | null> = async () => null;
/** Clerk's sign-in gives the pass that the database checks. */
export const signReportsWith = (next: typeof token) => { token = next; };

let made: SupabaseClient | undefined;
const database = () => (made ??= createClient(url!, key!, { accessToken: () => token() }));

export async function sharedReports(around: Coordinate): Promise<Report[]> {
  if (!isShared) return [];
  const { data, error } = await database().from('recent_reports').select('id,latitude,longitude,street,kind,reported_at')
    .in('cell', cellsAround(around)).limit(500);
  if (error) throw error;
  const now = Date.now();
  return (data ?? []).flatMap(raw => readShared(raw, now) ?? []);
}

export type Sent = 'sent' | 'tooMany' | 'signIn' | 'failed';

export async function sendReport(report: Report): Promise<Sent> {
  if (!isShared) return 'sent';
  if (!(await token())) return 'signIn';
  const { error } = await database().rpc('report_parking', {
    report_id: report.id, kind: report.kind, street: report.street,
    latitude: report.at.latitude, longitude: report.at.longitude,
  });
  if (!error) return 'sent';
  return error.message.includes('too many') ? 'tooMany' : 'failed';
}
