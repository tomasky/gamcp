"use strict";

// Unit tests for the launcher's platform mapping and URL construction. Run
// with `node --test` from this directory.

const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const http = require("node:http");
const os = require("node:os");
const path = require("node:path");

const lib = require("./lib.js");

test("maps every supported Node platform-arch to a release target", () => {
  assert.equal(lib.TARGETS["linux-x64"], "linux-x86_64");
  assert.equal(lib.TARGETS["linux-arm64"], "linux-aarch64");
  assert.equal(lib.TARGETS["darwin-arm64"], "darwin-aarch64");
  assert.equal(Object.keys(lib.TARGETS).length, 3);
});

test("resolves the repository slug from package.json", () => {
  assert.equal(lib.repoSlug(), "tomasky/gamcp");
});

test("falls back from the pinned version to latest", () => {
  const urls = lib.downloadUrls("linux-x86_64");
  assert.equal(urls.length, 2);
  assert.match(
    urls[0],
    /^https:\/\/github\.com\/tomasky\/gamcp\/releases\/download\/v\d+\.\d+\.\d+\/gamcp-linux-x86_64$/
  );
  assert.equal(
    urls[1],
    "https://github.com/tomasky/gamcp/releases/latest/download/gamcp-linux-x86_64"
  );
});

test("GAMCP_DOWNLOAD_BASE replaces both default URLs", () => {
  const saved = process.env.GAMCP_DOWNLOAD_BASE;
  process.env.GAMCP_DOWNLOAD_BASE = "https://mirror.example.com/gamcp/";
  try {
    assert.deepEqual(lib.downloadUrls("darwin-aarch64"), [
      "https://mirror.example.com/gamcp/gamcp-darwin-aarch64",
    ]);
  } finally {
    if (saved === undefined) delete process.env.GAMCP_DOWNLOAD_BASE;
    else process.env.GAMCP_DOWNLOAD_BASE = saved;
  }
});

test("GAMCP_VERSION wins over the package version and tolerates a v prefix", () => {
  const saved = process.env.GAMCP_VERSION;
  process.env.GAMCP_VERSION = "v9.9.9";
  try {
    assert.equal(lib.version(), "9.9.9");
    assert.match(lib.downloadUrls("linux-aarch64")[0], /\/v9\.9\.9\//);
  } finally {
    if (saved === undefined) delete process.env.GAMCP_VERSION;
    else process.env.GAMCP_VERSION = saved;
  }
});

test("the cache directory can be redirected", () => {
  const saved = process.env.GAMCP_CACHE_DIR;
  process.env.GAMCP_CACHE_DIR = "/tmp/gamcp-test-cache";
  try {
    assert.equal(lib.cacheDir(), "/tmp/gamcp-test-cache");
    assert.equal(
      lib.binaryPath("linux-x86_64"),
      path.join("/tmp/gamcp-test-cache", `gamcp-${lib.version()}-linux-x86_64`)
    );
  } finally {
    if (saved === undefined) delete process.env.GAMCP_CACHE_DIR;
    else process.env.GAMCP_CACHE_DIR = saved;
  }
});

test("GAMCP_BINARY short-circuits every download path", async () => {
  const saved = process.env.GAMCP_BINARY;
  process.env.GAMCP_BINARY = "/bin/sh";
  try {
    assert.equal(await lib.ensureBinary(), "/bin/sh");
  } finally {
    if (saved === undefined) delete process.env.GAMCP_BINARY;
    else process.env.GAMCP_BINARY = saved;
  }
});

test("GAMCP_BINARY pointing nowhere is a clear error", async () => {
  const saved = process.env.GAMCP_BINARY;
  process.env.GAMCP_BINARY = "/nonexistent/gamcp";
  try {
    await assert.rejects(lib.ensureBinary(), /does not exist/);
  } finally {
    if (saved === undefined) delete process.env.GAMCP_BINARY;
    else process.env.GAMCP_BINARY = saved;
  }
});

test("an unsupported platform explains itself", async () => {
  const saved = process.env.GAMCP_BINARY;
  delete process.env.GAMCP_BINARY;
  const realPlatform = process.platform;
  const realArch = process.arch;
  try {
    Object.defineProperty(process, "platform", { value: "sunos" });
    Object.defineProperty(process, "arch", { value: "sparc" });
    await assert.rejects(lib.ensureBinary(), /does not ship a binary/);
  } finally {
    Object.defineProperty(process, "platform", { value: realPlatform });
    Object.defineProperty(process, "arch", { value: realArch });
    if (saved === undefined) delete process.env.GAMCP_BINARY;
    else process.env.GAMCP_BINARY = saved;
  }
});

test("a binary with no published checksum is not left runnable", async () => {
  if (!lib.targetName()) return;
  const keys = [
    "GAMCP_BINARY",
    "GAMCP_SKIP_DOWNLOAD",
    "GAMCP_FORCE_DOWNLOAD",
    "GAMCP_NO_VERIFY",
    "GAMCP_DOWNLOAD_BASE",
    "GAMCP_CACHE_DIR",
  ];
  const saved = Object.fromEntries(keys.map((key) => [key, process.env[key]]));
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "gamcp-test-"));
  const server = http.createServer((req, res) => {
    if (req.url.endsWith(".sha256")) {
      res.statusCode = 404;
      res.end("missing");
    } else {
      res.statusCode = 200;
      res.end("#!/bin/sh\nexit 0\n");
    }
  });
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const { port } = server.address();
  for (const key of keys) delete process.env[key];
  process.env.GAMCP_CACHE_DIR = dir;
  process.env.GAMCP_DOWNLOAD_BASE = `http://127.0.0.1:${port}/`;
  try {
    await assert.rejects(lib.ensureBinary(), /no checksum published/);
    const dest = lib.binaryPath(lib.targetName());
    assert.equal(fs.existsSync(dest), false);
    // A second run must download and verify again, not execute the leftover.
    await assert.rejects(lib.ensureBinary(), /no checksum published/);
    assert.equal(fs.existsSync(dest), false);
  } finally {
    for (const key of keys) {
      if (saved[key] === undefined) delete process.env[key];
      else process.env[key] = saved[key];
    }
    await new Promise((resolve) => server.close(resolve));
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
