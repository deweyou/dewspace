<script setup lang="ts">
definePageMeta({ alias: ["/en/"] });
const { en, t } = useSite();
const { version, build } = useAppConfig().content.releases[0];
const download = `https://github.com/deweyou/dewspace/releases/download/v${version}/DewSpace-${version}-${build}-arm64`;
const previews = [
  ["search", t("应用搜索", "App search"), t("输入 Safari，按回车打开应用。", "Find Safari and press Return to launch.")],
  ["translate", t("翻译", "Translate"), t("输入 /tr Good morning，回车翻译，再按回车复制译文。", "Type /tr 早上好 and press Return to translate. Press again to copy.")],
  ["calculate", t("计算器", "Calculator"), t("开发版 · 输入 200的15%，回车复制结果。", "Development preview · Calculate 15% of 200.")],
  ["time", t("时区转换", "Time zones"), t("开发版 · 把北京时间换算为纽约时间。", "Development preview · Convert Beijing time to New York time.")],
];
const selected = ref(1);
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
      <h1 v-if="en">Your Mac launcher</h1>
      <h1 v-else>Mac 快捷启动器</h1>
      <p>{{ t('按下', 'Press') }}
        <span class="keys"><kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>Space</kbd></span>
        <template v-if="en"> to launch apps, search the web or translate selected text.</template>
        <template v-else> 唤起 DewSpace<br>打开应用、搜索网页，或直接翻译文字。</template>
      </p>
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
      <div class="scene">
        <div class="launcher" :class="previews[selected][0]">
          <img v-for="suffix in ['', '-dark']" :key="suffix" :class="suffix ? 'dark' : 'light'"
            :src="`/images/${previews[selected][0]}-${en ? 'en' : 'zh'}${suffix}.png`" :alt="previews[selected][2]">
        </div>
      </div>
      <div class="switcher" role="group" :aria-label="t('选择示例', 'Choose a preview')">
        <label v-for="([key, label], index) in previews" :key="key">
          <input v-model="selected" type="radio" name="preview" :value="index">
          <span>{{ label }}</span>
        </label>
      </div>
      <p aria-live="polite">{{ previews[selected][2] }}</p>
    </section>
  </main>
</template>
