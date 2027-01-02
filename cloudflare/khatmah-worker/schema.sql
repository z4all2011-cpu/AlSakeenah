-- Al-Sakeenah Group Khatmah (الختمة الجماعية) — Cloudflare D1 Schema

CREATE TABLE IF NOT EXISTS khatmahs (
  code TEXT PRIMARY KEY NOT NULL,
  title TEXT NOT NULL,
  dedication TEXT NOT NULL DEFAULT '',
  parts_count INTEGER NOT NULL CHECK (parts_count IN (30, 60)),
  creator_name TEXT NOT NULL,
  creator_token TEXT NOT NULL,
  target_date TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS khatmah_parts (
  khatmah_code TEXT NOT NULL,
  part_number INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'available' CHECK (status IN ('available', 'reading', 'completed')),
  reader_name TEXT,
  reader_token TEXT,
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (khatmah_code, part_number),
  FOREIGN KEY (khatmah_code) REFERENCES khatmahs(code) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_khatmah_parts_code ON khatmah_parts (khatmah_code, part_number);
