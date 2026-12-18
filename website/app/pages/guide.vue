<script setup lang="ts">
definePageMeta({ alias: ["/en/guide/"] });
const { t } = useSite();
const { guide } = useAppConfig().content;
</script>

<template>
  <main class="article">
    <h1>{{ t('使用手册', 'User guide') }}</h1>
    <article v-html="t(guide.zh, guide.en)" />
  </main>
</template>
