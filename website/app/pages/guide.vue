<script setup lang="ts">
definePageMeta({ alias: ["/en/guide/"] });
const { en, t } = useSite();
const { guide } = useAppConfig().content;
const chapters = en.value ? guide.en : guide.zh;
</script>

<template>
  <main class="guide">
    <aside>
      <h1>{{ t('使用手册', 'User guide') }}</h1>
      <a v-for="({ title }, index) in chapters" :key="title" :href="'#chapter-' + index">{{ title }}</a>
    </aside>
    <article class="article">
      <section v-for="({ title, html }, index) in chapters" :id="'chapter-' + index" :key="title">
        <h2>{{ title }}</h2>
        <div v-html="html" />
      </section>
    </article>
  </main>
</template>
