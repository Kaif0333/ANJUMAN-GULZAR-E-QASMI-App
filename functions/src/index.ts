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
} from './membership';

// ADR-0019 — the email code sits at LOGIN, not registration, with
// remembered devices so members are not asked on every sign-in.
export {
  requestLoginCode,
  verifyLoginCode,
  revokeTrustedDevice,
} from './login_otp';

// DPDP consent register + the data-access right. Consent records are legal
// evidence, so they are server-written only — see docs/12 §4.
export { setConsent, exportMyData } from './consent';
