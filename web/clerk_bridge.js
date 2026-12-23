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
  let _dartListener = null;
  let _clerkUnsubscribe = null;
  let _lastOAuthError = null;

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

          let signUp = await clerk.client.signUp.create(payload);
          signUp = await maybeResolveProtectCheck(clerk, signUp);

          if (signUp.status === 'complete' && signUp.createdSessionId) {
            await clerk.setActive({ session: signUp.createdSessionId });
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

          let res = await clerk.client.signIn.create({
            identifier: email,
            password: password,
          });
          res = await maybeResolveProtectCheck(clerk, res);

          if (res.status === 'complete' && res.createdSessionId) {
            await clerk.setActive({ session: res.createdSessionId });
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
          _lastOAuthError = null;

          const base = (redirectUrl || window.location.origin + '/').split('?')[0];
          const callbackUrl = base + '?clerk_oauth_callback=1';

          await clerk.client.signIn.authenticateWithRedirect({
            strategy: 'oauth_google',
            redirectUrl: callbackUrl,
            redirectUrlComplete: base,
          });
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

    async signOut() {
      return withMutationLock(async () => {
        try {
          const clerk = window.Clerk;
          _hadOAuthRedirect = false;
          _lastOAuthError = null;
          if (clerk && clerk.loaded) {
            await clerk.signOut();
          }
          return JSON.stringify({ ok: true });
        } catch (err) {
          return JSON.stringify(formatClerkError(err));
        }
      });
    },
  };
})();
