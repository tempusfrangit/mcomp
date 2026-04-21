#!/usr/bin/env python3
"""mcomp plumbing: read/write registry.json and config.json.

Shells call this binary for administrative operations; JSON is corruption-
resistant (atomic write, well-defined escape rules). This is not run on
every tab-complete, only on `mcomp add/rm/save/config` and on cache miss
inside __mcomp_load.
"""

from __future__ import annotations

import argparse
import json
import os
import pathlib
import sys

ROOT = pathlib.Path(os.environ.get("MCOMP_ROOT") or (pathlib.Path.home() / ".config" / "mcomp"))
REGISTRY = ROOT / "registry.json"
CONFIG = ROOT / "config.json"


CORRUPT_EXIT = 3


def _load(path: pathlib.Path, default):
    """Load JSON. Missing file returns default. Corrupt file aborts (never
    masks user data). Callers should assume the process exits on corruption."""
    if not path.exists():
        return default
    try:
        with path.open("r", encoding="utf-8") as f:
            return json.load(f)
    except json.JSONDecodeError as e:
        sys.stderr.write(
            f"mcomp: {path} is not valid JSON ({e.msg} at line {e.lineno} col {e.colno}). "
            f"Refusing to overwrite. Move or repair the file and retry.\n"
        )
        sys.exit(CORRUPT_EXIT)
    except OSError as e:
        sys.stderr.write(f"mcomp: cannot read {path}: {e}\n")
        sys.exit(CORRUPT_EXIT)


def _save(path: pathlib.Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + f".tmp.{os.getpid()}")
    with tmp.open("w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, sort_keys=True)
        f.write("\n")
    tmp.replace(path)


# --- registry --------------------------------------------------------------


def reg_get(args) -> None:
    data = _load(REGISTRY, {})
    entry = data.get(args.cmd)
    if entry is None:
        sys.exit(1)
    # TAB-separated: strategy<TAB>generator
    # Generator has no tabs by construction (it's a shell command token list).
    sys.stdout.write(f"{entry.get('strategy', '')}\t{entry.get('generator', '')}\n")


def reg_set(args) -> None:
    if args.strategy not in ("native", "bash-bridge", "static"):
        sys.stderr.write(f"mcomp: invalid strategy '{args.strategy}'\n")
        sys.exit(2)
    data = _load(REGISTRY, {})
    entry = {"strategy": args.strategy}
    gen = " ".join(args.generator) if args.generator else ""
    if gen:
        entry["generator"] = gen
    data[args.cmd] = entry
    _save(REGISTRY, data)


def reg_rm(args) -> None:
    data = _load(REGISTRY, {})
    if data.pop(args.cmd, None) is None:
        sys.exit(1)
    _save(REGISTRY, data)


def reg_list(args) -> None:
    data = _load(REGISTRY, {})
    for cmd in sorted(data):
        e = data[cmd]
        sys.stdout.write(f"{cmd}\t{e.get('strategy', '')}\t{e.get('generator', '')}\n")


def reg_path(args) -> None:
    sys.stdout.write(str(REGISTRY) + "\n")


def cfg_get(args) -> None:
    data = _load(CONFIG, {})
    v = data.get(args.key)
    if v is None:
        sys.exit(1)
    if isinstance(v, bool):
        v = "true" if v else "false"
    sys.stdout.write(f"{v}\n")


def cfg_set(args) -> None:
    data = _load(CONFIG, {})
    # Coerce common booleans so `sync.chezmoi=true` is a real JSON bool.
    v = args.value
    if v.lower() in ("true", "false"):
        v = v.lower() == "true"
    data[args.key] = v
    _save(CONFIG, data)


def cfg_unset(args) -> None:
    data = _load(CONFIG, {})
    if data.pop(args.key, None) is None:
        sys.exit(1)
    _save(CONFIG, data)


def cfg_list(args) -> None:
    data = _load(CONFIG, {})
    for k in sorted(data):
        v = data[k]
        if isinstance(v, bool):
            v = "true" if v else "false"
        sys.stdout.write(f"{k}={v}\n")


def cfg_path(args) -> None:
    sys.stdout.write(str(CONFIG) + "\n")


def main() -> None:
    p = argparse.ArgumentParser(prog="mcomp-py", description=__doc__.splitlines()[0])
    sub = p.add_subparsers(dest="sub", required=True)

    def add(name, fn, *args_setup):
        s = sub.add_parser(name)
        for setup in args_setup:
            setup(s)
        s.set_defaults(f=fn)

    add("reg-get", reg_get, lambda s: s.add_argument("cmd"))
    add(
        "reg-set",
        reg_set,
        lambda s: s.add_argument("cmd"),
        lambda s: s.add_argument("strategy"),
        lambda s: s.add_argument("generator", nargs="*"),
    )
    add("reg-rm", reg_rm, lambda s: s.add_argument("cmd"))
    add("reg-list", reg_list)
    add("reg-path", reg_path)
    add("cfg-get", cfg_get, lambda s: s.add_argument("key"))
    add("cfg-set", cfg_set, lambda s: s.add_argument("key"), lambda s: s.add_argument("value"))
    add("cfg-unset", cfg_unset, lambda s: s.add_argument("key"))
    add("cfg-list", cfg_list)
    add("cfg-path", cfg_path)

    args = p.parse_args()
    args.f(args)


if __name__ == "__main__":
    main()
