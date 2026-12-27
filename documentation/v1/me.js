import { authenticateRequest } from '../_lib/auth.js';
import { assertMethod, handleApiError, sendSuccess } from '../_lib/response.js';

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['GET'])) {
    return undefined;
  }

  try {
    const auth = await authenticateRequest(req, {
      allowJwt: true,
      allowApiKey: true,
    });

    return sendSuccess(res, {
      authenticated: true,
      userId: auth.userId,
      authMode: auth.authMode,
    });
  } catch (err) {
    return handleApiError(res, err);
  }
}
