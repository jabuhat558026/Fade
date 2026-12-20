const FIREBASE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

let cachedJwks;
let jwksExpiresAt = 0;

export default {
  async fetch(request, env) {
    const corsHeaders = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Authorization, Content-Type',
      'Access-Control-Max-Age': '86400',
    };

    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders });
    }

    const url = new URL(request.url);
    if (url.pathname !== '/sign-upload') {
      return json({ error: 'Not found.' }, 404, corsHeaders);
    }
    if (request.method !== 'POST') {
      return json({ error: 'Method not allowed.' }, 405, corsHeaders);
    }
    if (!env.FIREBASE_PROJECT_ID ||
        !env.CLOUDINARY_CLOUD_NAME ||
        !env.CLOUDINARY_UPLOAD_PRESET ||
        !env.CLOUDINARY_API_KEY ||
        !env.CLOUDINARY_API_SECRET) {
      return json({ error: 'Image signing is not configured.' }, 503, corsHeaders);
    }

    try {
      const authorization = request.headers.get('Authorization') ?? '';
      const tokenMatch = authorization.match(/^Bearer\s+(\S+)$/);
      if (!tokenMatch) {
        return json({ error: 'Sign in to upload images.' }, 401, corsHeaders);
      }

      const claims = await verifyFirebaseIdToken(
        tokenMatch[1],
        env.FIREBASE_PROJECT_ID,
      );
      const profile = await loadUserProfile(
        claims.sub,
        tokenMatch[1],
        env.FIREBASE_PROJECT_ID,
      );
      if (profile.status === 'inactive') {
        return json({ error: 'This account cannot upload images.' }, 403, corsHeaders);
      }

      const bodyText = await request.text();
      if (bodyText.length > 2048) {
        return json({ error: 'Invalid upload request.' }, 413, corsHeaders);
      }
      let body;
      try {
        body = JSON.parse(bodyText);
      } catch {
        return json({ error: 'Invalid upload request.' }, 400, corsHeaders);
      }
      const folder = resolveFolder(body, claims.sub, profile);
      if (!folder) {
        return json({ error: 'You are not allowed to upload to this location.' }, 403, corsHeaders);
      }

      const timestamp = Math.floor(Date.now() / 1000).toString();
      const signedParams = {
        folder,
        timestamp,
        upload_preset: env.CLOUDINARY_UPLOAD_PRESET,
      };
      const signature = await signCloudinaryParams(
        signedParams,
        env.CLOUDINARY_API_SECRET,
      );

      return json({
        apiKey: env.CLOUDINARY_API_KEY,
        folder,
        signature,
        timestamp,
        uploadPreset: env.CLOUDINARY_UPLOAD_PRESET,
        uploadUrl:
          `https://api.cloudinary.com/v1_1/${env.CLOUDINARY_CLOUD_NAME}/image/upload`,
      }, 200, corsHeaders);
    } catch (error) {
      if (error instanceof AuthorizationError) {
        return json({ error: error.message }, 401, corsHeaders);
      }
      if (error instanceof ProfileError) {
        return json({ error: error.message }, 403, corsHeaders);
      }
      console.error('Cloudinary signing request failed:', error);
      return json({ error: 'Could not authorize this image upload.' }, 500, corsHeaders);
    }
  },
};

class AuthorizationError extends Error {}
class ProfileError extends Error {}

function json(value, status, headers) {
  return new Response(JSON.stringify(value), {
    status,
    headers: { ...headers, 'Content-Type': 'application/json' },
  });
}

async function verifyFirebaseIdToken(token, projectId) {
  const parts = token.split('.');
  if (parts.length !== 3) throw new AuthorizationError('Invalid sign-in token.');

  const header = decodeJson(parts[0]);
  const claims = decodeJson(parts[1]);
  if (header.alg !== 'RS256' || typeof header.kid !== 'string') {
    throw new AuthorizationError('Invalid sign-in token.');
  }

  const now = Math.floor(Date.now() / 1000);
  if (
    claims.aud !== projectId ||
    claims.iss !== `https://securetoken.google.com/${projectId}` ||
    typeof claims.sub !== 'string' ||
    claims.sub.length === 0 ||
    claims.sub.length > 128 ||
    !Number.isInteger(claims.exp) ||
    claims.exp <= now ||
    !Number.isInteger(claims.iat) ||
    claims.iat > now + 60
  ) {
    throw new AuthorizationError('Invalid or expired sign-in token.');
  }

  const jwks = await getFirebaseJwks();
  const keyData = jwks.keys.find((key) => key.kid === header.kid);
  if (!keyData) throw new AuthorizationError('Invalid sign-in token.');

  const key = await crypto.subtle.importKey(
    'jwk',
    keyData,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );
  const signedData = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
  const signature = decodeBase64Url(parts[2]);
  const isValid = await crypto.subtle.verify(
    { name: 'RSASSA-PKCS1-v1_5' },
    key,
    signature,
    signedData,
  );
  if (!isValid) throw new AuthorizationError('Invalid sign-in token.');
  return claims;
}

async function getFirebaseJwks() {
  if (cachedJwks && Date.now() < jwksExpiresAt) return cachedJwks;

  const response = await fetch(FIREBASE_JWKS_URL);
  if (!response.ok) throw new Error('Could not load Firebase signing keys.');
  const jwks = await response.json();
  if (!Array.isArray(jwks.keys)) throw new Error('Firebase signing keys are invalid.');

  const cacheControl = response.headers.get('Cache-Control') ?? '';
  const maxAge = Number(cacheControl.match(/max-age=(\d+)/)?.[1] ?? 3600);
  cachedJwks = jwks;
  jwksExpiresAt = Date.now() + maxAge * 1000;
  return jwks;
}

async function loadUserProfile(uid, token, projectId) {
  const documentUrl =
    `https://firestore.googleapis.com/v1/projects/${projectId}` +
    `/databases/(default)/documents/users/${encodeURIComponent(uid)}`;
  const response = await fetch(documentUrl, {
    headers: { Authorization: `Bearer ${token}` },
  });
  if (response.status === 401 || response.status === 403 || response.status === 404) {
    throw new ProfileError('A valid Fade user profile is required.');
  }
  if (!response.ok) throw new Error('Could not verify the Fade user profile.');

  const document = await response.json();
  const fields = document.fields ?? {};
  return {
    role: fields.role?.stringValue,
    status: fields.status?.stringValue,
    assignedBarbershopId: fields.assignedBarbershopId?.stringValue,
  };
}

function resolveFolder(body, uid, profile) {
  const imageKind = body?.imageKind;
  const barbershopId = body?.barbershopId;
  if (imageKind === 'profile') {
    if (!['customer', 'manager', 'admin'].includes(profile.role)) return null;
    return `fade/users/${uid}`;
  }

  if (!['barbershop', 'service', 'barber'].includes(imageKind)) return null;
  if (typeof barbershopId !== 'string' ||
      !/^[A-Za-z0-9_-]{1,128}$/.test(barbershopId)) {
    return null;
  }
  if (profile.role === 'manager' &&
      profile.assignedBarbershopId !== barbershopId) {
    return null;
  }
  if (profile.role !== 'admin' && profile.role !== 'manager') return null;

  const folderKind = imageKind === 'barbershop' ? '' : `/${imageKind}s`;
  return `fade/barbershops/${barbershopId}${folderKind}`;
}

async function signCloudinaryParams(params, apiSecret) {
  const canonical = Object.keys(params)
    .sort()
    .map((key) => `${key}=${params[key]}`)
    .join('&');
  const digest = await crypto.subtle.digest(
    'SHA-1',
    new TextEncoder().encode(`${canonical}${apiSecret}`),
  );
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

function decodeJson(value) {
  try {
    return JSON.parse(new TextDecoder().decode(decodeBase64Url(value)));
  } catch {
    throw new AuthorizationError('Invalid sign-in token.');
  }
}

function decodeBase64Url(value) {
  const base64 = value.replace(/-/g, '+').replace(/_/g, '/');
  const padded = base64.padEnd(Math.ceil(base64.length / 4) * 4, '=');
  return Uint8Array.from(atob(padded), (character) => character.charCodeAt(0));
}
