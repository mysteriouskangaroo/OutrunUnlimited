"""Create missing project files or install this skill with the portable workflow."""
import argparse
import os
from pathlib import Path
import re

SKILL = Path(__file__).resolve().parents[1]
WORKFLOW = SKILL / "references/ARCADE_WORKFLOW.md"
if not WORKFLOW.is_file():
    WORKFLOW = SKILL.parents[1] / "docs/ARCADE_WORKFLOW.md"


def create(root, files, folders=()):
    root = root.resolve()
    for name in [*files, *folders]:
        path = root / name
        if not path.resolve().is_relative_to(root):
            raise SystemExit(f"Path leaves project: {path}")
        if path.exists() and (name in files and
            (not path.is_file() or path.read_bytes() != files[name])
            or name in folders and not path.is_dir()):
            raise SystemExit(f"Existing content at {path}. Merge the workflow manually.")
    for folder in folders:
        (root / folder).mkdir(parents=True, exist_ok=True)
    for name, data in files.items():
        path = root / name
        if not path.exists():
            path.parent.mkdir(parents=True, exist_ok=True)
            with path.open("xb") as output:
                output.write(data)
    print(root)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path, nargs="?")
    parser.add_argument("variation", nargs="?")
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()
    if args.install:
        if args.project or args.variation:
            parser.error("--install takes no project or variation")
        home = Path(os.environ.get("CODEX_HOME") or Path.home()/".codex")
        files = {p:(SKILL/p).read_bytes() for p in
                 ("SKILL.md", "agents/openai.yaml", "scripts/setup.py")}
        files["references/ARCADE_WORKFLOW.md"] = WORKFLOW.read_bytes()
        create(home/"skills"/SKILL.name, files)
        return
    slug = args.variation
    if not args.project or not slug or not re.fullmatch("[a-z][a-z0-9-]*", slug) or slug == "originals":
        parser.error("supply a project directory and a distinct lowercase variation slug")
    folders = ["roms","tools","tests","src/originals/asm","src/originals/ghidra"]
    rules = f"""# Arcade extension for {slug}

Follow [the arcade workflow](docs/ARCADE_WORKFLOW.md). Record this game's
board, revision, tool versions, chip layout and executable verification
commands here as you establish them. Setup status is unverified.

Keep supplied inputs immutable and local. Build src/originals from source,
verify the exact package, trace hardware and measure baseline performance.
Only then fork src/{slug} and change behavior there.

After ROM changes run structural checks, isolated package boot, functional
scenarios and stock-clock timing and input regressions for every mode.
Require fresh reports. Keep CI source-only. Record outstanding interactive
and hardware checks. Do not automatically deploy or burn a build.
"""
    create(args.project, {"docs/ARCADE_WORKFLOW.md": WORKFLOW.read_bytes(),
        "AGENTS.md": rules.encode(),
        ".gitignore": b"roms/\nbuild/\nghidra/\n__pycache__/\n*.bin\n*.zip\n*.7z\n"}, folders)


if __name__ == "__main__":
    main()
