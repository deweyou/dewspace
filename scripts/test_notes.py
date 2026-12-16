import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

from notes import feed, release, sparkle


class ReleaseTests(unittest.TestCase):
    info = {"CFBundleShortVersionString": "1.2.3", "CFBundleVersion": "4", "LSMinimumSystemVersion": "26.0"}
    log = """## Unreleased

## 1.2.3 (4)

### zh-Hans

- 搜索

### en

- A & B <test>

## 1.2.2 (3)
"""

    def test_reject_inconsistent_release(self):
        for broken in ["", self.log.replace("1.2.3", "1.2.4"), self.log.replace("(3)", "(4)"),
                       self.log.replace("### en", "### fr"), self.log.replace("- 搜索", "")]:
            with self.subTest(broken=broken), self.assertRaises(ValueError):
                release(self.info, broken)

    def test_feed_describes_signed_archive(self):
        with tempfile.TemporaryDirectory() as folder:
            archive = Path(folder) / "DewSpace.zip"
            archive.write_bytes(b"test")
            feed(self.info, release(self.info, self.log), archive, "signature")
            item = ET.parse(archive.parent / "appcast.xml").find("./channel/item")
            ns = "{" + sparkle + "}"
            self.assertEqual(item.findtext(ns + "version"), "4")
            self.assertEqual(item.findtext(ns + "shortVersionString"), "1.2.3")
            self.assertEqual(item.findtext(ns + "minimumSystemVersion"), "26.0")
            enclosure = item.find("enclosure")
            self.assertEqual(enclosure.get(ns + "edSignature"), "signature")
            self.assertEqual(enclosure.get("length"), "4")
            self.assertEqual(enclosure.get("url"), "https://github.com/deweyou/dewspace/releases/download/v1.2.3/DewSpace.zip")
            self.assertEqual(item.findall("description")[0].text, "<ul><li>A &amp; B &lt;test&gt;</li></ul>")
            self.assertIn("搜索", item.findall("description")[1].text)
