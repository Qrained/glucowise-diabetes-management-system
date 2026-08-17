# Local Setup

This guide describes a safe development setup for the sanitized GlucoWise source. It does not contain production credentials or private infrastructure details.

## Prerequisites

- Flutter SDK
- Node.js and npm
- PHP with PDO MySQL support
- MySQL server
- A local web server suitable for the PHP portal
- Private Firebase client configuration for Firebase-dependent mobile features

## Backend configuration

1. Copy `backend/.env.example` to `backend/.env` on your own machine.
2. Replace every `YOUR_...` placeholder with a private local value.
3. Keep `backend/.env` untracked.
4. Use a least-privilege MySQL account.
5. Configure private upload directories outside the repository.
6. Leave optional SMTP or food-search integrations disabled unless valid development credentials are available.

Install dependencies only when preparing a local runtime:

```text
cd backend
npm install
npm start
```

## Administrator portal configuration

Configure every variable documented in `admin-web/.env.example` through Apache, PHP-FPM, a container environment, or another private local mechanism. The example file is documentation and is not automatically loaded by PHP.

Serve `admin-web/` through a PHP-capable local web server. Development database setup and destructive diagnostic utilities are intentionally absent from the public copy.

## Flutter configuration

1. Restore private Firebase client configuration locally if Firebase-dependent features are required.
2. Do not commit the restored values.
3. Install Flutter dependencies:

   ```text
   cd mobile-app
   flutter pub get
   ```

4. Replace the documentation-only `192.0.2.1` API host placeholder with a suitable private local endpoint for the selected emulator, device, or network. Do not commit a private network address.
5. Run `flutter analyze` and the appropriate Flutter build or run command.

## Database requirement

The public repository does not yet contain a complete clean schema migration set. Data-filled exports were excluded for privacy. Before end-to-end testing, create a sanitized schema-only migration or provision an equivalent empty schema privately.

## Verification before development

- Confirm no real `.env` file is staged.
- Confirm Firebase service-account files are outside the repository.
- Confirm upload directories are private and untracked.
- Use synthetic accounts and synthetic health data for demonstrations.
