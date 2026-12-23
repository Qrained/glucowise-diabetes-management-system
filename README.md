# GlucoWise — Diabetes Self-Management System

GlucoWise helps patients track glucose readings and meals, share progress with a nutritionist, and follow personalised meal plans. Administrators review nutritionist applications and manage accounts.

**[Open the admin demo](https://glucowise-demo.nurarinaqistinah.workers.dev/)** · [Demo source](cloudflare-web/) · [Original PHP portal](admin-web/) · [Flutter app](mobile-app/) · [REST API](backend/)

## Try the admin workflow

1. Open the demo and select **Open admin demo**. No account is required.
2. Under **Pending Nutritionist Applications**, select **Review** and approve an application or reject it with a reason.
3. Return to **Dashboard** to see the pending count change. Filter **Recent Activity** by event type or date range to find your decision.
4. Select **Reset demo** to restore the sample records.

![GlucoWise dashboard showing registration trends, recent activity and pending nutritionist applications](docs/screenshots/admin-dashboard.svg)

The Cloudflare Workers demo uses synthetic profiles. Changes stay in your browser tab and clear when you sign out. Please use sample data only.

The original Final Year Project includes a Flutter app for patients and nutritionists, a PHP admin portal and a Node.js/Express API backed by MySQL. Running the full system requires a compatible database and private configuration. See [local setup](#safe-local-setup).

## Project context and recognition

GlucoWise was developed as a Bachelor of Software Engineering Final Year Project and received the following recognition:

- Top 20 in the Bachelor of Software Engineering programme
- Silver Award at the FYP Innovation Showcase 2025
- Top 100 across nine programmes

## User roles

- **Patient:** records diabetes-related measurements, follows meal and activity guidance, manages health goals, communicates with a nutritionist, and reviews personal progress.
- **Nutritionist:** manages assigned patients, reviews submitted information, provides nutritional guidance, and monitors progress.
- **Administrator:** reviews account applications, manages platform records, monitors operational information, and accesses reporting functions through the PHP portal.

## Key features

- Patient and nutritionist registration and authentication flows
- Patient onboarding and health-goal management
- Glucose, meal, activity, body-measurement, and progress tracking
- Nutritionist discovery and assignment workflows
- Meal planning, recipes, nutritional resources, and educational media
- Patient–nutritionist messaging and notification features
- Administrator application review and account management
- REST API integration across the mobile client and backend
- MySQL-backed persistence for application records
- Optional email and food-search integrations through environment configuration

## Technology stack

| Layer | Technologies |
|---|---|
| Public admin demo | HTML, CSS, JavaScript, Cloudflare Workers and D1 |
| Mobile client | Flutter and Dart |
| Administrator portal | PHP, HTML, CSS, and JavaScript |
| REST API | Node.js and Express |
| Database | MySQL |
| Mobile services | Firebase client SDK configuration |
| Package management | Flutter Pub and npm |

## Monorepo structure

```text
glucowise-diabetes-management-system/
├── cloudflare-web/    # Public admin demo on Cloudflare Workers
├── mobile-app/        # Flutter application for patients and nutritionists
├── admin-web/         # PHP administrator portal
├── backend/           # Node.js/Express REST API
├── docs/              # Architecture, setup, privacy, and security notes
├── scripts/           # Reserved for safe development/maintenance scripts
├── reference-data/    # Reserved for sanitized non-personal reference data
├── .gitignore
└── README.md
```

## Three-tier architecture

GlucoWise follows a three-tier architecture:

1. **Presentation tier:** the Flutter mobile application and PHP administrator portal provide role-specific user interfaces.
2. **Application tier:** the Node.js/Express backend implements REST endpoints, validation, business rules, email integration, upload handling, and access to application services. The PHP portal also contains administrator-specific server-side request handling.
3. **Data tier:** MySQL stores accounts, health-management records, nutrition information, assignments, messages, and other structured application data.

See [Architecture](docs/architecture.md) for more detail.

## Application components

### Mobile application

`mobile-app/` contains the Flutter/Dart client used by patients and nutritionists. It provides role-specific navigation, form-based data capture, progress views, nutritional resources, messaging features, and calls to the GlucoWise APIs.

The internal Flutter package and platform application identifiers retain their original development names in this public-copy phase. The public display name is GlucoWise.

### PHP administrator portal

`admin-web/` contains the administrator dashboard, account-application review, patient and nutritionist management, reports, authentication helpers, static styles, and browser-side scripts. Database credentials are read from environment variables in the sanitized copy.

Development-only database setup, destructive cleanup, and diagnostic pages have intentionally been excluded from this public repository.

### Node.js/Express backend

`backend/` contains the main REST API, database connection module, email helpers, API routes, validation, and application business logic. Runtime paths and external-service credentials are supplied through environment variables.

### MySQL and REST integration

The mobile client communicates with the backend through REST API calls. The PHP portal uses its server-side database configuration for administrator workflows. Both components depend on a compatible MySQL schema. Production records and data-filled SQL exports are not included.

## Setup requirements

- Flutter SDK compatible with the checked-in `pubspec.lock`
- Node.js and npm compatible with the checked-in `package-lock.json`
- PHP with PDO MySQL support
- MySQL server
- A private Firebase client configuration for the intended mobile platforms
- Optional SMTP and food-search provider credentials

## Safe local setup

1. Review [Setup](docs/setup.md) and provision a clean compatible MySQL schema.
2. Copy `backend/.env.example` to `backend/.env` locally and replace every placeholder with a private development value.
3. Configure the variables documented in `admin-web/.env.example` through the local web-server environment. Do not commit a real `.env` file.
4. Replace the placeholder Firebase client configuration with private project-specific client configuration.
5. Replace the documentation-only `192.0.2.1` API host placeholder locally where a physical-device endpoint is required.
6. Install dependencies locally:

   ```text
   cd backend
   npm install

   cd ../mobile-app
   flutter pub get
   ```

7. Start MySQL and configure the required database schema.
8. Start the backend using the scripts declared in `backend/package.json`.
9. Serve `admin-web/` through a local PHP-capable web server.
10. Run the Flutter application on a configured emulator or device.

Never commit local environment files or restored Firebase configuration.

## What I learned

Building GlucoWise provided practical experience designing a multi-role health-management system, integrating mobile and web clients with REST services, structuring relational data, handling asynchronous client/server workflows, and improving the security and privacy boundaries required for health-related software.

## Privacy and security notice

The public repository intentionally excludes database, SMTP, API, and production credentials; Firebase service-account keys; personal uploads; résumés; profile images; chat attachments; medical documents; real health records; production database content; private Git history; and generated dependencies.

The remaining example configuration contains placeholders only. This source is an academic software project and must not be treated as a certified medical device or as a substitute for professional medical advice. See [Privacy and Security](docs/privacy-and-security.md).

## Known limitations

- A clean compatible database schema is required and is not currently included as a complete public migration set.
- Private environment and Firebase client configuration must be supplied locally.
- The sanitized copy has not been validated against production infrastructure.
- Comprehensive CSRF protection remains future work before deploying the original PHP administrator portal publicly.
