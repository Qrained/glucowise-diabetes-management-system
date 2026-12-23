# GlucoWise production workspace

This branch starts from the sanitized FYP release at 3851d27b. The Flutter, PHP and Express sources are preserved. The Worker currently implements only GET /api/health. A successful response verifies a populated food table only.

## Deployment checklist

1. Create a separate Worker named `glucowise-app` with production branch `production` and root `/cloudflare-web`. Keep the existing `glucowise` Worker on `main`. Disable cross-branch preview builds on both.
2. Provision a dedicated D1 database named `glucowise-app-db`. Bind it as `DB` in this branch's Wrangler configuration. Never reuse the portfolio binding or import demo users. Keep credentials outside Git.
3. Validate schema migrations with synthetic fixtures. The original MySQL schema is absent from the public snapshot.
4. Port the admin workflows and Flutter API contracts. Verify authentication, role and record ownership checks, protected document access, logout and cross-device persistence.
5. Keep public routes disabled until the application passes review. Configure the Flutter release API URL only after verifying HTTPS and access controls.
