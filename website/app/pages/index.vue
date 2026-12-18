<script setup lang="ts">
definePageMeta({ alias: ["/en/"] });
const { en, t } = useSite();
const { version, build } = useAppConfig().content.releases[0];
const download = `https://github.com/deweyou/dewspace/releases/download/v${version}/DewSpace-${version}-${build}-arm64`;
const previews = [
  ["search", t("应用搜索", "App search"), t("搜索 Safari，回车打开应用", "Find Safari and press Return to launch")],
  ["calculate", t("计算器", "Calculator"), t("200 的 15% 是 30", "15% of 200 is 30")],
  ["time", t("时区转换", "Time zones"), t("把北京时间换算为纽约时间", "Convert Beijing time to New York time")],
];
const selected = ref(0);
const menu = ref<HTMLDivElement>();
</script>

<template>
  <main class="home">
    <svg width="0" height="0" style="position:absolute" aria-hidden="true">
      <defs>
        <clipPath v-for="height in [478, 422]" :id="height === 478 ? 'panels' : 'short-panels'" :key="height" clipPathUnits="objectBoundingBox">
          <rect width="1" :height="120 / height" :rx="44 / 1280" :ry="44 / height"/>
          <rect :y="140 / height" width="1" :height="1 - 140 / height" :rx="44 / 1280" :ry="44 / height"/>
        </clipPath>
      </defs>
    </svg>
    <section class="intro">
      <h1 v-if="en">Your Mac<br><em>launcher.</em></h1>
      <h1 v-else>Mac 上的<br><em>快捷启动器</em></h1>
      <p>{{ t('按下', 'Press') }}
        <span class="keys"><kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>Space</kbd></span>
        <template v-if="en"> to launch apps, search the web or translate selected text.</template>
        <template v-else> 唤起 DewSpace<br>打开应用、搜索网页，或翻译选中的文字。</template>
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
        <div class="launcher" :class="{ compact: selected }">
          <img v-for="suffix in ['', '-dark']" :key="suffix" :class="suffix ? 'dark' : 'light'"
            :src="`/images/${previews[selected][0]}-${en ? 'en' : 'zh'}${suffix}.png`" :alt="previews[selected][2]">
        </div>
        <span v-if="selected">{{ t('开发版预览', 'Development preview') }}</span>
      </div>
      <div class="switcher" role="group" :aria-label="t('选择示例', 'Choose a preview')">
        <label v-for="([key, label], index) in previews" :key="key">
          <input v-model="selected" type="radio" name="preview" :value="index">
          <span>
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <g v-if="index === 0"><circle cx="10" cy="10" r="7"/><path d="m15 15 6 6"/></g>
              <path v-else-if="index === 1" d="M3 6h7M6.5 2.5v7M14 6h7M4 15l5 5m-5 0 5-5m5 1h7m-7 4h7"/>
              <g v-else><circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2"/></g>
            </svg>
            {{ label }}
          </span>
        </label>
      </div>
    </section>
  </main>
</template>
