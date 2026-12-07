/**
 * Google Apps Script - Auto Rekap & Tata Rapi Tabel SmartBedroom ESP32
 *
 * Cara update (sekali saja):
 * 1. Salin seluruh isi file ini -> buka Google Sheet -> Ekstensi -> Apps Script.
 * 2. Hapus kode lama, tempel kode baru ini, lalu Simpan (Ctrl+S).
 * 3. Di toolbar atas Apps Script, pilih fungsi "perbaikiSekarang" -> klik "Jalankan" (Run)
 *    untuk langsung merapikan tabel Data Sensor & Ringkasan seketika.
 * 4. Klik "Terapkan" (Deploy) -> "Kelola deployment" -> ikon pensil (Edit) ->
 *    Version: "Versi baru" (New version) -> "Terapkan" (URL /exec tetap sama).
 */

var STYLE_VERSION = "2";

function doGet(e) {
  return handleRequest_(e);
}

function doPost(e) {
  return handleRequest_(e);
}

/**
 * Jalankan dari editor Apps Script untuk membersihkan baris kosong lama,
 * memperbaiki rumus, dan menata rapi tampilan seluruh tabel di kedua sheet.
 */
function perbaikiSekarang() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var dataSheet = ensureDataSheet_(ss);
  removeEmptyDummyRows_(dataSheet);
  formatDataSheetAll_(dataSheet);
  var summary = ensureSummarySheet_(ss, true);
  PropertiesService.getDocumentProperties().setProperty("style_version", STYLE_VERSION);
  return {
    dataRows: dataSheet.getLastRow(),
    summaryRows: summary.getLastRow()
  };
}

function handleRequest_(e) {
  var lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    var params = (e && e.parameter) ? e.parameter : {};
    if (e && e.postData && e.postData.contents) {
      try {
        var body = JSON.parse(e.postData.contents);
        for (var k in body) {
          if (Object.prototype.hasOwnProperty.call(body, k)) {
            params[k] = String(body[k]);
          }
        }
      } catch (_) {}
    }

    var ss = SpreadsheetApp.getActiveSpreadsheet();
    var dataSheet = ensureDataSheet_(ss);

    var docProps = PropertiesService.getDocumentProperties();
    var needFullFormat = docProps.getProperty("style_version") !== STYLE_VERSION;
    if (needFullFormat) {
      removeEmptyDummyRows_(dataSheet);
      formatDataSheetAll_(dataSheet);
      ensureSummarySheet_(ss, true);
      docProps.setProperty("style_version", STYLE_VERSION);
    } else {
      ensureSummarySheet_(ss, false);
    }

    var hasSensorPayload = (params.temp !== undefined && params.temp !== "") ||
      (params.hum !== undefined && params.hum !== "") ||
      (params.gas_ppm !== undefined && params.gas_ppm !== "") ||
      (params.motion !== undefined && params.motion !== "") ||
      (params.score !== undefined && params.score !== "");

    if (!hasSensorPayload) {
      return ContentService
        .createTextOutput(JSON.stringify({
          ok: true,
          skipped: true,
          rows: dataSheet.getLastRow(),
          message: "Apps Script aktif & tabel sudah dirapikan."
        }))
        .setMimeType(ContentService.MimeType.JSON);
    }

    var now = new Date();
    var tz = "Asia/Jakarta";
    var dateVal = params.date && params.date.length > 0
      ? params.date
      : Utilities.formatDate(now, tz, "yyyy-MM-dd");
    var timeVal = params.time && params.time.length > 0
      ? params.time
      : Utilities.formatDate(now, tz, "HH:mm:ss");

    var row = [
      dateVal,
      timeVal,
      toNumberOrBlank_(params.temp),
      toNumberOrBlank_(params.hum),
      toNumberOrBlank_(params.motion),
      toNumberOrBlank_(params.pir_total),
      toNumberOrBlank_(params.sound_dba),
      toNumberOrBlank_(params.gas_ppm),
      toNumberOrBlank_(params.score),
      params.category || "-",
      params.fan || "OFF",
      params.fan_mode || "Manual",
      params.lamp || "OFF",
      params.buzzer || "OFF",
      params.note || "Normal"
    ];

    dataSheet.appendRow(row);
    var newRowIdx = dataSheet.getLastRow();
    styleDataRows_(dataSheet, newRowIdx, newRowIdx);

    return ContentService
      .createTextOutput(JSON.stringify({ ok: true, row: newRowIdx }))
      .setMimeType(ContentService.MimeType.JSON);
  } catch (err) {
    return ContentService
      .createTextOutput(JSON.stringify({ ok: false, error: String(err) }))
      .setMimeType(ContentService.MimeType.JSON);
  } finally {
    lock.releaseLock();
  }
}

function toNumberOrBlank_(val) {
  if (val === undefined || val === null || val === "") return "";
  var num = Number(val);
  return isNaN(num) ? val : num;
}

function getFormulaSeparator_(ss) {
  var loc = String(ss.getSpreadsheetLocale() || "").toLowerCase();
  var commaLocales = ["en_", "zh_", "ja_", "ko_", "th_", "hi_", "bn_", "ms_", "tl_"];
  for (var i = 0; i < commaLocales.length; i++) {
    if (loc.indexOf(commaLocales[i]) === 0) return ",";
  }
  return ";";
}

function ensureDataSheet_(ss) {
  var sheet = ss.getSheetByName("Data Sensor");
  if (!sheet) {
    var first = ss.getSheets()[0];
    if (first && first.getLastRow() <= 1) {
      first.setName("Data Sensor");
      sheet = first;
    } else {
      sheet = ss.insertSheet("Data Sensor");
    }
  }

  var headers = [
    "Tanggal",
    "Jam WIB",
    "Suhu (°C)",
    "Kelembapan (% RH)",
    "Gerakan (/mnt)",
    "PIR Total",
    "Suara (dBA)",
    "Gas (ppm)",
    "Indeks Prototipe",
    "Kategori",
    "Kipas",
    "Mode Kipas",
    "Lampu",
    "Buzzer",
    "Catatan"
  ];

  if (sheet.getLastRow() === 0) {
    sheet.appendRow(headers);
    formatDataSheetAll_(sheet);
  } else if (sheet.getRange(1, 3).getValue() === "Suhu (C)") {
    sheet.getRange(1, 1, 1, headers.length).setValues([headers]);
  }
  return sheet;
}

/**
 * Menghapus baris kosong sisa uji akses URL browser tanpa parameter sensor
 * (kolom Suhu, Kelembapan, Gerakan, Suara, Gas, Skor semuanya kosong).
 */
function removeEmptyDummyRows_(sheet) {
  var lastRow = sheet.getLastRow();
  if (lastRow < 2) return;
  var values = sheet.getRange(2, 1, lastRow - 1, 15).getValues();
  for (var i = values.length - 1; i >= 0; i--) {
    var r = values[i];
    var allMetricsEmpty = r[2] === "" && r[3] === "" && r[4] === "" && r[6] === "" && r[7] === "" && r[8] === "";
    if (allMetricsEmpty) {
      sheet.deleteRow(i + 2);
    }
  }
}

function formatDataSheetAll_(sheet) {
  var headersCount = 15;
  var headerRange = sheet.getRange(1, 1, 1, headersCount);
  headerRange
    .setFontFamily("Roboto")
    .setFontSize(10)
    .setFontWeight("bold")
    .setBackground("#0F172A")
    .setFontColor("#FFFFFF")
    .setHorizontalAlignment("center")
    .setVerticalAlignment("middle")
    .setWrapStrategy(SpreadsheetApp.WrapStrategy.WRAP);
  sheet.setRowHeight(1, 36);
  sheet.setFrozenRows(1);

  var widths = [105, 90, 95, 130, 110, 85, 100, 95, 130, 155, 75, 100, 75, 75, 220];
  for (var c = 0; c < widths.length; c++) {
    sheet.setColumnWidth(c + 1, widths[c]);
  }

  var lastRow = sheet.getLastRow();
  if (lastRow >= 2) {
    styleDataRows_(sheet, 2, lastRow);
  } else {
    headerRange.setBorder(true, true, true, true, true, true, "#1E293B", SpreadsheetApp.BorderStyle.SOLID);
  }

  applyDataConditionalRules_(sheet);
}

function styleDataRows_(sheet, startRow, endRow) {
  var numRows = endRow - startRow + 1;
  if (numRows <= 0) return;

  var fullRange = sheet.getRange(startRow, 1, numRows, 15);
  fullRange
    .setFontFamily("Roboto")
    .setFontSize(10)
    .setVerticalAlignment("middle")
    .setBorder(true, true, true, true, true, true, "#CBD5E1", SpreadsheetApp.BorderStyle.SOLID);

  // Zebra striping (baris genap putih, ganjil abu lembut)
  var bgColors = [];
  for (var r = 0; r < numRows; r++) {
    var rowNum = startRow + r;
    var bg = (rowNum % 2 === 0) ? "#FFFFFF" : "#F8FAFC";
    var rowBgs = [];
    for (var c = 0; c < 15; c++) rowBgs.push(bg);
    bgColors.push(rowBgs);
    sheet.setRowHeight(rowNum, 26);
  }
  fullRange.setBackgrounds(bgColors);

  // Alignment & format angka presisi tiap kolom
  sheet.getRange(startRow, 1, numRows, 2).setHorizontalAlignment("center");
  sheet.getRange(startRow, 1, numRows, 1).setNumberFormat("yyyy-mm-dd");
  sheet.getRange(startRow, 2, numRows, 1).setNumberFormat("hh:mm:ss");

  sheet.getRange(startRow, 3, numRows, 7).setHorizontalAlignment("right");
  sheet.getRange(startRow, 3, numRows, 2).setNumberFormat("0.0");
  sheet.getRange(startRow, 5, numRows, 2).setNumberFormat("0");
  sheet.getRange(startRow, 7, numRows, 2).setNumberFormat("0.0");
  sheet.getRange(startRow, 9, numRows, 1).setNumberFormat("0.00").setFontWeight("bold");

  sheet.getRange(startRow, 10, numRows, 5).setHorizontalAlignment("center");
  sheet.getRange(startRow, 10, numRows, 1).setFontWeight("bold");
  sheet.getRange(startRow, 15, numRows, 1)
    .setHorizontalAlignment("left")
    .setWrapStrategy(SpreadsheetApp.WrapStrategy.WRAP);
}

function applyDataConditionalRules_(sheet) {
  var rules = [];
  var catRange = sheet.getRange("J2:J");
  var actRange = sheet.getRange("K2:N");
  var noteRange = sheet.getRange("O2:O");

  rules.push(
    SpreadsheetApp.newConditionalFormatRule()
      .whenTextEqualTo("Indeks tinggi")
      .setBackground("#DCFCE7")
      .setFontColor("#166534")
      .setRanges([catRange])
      .build(),
    SpreadsheetApp.newConditionalFormatRule()
      .whenTextEqualTo("Indeks sedang")
      .setBackground("#FEF9C3")
      .setFontColor("#854D0E")
      .setRanges([catRange])
      .build(),
    SpreadsheetApp.newConditionalFormatRule()
      .whenTextEqualTo("Indeks rendah")
      .setBackground("#FEE2E2")
      .setFontColor("#991B1B")
      .setRanges([catRange])
      .build(),
    SpreadsheetApp.newConditionalFormatRule()
      .whenTextContains("Pre-heating")
      .setBackground("#F1F5F9")
      .setFontColor("#475569")
      .setRanges([catRange])
      .build(),
    SpreadsheetApp.newConditionalFormatRule()
      .whenTextEqualTo("ON")
      .setBackground("#DBEAFE")
      .setFontColor("#1E40AF")
      .setBold(true)
      .setRanges([actRange])
      .build(),
    SpreadsheetApp.newConditionalFormatRule()
      .whenTextContains("BAHAYA")
      .setBackground("#FEE2E2")
      .setFontColor("#991B1B")
      .setBold(true)
      .setRanges([noteRange])
      .build()
  );

  sheet.setConditionalFormatRules(rules);
}

function ensureSummarySheet_(ss, forceRewrite) {
  var summary = ss.getSheetByName("Ringkasan");
  if (!summary) {
    summary = ss.insertSheet("Ringkasan");
  }

  var needsRepair = forceRewrite === true || summary.getLastRow() === 0;
  if (!needsRepair && summary.getLastRow() >= 14) {
    var vals = summary.getRange("B2:B15").getDisplayValues();
    for (var i = 0; i < vals.length; i++) {
      var cellText = String(vals[i][0] || "");
      if (cellText.indexOf("#") === 0) {
        needsRepair = true;
        break;
      }
    }
  }

  if (needsRepair) {
    var primarySep = getFormulaSeparator_(ss);
    writeSummaryRows_(summary, primarySep);
    SpreadsheetApp.flush();

    var checkCell = String(summary.getRange("B5").getDisplayValue() || "");
    if (checkCell.indexOf("#") === 0) {
      writeSummaryRows_(summary, primarySep === ";" ? "," : ";");
      SpreadsheetApp.flush();
    }
  }
  return summary;
}

function writeSummaryRows_(summary, s) {
  summary.clear();
  var rows = [
    ["REKAP PENGUJIAN MINIATUR SMARTBEDROOM", ""],
    ["Parameter Pengamatan", "Hasil / Statistik"],
    ["Total Data Masuk", "=COUNTA('Data Sensor'!A2:A)"],
    ["Mulai Pencatatan", "=IF(COUNTA('Data Sensor'!A2:A)=0" + s + "\"-\"" + s + "IFERROR(TEXT(MIN('Data Sensor'!A2:A)" + s + "\"yyyy-mm-dd\")&\" \"&TEXT(INDEX('Data Sensor'!B2:B" + s + "1)" + s + "\"hh:mm:ss\")" + s + "INDEX('Data Sensor'!A2:A" + s + "1)&\"\"))"],
    ["Rata-rata Suhu (°C)", "=IFERROR(ROUND(AVERAGE('Data Sensor'!C2:C)" + s + "2)" + s + "\"-\")"],
    ["Suhu Minimum / Maksimum (°C)", "=IFERROR(ROUND(MIN('Data Sensor'!C2:C)" + s + "1)&\" / \"&ROUND(MAX('Data Sensor'!C2:C)" + s + "1)" + s + "\"-\")"],
    ["Rata-rata Kelembapan (% RH)", "=IFERROR(ROUND(AVERAGE('Data Sensor'!D2:D)" + s + "2)" + s + "\"-\")"],
    ["Total Transisi Gerak PIR", "=IFERROR(SUM('Data Sensor'!E2:E)" + s + "0)"],
    ["Rata-rata Kebisingan (dBA)", "=IFERROR(ROUND(AVERAGE('Data Sensor'!G2:G)" + s + "2)" + s + "\"-\")"],
    ["Rata-rata Respons Gas (ppm)", "=IFERROR(ROUND(AVERAGE('Data Sensor'!H2:H)" + s + "2)" + s + "\"-\")"],
    ["Rata-rata Indeks Prototipe", "=IFERROR(ROUND(AVERAGE('Data Sensor'!I2:I)" + s + "2)" + s + "\"-\")"],
    ["Jumlah Menit Kipas ON", "=COUNTIF('Data Sensor'!K2:K" + s + "\"ON\")"],
    ["Jumlah Indeks Tinggi (>=80)", "=COUNTIF('Data Sensor'!J2:J" + s + "\"Indeks tinggi\")"],
    ["Jumlah Indeks Sedang (60-79)", "=COUNTIF('Data Sensor'!J2:J" + s + "\"Indeks sedang\")"],
    ["Jumlah Indeks Rendah (<60)", "=COUNTIF('Data Sensor'!J2:J" + s + "\"Indeks rendah\")"]
  ];

  var totalRows = rows.length;
  var fullRange = summary.getRange(1, 1, totalRows, 2);
  fullRange.setValues(rows);

  // Title Baris 1
  summary.getRange("A1:B1")
    .merge()
    .setFontFamily("Roboto")
    .setFontSize(11)
    .setFontWeight("bold")
    .setBackground("#0F172A")
    .setFontColor("#FFFFFF")
    .setHorizontalAlignment("center")
    .setVerticalAlignment("middle");
  summary.setRowHeight(1, 40);

  // Header Kolom Baris 2
  summary.getRange("A2:B2")
    .setFontFamily("Roboto")
    .setFontSize(10)
    .setFontWeight("bold")
    .setBackground("#E2E8F0")
    .setFontColor("#0F172A")
    .setHorizontalAlignment("center")
    .setVerticalAlignment("middle");
  summary.setRowHeight(2, 30);

  // Isi Metrik Baris 3..15
  var bodyRange = summary.getRange(3, 1, totalRows - 2, 2);
  bodyRange
    .setFontFamily("Roboto")
    .setFontSize(10)
    .setVerticalAlignment("middle");

  for (var r = 3; r <= totalRows; r++) {
    summary.setRowHeight(r, 28);
    var bg = (r % 2 === 1) ? "#FFFFFF" : "#F8FAFC";
    summary.getRange(r, 1, 1, 2).setBackground(bg);
  }

  summary.getRange(3, 1, totalRows - 2, 1)
    .setHorizontalAlignment("left")
    .setFontWeight("bold")
    .setFontColor("#1E293B");
  summary.getRange(3, 2, totalRows - 2, 1)
    .setHorizontalAlignment("right")
    .setFontWeight("bold")
    .setFontColor("#0F172A");
  summary.getRange(4, 2).setHorizontalAlignment("center");
  summary.getRange(6, 2).setHorizontalAlignment("center");

  summary.getRange(5, 2).setNumberFormat("0.00");
  summary.getRange(7, 2).setNumberFormat("0.00");
  summary.getRange(9, 2, 3, 1).setNumberFormat("0.00");

  fullRange.setBorder(true, true, true, true, true, true, "#CBD5E1", SpreadsheetApp.BorderStyle.SOLID);
  summary.setColumnWidth(1, 290);
  summary.setColumnWidth(2, 220);
}
