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
