<script setup lang="ts">
const { en, path, local, t } = useSite();
const links = computed(() => [
  ["/guide/", t("使用手册", "Guide")],
  ["/changelog/", t("更新日志", "Changelog")],
]);
const languageLabel = computed(() => t("切换到英文", "Switch to Simplified Chinese"));
const dark = ref(false);
const themeLabel = computed(() => dark.value ? t("切换到浅色模式", "Switch to light mode") : t("切换到深色模式", "Switch to dark mode"));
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
    <NuxtLink class="brand" :to="local('/')">
      <picture>
        <source media="(prefers-reduced-motion: reduce)" srcset="/mark.svg">
        <img src="/mark.svg#brand" alt="">
      </picture>
      <span class="wordmark" role="img" aria-label="DewSpace"></span>
    </NuxtLink>
    <nav>
      <NuxtLink v-for="[url, name] in links" :key="url" :to="local(url)">{{ name }}</NuxtLink>
      <div class="preferences">
        <a class="icon" :href="en ? path : '/en' + path" :hreflang="en ? 'zh-Hans' : 'en'"
          :title="languageLabel" :aria-label="languageLabel">
          <svg aria-hidden="true"><use href="/preferences.svg#language" /></svg>
        </a>
        <button class="icon theme" :aria-label="themeLabel" :title="themeLabel" @click="toggleTheme">
          <svg aria-hidden="true"><use :href="dark ? '/preferences.svg#sun' : '/preferences.svg#moon'" /></svg>
        </button>
      </div>
    </nav>
  </header>
  <NuxtPage :page-key="route => route.path" />
  <footer>
    <NuxtLink :to="local('/privacy/')">{{ t('隐私说明', 'Privacy') }}</NuxtLink>
    <a class="icon" href="https://github.com/deweyou/dewspace" aria-label="GitHub" title="GitHub">
      <svg aria-hidden="true"><use href="/preferences.svg#github" /></svg>
    </a>
  </footer>
</template>
