<script setup lang="ts">
definePageMeta({ alias: ["/en/privacy/"] });
const { t } = useSite();
</script>

<template>
  <main class="article">
    <h1>{{ t('隐私说明', 'Privacy') }}</h1>
    <h2>{{ t('本地搜索', 'Local search') }}</h2>
    <p>{{ t('应用搜索在 Mac 上完成，别名、偏好和搜索历史保存在本机。开启「快捷键唤起时带入选中文字」需要辅助功能权限，可在系统设置中撤销。', 'App search runs on your Mac. Aliases, preferences and search history are stored locally. Bringing selected text into DewSpace requires Accessibility access, which you can revoke in System Settings.') }}</p>
    <h2>{{ t('联网功能', 'Online services') }}</h2>
    <ul>
      <li>{{ t('网页搜索会把查询交给你选择的浏览器和搜索引擎。', 'Web queries go to your chosen browser and search engine.') }}</li>
      <li>{{ t('翻译和朗读可能将文字发送到 Google 或有道。下载 Apple 语言包后，离线时可使用本地翻译。', 'Translation and speech may send text to Google or Youdao. Download Apple language packs to translate locally when offline.') }}</li>
      <li>{{ t('开发版从 Frankfurter 获取汇率表，换算金额留在本机。', 'The development build fetches exchange rates from Frankfurter. Your amount stays on your Mac.') }}</li>
      <li>{{ t('下载和检查更新时会连接 GitHub。', 'Downloads and update checks connect to GitHub.') }}</li>
    </ul>
    <h2>{{ t('网站偏好', 'Website preferences') }}</h2>
    <p>{{ t('切换明暗主题时，网站会在浏览器中保存你的选择。', 'When you switch themes, the website stores your choice in your browser.') }}</p>
  </main>
</template>
