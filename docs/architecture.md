# GlucoWise Architecture

## Overview

GlucoWise is organized as a monorepo containing two presentation clients and the primary application API. The components share a MySQL data model but remain independently deployable.

```text
Flutter mobile application ── REST/JSON ──> Node.js/Express API ──> MySQL

PHP administrator portal ── server-side database access ─────────> MySQL
```

## Presentation tier

The Flutter application provides patient and nutritionist experiences, including navigation, data entry, API requests, progress views, messaging, and nutritional resources.

The PHP portal provides administrator application review, account management, reporting, and operational views. PHP handles sessions and server-side workflows, while HTML, CSS, and JavaScript provide the browser interface.

## Application tier

The Node.js/Express backend exposes REST endpoints used by the mobile application. Its responsibilities include request validation, business rules, database access, notification and email integration, upload-path coordination, and JSON responses.

PHP endpoints under `admin-web/api/` belong to the administrator portal because they use its PHP sessions, authentication helpers, and database configuration.

## Data tier

MySQL stores structured application data. The public repository excludes production records and data-filled exports. A clean, compatible schema must be provisioned separately before integration testing.

## Configuration boundaries

- Backend configuration is supplied through variables documented in `backend/.env.example`.
- PHP database configuration is supplied through the web-server environment using `admin-web/.env.example` as documentation.
- Firebase service-account keys must never be committed.
- Runtime uploads should remain outside Git and preferably outside the public webroot.

## Trust boundaries

All client input must be treated as untrusted. Authentication and authorization belong at the server boundary, database accounts should use least privilege, and sensitive health-related data must be protected in transit and at rest. The PHP portal requires additional CSRF hardening before public deployment.
