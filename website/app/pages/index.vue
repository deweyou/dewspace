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
    <h1><img src="/mark.svg" alt=""><span><i>Dew</i>Space</span></h1>
    <p v-if="en">Launch apps, search the web and translate selected text.</p>
    <p v-else>一个搜索框，<wbr>打开应用、搜索网页、翻译选中文字。</p>
    <button class="download" popovertarget="downloads">
      {{ t('下载 Mac 版', 'Download for Mac') }}
      <svg viewBox="0 0 24 24" aria-hidden="true"><path d="m6 9 6 6 6-6"/></svg>
    </button>
    <div id="downloads" ref="menu" popover>
      <a v-for="ext in ['dmg', 'zip']" :key="ext" :href="download + '.' + ext" @click="menu?.hidePopover()">
        {{ t('下载', 'Download') }} {{ ext.toUpperCase() }}
      </a>
    </div>
    <small>v{{ version }} · {{ t('Apple 芯片 · macOS 26 或更高版本', 'Apple silicon · macOS 26 or later') }}</small>
    <div class="switcher" role="group" :aria-label="t('界面预览', 'Preview')">
      <label v-for="([key, label], index) in previews" :key="key">
        <input v-model="selected" type="radio" name="preview" :value="index">
        <span>{{ label }}</span>
      </label>
    </div>
    <div class="scene">
      <img :src="`/images/${previews[selected][0]}-${en ? 'en' : 'zh'}.png`" :alt="previews[selected][2]">
      <span v-if="selected">{{ t('开发版预览', 'Development preview') }}</span>
    </div>
  </main>
</template>
