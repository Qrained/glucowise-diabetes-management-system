# Privacy and Security

## Public repository scope

This repository is a sanitized portfolio copy. It demonstrates software structure and implementation without publishing operational secrets or personal information.

The public copy excludes:

- Real environment files and credentials
- Firebase service-account keys and private keys
- Production database records and data-filled dumps
- Résumés and application documents
- Medical documents and user health records
- Chat attachments and profile images
- Runtime upload directories
- Private Git history, dependency folders, generated builds, crash logs, and backups

## Safe demonstration data

Only synthetic users, fictional contact details, and synthetic health measurements should be used in public screenshots, tests, seed data, and demonstrations. Do not reuse private working-project uploads or production exports.

## Credential handling

- Keep real values in local environment variables or an approved secret manager.
- Commit only `.env.example` files containing obvious placeholders.
- Rotate any credential that may previously have been committed or shared.
- Never place a Firebase service-account key in a mobile client or public repository.
- Use separate development and production credentials with least privilege.

## Application hardening

Before public deployment:

- Add comprehensive CSRF protection to every state-changing PHP request.
- Enforce authorization checks at API boundaries.
- Validate file types, sizes, and destinations for uploads.
- Store private uploads outside the public webroot.
- Use HTTPS and secure session-cookie attributes.
- Apply rate limiting to authentication and password-reset workflows.
- Replace temporary-password workflows with short-lived, single-use setup links.
- Review database queries, errors, and logs for information exposure.
- Establish retention, deletion, backup, and incident-response procedures.

## Health-software notice

GlucoWise is an academic Final Year Project. It is not presented as a certified medical device and should not be used as a substitute for diagnosis, treatment, or advice from qualified healthcare professionals.
