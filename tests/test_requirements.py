"""Guard against re-introducing the unrelated ``tk`` PyPI package.

``tkinter`` ships with the Python standard library. The PyPI distribution
named ``tk`` is an unrelated third-party package ("TensorKit") and must
never be declared in ``pyproject.toml`` nor bundled by PyInstaller.
"""

from __future__ import annotations

import ast
import re
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PYPROJECT = ROOT / "pyproject.toml"
FORBIDDEN = {"tk"}


def _requirement_names(requirements: list[str]) -> set[str]:
    names: set[str] = set()
    for requirement in requirements:
        match = re.match(r"[A-Za-z0-9][A-Za-z0-9._-]*", requirement.strip())
        if match:
            names.add(re.sub(r"[-_.]+", "-", match.group(0)).lower())
    return names


def _declared_requirements(text: str) -> list[str]:
    data = tomllib.loads(text)
    project = data.get("project", {})
    groups = [
        project.get("dependencies", []),
        *project.get("optional-dependencies", {}).values(),
        *data.get("dependency-groups", {}).values(),
    ]
    return [item for group in groups for item in group if isinstance(item, str)]


def test_pyproject_does_not_declare_third_party_tk() -> None:
    declared = _declared_requirements(PYPROJECT.read_text(encoding="utf-8"))
    assert declared, "expected dependencies in pyproject.toml"
    assert not _requirement_names(declared) & FORBIDDEN


def test_parser_detects_forbidden_name() -> None:
    declared = _declared_requirements('[project]\ndependencies = ["tk==0.1.0"]\n')
    assert "tk" in _requirement_names(declared)
    assert "tk" not in _requirement_names(["tkinter-tooltip==1.0"])


def _top_level_imports(source: str) -> set[str]:
    modules: set[str] = set()
    for node in ast.walk(ast.parse(source)):
        if isinstance(node, ast.Import):
            modules.update(alias.name.split(".")[0] for alias in node.names)
        elif isinstance(node, ast.ImportFrom) and node.module and node.level == 0:
            modules.add(node.module.split(".")[0])
    return modules


def test_no_module_imports_the_tk_distribution() -> None:
    sources = sorted(ROOT.glob("*.py"))
    assert sources, "expected the application modules next to pyproject.toml"
    for path in sources:
        imports = _top_level_imports(path.read_text(encoding="utf-8"))
        assert "tk" not in imports, path.name
