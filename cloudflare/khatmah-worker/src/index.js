/**
 * Al-Sakeenah Group Khatmah (الختمة الجماعية) — Cloudflare Worker + D1
 *
 * Endpoints:
 *   GET  /api/health
 *   POST /api/khatmah
 *   GET  /api/khatmah/:code
 *   POST /api/khatmah/:code/parts/:num/claim
 *   POST /api/khatmah/:code/parts/:num/complete
 *   POST /api/khatmah/:code/parts/:num/release
 *   GET  /k/:code   (Arabic RTL web invite card for WhatsApp / browser)
 */

const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; // 32 chars, no 0/O/1/I
const CODE_LENGTH = 6;
const APP_DOWNLOAD_URL = "https://github.com/z4all2011-cpu/AlSakeenah/releases/latest";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, X-Device-Token",
  "Access-Control-Max-Age": "86400",
};

function jsonResponse(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      ...CORS_HEADERS,
    },
  });
}

function htmlResponse(html, status = 200) {
  return new Response(html, {
    status,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

function normalizeCode(raw) {
  return String(raw || "")
    .trim()
    .toUpperCase()
    .replace(/[^A-Z0-9]/g, "");
}

function generateCode() {
  for (let tries = 0; tries < 20; tries++) {
    const bytes = new Uint8Array(CODE_LENGTH);
    crypto.getRandomValues(bytes);
    let out = "";
    for (let i = 0; i < CODE_LENGTH; i++) {
      out += CODE_ALPHABET[bytes[i] % CODE_ALPHABET.length];
    }
    if (/[A-Z]/.test(out) && /[2-9]/.test(out)) return out;
  }
  return "H7K9M2";
}

function getDeviceToken(request, body = null) {
  const headerToken = (request.headers.get("X-Device-Token") || "").trim();
  if (headerToken.length >= 8) return headerToken.slice(0, 128);
  const bodyToken = body && typeof body.deviceToken === "string" ? body.deviceToken.trim() : "";
  if (bodyToken.length >= 8) return bodyToken.slice(0, 128);
  return "";
}

function cleanText(raw, maxLen) {
  return String(raw || "").trim().replace(/\s+/g, " ").slice(0, maxLen);
}

function escapeHtml(str) {
  return String(str || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

async function fetchKhatmahState(env, code, deviceToken) {
  const khatmah = await env.DB.prepare(
    `SELECT code, title, dedication, parts_count, creator_name, creator_token, target_date, created_at, updated_at
     FROM khatmahs WHERE code = ?`
  )
    .bind(code)
    .first();

  if (!khatmah) return null;

  const partsResult = await env.DB.prepare(
    `SELECT part_number, status, reader_name, reader_token, updated_at
     FROM khatmah_parts
     WHERE khatmah_code = ?
     ORDER BY part_number ASC`
  )
    .bind(code)
    .all();

  const rows = partsResult.results || [];
  let completedCount = 0;
  let readingCount = 0;
  let availableCount = 0;

  const parts = rows.map((row) => {
    if (row.status === "completed") completedCount++;
    else if (row.status === "reading") readingCount++;
    else availableCount++;

    const isMine =
      Boolean(deviceToken) &&
      Boolean(row.reader_token) &&
      row.reader_token === deviceToken;

    return {
      partNumber: row.part_number,
      status: row.status,
      readerName: row.reader_name || null,
      isMine,
      updatedAt: row.updated_at,
    };
  });

  const partsCount = khatmah.parts_count;
  const progressPercent =
    partsCount > 0 ? Math.round((completedCount * 100) / partsCount) : 0;
  const isCreator =
    Boolean(deviceToken) && khatmah.creator_token === deviceToken;

  return {
    code: khatmah.code,
    title: khatmah.title,
    dedication: khatmah.dedication || "",
    partsCount,
    creatorName: khatmah.creator_name,
    targetDate: khatmah.target_date || null,
    createdAt: khatmah.created_at,
    updatedAt: khatmah.updated_at,
    isCreator,
    completedCount,
    readingCount,
    availableCount,
    progressPercent,
    parts,
  };
}

async function handleCreateKhatmah(request, env) {
  let body;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: "INVALID_JSON", message: "صيغة الطلب غير صالحة." }, 400);
  }

  const deviceToken = getDeviceToken(request, body);
  if (!deviceToken) {
    return jsonResponse(
      { error: "MISSING_TOKEN", message: "معرّف الجهاز مطلوب لإنشاء ختمة." },
      400
    );
  }

  const title = cleanText(body.title, 80);
  if (title.length < 2) {
    return jsonResponse(
      { error: "INVALID_TITLE", message: "يرجى إدخال عنوان واضح للختمة." },
      400
    );
  }

  const dedication = cleanText(body.dedication, 180);
  const creatorName = cleanText(body.creatorName, 40) || "مشارك";
  const partsCount = Number(body.partsCount) === 60 ? 60 : 30;
  const targetDate = body.targetDate ? cleanText(body.targetDate, 32) : null;
  const now = Date.now();

  let code = "";
  for (let attempt = 0; attempt < 8; attempt++) {
    const candidate = generateCode();
    const existing = await env.DB.prepare("SELECT code FROM khatmahs WHERE code = ?")
      .bind(candidate)
      .first();
    if (!existing) {
      code = candidate;
      break;
    }
  }
  if (!code) {
    return jsonResponse(
      { error: "CODE_GEN_FAILED", message: "تعذّر توليد كود للختمة، حاول مجدداً." },
      500
    );
  }

  const statements = [
    env.DB.prepare(
      `INSERT INTO khatmahs (code, title, dedication, parts_count, creator_name, creator_token, target_date, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`
    ).bind(code, title, dedication, partsCount, creatorName, deviceToken, targetDate, now, now),
  ];

  const insertPartStmt = env.DB.prepare(
    `INSERT INTO khatmah_parts (khatmah_code, part_number, status, reader_name, reader_token, updated_at)
     VALUES (?, ?, 'available', NULL, NULL, ?)`
  );

  for (let i = 1; i <= partsCount; i++) {
    statements.push(insertPartStmt.bind(code, i, now));
  }

  await env.DB.batch(statements);

  const state = await fetchKhatmahState(env, code, deviceToken);
  return jsonResponse({ ok: true, khatmah: state }, 201);
}

async function handleGetKhatmah(request, env, rawCode) {
  const code = normalizeCode(rawCode);
  if (code.length !== CODE_LENGTH) {
    return jsonResponse(
      { error: "INVALID_CODE", message: "كود الختمة يجب أن يتكوّن من 6 أحرف أو أرقام." },
      400
    );
  }

  const deviceToken = getDeviceToken(request);
  const state = await fetchKhatmahState(env, code, deviceToken);
  if (!state) {
    return jsonResponse(
      { error: "NOT_FOUND", message: "لم يتم العثور على ختمة بهذا الكود." },
      404
    );
  }
  return jsonResponse({ ok: true, khatmah: state });
}

async function handleClaimPart(request, env, rawCode, rawNum) {
  const code = normalizeCode(rawCode);
  const partNum = Number(rawNum);
  let body = {};
  try {
    body = await request.json();
  } catch {
    body = {};
  }

  const deviceToken = getDeviceToken(request, body);
  if (!deviceToken) {
    return jsonResponse(
      { error: "MISSING_TOKEN", message: "معرّف الجهاز مطلوب لحجز الجزء." },
      400
    );
  }

  const readerName = cleanText(body.readerName, 40) || "مشارك";
  if (!Number.isInteger(partNum) || partNum < 1 || partNum > 60) {
    return jsonResponse({ error: "INVALID_PART", message: "رقم الجزء غير صالح." }, 400);
  }

  const now = Date.now();
  const updateRes = await env.DB.prepare(
    `UPDATE khatmah_parts
     SET status = 'reading', reader_name = ?, reader_token = ?, updated_at = ?
     WHERE khatmah_code = ? AND part_number = ? AND status = 'available'`
  )
    .bind(readerName, deviceToken, now, code, partNum)
    .run();

  const changes = updateRes.meta?.changes ?? 0;
  if (changes === 0) {
    const current = await env.DB.prepare(
      `SELECT status, reader_name FROM khatmah_parts WHERE khatmah_code = ? AND part_number = ?`
    )
      .bind(code, partNum)
      .first();

    if (!current) {
      return jsonResponse(
        { error: "NOT_FOUND", message: "الختمة أو الجزء غير موجود." },
        404
      );
    }

    const holder = current.reader_name || "مشارك آخر";
    const statusText =
      current.status === "completed"
        ? `تم إتمام هذا الجزء بالفعل بواسطة ${holder}.`
        : `سبقك ${holder} إلى حجز هذا الجزء قبل لحظات.`;
    return jsonResponse(
      {
        error: "CONFLICT",
        message: statusText,
        currentHolder: holder,
        currentStatus: current.status,
      },
      409
    );
  }

  await env.DB.prepare("UPDATE khatmahs SET updated_at = ? WHERE code = ?")
    .bind(now, code)
    .run();

  const state = await fetchKhatmahState(env, code, deviceToken);
  return jsonResponse({ ok: true, khatmah: state });
}

async function handleCompletePart(request, env, rawCode, rawNum) {
  const code = normalizeCode(rawCode);
  const partNum = Number(rawNum);
  let body = {};
  try {
    body = await request.json();
  } catch {
    body = {};
  }

  const deviceToken = getDeviceToken(request, body);
  if (!deviceToken) {
    return jsonResponse({ error: "MISSING_TOKEN", message: "معرّف الجهاز مطلوب." }, 400);
  }

  const khatmah = await env.DB.prepare("SELECT creator_token FROM khatmahs WHERE code = ?")
    .bind(code)
    .first();
  if (!khatmah) {
    return jsonResponse({ error: "NOT_FOUND", message: "الختمة غير موجودة." }, 404);
  }

  const part = await env.DB.prepare(
    `SELECT status, reader_token FROM khatmah_parts WHERE khatmah_code = ? AND part_number = ?`
  )
    .bind(code, partNum)
    .first();
  if (!part) {
    return jsonResponse({ error: "NOT_FOUND", message: "الجزء غير موجود." }, 404);
  }

  const isCreator = khatmah.creator_token === deviceToken;
  const isOwner = part.reader_token === deviceToken;
  if (!isOwner && !isCreator) {
    return jsonResponse(
      { error: "FORBIDDEN", message: "يُسمح فقط لصاحب الجزء أو منشئ الختمة بإتمامه." },
      403
    );
  }

  const now = Date.now();
  await env.DB.prepare(
    `UPDATE khatmah_parts SET status = 'completed', updated_at = ?
     WHERE khatmah_code = ? AND part_number = ?`
  )
    .bind(now, code, partNum)
    .run();

  await env.DB.prepare("UPDATE khatmahs SET updated_at = ? WHERE code = ?")
    .bind(now, code)
    .run();

  const state = await fetchKhatmahState(env, code, deviceToken);
  return jsonResponse({ ok: true, khatmah: state });
}

async function handleReleasePart(request, env, rawCode, rawNum) {
  const code = normalizeCode(rawCode);
  const partNum = Number(rawNum);
  let body = {};
  try {
    body = await request.json();
  } catch {
    body = {};
  }

  const deviceToken = getDeviceToken(request, body);
  if (!deviceToken) {
    return jsonResponse({ error: "MISSING_TOKEN", message: "معرّف الجهاز مطلوب." }, 400);
  }

  const khatmah = await env.DB.prepare("SELECT creator_token FROM khatmahs WHERE code = ?")
    .bind(code)
    .first();
  if (!khatmah) {
    return jsonResponse({ error: "NOT_FOUND", message: "الختمة غير موجودة." }, 404);
  }

  const part = await env.DB.prepare(
    `SELECT status, reader_token FROM khatmah_parts WHERE khatmah_code = ? AND part_number = ?`
  )
    .bind(code, partNum)
    .first();
  if (!part) {
    return jsonResponse({ error: "NOT_FOUND", message: "الجزء غير موجود." }, 404);
  }

  const isCreator = khatmah.creator_token === deviceToken;
  const isOwner = part.reader_token === deviceToken;
  if (!isOwner && !isCreator) {
    return jsonResponse(
      { error: "FORBIDDEN", message: "يُسمح فقط لصاحب الحجز أو منشئ الختمة بإلغائه." },
      403
    );
  }

  const now = Date.now();
  await env.DB.prepare(
    `UPDATE khatmah_parts
     SET status = 'available', reader_name = NULL, reader_token = NULL, updated_at = ?
     WHERE khatmah_code = ? AND part_number = ?`
  )
    .bind(now, code, partNum)
    .run();

  await env.DB.prepare("UPDATE khatmahs SET updated_at = ? WHERE code = ?")
    .bind(now, code)
    .run();

  const state = await fetchKhatmahState(env, code, deviceToken);
  return jsonResponse({ ok: true, khatmah: state });
}

async function handleInvitePage(env, rawCode) {
  const code = normalizeCode(rawCode);
  const state = code.length === CODE_LENGTH ? await fetchKhatmahState(env, code, "") : null;

  if (!state) {
    const notFoundHtml = `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>الختمة غير موجودة — تطبيق السكينة</title>
  <style>
    body { margin:0; font-family: Tahoma, Arial, sans-serif; background:#071710; color:#f4f8f5; display:flex; align-items:center; justify-content:center; min-height:100vh; padding:20px; }
    .card { max-width:420px; width:100%; background:#0c261a; border:1px solid rgba(217,182,107,0.4); border-radius:22px; padding:28px; text-align:center; }
    h1 { color:#f3dca0; font-size:20px; margin:0 0 10px; }
    p { color:#cbe0d4; font-size:14px; line-height:1.7; margin:0 0 20px; }
    a.btn { display:inline-block; background:#d9b66b; color:#092518; text-decoration:none; font-weight:700; padding:12px 22px; border-radius:14px; }
  </style>
</head>
<body>
  <div class="card">
    <h1>لم يتم العثور على هذه الختمة</h1>
    <p>تأكّد من صحة كود الدعوة أو اطلب رابطاً جديداً من منشئ الختمة داخل تطبيق السكينة.</p>
    <a class="btn" href="${APP_DOWNLOAD_URL}">تحميل تطبيق السكينة</a>
  </div>
</body>
</html>`;
    return htmlResponse(notFoundHtml, 404);
  }

  const unitLabel = state.partsCount === 60 ? "حزب" : "جزء";
  const deepLink = `alsakeenah://khatmah/${state.code}`;
  const safeTitle = escapeHtml(state.title);
  const safeDedication = escapeHtml(state.dedication);
  const safeCreator = escapeHtml(state.creatorName);
  const ogDesc = state.dedication
    ? `${state.dedication} • ${state.completedCount}/${state.partsCount} ${unitLabel} مكتمل (${state.progressPercent}%)`
    : `انضم إلينا في الختمة الجماعية عبر تطبيق السكينة • ${state.completedCount}/${state.partsCount} ${unitLabel} مكتمل (${state.progressPercent}%)`;

  const html = `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>${safeTitle} — ختمة جماعية | السكينة</title>
  <meta property="og:title" content="دعوة لختمة قرآنية جماعية: ${safeTitle}" />
  <meta property="og:description" content="${escapeHtml(ogDesc)}" />
  <meta name="theme-color" content="#0F5132" />
  <style>
    * { box-sizing: border-box; }
    body {
      margin: 0;
      min-height: 100vh;
      font-family: "Tajawal", "Cairo", Tahoma, Arial, sans-serif;
      background: radial-gradient(circle at top right, #124d31, #071911 72%);
      color: #f5f9f7;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 18px;
    }
    .card {
      width: 100%;
      max-width: 440px;
      background: linear-gradient(160deg, rgba(15, 81, 50, 0.92), rgba(7, 30, 19, 0.96));
      border: 1.5px solid rgba(217, 182, 107, 0.5);
      border-radius: 26px;
      padding: 26px 22px 22px;
      box-shadow: 0 20px 50px rgba(0, 0, 0, 0.45);
      text-align: center;
    }
    .badge {
      display: inline-block;
      background: rgba(217, 182, 107, 0.16);
      border: 1px solid rgba(217, 182, 107, 0.45);
      color: #f3dca0;
      font-size: 12px;
      font-weight: 700;
      padding: 5px 14px;
      border-radius: 99px;
      margin-bottom: 14px;
    }
    h1 {
      margin: 0 0 8px;
      font-size: 22px;
      line-height: 1.4;
      color: #ffffff;
    }
    .dedication {
      margin: 0 0 14px;
      color: #f3dca0;
      font-size: 14px;
      line-height: 1.65;
    }
    .meta {
      color: #c8ded2;
      font-size: 12.5px;
      margin-bottom: 18px;
    }
    .progress-box {
      background: rgba(255, 255, 255, 0.08);
      border: 1px solid rgba(255, 255, 255, 0.12);
      border-radius: 16px;
      padding: 14px;
      margin-bottom: 18px;
    }
    .progress-row {
      display: flex;
      justify-content: space-between;
      align-items: center;
      font-size: 13px;
      font-weight: 700;
      margin-bottom: 8px;
    }
    .bar-bg {
      height: 9px;
      border-radius: 99px;
      background: rgba(255, 255, 255, 0.14);
      overflow: hidden;
      direction: ltr;
    }
    .bar-fill {
      height: 100%;
      width: ${state.progressPercent}%;
      background: linear-gradient(90deg, #d9b66b, #52b788);
      border-radius: 99px;
    }
    .stats {
      display: flex;
      justify-content: space-around;
      margin-top: 10px;
      font-size: 12px;
      color: #d6e8de;
    }
    .code-box {
      background: rgba(0, 0, 0, 0.28);
      border: 1px dashed rgba(217, 182, 107, 0.6);
      border-radius: 14px;
      padding: 10px 14px;
      margin-bottom: 18px;
    }
    .code-label { font-size: 11.5px; color: #cbe0d4; margin-bottom: 4px; }
    .code-val {
      font-size: 24px;
      font-weight: 800;
      letter-spacing: 5px;
      color: #f3dca0;
      direction: ltr;
      display: inline-block;
    }
    .btn {
      display: block;
      width: 100%;
      padding: 13px 16px;
      border-radius: 14px;
      font-size: 15px;
      font-weight: 700;
      text-decoration: none;
      border: none;
      cursor: pointer;
      margin-bottom: 10px;
      font-family: inherit;
    }
    .btn-primary { background: #d9b66b; color: #092518; }
    .btn-secondary {
      background: rgba(255, 255, 255, 0.12);
      color: #ffffff;
      border: 1px solid rgba(255, 255, 255, 0.2);
    }
    .btn-outline {
      background: transparent;
      color: #d2e5da;
      border: 1px solid rgba(217, 182, 107, 0.35);
      font-size: 13.5px;
    }
    .footer {
      margin-top: 14px;
      font-size: 11.5px;
      color: rgba(210, 229, 218, 0.75);
      line-height: 1.6;
    }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">السكينة • ختمة قرآنية جماعية</div>
    <h1>${safeTitle}</h1>
    ${safeDedication ? `<p class="dedication">${safeDedication}</p>` : ""}
    <div class="meta">أنشأها: ${safeCreator} • ${state.partsCount} ${unitLabel}</div>

    <div class="progress-box">
      <div class="progress-row">
        <span>${state.completedCount} / ${state.partsCount} ${unitLabel} مكتمل</span>
        <span>${state.progressPercent}%</span>
      </div>
      <div class="bar-bg"><div class="bar-fill"></div></div>
      <div class="stats">
        <span>مكتمل: ${state.completedCount}</span>
        <span>قيد القراءة: ${state.readingCount}</span>
        <span>متاح: ${state.availableCount}</span>
      </div>
    </div>

    <div class="code-box">
      <div class="code-label">كود الدعوة</div>
      <div class="code-val" id="kCode">${state.code}</div>
    </div>

    <a class="btn btn-primary" href="${deepLink}">فتح في تطبيق السكينة</a>
    <button class="btn btn-secondary" type="button" id="copyBtn" onclick="copyCode()">نسخ الكود (${state.code})</button>
    <a class="btn btn-outline" href="${APP_DOWNLOAD_URL}">تحميل تطبيق السكينة (أندرويد مجاناً)</a>

    <div class="footer">
      صدقة جارية عن روح المرحوم بإذن الله أمين محمد عمر الفرا<br/>
      تطبيق السكينة — تلاوات قرآنية ومصحف ومواقيت الصلاة بدون إعلانات
    </div>
  </div>
  <script>
    function copyCode() {
      var code = "${state.code}";
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(code).then(showCopied).catch(fallbackCopy);
      } else {
        fallbackCopy();
      }
      function fallbackCopy() {
        var el = document.createElement("textarea");
        el.value = code;
        document.body.appendChild(el);
        el.select();
        document.execCommand("copy");
        document.body.removeChild(el);
        showCopied();
      }
      function showCopied() {
        var btn = document.getElementById("copyBtn");
        btn.textContent = "تم نسخ الكود: " + code + " ✓";
        setTimeout(function() { btn.textContent = "نسخ الكود (" + code + ")"; }, 2500);
      }
    }
  </script>
</body>
</html>`;

  return htmlResponse(html, 200);
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "") || "/";

    try {
      if (request.method === "GET" && (path === "/api/health" || path === "/")) {
        return jsonResponse({ ok: true, service: "alsakeenah-khatmah" });
      }

      if (request.method === "POST" && path === "/api/khatmah") {
        return await handleCreateKhatmah(request, env);
      }

      const getMatch = path.match(/^\/api\/khatmah\/([A-Za-z0-9]{4,12})$/);
      if (request.method === "GET" && getMatch) {
        return await handleGetKhatmah(request, env, getMatch[1]);
      }

      const partMatch = path.match(
        /^\/api\/khatmah\/([A-Za-z0-9]{4,12})\/parts\/(\d{1,2})\/(claim|complete|release)$/
      );
      if (request.method === "POST" && partMatch) {
        const [, code, num, action] = partMatch;
        if (action === "claim") return await handleClaimPart(request, env, code, num);
        if (action === "complete") return await handleCompletePart(request, env, code, num);
        if (action === "release") return await handleReleasePart(request, env, code, num);
      }

      const inviteMatch = path.match(/^\/k\/([A-Za-z0-9]{4,12})$/);
      if (request.method === "GET" && inviteMatch) {
        return await handleInvitePage(env, inviteMatch[1]);
      }

      return jsonResponse({ error: "NOT_FOUND", message: "المسار غير موجود." }, 404);
    } catch (err) {
      return jsonResponse(
        {
          error: "INTERNAL_ERROR",
          message: "حدث خطأ مؤقت في الخادم، يرجى المحاولة مجدداً.",
        },
        500
      );
    }
  },
};
