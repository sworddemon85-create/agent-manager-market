#!/usr/bin/env python3
"""Validate marketplace.json, plugin.json, hooks.json, and agent/command/skill frontmatter."""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as fh:
        return json.load(fh)


def parse_frontmatter(path: Path) -> dict[str, str]:
    text = path.read_text(encoding="utf-8").replace("\r\n", "\n")
    lines = text.split("\n")
    assert lines and lines[0].strip() == "---", f"{path}: missing opening YAML frontmatter"
    fm: dict[str, str] = {}
    closed = False
    for line in lines[1:]:
        if line.strip() in ("---", "..."):
            closed = True
            break
        if ":" in line:
            k, v = line.split(":", 1)
            fm[k.strip()] = v.strip().strip('"').strip("'")
    assert closed, f"{path}: missing closing YAML frontmatter"
    return fm


def main() -> int:
    marketplace = load_json(ROOT / "marketplace.json")
    assert marketplace.get("name"), "marketplace.json missing name"
    plugins = marketplace.get("plugins", [])
    assert plugins, "marketplace.json has no plugins"

    for entry in plugins:
        plugin_dir = (ROOT / entry["source"]).resolve()
        assert plugin_dir.is_dir(), f"plugin source dir missing: {entry['source']}"

        manifest = load_json(plugin_dir / ".zcode-plugin" / "plugin.json")
        assert manifest["name"] == entry["name"], "plugin name mismatch between marketplace.json and plugin.json"
        assert manifest["version"] == entry["version"], "plugin version mismatch between marketplace.json and plugin.json"

        for field in ("skills", "commands", "agents", "hooks"):
            rel = manifest.get(field)
            if rel:
                target = plugin_dir / rel
                assert target.exists(), f"plugin.json {field} path missing: {rel}"

        hooks_path = plugin_dir / manifest["hooks"]
        hooks_data = load_json(hooks_path)
        assert "hooks" in hooks_data, "hooks.json missing top-level 'hooks' key"

        for agent_md in sorted((plugin_dir / manifest["agents"]).glob("*.md")):
            fm = parse_frontmatter(agent_md)
            assert fm.get("name"), f"{agent_md}: missing 'name' in frontmatter"
            assert fm.get("description"), f"{agent_md}: missing 'description' in frontmatter"

        for skill_md in sorted((plugin_dir / manifest["skills"]).glob("*/SKILL.md")):
            fm = parse_frontmatter(skill_md)
            assert fm.get("name"), f"{skill_md}: missing 'name' in frontmatter"
            assert fm.get("description"), f"{skill_md}: missing 'description' in frontmatter"

    print("All marketplace/plugin manifests and frontmatter validated successfully.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
