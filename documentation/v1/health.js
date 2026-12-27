import { getSupabaseServerConfig } from '../_lib/auth.js';
import { assertMethod, handleApiError, sendSuccess } from '../_lib/response.js';
import { formatInstantAsWibIso } from '../_lib/validation.js';

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['GET'])) {
    return undefined;
  }

  try {
    const { url, anonKey, serviceRoleKey } = getSupabaseServerConfig();
    return sendSuccess(res, {
      status: 'ok',
      service: 'asisten-hub-api',
      version: 'v1',
      wibTime: formatInstantAsWibIso(new Date()),
      capabilities: {
        supabaseConfigured: Boolean(url && anonKey),
        mobileApiKeyReady: Boolean(url && serviceRoleKey),
        aiScannerConfigured: Boolean(process.env.GEMINI_API_KEY),
      },
    });
  } catch (err) {
    return handleApiError(res, err);
  }
}
