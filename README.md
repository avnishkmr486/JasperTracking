# Jasper Report Tracker

A web app for testers, developers and the project lead to track Jasper report configuration,
data validation, issues, templates and logs. It runs as a static site on GitHub Pages and keeps
its data in Supabase, so the whole team sees the same live data.

## What is in this folder

| File | Purpose |
|---|---|
| `index.html` | The whole app |
| `config.js` | Your Supabase URL and anon key (you fill this in) |
| `supabase/schema.sql` | Database tables, access rules and admin functions |
| `supabase/seed_data.sql` | The starting data as SQL (the no-Node route) |
| `scripts/seed.mjs` | One-time script: creates the sign-in accounts and loads the starting data |
| `seed/data.json` | The starting data (22 reports, 33 issues, 5 templates, playbook) and the 8 accounts |
| `.github/workflows/pages.yml` | Publishes the site to GitHub Pages on every push to `main` |

## Setup

### 1. Create a Supabase project
Go to supabase.com, create a free project, and wait for it to finish starting.

### 2. Turn off email confirmation
In Supabase: **Authentication, then Providers, then Email**. Turn **Confirm email** off.
Leave sign-ups enabled. The project lead adds people inside the app, and that needs sign-ups on.
A stranger who signs up gets no access, because every table read requires an enabled profile
that only a project lead can create.

### 3. Create the database
In Supabase: **SQL Editor, New query**. Paste all of `supabase/schema.sql` and run it.

### 4. Create the accounts and load the data
Pick one of the two routes.

**Route A, no Node needed**
1. In Supabase: **SQL Editor, New query**. Paste all of `supabase/seed_data.sql` and run it. This loads the 22 reports, 33 issues, templates, playbook and the 8 user profiles.
2. In Supabase: **Authentication, then Users, then Add user, Create new user**. Create one account per person, with **Auto Confirm User** ticked and the password `Jasper123`. The email is the login ID plus `@jasper-tracker.example.com`:
   `lead@`, `nikhil@`, `mohit@`, `ankit@`, `anurag@`, `muktesh@`, `aman@`, `rajendra@` (each followed by `jasper-tracker.example.com`).

**Route B, one command (Node 18 or newer)**
Copy the Project URL and the secret / `service_role` key from **Project Settings, then API Keys** (the legacy tab shows `service_role`). Then:

```bash
cd scripts
npm install
SUPABASE_URL=https://YOUR-PROJECT.supabase.co SUPABASE_SERVICE_ROLE_KEY=YOUR-SECRET-KEY node seed.mjs
```

On Windows PowerShell:

```powershell
cd scripts
npm install
$env:SUPABASE_URL="https://YOUR-PROJECT.supabase.co"; $env:SUPABASE_SERVICE_ROLE_KEY="YOUR-SECRET-KEY"; node seed.mjs
```

Either route creates eight accounts with the password `Jasper123`: `lead`, `nikhil`, `mohit`, `ankit`, `anurag`, `muktesh`, `aman`, `rajendra`.
Never put the secret key or the database password in the repository.

### 5. Check your keys
`config.js` is already filled in for this project. If you ever move to another Supabase project, change `SUPABASE_URL` and `SUPABASE_ANON_KEY` there. The anon key is designed to
be public. The access rules in `schema.sql` are what protect your data.

### 6. Publish on GitHub
1. Create a new repository and upload everything in this folder (or `git push` it).
2. In the repository: **Settings, then Pages, then Source: GitHub Actions**.
3. Open the **Actions** tab and wait for "Deploy to GitHub Pages" to finish.
4. Your site is at `https://YOUR-USER.github.io/YOUR-REPO/`.

Only `index.html` and `config.js` are published. The seed data and scripts are not.

### 7. Sign in
Sign in as `lead` with `Jasper123`, then open **Settings** to add people, reset passwords and
change the default password for everyone.

## How accounts work
- Accounts use Supabase Auth. The login ID `nikhil` is stored as `nikhil@jasper-tracker.example.com`.
  The address is never emailed. If you change `EMAIL_DOMAIN`, change it in both `config.js`
  and when running `seed.mjs` (`EMAIL_DOMAIN=...`).
- The project lead adds users, resets passwords, disables and deletes users in **Settings**.
- Everyone can change their own password in **Settings, then My account**.
- Disabling a user blocks their access straight away.

## Good to know
- A GitHub Pages site is public on the internet unless your GitHub plan makes it private. The
  data is protected by sign-in, but the sign-in page itself is public.
- `Jasper123` is a shared default, so change it. Anyone who knows a login ID and that password
  can sign in.
- Attachment files are stored in a public bucket under random names. Anyone with a file's exact
  link can open it, so don't attach anything highly sensitive.
- This starts with the data as it was when exported from the Claude-hosted version. Activity
  history and attached files were not copied. The two versions do not sync with each other.
- Roles (tester, developer, project lead) control what the app shows. The database enforces one
  rule on top: only a project lead can change user profiles.
