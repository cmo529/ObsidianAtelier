#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, "..");

const SRC_DIR = path.join(ROOT, "src");
const EXAMPLES_DIR = path.join(ROOT, "examples");
const DOCS_DIR = path.join(ROOT, "docs");
const DIST_FILE = path.join(ROOT, "dist", "ObsidianAtelier.lua");

const EXPECTED_FILES = [
  ".gitignore",
  "LICENSE",
  "package.json",
  "README.md",
  "scripts/build.mjs",
  "scripts/verify.mjs",
  "src/init.lua",
  "src/core/Signal.lua",
  "src/core/Janitor.lua",
  "src/core/Environment.lua",
  "src/core/Theme.lua",
  "src/core/Icons.lua",
  "src/core/Animator.lua",
  "src/core/Creator.lua",
  "src/core/Responsive.lua",
  "src/core/ConfigManager.lua",
  "src/shell/Window.lua",
  "src/shell/Tab.lua",
  "src/shell/Section.lua",
  "src/shell/Notifications.lua",
  "src/components/Toggle.lua",
  "src/components/Slider.lua",
  "src/components/Dropdown.lua",
  "src/components/Button.lua",
  "src/components/Input.lua",
  "src/components/Keybind.lua",
  "src/components/Colorpicker.lua",
  "src/components/Display.lua",
  "docs/getting-started.md",
  "docs/api-reference.md",
  "docs/components.md",
  "docs/responsiveness-and-theming.md",
  "examples/showcase.lua",
];

const THEME_PRESETS = ["Obsidian", "Slate", "Amber", "Emerald", "Crimson"];

const COMPONENT_FACTORIES = [
  "Toggle",
  "Slider",
  "Dropdown",
  "Button",
  "Input",
  "Keybind",
  "Colorpicker",
  "Paragraph",
  "Label",
  "Divider",
];

const INIT_EXPORTS = [
  "Version",
  "Flags",
  "Theme",
  "Icons",
  "CreateWindow",
  "Notify",
  "SetTheme",
  "SetAccent",
  "CreateConfigManager",
  "DestroyAll",
];

const EXPR_IF_PREV_VALUES = new Set([
  "=",
  "(",
  "[",
  "{",
  ",",
  "return",
  "and",
  "or",
  "not",
  "elseif",
  "==",
  "~=",
  "<",
  "<=",
  ">",
  ">=",
  "+",
  "-",
  "*",
  "/",
  "//",
  "%",
  "^",
  "..",
  "#",
  "+=",
  "-=",
  "*=",
  "/=",
  "//=",
  "%=",
  "^=",
  "..=",
]);

const MULTI_OPS = [
  "...",
  "//=",
  "..=",
  "==",
  "~=",
  "<=",
  ">=",
  "//",
  "..",
  "::",
  "->",
  "+=",
  "-=",
  "*=",
  "/=",
  "%=",
  "^=",
];

const results = [];
let totalErrors = 0;

function record(category, passed, detail) {
  results.push({ category, passed, detail });
  if (!passed) totalErrors++;
}

function toPosixRel(absPath) {
  return path.relative(ROOT, absPath).split(path.sep).join("/");
}

function walkFiles(dir, extFilter = null) {
  const out = [];
  if (!fs.existsSync(dir)) return out;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      out.push(...walkFiles(full, extFilter));
    } else if (!extFilter || entry.name.endsWith(extFilter)) {
      out.push(full);
    }
  }
  return out.sort((a, b) => a.localeCompare(b));
}

function matchLongBracket(src, pos) {
  if (src[pos] !== "[") return -1;
  let i = pos + 1;
  let eqCount = 0;
  while (i < src.length && src[i] === "=") {
    eqCount++;
    i++;
  }
  if (i < src.length && src[i] === "[") return eqCount;
  return -1;
}

function lexLua(src, relPath) {
  const tokens = [];
  const errors = [];
  let i = 0;
  let line = 1;
  let col = 1;

  const advance = (count = 1) => {
    for (let k = 0; k < count; k++) {
      if (src[i] === "\n") {
        line++;
        col = 1;
      } else {
        col++;
      }
      i++;
    }
  };

  while (i < src.length) {
    const ch = src[i];

    // Whitespace
    if (ch === " " || ch === "\t" || ch === "\r" || ch === "\n" || ch === "\f" || ch === "\v") {
      advance(1);
      continue;
    }

    // Comments
    if (ch === "-" && src[i + 1] === "-") {
      const startLine = line;
      const startCol = col;
      advance(2);
      const eqCount = matchLongBracket(src, i);
      if (eqCount >= 0) {
        const closeSeq = "]" + "=".repeat(eqCount) + "]";
        advance(eqCount + 2);
        const closeIdx = src.indexOf(closeSeq, i);
        if (closeIdx === -1) {
          errors.push(`${relPath}:${startLine}:${startCol} Unterminated long comment`);
          break;
        }
        advance(closeIdx - i + closeSeq.length);
      } else {
        while (i < src.length && src[i] !== "\n") {
          advance(1);
        }
      }
      continue;
    }

    // Long string literal
    if (ch === "[") {
      const eqCount = matchLongBracket(src, i);
      if (eqCount >= 0) {
        const startLine = line;
        const startCol = col;
        const closeSeq = "]" + "=".repeat(eqCount) + "]";
        advance(eqCount + 2);
        const contentStart = i;
        const closeIdx = src.indexOf(closeSeq, i);
        if (closeIdx === -1) {
          errors.push(`${relPath}:${startLine}:${startCol} Unterminated long string`);
          break;
        }
        const value = src.slice(contentStart, closeIdx);
        advance(closeIdx - i + closeSeq.length);
        tokens.push({ type: "string", value, raw: value, line: startLine, col: startCol });
        continue;
      }
    }

    // Quoted string literal
    if (ch === '"' || ch === "'") {
      const quote = ch;
      const startLine = line;
      const startCol = col;
      advance(1);
      let value = "";
      let closed = false;
      while (i < src.length) {
        const c = src[i];
        if (c === "\\") {
          if (i + 1 >= src.length) {
            errors.push(`${relPath}:${startLine}:${startCol} Unterminated escape in string`);
            break;
          }
          const next = src[i + 1];
          if (next === "\n") {
            value += "\n";
            advance(2);
          } else if (next === "\r" && src[i + 2] === "\n") {
            value += "\n";
            advance(3);
          } else if (next === "n") {
            value += "\n";
            advance(2);
          } else if (next === "r") {
            value += "\r";
            advance(2);
          } else if (next === "t") {
            value += "\t";
            advance(2);
          } else {
            value += next;
            advance(2);
          }
          continue;
        }
        if (c === quote) {
          advance(1);
          closed = true;
          break;
        }
        if (c === "\n") {
          errors.push(`${relPath}:${startLine}:${startCol} Unterminated string literal`);
          break;
        }
        value += c;
        advance(1);
      }
      if (!closed && errors.length === 0) {
        errors.push(`${relPath}:${startLine}:${startCol} Unterminated string literal`);
      }
      tokens.push({ type: "string", value, raw: quote + value + quote, line: startLine, col: startCol });
      continue;
    }

    // Luau backtick interpolated string (scan safely including nested { ... })
    if (ch === "`") {
      const startLine = line;
      const startCol = col;
      advance(1);
      let value = "";
      let closed = false;
      let braceDepth = 0;
      while (i < src.length) {
        const c = src[i];
        if (c === "\\") {
          advance(Math.min(2, src.length - i));
          continue;
        }
        if (c === "{") {
          braceDepth++;
          advance(1);
          continue;
        }
        if (c === "}" && braceDepth > 0) {
          braceDepth--;
          advance(1);
          continue;
        }
        if (c === "`" && braceDepth === 0) {
          advance(1);
          closed = true;
          break;
        }
        value += c;
        advance(1);
      }
      if (!closed) {
        errors.push(`${relPath}:${startLine}:${startCol} Unterminated interpolated string`);
      }
      tokens.push({ type: "string", value, raw: "`" + value + "`", line: startLine, col: startCol });
      continue;
    }

    // Numbers
    if (ch >= "0" && ch <= "9") {
      const startLine = line;
      const startCol = col;
      const start = i;
      while (i < src.length && /[0-9a-fA-FxXbB._]/.test(src[i])) {
        if ((src[i] === "e" || src[i] === "E" || src[i] === "p" || src[i] === "P") && (src[i + 1] === "+" || src[i + 1] === "-")) {
          advance(2);
        } else {
          advance(1);
        }
      }
      tokens.push({ type: "number", value: src.slice(start, i), line: startLine, col: startCol });
      continue;
    }

    // Identifiers / keywords
    if (/[A-Za-z_]/.test(ch)) {
      const startLine = line;
      const startCol = col;
      const start = i;
      while (i < src.length && /[A-Za-z0-9_]/.test(src[i])) {
        advance(1);
      }
      tokens.push({ type: "ident", value: src.slice(start, i), line: startLine, col: startCol });
      continue;
    }

    // Multi-char operators
    const startLine = line;
    const startCol = col;
    let matchedOp = null;
    for (const op of MULTI_OPS) {
      if (src.startsWith(op, i)) {
        matchedOp = op;
        break;
      }
    }
    if (matchedOp) {
      advance(matchedOp.length);
      tokens.push({ type: "punct", value: matchedOp, line: startLine, col: startCol });
      continue;
    }

    // Single-char punctuation/operator
    advance(1);
    tokens.push({ type: "punct", value: ch, line: startLine, col: startCol });
  }

  return { tokens, errors };
}

function checkBalancedLua(filePath) {
  const relPath = toPosixRel(filePath);
  const src = fs.readFileSync(filePath, "utf8");
  const { tokens, errors } = lexLua(src, relPath);

  const delimStack = [];
  const blockStack = [];
  const matchingClose = { "(": ")", "{": "}", "[": "]" };
  const matchingOpen = { ")": "(", "}": "{", "]": "[" };

  let prev = null;
  for (let idx = 0; idx < tokens.length; idx++) {
    const tok = tokens[idx];

    if (tok.type === "punct") {
      if (tok.value === "(" || tok.value === "{" || tok.value === "[") {
        delimStack.push(tok);
      } else if (tok.value === ")" || tok.value === "}" || tok.value === "]") {
        const expected = matchingOpen[tok.value];
        const top = delimStack.pop();
        if (!top) {
          errors.push(`${relPath}:${tok.line}:${tok.col} Unexpected '${tok.value}' with no matching '${expected}'`);
        } else if (top.value !== expected) {
          errors.push(
            `${relPath}:${tok.line}:${tok.col} Mismatched '${tok.value}', expected '${matchingClose[top.value]}' (opened at line ${top.line}:${top.col})`
          );
        }
      }
    } else if (tok.type === "ident") {
      const isMemberName = prev && prev.type === "punct" && (prev.value === "." || prev.value === ":");
      if (!isMemberName) {
        const kw = tok.value;
        if (kw === "function") {
          blockStack.push({ type: "function", line: tok.line, col: tok.col, awaitingDo: false });
        } else if (kw === "if") {
          const isExprIf = prev && EXPR_IF_PREV_VALUES.has(prev.value);
          if (!isExprIf) {
            blockStack.push({ type: "if", line: tok.line, col: tok.col, awaitingDo: false });
          }
        } else if (kw === "for" || kw === "while") {
          blockStack.push({ type: kw, line: tok.line, col: tok.col, awaitingDo: true });
        } else if (kw === "do") {
          const top = blockStack[blockStack.length - 1];
          if (top && top.awaitingDo) {
            top.awaitingDo = false;
          } else {
            blockStack.push({ type: "do", line: tok.line, col: tok.col, awaitingDo: false });
          }
        } else if (kw === "repeat") {
          blockStack.push({ type: "repeat", line: tok.line, col: tok.col, awaitingDo: false });
        } else if (kw === "until") {
          const top = blockStack.pop();
          if (!top) {
            errors.push(`${relPath}:${tok.line}:${tok.col} Unexpected 'until' with no matching 'repeat'`);
          } else if (top.type !== "repeat") {
            errors.push(
              `${relPath}:${tok.line}:${tok.col} Mismatched 'until', expected 'end' for '${top.type}' (opened at line ${top.line}:${top.col})`
            );
          }
        } else if (kw === "end") {
          const top = blockStack.pop();
          if (!top) {
            errors.push(`${relPath}:${tok.line}:${tok.col} Unexpected 'end' with no matching block opener`);
          } else if (top.type === "repeat") {
            errors.push(
              `${relPath}:${tok.line}:${tok.col} Mismatched 'end', expected 'until' for 'repeat' (opened at line ${top.line}:${top.col})`
            );
          }
        }
      }
    }

    prev = tok;
  }

  for (const unclosed of delimStack) {
    errors.push(`${relPath}:${unclosed.line}:${unclosed.col} Unclosed '${unclosed.value}'`);
  }
  for (const unclosed of blockStack) {
    const closer = unclosed.type === "repeat" ? "until" : "end";
    errors.push(`${relPath}:${unclosed.line}:${unclosed.col} Unclosed '${unclosed.type}' (expected '${closer}')`);
  }

  return { tokens, errors };
}

function extractRequires(tokens) {
  const requires = [];
  for (let i = 0; i < tokens.length; i++) {
    const tok = tokens[i];
    if (tok.type === "ident" && tok.value === "require") {
      const prev = tokens[i - 1];
      if (prev && prev.type === "punct" && (prev.value === "." || prev.value === ":")) {
        continue;
      }
      const next = tokens[i + 1];
      if (next && next.type === "string") {
        requires.push({ id: next.value, line: tok.line });
      } else if (next && next.type === "punct" && next.value === "(") {
        const arg = tokens[i + 2];
        const close = tokens[i + 3];
        if (arg && arg.type === "string" && close && close.type === "punct" && close.value === ")") {
          requires.push({ id: arg.value, line: tok.line });
        }
      }
    }
  }
  return requires;
}

function checkExpectedFiles() {
  const missing = [];
  for (const rel of EXPECTED_FILES) {
    if (!fs.existsSync(path.join(ROOT, rel))) {
      missing.push(rel);
    }
  }
  if (missing.length > 0) {
    record("Expected Files", false, `Missing ${missing.length} file(s): ${missing.join(", ")}`);
  } else {
    record("Expected Files", true, `All ${EXPECTED_FILES.length} expected files present`);
  }
}

function checkLuaSyntaxAndDeps() {
  const srcFiles = walkFiles(SRC_DIR, ".lua");
  const exampleFiles = walkFiles(EXAMPLES_DIR, ".lua");
  const allLuaFiles = [...srcFiles, ...exampleFiles];

  const syntaxErrors = [];
  const moduleIds = new Set();
  const depGraph = new Map();
  const missingDeps = [];

  for (const f of srcFiles) {
    const id = path.relative(SRC_DIR, f).split(path.sep).join("/").replace(/\.lua$/, "");
    moduleIds.add(id);
  }

  for (const f of allLuaFiles) {
    const { tokens, errors } = checkBalancedLua(f);
    syntaxErrors.push(...errors);

    if (f.startsWith(SRC_DIR + path.sep)) {
      const id = path.relative(SRC_DIR, f).split(path.sep).join("/").replace(/\.lua$/, "");
      const reqs = extractRequires(tokens);
      const edges = [];
      for (const req of reqs) {
        const normalized = req.id.replace(/\\/g, "/").replace(/\.lua$/, "").replace(/^\.\//, "");
        if (!moduleIds.has(normalized)) {
          missingDeps.push(`${toPosixRel(f)}:${req.line} -> require("${req.id}") not found in src/`);
        } else {
          edges.push(normalized);
        }
      }
      depGraph.set(id, edges);
    }
  }

  if (syntaxErrors.length > 0) {
    record("Lua Syntax (src & examples)", false, `${syntaxErrors.length} error(s):\n  - ${syntaxErrors.join("\n  - ")}`);
  } else {
    record("Lua Syntax (src & examples)", true, `${allLuaFiles.length} file(s) balanced (${srcFiles.length} src, ${exampleFiles.length} examples)`);
  }

  if (missingDeps.length > 0) {
    record("Module Requires", false, `${missingDeps.length} unresolved require(s):\n  - ${missingDeps.join("\n  - ")}`);
  } else {
    record("Module Requires", true, `All require() calls across ${srcFiles.length} src modules resolve`);
  }

  // Cycle detection via DFS
  const visiting = new Set();
  const visited = new Set();
  const cycles = [];

  function dfs(node, stack) {
    if (visiting.has(node)) {
      const startIdx = stack.indexOf(node);
      cycles.push([...stack.slice(startIdx), node].join(" -> "));
      return;
    }
    if (visited.has(node)) return;
    visiting.add(node);
    stack.push(node);
    for (const next of depGraph.get(node) || []) {
      dfs(next, stack);
    }
    stack.pop();
    visiting.delete(node);
    visited.add(node);
  }

  for (const id of [...moduleIds].sort()) {
    dfs(id, []);
  }

  if (cycles.length > 0) {
    record("Circular Dependencies", false, `${cycles.length} cycle(s):\n  - ${cycles.join("\n  - ")}`);
  } else {
    record("Circular Dependencies", true, `0 circular dependencies across ${moduleIds.size} modules`);
  }

  return { moduleIds: [...moduleIds].sort() };
}

function checkHygiene() {
  const issues = [];
  const checkDirs = [SRC_DIR, EXAMPLES_DIR, DOCS_DIR];
  const filesToCheck = [];

  for (const dir of checkDirs) {
    filesToCheck.push(...walkFiles(dir));
  }
  for (const top of ["README.md", "LICENSE", "package.json", ".gitignore"]) {
    const p = path.join(ROOT, top);
    if (fs.existsSync(p)) filesToCheck.push(p);
  }
  if (fs.existsSync(DIST_FILE)) {
    filesToCheck.push(DIST_FILE);
  }

  const conflictRe = /^(<{7}(?: |$)|={7}$|>{7}(?: |$))/m;

  for (const f of filesToCheck) {
    const rel = toPosixRel(f);
    const content = fs.readFileSync(f, "utf8");
    if (content.trim().length === 0) {
      issues.push(`${rel}: file is empty`);
    }
    if (conflictRe.test(content)) {
      issues.push(`${rel}: contains unresolved git conflict marker`);
    }
    if (rel.endsWith(".lua") && /backdrop-filter/i.test(content)) {
      issues.push(`${rel}: contains forbidden pattern 'backdrop-filter'`);
    }
  }

  if (issues.length > 0) {
    record("Hygiene Check", false, `${issues.length} issue(s):\n  - ${issues.join("\n  - ")}`);
  } else {
    record("Hygiene Check", true, `Scanned ${filesToCheck.length} files (no empty files, conflict markers, or backdrop-filter in Lua)`);
  }

  // Check Theme presets
  const themePath = path.join(SRC_DIR, "core", "Theme.lua");
  if (fs.existsSync(themePath)) {
    const themeSrc = fs.readFileSync(themePath, "utf8");
    const missingPresets = THEME_PRESETS.filter((p) => !new RegExp(`\\b${p}\\b`).test(themeSrc));
    if (missingPresets.length > 0) {
      record("Theme Presets", false, `Missing preset(s) in src/core/Theme.lua: ${missingPresets.join(", ")}`);
    } else {
      record("Theme Presets", true, `All 5 presets found (${THEME_PRESETS.join(", ")})`);
    }
  } else {
    record("Theme Presets", false, "src/core/Theme.lua not found");
  }
}

function checkBundle(moduleIds) {
  if (!fs.existsSync(DIST_FILE)) {
    record("Dist Bundle", false, "dist/ObsidianAtelier.lua does not exist (run node scripts/build.mjs)");
    return;
  }

  const stat = fs.statSync(DIST_FILE);
  if (stat.size === 0) {
    record("Dist Bundle", false, "dist/ObsidianAtelier.lua is empty");
    return;
  }

  const content = fs.readFileSync(DIST_FILE, "utf8");
  const missingMods = moduleIds.filter((id) => {
    const dq = `["${id}"]`;
    const sq = `['${id}']`;
    return !content.includes(dq) && !content.includes(sq);
  });

  if (missingMods.length > 0) {
    record("Bundle Module Coverage", false, `Missing module ID(s) in dist/ObsidianAtelier.lua: ${missingMods.join(", ")}`);
  } else {
    record("Bundle Module Coverage", true, `All ${moduleIds.length} module IDs present in dist/ObsidianAtelier.lua (${stat.size.toLocaleString()} bytes)`);
  }

  if (!/return\s+__require\s*\(\s*["']init["']\s*\)/.test(content)) {
    record("Bundle Entrypoint", false, `dist/ObsidianAtelier.lua does not end with return __require("init")`);
  } else {
    record("Bundle Entrypoint", true, `Returns __require("init")`);
  }

  const { errors } = checkBalancedLua(DIST_FILE);
  if (errors.length > 0) {
    record("Bundle Lua Syntax", false, `${errors.length} error(s):\n  - ${errors.join("\n  - ")}`);
  } else {
    record("Bundle Lua Syntax", true, `dist/ObsidianAtelier.lua balanced (${content.split(/\r?\n/).length} lines)`);
  }
}

function checkApiSmoke() {
  const checkMethods = (relPath, expectedMethods, label) => {
    const full = path.join(ROOT, relPath);
    if (!fs.existsSync(full)) {
      record(label, false, `${relPath} not found`);
      return;
    }
    const src = fs.readFileSync(full, "utf8");
    const missing = expectedMethods.filter((name) => {
      const re = new RegExp(`(?:function\\s+[A-Za-z0-9_]+[.:]${name}\\b|\\b${name}\\s*=|function\\s+${name}\\b)`);
      return !re.test(src);
    });
    if (missing.length > 0) {
      record(label, false, `Missing in ${relPath}: ${missing.join(", ")}`);
    } else {
      record(label, true, `All ${expectedMethods.length} expected symbols wired in ${relPath}`);
    }
  };

  checkMethods("src/shell/Section.lua", COMPONENT_FACTORIES, "Section Factories");
  checkMethods("src/shell/Tab.lua", [...COMPONENT_FACTORIES, "Section"], "Tab Factories");
  checkMethods("src/init.lua", INIT_EXPORTS, "init.lua Exports");
}

function printSummary() {
  const colWidth = 28;
  const line = "-".repeat(78);
  console.log(`\nObsidian Atelier Verification Summary`);
  console.log(line);
  console.log(`${"STATUS".padEnd(8)} ${"CHECK".padEnd(colWidth)} DETAIL`);
  console.log(line);
  for (const r of results) {
    const badge = r.passed ? "[PASS]" : "[FAIL]";
    console.log(`${badge.padEnd(8)} ${r.category.padEnd(colWidth)} ${r.detail}`);
  }
  console.log(line);
  const passedCount = results.filter((r) => r.passed).length;
  console.log(`Result: ${passedCount}/${results.length} checks passed, ${totalErrors} error(s).\n`);
}

checkExpectedFiles();
const { moduleIds } = checkLuaSyntaxAndDeps();
checkHygiene();
checkBundle(moduleIds);
checkApiSmoke();
printSummary();

process.exit(totalErrors > 0 ? 1 : 0);
