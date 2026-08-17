# GlucoWise Backend Deployment Guide

## Overview
- **API Domain**: https://api.glucowise.my (Node.js backend)
- **Admin Domain**: https://admin.glucowise.my (PHP web admin)
- Both share the same database and some upload directories

---

## Pre-Deployment Checklist

### 1. Database (Already Done)
- [x] Database imported to Hostinger: `u927612258_glucowise_db`
- [x] Database host: `auth-db2052.hstgr.io`

### 2. Email Setup (Already Done)
- [x] SMTP mailbox created: `user@example.com`

### 3. Files to Upload
Upload the entire `Backend` folder to your Hostinger Node.js app directory.

---

## Hostinger Node.js Setup

### Step 1: Create Node.js Application
1. Log in to Hostinger hPanel: https://auth.hostinger.com/login
2. Go to **Websites** → Select your domain
3. Go to **Advanced** → **Node.js**
4. Click **Create Application**
5. Configure:
   - **Node.js version**: 18.x or higher
   - **Application root**: Path where you upload backend files
   - **Application URL**: api.glucowise.my
   - **Application startup file**: server.js

### Step 2: Upload Backend Files
1. Go to **Files** → **File Manager**
2. Navigate to your Node.js app directory (note the exact path)
3. Upload all files from the `Backend` folder
4. Make sure `node.js.env` is uploaded (NOT `.env`)

### Step 3: Configure Environment
**IMPORTANT**: Delete or rename `.env` file on the server. Only `node.js.env` should exist.

Update `node.js.env` with the correct `UPLOADS_BASE_PATH`:
```
# Find your actual path from File Manager
# Common patterns:
UPLOADS_BASE_PATH=/home/u927612258/domains/api.glucowise.my/public_html/uploads
# OR
UPLOADS_BASE_PATH=/home/u927612258/nodejs/uploads
```

### Step 4: Install Dependencies
In Hostinger's Node.js terminal or SSH:
```bash
cd /path/to/your/nodejs/app
npm install
```

### Step 5: Create Upload Directories
Create these directories on the server (or they'll be created automatically):
- `/uploads/profile_images/`
- `/uploads/doctor_records/`
- `/uploads/recipe_images/`
- `/uploads/food_images/`
- `/uploads/chat_attachments/`

Set permissions to 755:
```bash
chmod -R 755 uploads/
```

### Step 6: Start the Application
1. In Hostinger hPanel → Node.js
2. Click **Restart** or **Start** for your application

---

## Configuration Files Summary

### node.js.env (Production)
```env
NODE_ENV=production
PORT=80

APP_URL=https://admin.glucowise.my
API_URL=https://api.glucowise.my

# Database (use 127.0.0.1 if Node.js runs on same server as MySQL)
DB_HOST=YOUR_VALUE_HERE
DB_PORT=3306
DB_USER=YOUR_VALUE_HERE
DB_PASSWORD=YOUR_VALUE_HERE
DB_NAME=YOUR_VALUE_HERE
DB_TIMEZONE=+08:00

# Email (Hostinger SMTP)
SMTP_HOST=YOUR_VALUE_HERE
SMTP_PORT=465
SMTP_SECURE=true
SMTP_USER=YOUR_VALUE_HERE
SMTP_PASSWORD=YOUR_VALUE_HERE
SMTP_FROM=GlucoWise Admin <user@example.com>

# File Uploads
ADMIN_UPLOADS_PATH=/home/u927612258/public_html/admin/uploads/resumes
UPLOADS_BASE_PATH=/home/u927612258/domains/api.glucowise.my/public_html/uploads
```

**Note**: Update `SMTP_PASSWORD` with the actual password for `user@example.com` mailbox.

---

## Testing

### 1. Test API Health
Visit: https://api.glucowise.my/
Should show: "Backend is running!"

### 2. Test Database Connection
Visit: https://api.glucowise.my/health
Should show database connection status

### 3. Test Email
Use the forgot password feature or admin approval to test emails

---

## Troubleshooting

### Database Connection Failed
- Verify `DB_HOST` is correct (check Hostinger hPanel → Databases)
- Verify credentials match
- Check if remote MySQL connections are allowed

### Emails Not Sending
- Verify SMTP password is correct for `user@example.com`
- Check Hostinger email logs
- Ensure port 465 is not blocked

### File Uploads Failing
- Check `UPLOADS_BASE_PATH` points to correct server directory
- Verify directory permissions (755)
- Check Node.js app has write access

### 502 Bad Gateway
- Check Node.js app is running in hPanel
- Check application logs for errors
- Verify `PORT=80` in node.js.env

---

## Mobile App Configuration

Update Flutter app's API base URL to:
```dart
const String apiBaseUrl = 'https://api.glucowise.my';
```

Location: Check `lib/config/` or similar for API configuration.

---

## Admin Web Configuration

Update PHP files to call Node.js API:
```php
$api_url = 'https://api.glucowise.my';
```

For internal email calls, use:
```php
$email_api = 'https://api.glucowise.my/api/internal/send-email';
```
