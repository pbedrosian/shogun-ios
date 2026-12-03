const alphaUrl = 'https://dxiwdblobeqyzxjktois.supabase.co';
const {
  SHOGUN_ALPHA_PUBLISHABLE_KEY: apiKey,
  SHOGUN_ALPHA_MONITOR_EMAIL: email,
  SHOGUN_ALPHA_MONITOR_PASSWORD: password,
} = process.env;

async function request(path, options) {
  const response = await fetch(alphaUrl + path, {
    ...options,
    redirect: 'error',
    signal: AbortSignal.timeout(10000),
  });
  if (!response.ok) {
    throw new Error(`Alpha returned HTTP ${response.status} for ${path.split('?')[0]}.`);
  }
  return response;
}

async function checkAlpha() {
  if (!apiKey?.startsWith('sb_publishable_') || !email || !password) {
    throw new Error('Configure the Alpha publishable key and dedicated monitoring account.');
  }

  const login = await request('/auth/v1/token?grant_type=password', {
    method: 'POST',
    headers: { apikey: apiKey, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  const { access_token: token, user } = await login.json();
  if (typeof token !== 'string' || !token || typeof user?.id !== 'string' || !user.id) {
    throw new Error('Alpha Auth did not return a session.');
  }

  const query = new URLSearchParams({
    select: 'id',
    owner_id: `eq.${user.id}`,
    is_shared: 'eq.false',
    limit: '1',
  });
  const library = await request(`/rest/v1/libraries?${query}`, {
    headers: { apikey: apiKey, Authorization: `Bearer ${token}` },
  });
  const rows = await library.json();
  if (!Array.isArray(rows) || rows.length !== 1 || typeof rows[0]?.id !== 'string') {
    throw new Error('The Alpha monitoring account could not read its personal library.');
  }

  console.log('Alpha Auth and personal library read succeeded.');
}

try {
  await checkAlpha();
} catch (error) {
  // Never log response bodies, fetch causes, credentials, tokens, or library data.
  const message = error instanceof SyntaxError
    ? 'Alpha returned invalid JSON.'
    : error?.name === 'TimeoutError' || error instanceof TypeError
      ? 'Alpha request failed or timed out.'
      : error.message;
  console.error(message);
  process.exitCode = 1;
}
