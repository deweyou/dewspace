<script setup lang="ts">
definePageMeta({ alias: ["/en/"] });
const { en, t } = useSite();
const { version, build } = useAppConfig().content.releases[0];
const download = `https://github.com/deweyou/dewspace/releases/download/v${version}/DewSpace-${version}-${build}-arm64`;
const previews = [
  ["search", t("应用搜索", "Apps"), t("搜索 Safari 浏览器", "Search for Safari")],
  ["translate", t("翻译", "Translate"), t("Good morning 译为早上好", "早上好 translates to Good morning")],
  ["calculate", t("计算器", "Calculator"), t("200 的 15% 是 30", "15% of 200 is 30")],
  ["time", t("时区转换", "Time zones"), t("北京时间转纽约时间", "Beijing to New York time")],
];
const selected = ref(1);
const motionAllowed = ref(false);
const hovered = ref(false);
const hidden = ref(false);

onMounted(() => {
  const motion = matchMedia("(prefers-reduced-motion: reduce)");
  const syncMotion = () => { motionAllowed.value = !motion.matches; };
  const syncVisibility = () => { hidden.value = document.hidden; };
  syncMotion();
  syncVisibility();
  motion.addEventListener("change", syncMotion);
  document.addEventListener("visibilitychange", syncVisibility);
  onUnmounted(() => {
    motion.removeEventListener("change", syncMotion);
    document.removeEventListener("visibilitychange", syncVisibility);
  });
});

watch([selected, motionAllowed, hovered, hidden], (_, __, onCleanup) => {
  if (!motionAllowed.value || hovered.value || hidden.value) return;
  const timer = window.setTimeout(() => {
    selected.value = (selected.value + 1) % previews.length;
  }, 4000);
  onCleanup(() => window.clearTimeout(timer));
});
const switcher = useTemplateRef<HTMLDivElement>("switcher");
watch(selected, (next, previous) => {
  if (!motionAllowed.value) return;
  const lines = switcher.value?.querySelectorAll(".underline");
  if (!lines) return;

  // Measure the moving line before Vue updates the selection, even on rapid clicks.
  const from = lines[previous].getBoundingClientRect();
  const target = lines[next];
  target.getAnimations().forEach(animation => animation.cancel());
  const to = target.getBoundingClientRect();
  target.animate([
    { transform: `translateX(${from.left - to.left}px) scaleX(${from.width / to.width})` },
    { transform: "none" },
  ], { duration: 600, easing: "cubic-bezier(.22, 1, .36, 1)" });
});
const menu = ref<HTMLDivElement>();
</script>

<template>
  <main class="home">
    <svg width="0" height="0" style="position:absolute" aria-hidden="true">
      <defs>
        <clipPath v-for="height in [478, 422, 344]" :id="'panels-' + height" :key="height" clipPathUnits="objectBoundingBox">
          <rect width="1" :height="120 / height" :rx="44 / 1280" :ry="44 / height"/>
          <rect :y="140 / height" width="1" :height="1 - 140 / height" :rx="44 / 1280" :ry="44 / height"/>
        </clipPath>
      </defs>
    </svg>
    <section class="intro">
      <h1>{{ t('常用的 都在手边', 'Always within reach') }}</h1>
      <p>{{ t('减少来回切换 专注手头的事', 'Less switching more focus') }}</p>
      <button class="download" popovertarget="downloads">
        <svg class="arrow" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3v12m-5-5 5 5 5-5M4 15v4q0 1 1 1h14q1 0 1-1v-4"/></svg>
        {{ t('下载 Mac 版', 'Download for Mac') }}
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="m6 9 6 6 6-6"/></svg>
      </button>
      <div id="downloads" ref="menu" popover>
        <a v-for="ext in ['dmg', 'zip']" :key="ext" :href="download + '.' + ext" @click="menu?.hidePopover()">
          {{ t('下载', 'Download') }} {{ ext.toUpperCase() }}
        </a>
      </div>
      <small>v{{ version }} · {{ t('Apple 芯片 · macOS 26 或更高版本', 'Apple silicon · macOS 26 or later') }}</small>
    </section>
    <section class="demo" :aria-label="t('界面预览', 'Preview')">
      <div class="scene" @pointerenter="hovered = $event.pointerType === 'mouse'" @pointerleave="hovered = false">
        <div v-for="([key, , alt], index) in previews" :key="key" class="launcher"
          :class="key" :aria-hidden="index !== selected">
          <img v-for="suffix in ['', '-dark']" :key="suffix" :class="suffix ? 'dark' : 'light'"
            :src="`/images/${key}-${en ? 'en' : 'zh'}${suffix}.png`" :alt="alt">
        </div>
      </div>
      <div ref="switcher" class="switcher" role="group" :aria-label="t('选择示例', 'Choose a preview')">
        <label v-for="([key, label], index) in previews" :key="key">
          <input v-model="selected" type="radio" name="preview" :value="index">
          <span>{{ label }}</span>
          <span class="underline" aria-hidden="true"></span>
        </label>
      </div>
    </section>
  </main>
</template>
