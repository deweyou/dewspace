try {
  const theme = localStorage.getItem("dewspace-theme");
  if (theme === "dark" || theme === "light") document.documentElement.style.colorScheme = theme;
} catch {
  // CSS follows system appearance when storage is unavailable.
}
