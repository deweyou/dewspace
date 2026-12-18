<script setup lang="ts">
const { en, path, local, t } = useSite();
const links = computed(() => [
  ["/guide/", t("使用手册", "Guide")],
  ["/changelog/", t("更新日志", "Changelog")],
]);
const dark = ref(false);
function syncTheme() {
  const scheme = document.documentElement.dataset.theme;
  dark.value = scheme ? scheme === "dark" : matchMedia("(prefers-color-scheme: dark)").matches;
}
function toggleTheme() {
  const theme = dark.value ? "light" : "dark";
  document.documentElement.dataset.theme = theme;
  syncTheme();
  try {
    localStorage.setItem("dewspace-theme", theme);
  } catch {
    // Keep the new theme for this session.
  }
}
onMounted(() => {
  syncTheme();
  matchMedia("(prefers-color-scheme: dark)").addEventListener("change", syncTheme);
});
useHead(() => ({
  htmlAttrs: { lang: en.value ? "en" : "zh-Hans" },
  title: "DewSpace · " + (path.value === "/" ? t("Mac 快捷启动器", "Launcher for Mac") :
    links.value.find(([url]) => url === path.value)?.[1] ?? t("隐私说明", "Privacy")),
  meta: [{ name: "description", content: t("用一个搜索框打开 Mac 应用、搜索网页、翻译选中的文字。", "Launch Mac apps, search the web and translate selected text from one search field.") }],
}));
</script>

<template>
  <header>
    <NuxtLink class="brand" :to="local('/')"><img src="/mark.svg" alt="">DewSpace</NuxtLink>
    <nav>
      <NuxtLink v-for="[url, name] in links" :key="url" :to="local(url)">{{ name }}</NuxtLink>
    </nav>
  </header>
  <NuxtPage :page-key="route => route.path" />
  <footer>
    <NuxtLink :to="local('/privacy/')">{{ t('隐私说明', 'Privacy') }}</NuxtLink>
    <a href="https://github.com/deweyou/dewspace">GitHub ↗</a>
    <a :href="en ? path : '/en' + path">{{ t('English', '简体中文') }}</a>
    <button class="theme" :aria-label="t('切换主题', 'Toggle theme')" :aria-pressed="dark" @click="toggleTheme">
      <svg viewBox="0 0 24 24" aria-hidden="true">
        <g v-if="dark"><circle cx="12" cy="12" r="4"/><path d="M12 1v3m0 16v3M1 12h3m16 0h3M4 4l2 2m12 12 2 2M4 20l2-2M18 6l2-2"/></g>
        <path v-else d="M21 14A9 9 0 0 1 10 3a9 9 0 1 0 11 11Z"/>
      </svg>
    </button>
  </footer>
</template>
