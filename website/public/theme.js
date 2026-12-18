try {
  const theme = localStorage.getItem("dewspace-theme");
  if (theme === "dark" || theme === "light") document.documentElement.dataset.theme = theme;
} catch {
  // CSS follows system appearance when storage is unavailable.
}
