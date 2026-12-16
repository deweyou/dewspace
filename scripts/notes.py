"""Use one changelog entry for Settings, GitHub Releases and Sparkle."""
import html
import plistlib
import re
import sys
import xml.etree.ElementTree as ET
from email.utils import formatdate
from pathlib import Path

sparkle = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", sparkle)


def release(info, changelog):
    version = info["CFBundleShortVersionString"]
    build = info["CFBundleVersion"]
    if not re.fullmatch(r"\d+\.\d+\.\d+", version) or not re.fullmatch(r"[1-9]\d*", build):
        raise ValueError("Expected X.Y.Z and a positive build number")
    entries = re.split(r"^## ", changelog, flags=re.M)[1:]
    if len(entries) < 2:
        raise ValueError("Missing versioned changelog entry")
    title, _, body = entries[1].partition("\n")
    if not entries[0].startswith("Unreleased\n") or title != f"{version} ({build})":
        raise ValueError("Latest CHANGELOG entry must match Info.plist")
    previous = int(build)
    seen = {version}
    for entry in entries[2:]:
        match = re.fullmatch(r"(\d+\.\d+\.\d+) \(([1-9]\d*)\)", entry.partition("\n")[0])
        if not match or match[1] in seen:
            raise ValueError("Expected a unique version per release")
        seen.add(match[1])
        older = int(match[2])
        if older >= previous:
            raise ValueError("Build numbers must increase")
        previous = older
    sections = re.split(r"^### (.+)$", body, flags=re.M)
    if sections[1::2] != ["zh-Hans", "en"]:
        raise ValueError("Expected zh-Hans and en release notes")
    notes = {}
    for lang, section in zip(sections[1::2], sections[2::2]):
        lines = section.strip().splitlines()
        if not lines or any(not line.startswith("- ") or not line[2:].strip() for line in lines):
            raise ValueError(f"Expected plain bullets for {lang}")
        notes[lang] = [line[2:] for line in lines]
    return notes


def feed(info, notes, archive, signature):
    version = info["CFBundleShortVersionString"]
    root = ET.Element("rss", version="2.0")
    channel = ET.SubElement(root, "channel")
    ET.SubElement(channel, "title").text = "DewSpace"
    item = ET.SubElement(channel, "item")
    ET.SubElement(item, "title").text = f"DewSpace {version}"
    ET.SubElement(item, "pubDate").text = formatdate(usegmt=True)
    for tag, key in [("version", "CFBundleVersion"), ("shortVersionString", "CFBundleShortVersionString"),
                     ("minimumSystemVersion", "LSMinimumSystemVersion")]:
        ET.SubElement(item, ET.QName(sparkle, tag)).text = info[key]
    for lang in ("en", "zh-Hans"):
        desc = ET.SubElement(item, "description", {"xml:lang": lang})
        desc.text = "<ul>" + "".join(f"<li>{html.escape(line)}</li>" for line in notes[lang]) + "</ul>"
    base = f"https://github.com/deweyou/dewspace/releases/download/v{version}"
    enclosure = ET.SubElement(item, "enclosure", url=f"{base}/{archive.name}",
                              length=str(archive.stat().st_size), type="application/octet-stream")
    enclosure.set(ET.QName(sparkle, "edSignature"), signature)
    ET.ElementTree(root).write(archive.parent / "appcast.xml", encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    contents = Path(sys.argv[1])
    info = plistlib.loads((contents / "Info.plist").read_bytes())
    notes = release(info, Path("CHANGELOG.md").read_text(encoding="utf-8"))
    if len(sys.argv) == 2:
        for lang, lines in notes.items():
            path = contents / "Resources" / f"{lang}.lproj" / "ReleaseNotes.txt"
            path.write_text("\n".join(f"• {line}" for line in lines), encoding="utf-8")
    else:
        archive = Path(sys.argv[2])
        feed(info, notes, archive, sys.argv[3])
        body = "\n\n".join("\n".join(f"- {line}" for line in lines) for lines in notes.values())
        (archive.parent / "notes.md").write_text(body + "\n", encoding="utf-8")
