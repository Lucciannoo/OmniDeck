"""Check macOS release inputs on any host with Python and Cargo, without Xcode."""
import hashlib
import json
from pathlib import Path
import plistlib
import re
import subprocess
import unittest


MAC = Path(__file__).resolve().parents[1]
ROOT = MAC.parent


class DistributionTests(unittest.TestCase):
    def test_bundle_matches_rust_package(self):
        packages = json.loads(subprocess.check_output([
            "cargo", "metadata", "--offline", "--locked", "--format-version", "1", "--no-deps",
        ], cwd=ROOT))["packages"]
        package = next(p for p in packages if p["name"] == "omnideck")
        self.assertIn("omnideck-mac-engine", [t["name"] for t in package["targets"] if "bin" in t["kind"]])
        info = plistlib.loads((MAC / "Info.plist").read_bytes())
        self.assertEqual(info["CFBundleShortVersionString"], package["version"])
        self.assertRegex(package["version"], r"^\d+\.\d+\.\d+$")
        self.assertEqual(info["CFBundleIdentifier"], "com.github.Lucciannoo.OmniDeck.mac.alpha")
        for key in ("CFBundleName", "CFBundleDisplayName", "CFBundleExecutable"):
            self.assertEqual(info[key], "OmniDeck")
        self.assertEqual(info["LSMinimumSystemVersion"], "15.0")

    def test_voice_split_notice_digest(self):
        # Hash the exact here-document, including the final LF written by the shell.
        script = (MAC / "fetch-onnx.sh").read_text(encoding="utf-8")
        name = "licenses/OmniDeck-Voice-Split-Sources.txt"
        notice = script.split(f"cat > {name} <<'NOTICES'\n", 1)[1].split("\nNOTICES\n", 1)[0] + "\n"
        digest = hashlib.sha256(notice.encode("utf-8")).hexdigest()
        hashes = script.split("<<'HASHES'\n", 1)[1].split("\nHASHES\n", 1)[0]
        self.assertIn(f"{digest}  {name}", hashes.splitlines())

    def test_catalog_resources(self):
        ui = ROOT / "ui"
        tools = json.loads((ui / "en.json").read_bytes())
        icons = json.loads((ui / "icons.json").read_bytes())
        active = [tool["id"] for tool in tools if not tool.get("disabled")]
        self.assertTrue(active)
        self.assertEqual(len(active), len(set(active)))
        self.assertEqual([key for key in active if not icons.get(key)], [])
        self.assertEqual((ui / "mobile.html").read_bytes().count(b"/*__OMNIDECK_HOST__*/"), 1)

    def test_localized_permissions(self):
        info = plistlib.loads((MAC / "Info.plist").read_bytes())
        german = (MAC / "Resources/de.lproj/InfoPlist.strings").read_text(encoding="utf-8")
        for key in info:
            if key.endswith("UsageDescription"):
                self.assertTrue(info[key].strip(), key)
                self.assertRegex(german, rf'"{re.escape(key)}"\s*=\s*"[^"\s]')


if __name__ == "__main__":
    unittest.main()
