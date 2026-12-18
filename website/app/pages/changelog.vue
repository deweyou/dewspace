<script setup lang="ts">
definePageMeta({ alias: ["/en/changelog/"] });
const { t } = useSite();
const { releases } = useAppConfig().content;
</script>

<template>
  <main class="article">
    <h1>{{ t('更新日志', 'Changelog') }}</h1>
    <section v-for="release in releases" :key="release.version">
      <h2><a :href="'https://github.com/deweyou/dewspace/releases/tag/v' + release.version">v{{ release.version }} ↗</a></h2>
      <div v-html="t(release.zh, release.en)" />
    </section>
  </main>
</template>
