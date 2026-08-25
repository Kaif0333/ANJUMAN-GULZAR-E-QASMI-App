import { initializeApp } from 'firebase-admin/app';
import { setGlobalOptions } from 'firebase-functions/v2';
import { REGION } from './shared';

initializeApp();

// A community app for one city: a runaway loop must cost the committee a
// capped amount, not an unbounded bill. maxInstances is the budget guard.
setGlobalOptions({ region: REGION, maxInstances: 10 });

export {
  submitRegistration,
  decideApplication,
  setAdminRole,
  deleteAccount,
  claimFirstAdmin,
  syncMyClaims,
} from './membership';

// ADR-0020 — there is NO OTP anywhere in this app. Sign-in is email and
// password; the committee's approval is the gate. Nothing to export here.

// DPDP consent register + the data-access right. Consent records are legal
// evidence, so they are server-written only — see docs/12 §4.
export { setConsent, exportMyData } from './consent';

// Push. Firestore triggers, not callables: the admin editors already write the
// content document, and a notification that depended on the admin's client
// staying alive long enough to make a second call is a notification the
// committee would sometimes believe it had sent.
export {
  onEventPublished,
  onAnnouncementPublished,
  onMemberDecided,
  sendTestNotification,
} from './notify';
