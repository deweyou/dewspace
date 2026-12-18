export function useSite() {
  const route = useRoute();
  const en = computed(() => route.path.startsWith("/en/"));
  const path = computed(() => route.path.replace(/^\/en\//, "/").replace(/\/?$/, "/"));
  const local = (url: string) => (en.value ? "/en" : "") + url;
  const t = (zh: string, english: string) => en.value ? english : zh;
  return { en, path, local, t };
}
