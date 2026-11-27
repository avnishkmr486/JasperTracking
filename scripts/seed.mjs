// One-time setup: creates the sign-in accounts and loads the starting data.
// Run on your own computer. The service role key must never go into the repository.
//
//   cd scripts && npm install
//   SUPABASE_URL=https://xxxx.supabase.co SUPABASE_SERVICE_ROLE_KEY=... node seed.mjs
import { createClient } from "@supabase/supabase-js";
import { readFileSync } from "node:fs";

const url = process.env.SUPABASE_URL;
const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
const domain = process.env.EMAIL_DOMAIN || "jasper-tracker.example.com";
if (!url || !key) {
  console.error("Set SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY first.");
  process.exit(1);
}
const data = JSON.parse(readFileSync(new URL("../seed/data.json", import.meta.url), "utf8"));
const password = process.env.DEFAULT_PASSWORD || data.defaultPassword;
const sb = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });

for (const u of data.users) {
  const { error } = await sb.auth.admin.createUser({
    email: `${u.login}@${domain}`, password, email_confirm: true,
  });
  const exists = error && /already|registered|exists/i.test(error.message);
  if (error && !exists) { console.error(`Could not create ${u.login}: ${error.message}`); process.exit(1); }
  console.log(`${exists ? "kept   " : "created"} ${u.login}`);
}

const now = Date.now();
const rows = [
  ...data.users.map((u) => ({
    collection: "users", id: u.login,
    data: { login: u.login, name: u.name, role: u.role, disabled: false, createdAt: now, createdBy: "seed", lastLogin: 0 },
  })),
  ...data.docs,
];
for (let i = 0; i < rows.length; i += 100) {
  const { error } = await sb.from("docs").upsert(rows.slice(i, i + 100));
  if (error) { console.error("Could not load data:", error.message); process.exit(1); }
}
console.log(`Loaded ${rows.length} records. Sign in as "lead" with the password in seed/data.json.`);
