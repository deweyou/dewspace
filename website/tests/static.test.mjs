import assert from "node:assert/strict";
import { readFileSync, existsSync } from "node:fs";
import test from "node:test";
import { content } from "../content.mjs";

const root = ".output/public";
for (const [prefix, lang] of [["", "zh-Hans"], ["/en", "en"]]) {
  test(`${lang} pages and local assets are available without JavaScript`, () => {
    for (const path of ["/", "/guide/", "/changelog/", "/privacy/"]) {
      const html = readFileSync(root + prefix + path + "index.html", "utf8");
      assert.ok(html.includes(`lang="${lang}"`));
      assert.match(html, /<h1[ >]/);
      assert.match(html, /prefers-reduced-motion: reduce/);
      assert.ok(html.includes('/mark.svg#brand'));
      assert.ok(html.includes('aria-label="DewSpace"'));
      assert.ok(existsSync(root + "/wordmark.svg"));
      for (const [, url] of html.matchAll(/(?:href|src)="(\/[^"]*)"/g)) {
        assert.ok(existsSync(root + url.split(/[?#]/)[0] + (url.endsWith("/") ? "index.html" : "")), url);
      }
      if (path === "/") {
        assert.doesNotMatch(html, /<kbd|<p aria-live/);
        assert.doesNotMatch(html, /preview-note|icon playback|Dev build|开发版|Development preview/);
        assert.ok(html.includes(prefix ? "Always within reach." : "常用的，都在手边。"));
        assert.ok(html.includes(prefix ? "Less switching. More focus." : "减少来回切换，专注手头的事。"));
        const { version, build } = content.releases[0];
        for (const ext of ["dmg", "zip"]) {
          assert.ok(html.includes(`/releases/download/v${version}/DewSpace-${version}-${build}-arm64.${ext}`));
        }
        for (const mode of ["search", "translate", "calculate", "time"]) {
          for (const suffix of ["", "-dark"]) {
            assert.ok(existsSync(`${root}/images/${mode}-${prefix ? "en" : "zh"}${suffix}.png`));
          }
        }
      } else if (path === "/guide/") {
        assert.match(html, /Frankfurter/);
        assert.match(html, /time-(en|zh)-dark.png/);
        for (const [, id] of html.matchAll(/href="#(chapter-\d+)"/g)) {
          assert.ok(html.includes(`id="${id}"`));
        }
        assert.ok(html.includes(prefix ? "Getting started" : "第一次使用"));
        assert.doesNotMatch(html, /make run/);
      } else if (path === "/changelog/") {
        assert.ok(html.includes(content.releases[0].version));
        assert.doesNotMatch(html, /Unreleased/);
      }
    }
  });
}
