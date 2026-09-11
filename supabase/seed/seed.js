// Faz 0 test verisi: 2 sahte firma + her birine 1 admin + 1 şoför kullanıcısı.
//
// service_role key kullanır (RLS'i bypass eder, auth.admin API'sine erişir).
// service_role key ASLA Flutter uygulamasına veya herhangi bir client'a
// gömülmemeli — sadece bu script gibi güvenli/sunucu tarafı ortamlarda kullanılır.
//
// Çalıştırma: bkz. proje kökündeki talimatlar (README/sohbet özeti).

const path = require("node:path");
require("dotenv").config({ path: path.resolve(__dirname, "../../.env") });
const { createClient } = require("@supabase/supabase-js");

const SUPABASE_URL = process.env.SUPABASE_URL;
const SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!SUPABASE_URL || !SERVICE_ROLE_KEY) {
  console.error(
    "Eksik ortam değişkeni: .env dosyasında SUPABASE_URL ve SUPABASE_SERVICE_ROLE_KEY olmalı.\n" +
      "SUPABASE_SERVICE_ROLE_KEY'i Supabase Dashboard > Project Settings > API > service_role'den al."
  );
  process.exit(1);
}

const supabase = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false },
});

const TEST_PASSWORD = "Test1234!"; // sadece test/demo amaçlı, prod'da kullanma

const COMPANIES = [
  {
    company: { name: "Deneme Servis A", contact_info: "0212 000 00 01", plan: "free" },
    admin: { email: "admin.a@example.com", full_name: "Ayşe Admin", phone: "0532 000 00 01" },
    driver: { email: "sofor.a@example.com", full_name: "Ahmet Şoför", phone: "0532 000 00 02" },
  },
  {
    company: { name: "Deneme Servis B", contact_info: "0212 000 00 02", plan: "free" },
    admin: { email: "admin.b@example.com", full_name: "Beyza Admin", phone: "0533 000 00 01" },
    driver: { email: "sofor.b@example.com", full_name: "Burak Şoför", phone: "0533 000 00 02" },
  },
];

async function createAuthUser(email) {
  const { data, error } = await supabase.auth.admin.createUser({
    email,
    password: TEST_PASSWORD,
    email_confirm: true,
  });
  if (error) {
    // Script tekrar çalıştırılırsa kullanıcı zaten var olabilir; devam et.
    if (error.message && error.message.toLowerCase().includes("already been registered")) {
      const { data: list, error: listErr } = await supabase.auth.admin.listUsers();
      if (listErr) throw listErr;
      const existing = list.users.find((u) => u.email === email);
      if (existing) return existing;
    }
    throw error;
  }
  return data.user;
}

async function seed() {
  for (const entry of COMPANIES) {
    console.log(`\n--- ${entry.company.name} ---`);

    const { data: company, error: companyError } = await supabase
      .from("companies")
      .insert(entry.company)
      .select()
      .single();
    if (companyError) throw companyError;
    console.log(`Firma oluşturuldu: ${company.id}`);

    for (const [role, person] of [
      ["admin", entry.admin],
      ["driver", entry.driver],
    ]) {
      const authUser = await createAuthUser(person.email);
      console.log(`Auth kullanıcısı hazır: ${person.email} (${authUser.id})`);

      const { error: appUserError } = await supabase.from("app_users").insert({
        auth_user_id: authUser.id,
        company_id: company.id,
        role,
        full_name: person.full_name,
        phone: person.phone,
      });
      if (appUserError) throw appUserError;
      console.log(`app_users kaydı oluşturuldu: ${person.email} -> role=${role}`);
    }
  }

  console.log("\nTamamlandı. Test şifresi (tüm kullanıcılar için):", TEST_PASSWORD);
}

seed().catch((err) => {
  console.error("Seed başarısız:", err);
  process.exit(1);
});
