import { fileURLToPath } from "node:url";
import { content } from "./content.mjs";

export default defineNuxtConfig({
  compatibilityDate: "2026-11-24",
  devtools: { enabled: false },
  app: {
    head: {
      link: [{ rel: "icon", href: "/mark.svg" }],
      script: [{ src: "/theme.js" }],
    },
  },
  appConfig: { content },
  css: ["~/site.css"],
  nitro: {
    publicAssets: [{ dir: fileURLToPath(new URL("../docs/images", import.meta.url)), baseURL: "/images" }],
    prerender: {
      routes: ["/", "/guide/", "/changelog/", "/privacy/"].flatMap(path => [path, "/en" + path]),
    },
  },
});
