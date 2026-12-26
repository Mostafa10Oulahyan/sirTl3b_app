/**
 * SIR TL3B — Official @clerk/clerk-js v6 Bridge for Flutter Web.
 *
 * Responsibilities:
 *   1. Loads Clerk's official browser bundle (`clerk.browser.js`) on the active
 *      Clerk Frontend API domain — ZERO manual `Authorization` headers on Web,
 *      preventing `origin_authorization_headers_conflict`.
 *   2. Allows Clerk Protect (`cdn.protect.clerk.com` -> `globalThis.__clerk_specter`)
 *      and Smart CAPTCHA (`#clerk-captcha`) to initialize in the real browser DOM
 *      before sign-up / sign-in mutations, and invokes Clerk's built-in Protect
 *      challenge modal if Clerk requests an interactive `protect_check`.
 *   3. Captures OAuth redirect query/hash state BEFORE `clerk.load()` strips
 *      `__clerk_*` parameters, completes Google OAuth for both existing and
 *      first-time (`transferable`) accounts, activates the session on the
 *      current origin (instead of redirecting to `accounts.dev/default-redirect`),
 *      and cleans temporary callback params from the URL.
 *   4. Implements Email/Password sign-in, Sign-up, Email code verification,
 *      Google OAuth, Password recovery (`reset_password_email_code`), Session
 *      restoration, Token refresh (`session.getToken()`), and Sign-out.
 *
 * Security:
 *   - No secret keys are ever stored or accepted here (Publishable Key only).
 *   - Session tokens are never logged to the browser console.
 */
(function () {
  // Capture redirect indicators immediately at page load BEFORE `clerk.load()`
  // consumes and strips `__clerk_db_jwt` / `__clerk_handshake` from the URL.
  const _initialSearch = window.location.search || '';
  const _initialHash = window.location.hash || '';
  let _hadOAuthRedirect =
    _initialSearch.includes('clerk_oauth_callback=1') ||
    _initialSearch.includes('__clerk_status=') ||
    _initialSearch.includes('__clerk_created_session=') ||
    _initialSearch.includes('__clerk_ticket=') ||
    _initialSearch.includes('rotating_token_nonce=') ||
    _initialHash.includes('sso-callback');

  let _publishableKey = null;
  let _frontendDomain = null;
  let _initPromise = null;
  let _inflightMutation = false;
  let _suppressNotifications = false;
  let _needsFreshDevBrowser = false;
  let _dartListener = null;
  let _clerkUnsubscribe = null;
  let _lastOAuthError = null;
  const _COOKIE_GUARD_NAME = 'sirtl3b_cookie_guard';
  const _SIGNED_IN_MARKER = 'sirtl3b_was_signed_in';

  function hasCookie(name) {
    try {
      return document.cookie
        .split(';')
        .some((c) => c.trim().startsWith(name + '='));
    } catch (_) {
      return false;
    }
  }

  function setCookieGuard() {
    try {
      document.cookie =
        _COOKIE_GUARD_NAME + '=1; path=/; SameSite=Lax; max-age=2592000';
      window.localStorage.setItem(_SIGNED_IN_MARKER, '1');
    } catch (_) {}
  }

  function expireCookieEverywhere(name) {
    if (!name) return;
    const past = 'expires=Thu, 01 Jan 1970 00:00:00 GMT; max-age=0';
    const host = window.location.hostname || '';
    const pathname = window.location.pathname || '/';
    const paths = new Set(['/', pathname]);
    const parts = host.split('.').filter(Boolean);
    const domains = new Set(['', host]);
    if (parts.length >= 2) {
      domains.add('.' + host);
      for (let i = 1; i < parts.length - 1; i++) {
        const suffix = parts.slice(i).join('.');
        domains.add(suffix);
        domains.add('.' + suffix);
      }
    }
    for (const p of paths) {
      for (const d of domains) {
        const domainPart = d ? '; domain=' + d : '';
        document.cookie = name + '=; ' + past + '; path=' + p + domainPart;
        document.cookie =
          name + '=; ' + past + '; path=' + p + domainPart + '; SameSite=Lax';
      }
    }
  }

  function clearAllSiteCookiesAndStorage() {
    try {
      const cookies = (document.cookie || '').split(';');
      for (const raw of cookies) {
        const eq = raw.indexOf('=');
        const name = (eq > -1 ? raw.slice(0, eq) : raw).trim();
        if (!name) continue;
        expireCookieEverywhere(name);
      }
      // Explicitly expire known Clerk & app session cookie names even if
      // scoped to a subpath or subdomain.
      [
        _COOKIE_GUARD_NAME,
        '__session',
        '__client',
        '__client_uat',
        '__clerk_db_jwt',
        '__refresh',
      ].forEach(expireCookieEverywhere);
    } catch (_) {}
    try {
      for (const store of [window.localStorage, window.sessionStorage]) {
        if (!store) continue;
        const keys = [];
        for (let i = 0; i < store.length; i++) {
          const k = store.key(i);
          if (!k) continue;
          const low = k.toLowerCase();
          if (
            low.includes('clerk') ||
            k === _SIGNED_IN_MARKER ||
            k.startsWith('__clerk') ||
            k.startsWith('flutter.clerk_sdk_') ||
            (low.startsWith('sb-') && low.includes('auth-token'))
          ) {
            keys.push(k);
          }
        }
        keys.forEach((k) => store.removeItem(k));
      }
    } catch (_) {}
  }

  // Detect BEFORE Clerk loads whether the user manually cleared browser cookies
  // while previously signed in. If so, we must explicitly sign out the remote
  // Clerk dev session (`*.clerk.accounts.dev`) instead of letting Clerk's dev
  // handshake silently log the old account back in!
  const _cookiesWereCleared = (() => {
    try {
      if (_hadOAuthRedirect) return false;
      const wasSignedIn = window.localStorage.getItem(_SIGNED_IN_MARKER) === '1';
      return wasSignedIn && !hasCookie(_COOKIE_GUARD_NAME);
    } catch (_) {
      return false;
    }
  })();

  if (_cookiesWereCleared) {
    clearAllSiteCookiesAndStorage();
  }

  function cleanCallbackUrl() {
    try {
      const url = new URL(window.location.href);
      const keysToDelete = [];
      url.searchParams.forEach((_, key) => {
        if (
          key === 'clerk_oauth_callback' ||
          key === 'rotating_token_nonce' ||
          key.startsWith('__clerk')
        ) {
          keysToDelete.push(key);
        }
      });
      if (keysToDelete.length > 0 || url.hash.includes('sso-callback')) {
        keysToDelete.forEach((k) => url.searchParams.delete(k));
        if (url.hash.includes('sso-callback')) {
          url.hash = '';
        }
        window.history.replaceState({}, document.title, url.toString());
      }
    } catch (_) {}
  }

  function ensureCaptchaContainer() {
    let overlay = document.getElementById('sirtl3b-captcha-overlay');
    let el = document.getElementById('clerk-captcha');
    if (!overlay) {
      overlay = document.createElement('div');
      overlay.id = 'sirtl3b-captcha-overlay';
      // Keep opacity:1 on #clerk-captcha itself so Turnstile/Protect visibility
      // checks pass; keep overlay off-screen until an interactive widget renders.
      overlay.style.cssText =
        'position:fixed;inset:0;z-index:2147483646;display:flex;align-items:center;' +
        'justify-content:center;background:rgba(10,14,11,0.76);backdrop-filter:blur(4px);' +
        'transform:translateY(-200vh);pointer-events:none;transition:opacity 150ms ease;';

      const card = document.createElement('div');
      card.style.cssText =
        'background:#121814;border:1px solid rgba(255,255,255,0.14);border-radius:16px;' +
        'padding:20px;max-width:360px;width:90%;color:#f3f6f4;font-family:sans-serif;text-align:center;';

      const title = document.createElement('div');
      title.textContent = 'Security verification';
      title.style.cssText = 'font-size:15px;font-weight:600;margin-bottom:12px;';

      el = document.createElement('div');
      el.id = 'clerk-captcha';
      el.setAttribute('data-cl-theme', 'dark');
      el.setAttribute('data-cl-size', 'flexible');

      card.appendChild(title);
      card.appendChild(el);
      overlay.appendChild(card);
      (document.body || document.documentElement).appendChild(overlay);

      const syncVisibility = () => {
        const mh = (el.style.maxHeight || '').trim();
        const hasVisibleChild = el.childElementCount > 0 && mh !== '0' && mh !== '0px';
        let childHeight = 0;
        if (el.firstElementChild) {
          childHeight = el.firstElementChild.getBoundingClientRect().height || 0;
        }
        const interactive = hasVisibleChild && childHeight > 24;
        overlay.style.transform = interactive ? 'translateY(0)' : 'translateY(-200vh)';
        overlay.style.pointerEvents = interactive ? 'auto' : 'none';
      };

      const obs = new MutationObserver(syncVisibility);
      obs.observe(el, {
        childList: true,
        subtree: true,
        attributes: true,
        attributeFilter: ['style', 'class'],
      });
    }
    return el;
  }

  function formatClerkError(err) {
    let code = 'clerk_error';
    let message = 'Authentication failed. Please try again.';

    if (err && Array.isArray(err.errors) && err.errors.length > 0) {
      const first = err.errors[0];
      code = first.code || code;
      message = first.longMessage || first.message || err.message || message;
    } else if (err) {
      code = err.code || code;
      message = err.longMessage || err.message || String(err);
    }

    // Add clear guidance when a browser shield / extension blocks Clerk Protect (`cdn.protect.clerk.com`).
    if (
      message.toLowerCase().includes('ad blockers') &&
      typeof globalThis.__clerk_specter === 'undefined'
    ) {
      message =
        message +
        ' (Allow cdn.protect.clerk.com and ' +
        (_frontendDomain || '*.clerk.accounts.dev') +
        ' in Brave Shields / browser tracking protection for localhost.)';
    }

    return {
      ok: false,
      code: code,
      message: message,
    };
  }

  function serializeState(clerk, extra) {
    const user = clerk && clerk.user ? clerk.user : null;
    const session = clerk && clerk.session ? clerk.session : null;

    if (user && session) {
      const emails = Array.isArray(user.emailAddresses) ? user.emailAddresses : [];
      const primary =
        emails.find((e) => e.id === user.primaryEmailAddressId) || emails[0] || null;
      const verifiedObj =
        emails.find((e) => e.verification && e.verification.status === 'verified') || null;
      // Accounts authenticated via verified Google OAuth external accounts have verified email identity.
      const externalVerified =
        Array.isArray(user.externalAccounts) &&
        user.externalAccounts.some(
          (ea) =>
            ea &&
            ea.verification &&
            ea.verification.status === 'verified' &&
            ea.emailAddress
        );
      const emailVerified = Boolean(verifiedObj) || Boolean(externalVerified);
      const email =
        (verifiedObj || primary || {}).emailAddress ||
        (Array.isArray(user.externalAccounts) && user.externalAccounts[0]
          ? user.externalAccounts[0].emailAddress
          : null) ||
        null;
      const fullName = [user.firstName, user.lastName].filter(Boolean).join(' ').trim();

      return JSON.stringify({
        ok: true,
        signedIn: true,
        hadOAuthRedirect: _hadOAuthRedirect,
        user: {
          clerkUserId: user.id,
          displayName: fullName || user.username || null,
          username: user.username || null,
          email: email,
          emailVerified: emailVerified,
          emailVerifiedAt: emailVerified
            ? new Date(user.updatedAt || Date.now()).toISOString()
            : null,
          avatarUrl: user.imageUrl || null,
        },
        ...(extra || {}),
      });
    }

    const su = clerk && clerk.client ? clerk.client.signUp : null;
    const si = clerk && clerk.client ? clerk.client.signIn : null;
    return JSON.stringify({
      ok: true,
      signedIn: false,
      hadOAuthRedirect: _hadOAuthRedirect,
      oauthError: _lastOAuthError,
      pendingSignUpId: su && su.id ? su.id : null,
      pendingSignUpEmail: su && su.emailAddress ? su.emailAddress : null,
      pendingSignInId: si && si.id ? si.id : null,
      ...(extra || {}),
    });
  }

  function notifyDart(clerk) {
    if (_suppressNotifications) return;
    if (typeof _dartListener === 'function') {
      try {
        _dartListener(serializeState(clerk));
      } catch (_) {}
    }
  }

  function loadClerkScript(publishableKey, frontendDomain) {
    return new Promise((resolve, reject) => {
      if (window.Clerk) {
        resolve(window.Clerk);
        return;
      }

      const existing = document.querySelector('script[data-sirtl3b-clerk-js="true"]');
      if (existing) {
        existing.addEventListener('load', () => {
          if (window.Clerk) resolve(window.Clerk);
          else reject(new Error('Clerk script loaded without window.Clerk.'));
        });
        existing.addEventListener('error', () =>
          reject(new Error('Failed to load Clerk browser SDK script.'))
        );
        return;
      }

      const script = document.createElement('script');
      script.async = true;
      script.crossOrigin = 'anonymous';
      script.setAttribute('data-clerk-publishable-key', publishableKey);
      script.setAttribute('data-sirtl3b-clerk-js', 'true');
      script.src =
        'https://' + frontendDomain + '/npm/@clerk/clerk-js@6/dist/clerk.browser.js';
      script.onload = () => {
        if (window.Clerk) resolve(window.Clerk);
        else reject(new Error('Clerk script loaded without window.Clerk global.'));
      };
      script.onerror = () =>
        reject(
          new Error(
            'Could not load Clerk browser SDK from ' +
              frontendDomain +
              '. Check your internet connection or disable ad-blockers for localhost.'
          )
        );
      document.head.appendChild(script);
    });
  }

  /**
   * Waits up to `maxWaitMs` for Clerk Protect (`cdn.protect.clerk.com` ->
   * `globalThis.__clerk_specter.ready`) to finish initializing when configured
   * on the Clerk instance, preventing `"no_token"` races on fast Sign-Up clicks.
   */
  async function waitForClerkProtect(clerk, maxWaitMs) {
    const hasProtectLoader =
      clerk &&
      clerk.__unstable__environment &&
      clerk.__unstable__environment.protectConfig &&
      Array.isArray(clerk.__unstable__environment.protectConfig.loaders) &&
      clerk.__unstable__environment.protectConfig.loaders.length > 0;

    const deadline = Date.now() + (maxWaitMs || 2500);
    while (Date.now() < deadline) {
      const specter = globalThis.__clerk_specter;
      if (specter && specter.ready) {
        try {
          await Promise.race([
            Promise.resolve(specter.ready),
            new Promise((r) => setTimeout(r, Math.max(250, deadline - Date.now()))),
          ]);
        } catch (_) {}
        return;
      }
      if (!hasProtectLoader && Date.now() + 1800 >= deadline) {
        // Instance doesn't declare protect loaders and none appeared after 700ms.
        return;
      }
      await new Promise((r) => setTimeout(r, 100));
    }
  }

  /**
   * If Clerk requests an interactive `protect_check` challenge on a SignIn or
   * SignUp resource, delegates to Clerk JS v6's official Protect modal.
   */
  async function maybeResolveProtectCheck(clerk, resource) {
    if (!clerk || !resource) return resource;
    const needsProtect =
      Boolean(resource.protectCheck) ||
      resource.status === 'needs_protect_check' ||
      (Array.isArray(resource.missingFields) &&
        resource.missingFields.includes('protect_check'));
    if (!needsProtect) return resource;

    if (typeof clerk.__internal_openProtectCheckModal === 'function') {
      await clerk.__internal_openProtectCheckModal({ resource: resource });
      if (typeof resource.reload === 'function') {
        return await resource.reload();
      }
    }
    return resource;
  }

  /**
   * Completes any pending OAuth redirect (`signIn` / `signUp` completion or
   * `transferable` external account) directly on the current SPA origin without
   * navigating away to Clerk's hosted `accounts.dev/default-redirect`.
   */
  async function completePendingOAuthIfNeeded(clerk) {
    if (!clerk || !clerk.client || clerk.user) {
      if (clerk && clerk.user && _hadOAuthRedirect) {
        cleanCallbackUrl();
      }
      return;
    }

    const si = clerk.client.signIn;
    const su = clerk.client.signUp;
    const ffv = si && si.firstFactorVerification ? si.firstFactorVerification : null;
    const extv =
      su && su.verifications && su.verifications.externalAccount
        ? su.verifications.externalAccount
        : null;

    const hasPendingOAuthState =
      _hadOAuthRedirect ||
      (ffv &&
        (ffv.status === 'transferable' ||
          (ffv.strategy && String(ffv.strategy).startsWith('oauth_') && ffv.status === 'verified'))) ||
      (extv && (extv.status === 'transferable' || extv.status === 'verified'));

    if (!hasPendingOAuthState) return;

    _hadOAuthRedirect = true;
    const homeOrigin = window.location.origin + '/';

    try {
      // Reload in-flight resource if returning from external OAuth redirect.
      if (si && si.id && ffv && ffv.strategy && String(ffv.strategy).startsWith('oauth_')) {
        try {
          await si.reload();
        } catch (_) {}
      } else if (su && su.id && extv && extv.strategy) {
        try {
          await su.reload();
        } catch (_) {}
      }

      const freshSi = clerk.client.signIn;
      const freshSu = clerk.client.signUp;
      const freshFfv = freshSi ? freshSi.firstFactorVerification : null;
      const freshExt =
        freshSu && freshSu.verifications ? freshSu.verifications.externalAccount : null;

      // Surface any OAuth error returned by Google / Clerk (e.g. canceled consent, locked account).
      if (freshFfv && freshFfv.error && freshFfv.error.code && freshFfv.status !== 'transferable') {
        _lastOAuthError =
          freshFfv.error.longMessage ||
          freshFfv.error.message ||
          'Google sign-in could not be completed.';
        cleanCallbackUrl();
        return;
      }
      if (freshExt && freshExt.error && freshExt.error.code && freshExt.status !== 'transferable') {
        _lastOAuthError =
          freshExt.error.longMessage ||
          freshExt.error.message ||
          'Google sign-up could not be completed.';
        cleanCallbackUrl();
        return;
      }

      // 1. Existing user sign-in already complete -> activate session in place.
      if (freshSi && freshSi.status === 'complete' && freshSi.createdSessionId) {
        await clerk.setActive({ session: freshSi.createdSessionId });
        cleanCallbackUrl();
        return;
      }

      // 2. Sign-up already complete -> activate session in place.
      if (freshSu && freshSu.status === 'complete' && freshSu.createdSessionId) {
        await clerk.setActive({ session: freshSu.createdSessionId });
        cleanCallbackUrl();
        return;
      }

      // 3. Brand-new Google user started via `signIn.authenticateWithRedirect` -> transfer to `signUp`!
      if (freshFfv && freshFfv.status === 'transferable') {
        let createdSu = await clerk.client.signUp.create({ transfer: true });
        createdSu = await maybeResolveProtectCheck(clerk, createdSu);
        if (createdSu.status === 'complete' && createdSu.createdSessionId) {
          await clerk.setActive({ session: createdSu.createdSessionId });
          cleanCallbackUrl();
          return;
        }
        if (
          createdSu.status === 'missing_requirements' &&
          Array.isArray(createdSu.missingFields) &&
          createdSu.missingFields.length > 0
        ) {
          _lastOAuthError =
            'Additional sign-up fields required by Clerk Dashboard (' +
            createdSu.missingFields.join(', ') +
            ').';
          cleanCallbackUrl();
          return;
        }
      }

      // 4. Existing Google user started via `signUp.authenticateWithRedirect` -> transfer to `signIn`!
      if (freshExt && freshExt.status === 'transferable') {
        let createdSi = await clerk.client.signIn.create({ transfer: true });
        createdSi = await maybeResolveProtectCheck(clerk, createdSi);
        if (createdSi.status === 'complete' && createdSi.createdSessionId) {
          await clerk.setActive({ session: createdSi.createdSessionId });
          cleanCallbackUrl();
          return;
        }
      }

      // 5. Fallback to Clerk's handleRedirectCallback scoped strictly to our SPA origin.
      if (!clerk.user) {
        await clerk.handleRedirectCallback(
          {
            signInForceRedirectUrl: homeOrigin,
            signUpForceRedirectUrl: homeOrigin,
            afterSignInUrl: homeOrigin,
            afterSignUpUrl: homeOrigin,
            signInUrl: homeOrigin,
            signUpUrl: homeOrigin,
          },
          async () => {
            // Keep navigation inside the current Flutter Web SPA instance.
          }
        );
      }
    } catch (err) {
      const formatted = formatClerkError(err);
      _lastOAuthError = formatted.message;
    } finally {
      cleanCallbackUrl();
    }
  }

  async function ensureLoaded(publishableKey, frontendDomain) {
    const pk = publishableKey || _publishableKey;
    const domain = frontendDomain || _frontendDomain;
    if (!pk || !domain) {
      throw new Error('Clerk Publishable Key or Frontend API domain is missing.');
    }

    if (_initPromise && _publishableKey === pk) {
      return _initPromise;
    }

    _publishableKey = pk;
    _frontendDomain = domain;

    _initPromise = (async () => {
      if (document.body) {
        ensureCaptchaContainer();
      } else {
        window.addEventListener('DOMContentLoaded', ensureCaptchaContainer, {
          once: true,
        });
      }

      const clerk = await loadClerkScript(pk, domain);
      const homeOrigin = window.location.origin + '/';
      if (!clerk.loaded) {
        await clerk.load({
          signInForceRedirectUrl: homeOrigin,
          signUpForceRedirectUrl: homeOrigin,
          afterSignOutUrl: homeOrigin,
        });
      }

      if (!_clerkUnsubscribe && typeof clerk.addListener === 'function') {
        _clerkUnsubscribe = clerk.addListener(() => {
          notifyDart(clerk);
        });
      }

      await completePendingOAuthIfNeeded(clerk);

      // If cookies were manually cleared by the user before reload (and we're
      // not completing an OAuth callback), destroy any Clerk session restored
      // via `*.clerk.accounts.dev` handshake so the old account NEVER returns.
      if (_cookiesWereCleared && !_hadOAuthRedirect && (clerk.user || clerk.session)) {
        try {
          await clerk.signOut(() => {});
        } catch (_) {}
        clearAllSiteCookiesAndStorage();
      } else if (clerk.user && clerk.session) {
        setCookieGuard();
      }

      return clerk;
    })().catch((err) => {
      // Allow retry if network failed during initial load.
      _initPromise = null;
      throw err;
    });

    return _initPromise;
  }

  async function withMutationLock(fn) {
    if (_inflightMutation) {
      return JSON.stringify({
        ok: false,
        code: 'request_in_progress',
        message: 'Please wait, an authentication request is already in progress.',
      });
    }
    _inflightMutation = true;
    try {
      return await fn();
    } finally {
      _inflightMutation = false;
    }
  }

  function isSessionExistsError(err) {
    const formatted = formatClerkError(err);
    const code = (formatted.code || '').toLowerCase();
    const msg = (formatted.message || '').toLowerCase();
    return (
      code.includes('session_exists') ||
      msg.includes('already signed in') ||
      msg.includes('single session')
    );
  }

  async function ensureFreshDevBrowser(clerk) {
    if (!_needsFreshDevBrowser || !_frontendDomain) return;
    try {
      const isDev =
        _frontendDomain.endsWith('.accounts.dev') ||
        _frontendDomain.includes('.clerk.accounts.dev');
      if (isDev && !hasCookie('__clerk_db_jwt')) {
        const resp = await fetch('https://' + _frontendDomain + '/v1/dev_browser', {
          method: 'POST',
          credentials: 'omit',
        });
        if (resp.ok) {
          const data = await resp.json().catch(() => null);
          const tok = data && data.token ? String(data.token).trim() : '';
          if (tok) {
            document.cookie =
              '__clerk_db_jwt=' + tok + '; path=/; SameSite=Lax; max-age=31536000';
            try {
              window.localStorage.setItem('__clerk_db_jwt', tok);
            } catch (_) {}
            if (clerk && clerk.client && typeof clerk.client.reload === 'function') {
              await clerk.client.reload().catch(() => {});
            }
          }
        }
      }
    } catch (_) {}
    _needsFreshDevBrowser = false;
  }

  async function revokeAllClerkSessions(clerk) {
    if (!clerk || !clerk.loaded) return;
    // Call `clerk.signOut(() => {})` FIRST (no sessionId) so Clerk sends
    // `DELETE /v1/client` to revoke all sessions and expire its `__client` cookie.
    try {
      await clerk.signOut(() => {});
    } catch (_) {}
    if (
      clerk.client &&
      Array.isArray(clerk.client.sessions) &&
      clerk.client.sessions.length > 0
    ) {
      for (const s of [...clerk.client.sessions]) {
        try {
          await clerk.signOut(() => {}, { sessionId: s.id });
        } catch (_) {}
      }
    }
    if (clerk.client && typeof clerk.client.destroy === 'function') {
      try {
        await clerk.client.destroy();
      } catch (_) {}
    }
  }

  async function clearExistingSessionIfNeeded(clerk) {
    const hasActive = Boolean(
      clerk &&
        (clerk.session ||
          clerk.user ||
          (clerk.client &&
            Array.isArray(clerk.client.sessions) &&
            clerk.client.sessions.length > 0))
    );
    if (!hasActive) {
      await ensureFreshDevBrowser(clerk);
      return;
    }
    _suppressNotifications = true;
    try {
      await revokeAllClerkSessions(clerk);
      clearAllSiteCookiesAndStorage();
      _needsFreshDevBrowser = true;
      await ensureFreshDevBrowser(clerk);
    } finally {
      _suppressNotifications = false;
    }
  }

  window.sirtl3bClerk = {
    registerListener(cb) {
      _dartListener = cb;
    },

    async init(publishableKey, frontendDomain) {
      try {
        const clerk = await ensureLoaded(publishableKey, frontendDomain);
        // Kick off non-blocking Clerk Protect warm-up in background so Sign-Up is instant.
        waitForClerkProtect(clerk, 2500).catch(() => {});
        return serializeState(clerk);
      } catch (err) {
        return JSON.stringify(formatClerkError(err));
      }
    },

    async signUp(email, password, firstName, lastName, username) {
      return withMutationLock(async () => {
        try {
          const clerk = await ensureLoaded();
          ensureCaptchaContainer();
          await waitForClerkProtect(clerk, 2500);
          await clearExistingSessionIfNeeded(clerk);

          const payload = {
            emailAddress: email,
            password: password,
          };
          if (firstName) payload.firstName = firstName;
          if (lastName) payload.lastName = lastName;

          // Only send `username` to Clerk FAPI if Username is enabled on the Clerk instance,
          // preventing HTTP 422 `username is not a valid parameter` when disabled in Dashboard.
          const usernameEnabled = Boolean(
            clerk.__unstable__environment &&
              clerk.__unstable__environment.userSettings &&
              clerk.__unstable__environment.userSettings.attributes &&
              clerk.__unstable__environment.userSettings.attributes.username &&
              clerk.__unstable__environment.userSettings.attributes.username.enabled
          );
          if (username && usernameEnabled) {
            payload.username = username;
          }

          let signUp;
          try {
            signUp = await clerk.client.signUp.create(payload);
          } catch (err) {
            if (isSessionExistsError(err)) {
              try {
                await clerk.signOut();
              } catch (_) {}
              signUp = await clerk.client.signUp.create(payload);
            } else {
              throw err;
            }
          }
          signUp = await maybeResolveProtectCheck(clerk, signUp);

          if (signUp.status === 'complete' && signUp.createdSessionId) {
            await clerk.setActive({ session: signUp.createdSessionId });
            setCookieGuard();
            return serializeState(clerk);
          }

          if (
            Array.isArray(signUp.unverifiedFields) &&
            signUp.unverifiedFields.includes('email_address')
          ) {
            await signUp.prepareEmailAddressVerification({ strategy: 'email_code' });
          }
          return serializeState(clerk);
        } catch (err) {
          return JSON.stringify(formatClerkError(err));
        }
      });
    },

    async signIn(email, password) {
      return withMutationLock(async () => {
        try {
          const clerk = await ensureLoaded();
          await waitForClerkProtect(clerk, 1500);
          await clearExistingSessionIfNeeded(clerk);

          let res;
          try {
            res = await clerk.client.signIn.create({
              identifier: email,
              password: password,
            });
          } catch (err) {
            if (isSessionExistsError(err)) {
              try {
                await clerk.signOut();
              } catch (_) {}
              res = await clerk.client.signIn.create({
                identifier: email,
                password: password,
              });
            } else {
              throw err;
            }
          }
          res = await maybeResolveProtectCheck(clerk, res);

          if (res.status === 'complete' && res.createdSessionId) {
            await clerk.setActive({ session: res.createdSessionId });
            setCookieGuard();
            return serializeState(clerk);
          }

          // If Clerk requires email_code first/second factor verification on sign-in,
          // prepare it automatically so the user receives the 6-digit code.
          if (res.status === 'needs_first_factor' && Array.isArray(res.supportedFirstFactors)) {
            const emailFactor = res.supportedFirstFactors.find(
              (f) => f.strategy === 'email_code'
            );
            if (emailFactor) {
              await res.prepareFirstFactor({
                strategy: 'email_code',
                emailAddressId: emailFactor.emailAddressId,
              });
            }
          } else if (
            res.status === 'needs_second_factor' &&
            Array.isArray(res.supportedSecondFactors)
          ) {
            const emailSecond = res.supportedSecondFactors.find(
              (f) => f.strategy === 'email_code'
            );
            if (emailSecond) {
              await res.prepareSecondFactor({ strategy: 'email_code' });
            }
          }

          return serializeState(clerk, { needsVerification: true });
        } catch (err) {
          return JSON.stringify(formatClerkError(err));
        }
      });
    },

    async requestEmailVerification(email) {
      return withMutationLock(async () => {
        try {
          const clerk = await ensureLoaded();
          const su = clerk.client && clerk.client.signUp;
          if (
            su &&
            su.id &&
            su.status !== 'complete' &&
            (!email || !su.emailAddress || su.emailAddress.toLowerCase() === email.toLowerCase())
          ) {
            await su.prepareEmailAddressVerification({ strategy: 'email_code' });
            return JSON.stringify({ ok: true });
          }

          const si = clerk.client && clerk.client.signIn;
          if (si && si.id && si.status !== 'complete' && Array.isArray(si.supportedFirstFactors)) {
            const emailFactor = si.supportedFirstFactors.find(
              (f) => f.strategy === 'email_code'
            );
            if (emailFactor) {
              await si.prepareFirstFactor({
                strategy: 'email_code',
                emailAddressId: emailFactor.emailAddressId,
              });
              return JSON.stringify({ ok: true });
            }
          }

          if (email) {
            const started = await clerk.client.signIn.create({ identifier: email });
            const factor = (started.supportedFirstFactors || []).find(
              (f) => f.strategy === 'email_code'
            );
            if (factor) {
              await started.prepareFirstFactor({
                strategy: 'email_code',
                emailAddressId: factor.emailAddressId,
              });
              return JSON.stringify({ ok: true });
            }
          }
          return JSON.stringify({ ok: true });
        } catch (err) {
          return JSON.stringify(formatClerkError(err));
        }
      });
    },

    async verifyEmailCode(code) {
      return withMutationLock(async () => {
        try {
          const clerk = await ensureLoaded();
          const su = clerk.client && clerk.client.signUp;
          if (su && su.id && su.status !== 'complete') {
            let res = await su.attemptEmailAddressVerification({ code });
            res = await maybeResolveProtectCheck(clerk, res);
            if (res.status === 'complete' && res.createdSessionId) {
              await clerk.setActive({ session: res.createdSessionId });
              setCookieGuard();
            }
            return serializeState(clerk);
          }

          const si = clerk.client && clerk.client.signIn;
          if (si && si.id && si.status !== 'complete') {
            let res;
            if (si.status === 'needs_second_factor') {
              res = await si.attemptSecondFactor({ strategy: 'email_code', code });
            } else {
              res = await si.attemptFirstFactor({ strategy: 'email_code', code });
            }
            res = await maybeResolveProtectCheck(clerk, res);
            if (res.status === 'complete' && res.createdSessionId) {
              await clerk.setActive({ session: res.createdSessionId });
              setCookieGuard();
            }
            return serializeState(clerk);
          }

          throw new Error('No pending email verification found. Please sign in or sign up again.');
        } catch (err) {
          return JSON.stringify(formatClerkError(err));
        }
      });
    },

    async requestPasswordReset(email) {
      return withMutationLock(async () => {
        try {
          const clerk = await ensureLoaded();
          await waitForClerkProtect(clerk, 1500);
          let res = await clerk.client.signIn.create({
            strategy: 'reset_password_email_code',
            identifier: email,
          });
          res = await maybeResolveProtectCheck(clerk, res);
          return JSON.stringify({
            ok: true,
            pendingSignInId: res && res.id ? res.id : null,
          });
        } catch (err) {
          return JSON.stringify(formatClerkError(err));
        }
      });
    },

    async confirmPasswordReset(code, newPassword) {
      return withMutationLock(async () => {
        try {
          const clerk = await ensureLoaded();
          const si = clerk.client && clerk.client.signIn;
          if (!si || !si.id) {
            throw new Error('Password recovery session expired. Please request a new reset code.');
          }

          let res = await si.attemptFirstFactor({
            strategy: 'reset_password_email_code',
            code: code,
            password: newPassword,
          });
          res = await maybeResolveProtectCheck(clerk, res);

          if (res.status === 'complete' && res.createdSessionId) {
            await clerk.setActive({ session: res.createdSessionId });
            setCookieGuard();
            return serializeState(clerk);
          }

          // Some Clerk instances require setting password in a separate resetPassword call
          // if `needs_new_password` is returned after code verification.
          if (res.status === 'needs_new_password' && typeof si.resetPassword === 'function') {
            const finalized = await si.resetPassword({
              password: newPassword,
              signOutOfOtherSessions: true,
            });
            if (finalized.status === 'complete' && finalized.createdSessionId) {
              await clerk.setActive({ session: finalized.createdSessionId });
              return serializeState(clerk);
            }
          }

          return serializeState(clerk);
        } catch (err) {
          return JSON.stringify(formatClerkError(err));
        }
      });
    },

    async signInGoogle(redirectUrl) {
      return withMutationLock(async () => {
        try {
          const clerk = await ensureLoaded();
          await waitForClerkProtect(clerk, 1500);
          await clearExistingSessionIfNeeded(clerk);
          _lastOAuthError = null;

          const base = (redirectUrl || window.location.origin + '/').split('?')[0];
          const callbackUrl = base + '?clerk_oauth_callback=1';

          const startGoogleRedirect = async () => {
            // Create the OAuth SignIn directly so we can guarantee Google's
            // `prompt=select_account` query parameter is present even when
            // browser cookies remember a previous Google account.
            let res = null;
            try {
              res = await clerk.client.signIn.create({
                strategy: 'oauth_google',
                redirectUrl: callbackUrl,
                actionCompleteRedirectUrl: base,
                oidcPrompt: 'select_account',
              });
            } catch (createErr) {
              if (isSessionExistsError(createErr)) {
                throw createErr;
              }
              res = null;
            }

            const extUrl =
              res &&
              res.firstFactorVerification &&
              res.firstFactorVerification.externalVerificationRedirectUrl;
            if (extUrl) {
              try {
                const parsed = new URL(extUrl);
                if (parsed.hostname.toLowerCase().includes('google.com')) {
                  parsed.searchParams.set('prompt', 'select_account');
                }
                window.location.assign(parsed.toString());
                return;
              } catch (_) {
                window.location.assign(extUrl);
                return;
              }
            }

            await clerk.client.signIn.authenticateWithRedirect({
              strategy: 'oauth_google',
              redirectUrl: callbackUrl,
              redirectUrlComplete: base,
              oidcPrompt: 'select_account',
            });
          };

          try {
            await startGoogleRedirect();
          } catch (err) {
            if (isSessionExistsError(err)) {
              await clearExistingSessionIfNeeded(clerk);
              await startGoogleRedirect();
            } else {
              throw err;
            }
          }
          return JSON.stringify({ ok: true, redirecting: true });
        } catch (err) {
          return JSON.stringify(formatClerkError(err));
        }
      });
    },

    async getToken() {
      try {
        const clerk = window.Clerk || (await ensureLoaded());
        if (!clerk || !clerk.session) return null;
        return await clerk.session.getToken();
      } catch (_) {
        return null;
      }
    },

    getUserState() {
      const clerk = window.Clerk;
      return serializeState(clerk);
    },

    consumeOAuthRedirectState() {
      const payload = JSON.stringify({
        hadOAuthRedirect: _hadOAuthRedirect,
        oauthError: _lastOAuthError,
      });
      _hadOAuthRedirect = false;
      _lastOAuthError = null;
      return payload;
    },

    async updateProfile(firstName, lastName, username) {
      try {
        const clerk = window.Clerk || (await ensureLoaded());
        if (!clerk || !clerk.user) {
          return JSON.stringify({ ok: false, code: 'not_signed_in', message: 'No active Clerk user.' });
        }
        const patch = {};
        if (typeof firstName === 'string' && firstName.trim()) {
          patch.firstName = firstName.trim();
        }
        if (typeof lastName === 'string') {
          patch.lastName = lastName.trim();
        }
        const usernameEnabled = Boolean(
          clerk.__unstable__environment &&
            clerk.__unstable__environment.userSettings &&
            clerk.__unstable__environment.userSettings.attributes &&
            clerk.__unstable__environment.userSettings.attributes.username &&
            clerk.__unstable__environment.userSettings.attributes.username.enabled
        );
        if (usernameEnabled && typeof username === 'string' && username.trim()) {
          patch.username = username.trim();
        }
        if (Object.keys(patch).length > 0) {
          try {
            await clerk.user.update(patch);
          } catch (firstErr) {
            // Fallback: retry with firstName only if Clerk rejects lastName/username.
            if (patch.firstName) {
              await clerk.user.update({ firstName: patch.firstName });
            } else {
              throw firstErr;
            }
          }
          if (typeof clerk.user.reload === 'function') {
            await clerk.user.reload();
          }
          if (clerk.session && typeof clerk.session.getToken === 'function') {
            await clerk.session.getToken({ skipCache: true }).catch(() => null);
          }
        }
        return serializeState(clerk);
      } catch (err) {
        const formatted = formatClerkError(err);
        console.warn('[SIRTL3B Clerk] updateProfile failed:', formatted);
        return JSON.stringify(formatted);
      }
    },

    async updateProfileImage(base64Data, mimeType) {
      try {
        const clerk = window.Clerk || (await ensureLoaded());
        if (!clerk || !clerk.user) {
          return JSON.stringify({ ok: false, code: 'not_signed_in', message: 'No active Clerk user.' });
        }
        const bin = atob(base64Data);
        const arr = new Uint8Array(bin.length);
        for (let i = 0; i < bin.length; i++) {
          arr[i] = bin.charCodeAt(i);
        }
        const type = mimeType || 'image/jpeg';
        const ext = type.includes('png') ? 'png' : type.includes('webp') ? 'webp' : 'jpg';
        const file = new File([arr], 'avatar.' + ext, { type });
        await clerk.user.setProfileImage({ file });
        if (typeof clerk.user.reload === 'function') {
          await clerk.user.reload();
        }
        if (clerk.session && typeof clerk.session.getToken === 'function') {
          await clerk.session.getToken({ skipCache: true }).catch(() => null);
        }
        return serializeState(clerk);
      } catch (err) {
        const formatted = formatClerkError(err);
        console.warn('[SIRTL3B Clerk] updateProfileImage failed:', formatted);
        return JSON.stringify(formatted);
      }
    },

    async verifySessionAlive() {
      try {
        const clerk = window.Clerk || (await ensureLoaded());
        if (!clerk || !clerk.user || !clerk.session) {
          return JSON.stringify({ ok: true, alive: false });
        }
        try {
          await clerk.user.reload();
          const tok = await clerk.session.getToken({ skipCache: true });
          if (!tok || !clerk.user) {
            notifyDart(clerk);
            return JSON.stringify({ ok: true, alive: false });
          }
          return JSON.stringify({ ok: true, alive: true });
        } catch (err) {
          const msg = String((err && (err.message || err.code)) || err || '').toLowerCase();
          const status = err && (err.status || err.statusCode);
          if (
            status === 401 ||
            status === 404 ||
            msg.includes('not found') ||
            msg.includes('unauthorized') ||
            msg.includes('session_not_found') ||
            msg.includes('user_not_found') ||
            msg.includes('signed out')
          ) {
            try {
              await clerk.signOut(() => {});
            } catch (_) {}
            notifyDart(clerk);
            return JSON.stringify({ ok: true, alive: false, deleted: true });
          }
          // Transient network error: treat as alive so user isn't kicked offline.
          return JSON.stringify({ ok: true, alive: true });
        }
      } catch (_) {
        return JSON.stringify({ ok: true, alive: true });
      }
    },

    async deleteAccount() {
      return withMutationLock(async () => {
        _suppressNotifications = true;
        try {
          const clerk = window.Clerk || (await ensureLoaded().catch(() => null));
          _hadOAuthRedirect = false;
          _lastOAuthError = null;
          let deleted = false;
          if (clerk && clerk.user && typeof clerk.user.delete === 'function') {
            try {
              await clerk.user.delete();
              deleted = true;
            } catch (delErr) {
              console.warn('[SIRTL3B Clerk] user.delete() failed:', formatClerkError(delErr));
              // If already deleted in Clerk Dashboard, continue clearing local session.
              await revokeAllClerkSessions(clerk);
            }
          } else if (clerk && clerk.loaded) {
            await revokeAllClerkSessions(clerk);
          }
          clearAllSiteCookiesAndStorage();
          _needsFreshDevBrowser = true;
          return JSON.stringify({ ok: true, deleted });
        } catch (err) {
          clearAllSiteCookiesAndStorage();
          _needsFreshDevBrowser = true;
          return JSON.stringify(formatClerkError(err));
        } finally {
          _suppressNotifications = false;
        }
      });
    },

    async signOut() {
      return withMutationLock(async () => {
        _suppressNotifications = true;
        try {
          const clerk = window.Clerk || (await ensureLoaded().catch(() => null));
          _hadOAuthRedirect = false;
          _lastOAuthError = null;
          await revokeAllClerkSessions(clerk);
          clearAllSiteCookiesAndStorage();
          _needsFreshDevBrowser = true;
          return JSON.stringify({ ok: true });
        } catch (err) {
          clearAllSiteCookiesAndStorage();
          _needsFreshDevBrowser = true;
          return JSON.stringify(formatClerkError(err));
        } finally {
          _suppressNotifications = false;
        }
      });
    },
  };
})();
