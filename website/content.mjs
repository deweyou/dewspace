import { readFileSync } from "node:fs";
import MarkdownIt from "markdown-it";

function read(name) {
  return readFileSync(new URL("../" + name, import.meta.url), "utf8");
}

// Only render trusted, repository-owned Markdown. The guide includes screenshot tags.
const md = new MarkdownIt({ html: true });
function guide(file) {
  const sections = read(file).split(/^## /m).slice(1);
  return sections.filter(section => !/^(本地开发|Development)\n/.test(section)).map(section => {
    const [title, ...lines] = section.split("\n");
    const html = md.render(lines.join("\n")).replace(
      /<img src="docs\/images\/(time-(?:zh|en))\.png"([^>]*)>/g,
      '<img class="light" src="/images/$1.png"$2><img class="dark" src="/images/$1-dark.png"$2>',
    ).replaceAll('src="docs/images/', 'src="/images/');
    return { title, html };
  });
}

const releases = read("CHANGELOG.md").split(/^## /m).slice(2).map(entry => {
  const [title, zh, en] = entry.trim().split(/^### (?:zh-Hans|en)$/m);
  const match = title.trim().match(/^(\d+\.\d+\.\d+) \((\d+)\)$/);
  if (!match || !zh || !en) throw new Error("Invalid release entry: " + title);
  const [, version, build] = match;
  return { version, build, zh: md.render(zh), en: md.render(en) };
});

export const content = {
  guide: { zh: guide("README.md"), en: guide("README_EN.md") },
  releases,
};
