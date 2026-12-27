import {
  authenticateRequest,
  generateMobileApiKey,
} from '../../_lib/auth.js';
import {
  assertMethod,
  handleApiError,
  sendSuccess,
} from '../../_lib/response.js';
import { ensureUserSettingsRow } from '../settings.js';

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['POST', 'DELETE'])) {
    return undefined;
  }

  try {
    // Only authenticated web sessions (JWT) may mint, rotate, or revoke Mobile API keys.
    const auth = await authenticateRequest(req, {
      allowJwt: true,
      allowApiKey: false,
    });

    await ensureUserSettingsRow(auth.db, auth.userId);

    if (req.method === 'DELETE') {
      const { error: revokeErr } = await auth.db
        .from('user_settings')
        .update({
          mobile_api_key_hash: null,
          mobile_api_key_prefix: null,
          mobile_api_key_last_used_at: null,
        })
        .eq('user_id', auth.userId);

      if (revokeErr) throw revokeErr;

      return sendSuccess(res, {
        revoked: true,
        hasMobileApiKey: false,
        mobileApiKeyPrefix: null,
      });
    }

    const { rawKey, hash, prefix } = generateMobileApiKey();

    const { error: rotateErr } = await auth.db
      .from('user_settings')
      .update({
        mobile_api_key_hash: hash,
        mobile_api_key_prefix: prefix,
        mobile_api_key_last_used_at: null,
      })
      .eq('user_id', auth.userId);

    if (rotateErr) throw rotateErr;

    // Return rawKey once; never persisted or logged.
    return sendSuccess(
      res,
      {
        apiKey: rawKey,
        prefix,
        hasMobileApiKey: true,
        mobileApiKeyLastUsedAt: null,
      },
      201
    );
  } catch (err) {
    return handleApiError(res, err);
  }
}
