.pragma library

/*
 * Pure helpers shared by the ported Go modules.
 *
 * The original Go code lives in ~/Projects/Active/go-waybar and is reproduced
 * here as plain JavaScript so Quickshell can render the same text without
 * spawning the waybar-modules binary.
 */

function repeat(str, count) {
  var out = "";
  for (var i = 0; i < count; i++) out += str;
  return out;
}

// Go's utf8.RuneCountInString: Nerd Font glyphs outside the BMP are surrogate
// pairs in JS strings, so count code points rather than UTF-16 units.
function runeCount(str) {
  var n = 0;
  for (var i = 0; i < str.length; i++) {
    var c = str.charCodeAt(i);
    if (c >= 0xd800 && c <= 0xdbff && i + 1 < str.length) {
      var d = str.charCodeAt(i + 1);
      if (d >= 0xdc00 && d <= 0xdfff) i++;
    }
    n++;
  }
  return n;
}

function truncate(str, max) {
  if (runeCount(str) <= max) return str;
  var out = "";
  var n = 0;
  for (var i = 0; i < str.length && n < max; i++) {
    var c = str.charCodeAt(i);
    if (c >= 0xd800 && c <= 0xdbff && i + 1 < str.length) {
      var d = str.charCodeAt(i + 1);
      if (d >= 0xdc00 && d <= 0xdfff) {
        out += str.charAt(i) + str.charAt(i + 1);
        i++;
        n++;
        continue;
      }
    }
    out += str.charAt(i);
    n++;
  }
  return out;
}

// Port of utils/ui/table.go DrawTable.
function drawTable(title, content) {
  if (!content || content.length === 0) return "";

  var maxW = runeCount(title) + 4;
  for (var i = 0; i < content.length; i++) {
    var len = runeCount(content[i]);
    if (len > maxW) maxW = len;
  }
  maxW += 2;

  var titleLen = runeCount(title);
  var side = Math.floor((maxW - titleLen - 2) / 2);
  if (side < 1) side = 1;
  var right = maxW - side - titleLen - 2;

  var out = "╭" + repeat("─", side) + " " + title + " " + repeat("─", right) + "╮\n";
  for (var j = 0; j < content.length; j++) {
    var padding = maxW - runeCount(content[j]);
    out += "│ " + content[j] + repeat(" ", padding - 1) + "│\n";
  }
  out += "╰" + repeat("─", maxW) + "╯";
  return out;
}

function contains(str, needle) {
  return str.indexOf(needle) >= 0;
}

function firstField(line) {
  var fields = line.trim().split(/\s+/);
  return fields.length > 0 && fields[0] !== "" ? fields[0] : "";
}

function packageLines(text) {
  var out = [];
  var lines = text.trim().split("\n");
  for (var i = 0; i < lines.length; i++) {
    var name = firstField(lines[i]);
    if (name !== "") out.push(name);
  }
  return out;
}

/* ------------------------------------------------------------------------- *
 * Weather — port of modules/weather/weather.go (wttr.in, ?0qnT format)
 * ------------------------------------------------------------------------- */

function weatherIcon(desc) {
  var d = desc.trim().toLowerCase();
  if (contains(d, "thunder") || contains(d, "lightning")) return "";
  if (contains(d, "drizzle") || (contains(d, "rain") && contains(d, "light"))) return "";
  if (contains(d, "rain") && contains(d, "heavy")) return "";
  if (contains(d, "rain") || contains(d, "shower")) return "󰼳";
  if (contains(d, "snow") || contains(d, "sleet") || contains(d, "blizzard")) return "󰙿";
  if (contains(d, "fog") || contains(d, "mist") || contains(d, "haze")) return "󰖑";
  if (contains(d, "cloudy") && contains(d, "partly")) return "";
  if (contains(d, "cloudy") || contains(d, "overcast")) return "";
  if (contains(d, "clear") && (contains(d, "night") || contains(d, "evening"))) return "";
  if (contains(d, "clear") || contains(d, "sunny")) return "";
  return "󰖐";
}

function dataIcon(content) {
  if (contains(content, "°C") || contains(content, "°F")) return "";
  if (contains(content, "km/h") || contains(content, "mph") || contains(content, "m/s")) return "󰖝";
  if (contains(content, "km") && !contains(content, "km/h")) return "󰈈";
  if (contains(content, "mm") || contains(content, "inch")) return "󰖗";
  if (contains(content, "%") || contains(content, "humidity")) return "";
  if (contains(content, "hPa") || contains(content, "mbar") || contains(content, "pressure")) return "󰅟";
  return "";
}

function weatherTooltip(lines) {
  var city = "";
  var details = [];
  for (var i = 0; i < lines.length; i++) {
    if (i === 0) {
      city = " " + lines[i].trim();
      continue;
    }
    if (runeCount(lines[i]) <= 16) continue;
    var content = lines[i].slice(16).trim();
    if (content === "" || content === "km" || content === "mm") continue;
    details.push(dataIcon(content) + " " + content);
  }
  return details.length === 0 ? city : drawTable(city, details);
}

function parseWeather(body) {
  var lines = body.split("\n");
  if (lines.length < 4) return null;

  var desc = lines[2].slice(15).trim();
  var icon = weatherIcon(desc);

  var fields = lines[3].slice(15).trim().split(/\s+/);
  var temp = "";
  var unit = "";
  if (fields.length >= 2) {
    temp = fields[0];
    unit = fields[1];
  } else if (fields.length === 1) {
    temp = fields[0];
    unit = "°C";
  } else {
    return null;
  }

  return {
    text: icon + "  " + temp + unit,
    alt: temp + unit,
    tooltip: weatherTooltip(lines)
  };
}

/* ------------------------------------------------------------------------- *
 * Countdown — port of modules/countdown/countdown.go
 * ------------------------------------------------------------------------- */

function splitDuration(seconds) {
  var negative = seconds < 0;
  var total = Math.round(Math.abs(seconds));
  return {
    weeks: Math.floor(total / 604800),
    days: Math.floor((total % 604800) / 86400),
    hours: Math.floor((total % 86400) / 3600),
    minutes: Math.floor((total % 3600) / 60),
    seconds: total % 60,
    negative: negative,
    totalSeconds: total
  };
}

function plural(singular, n) {
  return n === 1 ? singular : singular + "s";
}

function pad2(n) {
  return n < 10 ? "0" + n : "" + n;
}

function totalString(ts, divisor, decimals) {
  var value = ts.totalSeconds / divisor;
  if (decimals === 0) return "" + Math.round(value);
  return value.toFixed(decimals);
}

function applyFormat(format, ts) {
  if (!format) format = "{d}d {H}h {M}m {S}s";
  var out = "";
  var i = 0;
  while (i < format.length) {
    if (format.charAt(i) === "{") {
      if (format.charAt(i + 1) === "{") {
        out += "{";
        i += 2;
        continue;
      }
      var end = format.indexOf("}", i + 1);
      if (end < 0) {
        out += format.charAt(i);
        i++;
        continue;
      }
      var token = format.slice(i + 1, end);
      var value = null;
      switch (token) {
        case "w": value = "" + ts.weeks; break;
        case "ww": value = pad2(ts.weeks); break;
        case "d": value = "" + ts.days; break;
        case "dd": value = pad2(ts.days); break;
        case "H": value = "" + ts.hours; break;
        case "HH": value = pad2(ts.hours); break;
        case "M": value = "" + ts.minutes; break;
        case "MM": value = pad2(ts.minutes); break;
        case "S": value = "" + ts.seconds; break;
        case "SS": value = pad2(ts.seconds); break;
        case "total-d": value = totalString(ts, 86400, 1); break;
        case "total-h": value = totalString(ts, 3600, 1); break;
        case "total-m": value = totalString(ts, 60, 0); break;
        case "total-s": value = totalString(ts, 1, 0); break;
        case "label-w": value = "week"; break;
        case "label-d": value = "day"; break;
        case "label-h": value = "hour"; break;
        case "label-m": value = "minute"; break;
        case "label-s": value = "second"; break;
        case "label-ws": value = plural("week", ts.weeks); break;
        case "label-ds": value = plural("day", ts.days); break;
        case "label-hs": value = plural("hour", ts.hours); break;
        case "label-ms": value = plural("minute", ts.minutes); break;
        case "label-ss": value = plural("second", ts.seconds); break;
        case "status":
          value = ts.negative ? "overdue" : (ts.totalSeconds === 0 ? "done" : "active");
          break;
        default: value = "{" + token + "}";
      }
      out += value;
      i = end + 1;
    } else if (format.charAt(i) === "}" && format.charAt(i + 1) === "}") {
      out += "}";
      i += 2;
    } else {
      out += format.charAt(i);
      i++;
    }
  }
  return out;
}

var presets = {
  "compact": "{dd}:{HH}:{MM}:{SS}",
  "default": "{d}d {H}h {M}m {S}s",
  "long": "{w} {label-ws}, {d} {label-ds}, {H} {label-hs}, {M} {label-ms}",
  "clock": "{HH}:{MM}:{SS}",
  "days-hrs": "{d}d {H}h",
  "weeks": "{w}w {d}d",
  "total-hr": "{total-h}h",
  "total-d": "{total-d}d"
};

function resolveFormat(format) {
  return presets[format] || format || presets["default"];
}

function formatTargetDate(date) {
  var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
  return days[date.getDay()] + " " + date.getFullYear() + "-" +
    pad2(date.getMonth() + 1) + "-" + pad2(date.getDate()) + " " +
    pad2(date.getHours()) + ":" + pad2(date.getMinutes()) + ":" +
    pad2(date.getSeconds());
}

function countdownTooltip(ts, target, label) {
  var rows = [];
  if (label) rows.push("\uF015B " + label);
  if (ts.negative) {
    rows.push("⚠ Overdue");
    return drawTable("\uF00F0 Countdown", rows);
  }
  var parts = [];
  function add(n, icon, word) {
    if (n > 0) parts.push(icon + " " + n + " " + plural(word, n));
  }
  add(ts.weeks, "\uF0035", "week");
  add(ts.days, "\uF07DF", "day");
  add(ts.hours, "\uF0954", "hour");
  add(ts.minutes, "\uF02DA", "minute");
  add(ts.seconds, "\uF06EF", "second");
  if (parts.length === 0) parts.push("\uF0134 Done!");
  rows = rows.concat(parts);
  rows.push("");
  rows.push("\uF0150 " + formatTargetDate(target));
  return drawTable("\uF00F0 Countdown", rows);
}

function parseDuration(text) {
  var total = 0;
  var num = "";
  var i = 0;
  while (i < text.length) {
    var ch = text.charAt(i);
    if ((ch >= "0" && ch <= "9") || ch === ".") {
      num += ch;
      i++;
      continue;
    }
    if (num === "") return null;
    if (ch === "w") {
      total += parseFloat(num) * 604800;
      num = "";
    } else if (ch === "d") {
      total += parseFloat(num) * 86400;
      num = "";
    } else {
      var part = num + ch;
      var j = i + 1;
      while (j < text.length && text.charAt(j) >= "a" && text.charAt(j) <= "z") {
        part += text.charAt(j);
        j++;
      }
      var multiplier = 1;
      if (contains(part, "ms")) multiplier = 0.001;
      else if (contains(part, "s")) multiplier = 1;
      else if (contains(part, "m")) multiplier = 60;
      else if (contains(part, "h")) multiplier = 3600;
      else return null;
      total += parseFloat(num) * multiplier;
      num = "";
      i = j - 1;
    }
    i++;
  }
  return num === "" ? total : null;
}

var weekdays = {
  "sunday": 0, "sun": 0,
  "monday": 1, "mon": 1,
  "tuesday": 2, "tue": 2, "tues": 2,
  "wednesday": 3, "wed": 3,
  "thursday": 4, "thu": 4, "thur": 4,
  "friday": 5, "fri": 5,
  "saturday": 6, "sat": 6
};

function wallToFixedOffset(year, month, day, hour, minute, second, now) {
  // Go's time.Parse uses the current zone offset for a date with no explicit
  // offset, so a summer target keeps winter's offset. Date.UTC + the current
  // offset reproduces that instead of applying DST to the target.
  return Date.UTC(year, month - 1, day, hour, minute, second) -
    now.getTimezoneOffset() * 60000;
}

function nextWeekday(target, hour, minute, now) {
  var wall = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  var diff = (target - wall.getDay() + 7) % 7;
  var date = wallToFixedOffset(wall.getFullYear(), wall.getMonth() + 1,
    wall.getDate() + diff, hour, minute, 0, now);
  if (diff === 0 && date <= now.getTime()) date += 7 * 86400000;
  return new Date(date);
}

function parseTarget(text, now) {
  if (!text) return null;
  if (text.charAt(0) === "+") {
    var seconds = parseDuration(text.slice(1));
    return seconds === null ? null : new Date(now.getTime() + seconds * 1000);
  }

  var m = text.match(/^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?)?$/);
  if (m) {
    return new Date(wallToFixedOffset(parseInt(m[1]), parseInt(m[2]), parseInt(m[3]),
      parseInt(m[4] || "0"), parseInt(m[5] || "0"), parseInt(m[6] || "0"), now));
  }

  var parts = text.trim().split(/\s+/);
  var wd = weekdays[parts[0].toLowerCase()];
  if (wd !== undefined) {
    var hour = 0;
    var minute = 0;
    if (parts.length > 1) {
      var hm = parts[1].match(/^(\d{1,2}):(\d{2})$/);
      if (hm) {
        hour = parseInt(hm[1]);
        minute = parseInt(hm[2]);
      }
    }
    return nextWeekday(wd, hour, minute, now);
  }
  return null;
}

/* ------------------------------------------------------------------------- *
 * Calendar tooltip — a compact three-month view of the clock.jsonc calendar
 * ------------------------------------------------------------------------- */

var monthNames = ["January", "February", "March", "April", "May", "June",
  "July", "August", "September", "October", "November", "December"];

function padLeft(str, width, ch) {
  while (str.length < width) str = ch + str;
  return str;
}

function monthGrid(year, month, today) {
  var first = new Date(year, month, 1);
  // Monday-first weekday index, matching the waybar calendar.
  var offset = (first.getDay() + 6) % 7;
  var days = new Date(year, month + 1, 0).getDate();

  var lines = [padLeft(monthNames[month], 20, " ")];
  lines.push(" Mo Tu We Th Fr Sa Su");
  var row = repeat("   ", offset);
  for (var day = 1; day <= days; day++) {
    var mark = (today && today.getFullYear() === year && today.getMonth() === month &&
      today.getDate() === day) ? "*" : " ";
    row += pad2(day) + mark;
    if ((offset + day) % 7 === 0) {
      lines.push(row);
      row = "";
    }
  }
  if (row !== "") lines.push(row);
  return lines;
}

function calendarText(date) {
  var blocks = [];
  for (var i = -1; i <= 1; i++) {
    var d = new Date(date.getFullYear(), date.getMonth() + i, 1);
    blocks.push(monthGrid(d.getFullYear(), d.getMonth(), date));
  }
  var height = 0;
  for (var b = 0; b < blocks.length; b++) height = Math.max(height, blocks[b].length);
  var out = "";
  for (var line = 0; line < height; line++) {
    var row = "";
    for (var k = 0; k < blocks.length; k++) {
      row += (k === 0 ? "" : "  ") + (blocks[k][line] || repeat(" ", 20));
    }
    out += (line === 0 ? "" : "\n") + row;
  }
  return out;
}

// ── Shared helpers added with the glass bar ───────────────────────────────


/* "3h 12m", "12m", "45s" — for battery time-to-empty and media duration. */
function humanDuration(seconds) {
  var s = Math.max(0, Math.floor(seconds || 0));
  if (s >= 3600) return Math.floor(s / 3600) + "h " + pad2(Math.floor((s % 3600) / 60)) + "m";
  if (s >= 60) return Math.floor(s / 60) + "m";
  return s + "s";
}

/* "0:07", "1:23:45" — media position/length. */
function clockDuration(seconds) {
  var s = Math.max(0, Math.floor(seconds || 0));
  var h = Math.floor(s / 3600);
  var m = Math.floor((s % 3600) / 60);
  var sec = s % 60;
  return h > 0 ? h + ":" + pad2(m) + ":" + pad2(sec) : m + ":" + pad2(sec);
}

function bytesRate(bytesPerSecond) {
  var b = Math.max(0, bytesPerSecond || 0);
  if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s";
  if (b >= 1024) return (b / 1024).toFixed(0) + " KB/s";
  return Math.round(b) + " B/s";
}

/* Wi-Fi signal 0..100 -> Nerd Font bars. */
function wifiIcon(strength) {
  var s = strength || 0;
  if (s >= 75) return "󰤨";
  if (s >= 50) return "󰤥";
  if (s >= 25) return "󰤢";
  return "󰤟";
}

function batteryIcon(percent, charging) {
  if (charging) return percent >= 90 ? "󰂅" : percent >= 60 ? "󰂋" : percent >= 30 ? "󰂆" : "󰢟";
  if (percent >= 90) return "󰁹";
  if (percent >= 70) return "󰂁";
  if (percent >= 50) return "󰁾";
  if (percent >= 30) return "󰁻";
  if (percent >= 10) return "󰁺";
  return "󰂎";
}

/* ------------------------------------------------------------------------- *
 * Launcher calculator — a small recursive-descent evaluator
 *
 * Supports + - * / % ^, parentheses, unary signs, the constants pi/e/tau and
 * a handful of single-argument functions (sqrt, sin, log, …). It is not eval():
 * only the grammar below is accepted, so a stray app name never executes.
 * ------------------------------------------------------------------------- */

var mathFunctions = {
  sqrt: Math.sqrt, cbrt: Math.cbrt, abs: Math.abs,
  sin: Math.sin, cos: Math.cos, tan: Math.tan,
  asin: Math.asin, acos: Math.acos, atan: Math.atan,
  log: Math.log10, ln: Math.log, exp: Math.exp,
  round: Math.round, floor: Math.floor, ceil: Math.ceil,
  sign: Math.sign
};

var mathConstants = { pi: Math.PI, e: Math.E, tau: Math.PI * 2 };

function normalizeMathExpression(text) {
  return String(text)
    .replace(/[×·]/g, "*")
    .replace(/÷/g, "/")
    .replace(/[−–—]/g, "-")
    .replace(/(\d),(\d)/g, "$1.$2")
    .replace(/\s+/g, "");
}

function looksLikeMath(src) {
  if (!src) return false;
  // A bare date is a date, not subtraction.
  if (/^\d{4}-\d{1,2}-\d{1,2}$/.test(src)) return false;
  if (/^(pi|e|tau)$/.test(src)) return true;
  if (/^[a-z]+\(/.test(src)) return true;
  // Implicit multiplication with a constant or function: 2pi, 2sqrt(9).
  if (/^[0-9.]+(pi|e|tau)(?![a-z])/.test(src)) return true;
  if (/^[0-9.]+[a-z]+\(/.test(src)) return true;
  if (/^(pi|e|tau)(?![a-z])/.test(src) && /[+\-*/^%()]/.test(src)) return true;
  if (!/^[0-9.(+\-]/.test(src)) return false;
  return /[+\-*/^%()]/.test(src);
}

function tokenizeMath(src) {
  var tokens = [];
  var i = 0;
  while (i < src.length) {
    var ch = src.charAt(i);
    if ((ch >= "0" && ch <= "9") || ch === ".") {
      var start = i;
      var dots = 0;
      while (i < src.length) {
        var c = src.charAt(i);
        if (c === ".") {
          dots++;
          i++;
        } else if (c >= "0" && c <= "9") {
          i++;
        } else {
          break;
        }
      }
      if (dots > 1) throw new Error("bad number");
      var num = src.slice(start, i);
      if (num === ".") throw new Error("bad number");
      tokens.push({ type: "num", value: parseFloat(num) });
      continue;
    }
    if ((ch >= "a" && ch <= "z") || (ch >= "A" && ch <= "Z") || ch === "_") {
      var wordStart = i;
      while (i < src.length) {
        var wc = src.charAt(i);
        if ((wc >= "a" && wc <= "z") || (wc >= "A" && wc <= "Z") ||
            (wc >= "0" && wc <= "9") || wc === "_") {
          i++;
        } else {
          break;
        }
      }
      tokens.push({ type: "id", value: src.slice(wordStart, i).toLowerCase() });
      continue;
    }
    if ("+-*/^%(),".indexOf(ch) >= 0) {
      tokens.push({ type: ch });
      i++;
      continue;
    }
    throw new Error("unexpected character");
  }

  // Implicit multiplication: 2pi, 2(3+4), (1+2)(3+4).
  var out = [];
  for (var j = 0; j < tokens.length; j++) {
    var prev = out.length > 0 ? out[out.length - 1] : null;
    var cur = tokens[j];
    if (prev && (prev.type === "num" || prev.type === ")") &&
        (cur.type === "num" || cur.type === "id" || cur.type === "(")) {
      out.push({ type: "*" });
    }
    out.push(cur);
  }
  return out;
}

function parseMathTokens(tokens) {
  var pos = 0;

  function peek() { return tokens[pos]; }
  function eat(type) {
    var token = tokens[pos];
    if (!token || token.type !== type) throw new Error("expected " + type);
    pos++;
    return token;
  }

  function parseExpression() {
    var value = parseTerm();
    while (peek() && (peek().type === "+" || peek().type === "-")) {
      var op = tokens[pos++].type;
      var rhs = parseTerm();
      value = op === "+" ? value + rhs : value - rhs;
    }
    return value;
  }

  function parseTerm() {
    var value = parseUnary();
    while (peek() && (peek().type === "*" || peek().type === "/" ||
                      peek().type === "%")) {
      // `15%` is a percentage, `15%4` is a remainder. Treat % as modulo only
      // when something that can start an operand follows it.
      if (peek().type === "%") {
        var next = tokens[pos + 1];
        if (!next || (next.type !== "num" && next.type !== "id" &&
                      next.type !== "(")) {
          pos++;
          value /= 100;
          continue;
        }
      }
      var op = tokens[pos++].type;
      var rhs = parseUnary();
      if (op === "*") value *= rhs;
      else if (op === "/") value /= rhs;
      else value %= rhs;
    }
    return value;
  }

  function parseUnary() {
    if (peek() && (peek().type === "+" || peek().type === "-")) {
      var op = tokens[pos++].type;
      var value = parseUnary();
      return op === "-" ? -value : value;
    }
    return parsePower();
  }

  function parsePower() {
    var base = parsePrimary();
    if (peek() && peek().type === "^") {
      pos++;
      return Math.pow(base, parseUnary());
    }
    return base;
  }

  function parsePrimary() {
    var token = peek();
    if (!token) throw new Error("unexpected end");
    if (token.type === "num") {
      pos++;
      return token.value;
    }
    if (token.type === "(") {
      pos++;
      var value = parseExpression();
      eat(")");
      return value;
    }
    if (token.type === "id") {
      pos++;
      var name = token.value;
      if (mathConstants.hasOwnProperty(name)) return mathConstants[name];
      if (mathFunctions.hasOwnProperty(name)) {
        eat("(");
        var arg = parseExpression();
        eat(")");
        return mathFunctions[name](arg);
      }
      throw new Error("unknown name");
    }
    throw new Error("unexpected token");
  }

  var result = parseExpression();
  if (pos !== tokens.length) throw new Error("trailing tokens");
  return result;
}

function formatMathNumber(value) {
  var abs = Math.abs(value);
  if (abs !== 0 && (abs >= 1e12 || abs < 1e-6)) {
    return value.toExponential(6).replace(/\.?0+e/, "e");
  }
  return String(parseFloat(value.toPrecision(12)));
}

function evaluateExpression(text) {
  var raw = String(text || "").trim();
  if (raw === "") return null;

  var explicit = false;
  if (raw.charAt(0) === "=") {
    explicit = true;
    raw = raw.slice(1).trim();
  } else if (/^calc\b/i.test(raw)) {
    explicit = true;
    raw = raw.replace(/^calc\b/i, "").trim();
  }

  if (raw === "") {
    return explicit ? { ok: false, explicit: true, error: "Type an expression" } : null;
  }

  var src = normalizeMathExpression(raw);
  if (!explicit && !looksLikeMath(src)) return null;

  try {
    var tokens = tokenizeMath(src);
    if (tokens.length === 0) throw new Error("empty");
    var value = parseMathTokens(tokens);
    if (typeof value !== "number" || !isFinite(value)) throw new Error("not finite");
    return {
      ok: true,
      explicit: explicit,
      value: value,
      text: formatMathNumber(value),
      expression: raw
    };
  } catch (e) {
    return explicit ? { ok: false, explicit: true, error: "Invalid expression" } : null;
  }
}

/* ------------------------------------------------------------------------- *
 * Launcher extensions — web prefixes, modes, emoji and generic scoring
 * ------------------------------------------------------------------------- */

var launcherWebProviders = [
  { prefixes: ["g", "google"], label: "Google", base: "https://www.google.com/search?q=" },
  { prefixes: ["gh", "github"], label: "GitHub", base: "https://github.com/search?q=" },
  { prefixes: ["yt", "youtube"], label: "YouTube", base: "https://www.youtube.com/results?search_query=" },
  { prefixes: ["wiki", "wikipedia"], label: "Wikipedia", base: "https://en.wikipedia.org/wiki/Special:Search?search=" },
  { prefixes: ["maps", "map"], label: "OpenStreetMap", base: "https://www.openstreetmap.org/search?query=" },
  { prefixes: ["ddg", "duckduckgo"], label: "DuckDuckGo", base: "https://duckduckgo.com/?q=" }
];

function parseLauncherWebQuery(text) {
  var q = String(text || "").trim();
  var space = q.indexOf(" ");
  if (space < 0) return null;
  var prefix = q.slice(0, space).toLowerCase();
  var term = q.slice(space + 1).trim();
  if (!term) return null;
  for (var i = 0; i < launcherWebProviders.length; i++) {
    var provider = launcherWebProviders[i];
    if (provider.prefixes.indexOf(prefix) >= 0) {
      return {
        label: provider.label,
        term: term,
        url: provider.base + encodeURIComponent(term)
      };
    }
  }
  return null;
}

function launcherWebSearchUrl(term) {
  return "https://www.google.com/search?q=" + encodeURIComponent(String(term || "").trim());
}

function launcherDomainUrl(text) {
  var q = String(text || "").trim();
  if (!q || /\s/.test(q)) return "";
  if (q.indexOf("http://") === 0 || q.indexOf("https://") === 0) return q;
  var domain = /^(localhost|[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)+)(:\d+)?(?:\/\S*)?$/i;
  if (!domain.test(q)) return "";
  var host = q.split("/")[0].split(":")[0];
  var labels = host.split(".");
  // A local dev server is http, not https (https://localhost:5173 fails).
  // Check loopback first: it would fail the TLD-length rule below.
  if (host === "localhost" || host === "127.0.0.1" || host === "::1")
    return "http://" + q;
  if (labels[labels.length - 1].length < 2) return "";
  return "https://" + q;
}

// Extension modes keep the ordinary app search untouched while giving the
// slower/file-backed sources a predictable invocation.
function parseLauncherMode(text) {
  var q = String(text || "").trim();
  var lower = q.toLowerCase();
  if (lower === "clip" || lower === "clipboard") return { mode: "clipboard", term: "" };
  if (lower.indexOf("clipboard ") === 0) return { mode: "clipboard", term: q.slice(10).trim() };
  if (lower.indexOf("clip ") === 0) return { mode: "clipboard", term: q.slice(5).trim() };
  if (q.indexOf("~/") === 0 && q.length > 2) return { mode: "file", term: q.slice(2) };
  if (lower.indexOf("f ") === 0) return { mode: "file", term: q.slice(2).trim() };
  return { mode: "normal", term: q };
}

// Shared title/alias scoring for windows, commands and emoji. Higher is
// better and -1 means at least one query token matched nothing.
function scoreLauncherText(title, fields, query) {
  var q = String(query || "").trim().toLowerCase();
  if (!q) return 0;
  var t = String(title || "").toLowerCase();
  var all = (t + " " + String(fields || "")).toLowerCase();
  var tokens = q.split(/\s+/);
  for (var i = 0; i < tokens.length; i++) {
    if (tokens[i] !== "" && all.indexOf(tokens[i]) < 0) return -1;
  }
  if (t === q) return 1000;
  if (t.indexOf(q) === 0) return 850 - Math.min(50, t.length);
  var idx = t.indexOf(q);
  if (idx >= 0) return 650 - Math.min(100, idx);
  if (all.indexOf(q) >= 0) return 500;
  return 300;
}

var launcherEmojis = [
  { glyph: "🚀", name: "Rocket", keywords: "rocket ship launch space" },
  { glyph: "🔥", name: "Fire", keywords: "fire flame hot lit" },
  { glyph: "⭐", name: "Star", keywords: "star favorite favourite" },
  { glyph: "❤️", name: "Heart", keywords: "heart love like" },
  { glyph: "😀", name: "Smile", keywords: "smile happy face joy grin" },
  { glyph: "😂", name: "Joy", keywords: "joy laugh tears lol crying" },
  { glyph: "👍", name: "Thumbs up", keywords: "thumbs up yes ok agree good" },
  { glyph: "👎", name: "Thumbs down", keywords: "thumbs down no bad disagree" },
  { glyph: "🎉", name: "Party", keywords: "party celebration tada confetti" },
  { glyph: "💡", name: "Light bulb", keywords: "light bulb idea bright lamp" },
  { glyph: "✅", name: "Check", keywords: "check done ok yes tick correct" },
  { glyph: "❌", name: "Cross", keywords: "cross error no close delete" },
  { glyph: "⚠️", name: "Warning", keywords: "warning alert caution" },
  { glyph: "🔒", name: "Lock", keywords: "lock locked secure private padlock" },
  { glyph: "🔑", name: "Key", keywords: "key password access unlock" },
  { glyph: "📌", name: "Pin", keywords: "pin pinned bookmark pushpin" },
  { glyph: "🔍", name: "Search", keywords: "search magnify find zoom" },
  { glyph: "📅", name: "Calendar", keywords: "calendar date schedule event" },
  { glyph: "⏰", name: "Alarm clock", keywords: "alarm clock time alert" },
  { glyph: "💻", name: "Computer", keywords: "computer laptop code terminal device" },
  { glyph: "🌙", name: "Moon", keywords: "moon night sleep dark crescent" },
  { glyph: "☀️", name: "Sun", keywords: "sun sunny weather light bright" },
  { glyph: "🌧️", name: "Rain", keywords: "rain weather cloudy storm" },
  { glyph: "🎵", name: "Music", keywords: "music note song audio melody" },
  { glyph: "📷", name: "Camera", keywords: "camera photo picture snapshot" },
  { glyph: "📁", name: "Folder", keywords: "folder file directory open" },
  { glyph: "📄", name: "Document", keywords: "document file page paper" },
  { glyph: "🔗", name: "Link", keywords: "link chain url connection" },
  { glyph: "✓", name: "Check mark", keywords: "check mark tick symbol" },
  { glyph: "★", name: "Star symbol", keywords: "star symbol favourite" },
  { glyph: "→", name: "Arrow", keywords: "arrow right direction symbol" },
  { glyph: "♥", name: "Heart symbol", keywords: "heart symbol love" },
  { glyph: "⚡", name: "Lightning", keywords: "lightning bolt energy fast" },
  { glyph: "⌘", name: "Command", keywords: "command symbol meta key" }
];

function launcherEmojiMatches(query) {
  var q = String(query || "").trim().toLowerCase();
  if (!q) return [];
  var out = [];
  for (var i = 0; i < launcherEmojis.length && out.length < 6; i++) {
    var item = launcherEmojis[i];
    var score = scoreLauncherText(item.name, item.glyph + " " + item.keywords, q);
    if (score < 0) continue;
    // Symbols are useful at the bottom of the list; do not let a two-letter
    // prefix beat a real application whose name starts the same way.
    var capped = (q === item.glyph.toLowerCase() || q === item.name.toLowerCase())
      ? 700 : Math.min(score, 420);
    out.push({
      glyph: item.glyph,
      name: item.name,
      keywords: item.keywords,
      valueText: item.glyph,
      score: capped
    });
  }
  out.sort(function(a, b) { return b.score - a.score; });
  return out;
}

function launcherFileIcon(path) {
  var lower = String(path || "").toLowerCase();
  var dot = lower.lastIndexOf(".");
  var ext = dot >= 0 ? lower.slice(dot + 1) : "";
  if (["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "ico", "avif"].indexOf(ext) >= 0)
    return "image-x-generic";
  if (ext === "pdf") return "application-pdf";
  if (["mp3", "wav", "flac", "ogg", "opus", "m4a"].indexOf(ext) >= 0) return "audio-x-generic";
  if (["mp4", "mkv", "webm", "avi", "mov"].indexOf(ext) >= 0) return "video-x-generic";
  if (["zip", "tar", "gz", "xz", "bz2", "7z", "rar"].indexOf(ext) >= 0) return "package-x-generic";
  return "text-x-generic";
}
