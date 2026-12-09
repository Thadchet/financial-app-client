// Revokes the app's Sign in with Apple tokens before an account is deleted
// (App Review guideline 5.1.1(v)).
//
// The app asks Apple for a fresh authorization code just before deleting
// the account and posts it here. This function exchanges the code for a
// refresh token and revokes it, so nothing about Apple tokens is stored.
//
// Secrets (Edge Functions > Secrets):
//   APPLE_TEAM_ID      e.g. PSJLWTG4T4
//   APPLE_CLIENT_ID    the app bundle ID, com.bosskung.financialWallet
//   APPLE_KEY_ID       ID of the Sign in with Apple key (.p8)
//   APPLE_PRIVATE_KEY  contents of the .p8 file, BEGIN/END lines included
//
// JWT verification stays on: only a signed-in user can call this, and the
// code must belong to that user's Apple identity.

import { createClient } from "npm:@supabase/supabase-js@2";
import { decodeJwt, importPKCS8, SignJWT } from "npm:jose@5";

const APPLE = "https://appleid.apple.com";

function env(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`missing secret ${name}`);
  return value;
}

async function clientSecret(): Promise<string> {
  const key = await importPKCS8(
    env("APPLE_PRIVATE_KEY").replace(/\\n/g, "\n"),
    "ES256",
  );
  return await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: env("APPLE_KEY_ID") })
    .setIssuer(env("APPLE_TEAM_ID"))
    .setSubject(env("APPLE_CLIENT_ID"))
    .setAudience(APPLE)
    .setIssuedAt()
    .setExpirationTime("5m")
    .sign(key);
}

async function applePost(path: string, form: Record<string, string>) {
  const res = await fetch(`${APPLE}${path}`, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams(form),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`Apple ${path} ${res.status}: ${text}`);
  return text ? JSON.parse(text) : {};
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);

  // The app sends its publishable key as `apikey` and the user's session as
  // the bearer token; ask Auth who that user is.
  const apiKey = req.headers.get("apikey");
  const jwt = req.headers.get("Authorization")?.replace(/^Bearer /, "");
  if (!apiKey || !jwt) return json({ error: "not signed in" }, 401);
  const supabase = createClient(env("SUPABASE_URL"), apiKey);
  const { data: { user } } = await supabase.auth.getUser(jwt);
  if (!user) return json({ error: "not signed in" }, 401);

  const appleSub = user.identities
    ?.find((i) => i.provider === "apple")
    ?.identity_data?.sub;
  if (!appleSub) return json({ error: "no Apple identity" }, 400);

  let code: unknown;
  try {
    ({ code } = await req.json());
  } catch {
    return json({ error: "bad body" }, 400);
  }
  if (typeof code !== "string" || !code) {
    return json({ error: "missing code" }, 400);
  }

  try {
    const secret = await clientSecret();
    const clientId = env("APPLE_CLIENT_ID");
    const tokens = await applePost("/auth/token", {
      client_id: clientId,
      client_secret: secret,
      code,
      grant_type: "authorization_code",
    });
    if (decodeJwt(tokens.id_token).sub !== appleSub) {
      return json({ error: "code belongs to another Apple ID" }, 403);
    }
    await applePost("/auth/revoke", {
      client_id: clientId,
      client_secret: secret,
      token: tokens.refresh_token ?? tokens.access_token,
      token_type_hint: tokens.refresh_token ? "refresh_token" : "access_token",
    });
    return json({ revoked: true });
  } catch (e) {
    console.error(e);
    return json({ error: "revoke failed" }, 502);
  }
});
