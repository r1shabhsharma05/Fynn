# Security Policy

## Supported versions

Only the latest release of Fynn receives security fixes. Please update to
the newest version from [fynn.r1shabh.me](https://fynn.r1shabh.me) before
reporting an issue.

## Reporting a vulnerability

Please do **not** open a public issue for a security problem.

Report it privately through GitHub:
[Report a vulnerability](https://github.com/r1shabhsharma05/Fynn/security/advisories/new)

Include what you found, how to reproduce it, and the impact you believe it
has. You will get an acknowledgement, and fixes are released as soon as a
verified patch is ready. Please give the maintainer reasonable time to fix
the issue before disclosing it publicly.

## Scope

In scope: the Fynn app, its question-pack update mechanism, and the optional
Firebase cloud backup integration.

Out of scope: third-party services (Firebase, Google sign-in), social
engineering, and issues that require a rooted device or physical access to
an unlocked phone.

## Secrets

Never commit API keys, keystores, `google-services.json` or `.env` files.
CI runs a secret scan on every pull request and will block the merge if a
credential is detected. If you accidentally commit a secret anywhere, rotate
it immediately and tell the maintainer.
