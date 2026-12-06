# CR-02: Shared server, no staging, and sign-in without SMS or email

Status: **built, waiting for the client's written approval** · 6 December 2026

## What changes

| Area | Plan (PROJECT1_PLAN.md) | Now |
|---|---|---|
| Production server | A dedicated Hostinger KVM 8 | The existing Hostinger KVM 4 that runs another app, with separate containers, network, database and memory limits (`infra/prod/compose.shared-host.yaml`) |
| Staging server | A Hostinger KVM 4 | None. Production is tested with synthetic data before launch and reset before the pilot |
| Dentist sign-in | Phone number + a 6-digit code by SMS | Phone number or email + password. First sign-in and forgotten passwords use a one-time activation code that the admin sends by WhatsApp |
| Invitations | Dentists by SMS, lawyers by email | The portal shows the code or link once, with a ready message and a WhatsApp button |
| Providers | SMS provider with a registered sender ID (D13), email provider (D17) | Neither is needed |

## Why

- No SMS or email provider will be used. Without SMS, dentists could not sign in under the original design.
- Removing the SMS sender ID also removes its registration wait (about 20 business days).

## Effect on cost and schedule

- Running costs drop from about 505 SAR to about 315 SAR a month (no SMS, no staging, no new server).
- The work was absorbed in the build (backend, portal, app and tests); no change to price or milestones is proposed.

## Trade-offs the client accepts

- **Shared server.** DentLegal and the other app share 4 CPUs and 16 GB of memory. A security issue in one app is closer to the other than on separate servers; the separation above limits it. The "first draft within 10 minutes" target is measured once it runs; if it isn't met, DentLegal moves to its own server with a backup and restore.
- **No staging.** Updates after launch go straight to production, after CI, a server snapshot and automatic health checks.
- **Passwords.** Onboarding is manual (the admin sends each code), and dentists keep a password. Day to day the app opens with Face ID or a fingerprint, as before.

## Approval

The client confirms in writing (email or WhatsApp) that these changes are accepted.
