# /// script
# requires-python = ">=3.10"
# dependencies = ["requests>=2.31"]
# ///
"""Upload exported Blender 3D assets (.glb/.gltf/.fbx) to Roblox Open Cloud Assets API v1."""

from __future__ import annotations

import argparse
import json
import os
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

ASSETS_ENDPOINT = "https://apis.roblox.com/assets/v1/assets"
CONTENT_TYPES = {
    ".glb": "model/gltf-binary",
    ".gltf": "model/gltf+json",
    ".fbx": "model/fbx",
    ".rbxm": "model/x-rbxm",
    ".rbxmx": "model/x-rbxmx",
}
ALLOWED_EXTENSIONS = set(CONTENT_TYPES.keys())
PROJECT_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_ENV_PATHS = (PROJECT_ROOT / ".env.local", PROJECT_ROOT / ".env")


def load_dotenv(env_path: Path | None = None) -> None:
    """Populate os.environ from .env.local/.env without overriding existing env vars."""
    paths = (env_path,) if env_path is not None else DEFAULT_ENV_PATHS
    for candidate in paths:
        if not candidate.is_file():
            continue
        for raw_line in candidate.read_text(encoding="utf-8").splitlines():
            line = raw_line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            key = key.strip()
            value = value.strip().strip('"').strip("'")
            if key:
                os.environ.setdefault(key, value)


def build_creator_context(creator_type: str, creator_id: str) -> dict[str, Any]:
    """Build Roblox Open Cloud creationContext.creator object from type and ID."""
    kind = creator_type.strip().lower()
    if kind not in {"user", "group"}:
        raise ValueError(f"ROBLOX_CREATOR_TYPE must be 'user' or 'group', got {creator_type!r}")
    if not creator_id.strip().isdigit():
        raise ValueError(f"ROBLOX_CREATOR_ID must be numeric, got {creator_id!r}")
    field = "userId" if kind == "user" else "groupId"
    return {"creator": {field: int(creator_id.strip())}}


def build_operation_url(operation_path: str) -> str:
    """Normalize an Open Cloud operation path into a full polling URL."""
    clean = operation_path.strip().lstrip("/")
    if not clean:
        raise ValueError("Empty operation path returned by Roblox Open Cloud")
    if clean.startswith(("assets/", "cloud/")):
        return f"https://apis.roblox.com/{clean}"
    return f"https://apis.roblox.com/assets/v1/{clean}"


def upload_model(
    file_path: Path,
    api_key: str,
    creator_type: str,
    creator_id: str,
    display_name: str,
    description: str,
    timeout_seconds: int = 180,
) -> dict[str, Any]:
    """Upload a 3D asset file to Roblox Open Cloud and poll until processing completes."""
    import requests

    if not file_path.is_file():
        raise FileNotFoundError(f"Model file not found: {file_path}")
    if file_path.suffix.lower() not in ALLOWED_EXTENSIONS:
        raise ValueError(
            f"Unsupported extension {file_path.suffix!r}; expected one of {sorted(ALLOWED_EXTENSIONS)}"
        )

    metadata = {
        "assetType": "Model",
        "displayName": display_name[:50],
        "description": description[:1000],
        "creationContext": build_creator_context(creator_type, creator_id),
    }
    headers = {"x-api-key": api_key}

    content_type = CONTENT_TYPES[file_path.suffix.lower()]
    with file_path.open("rb") as handle:
        files = {
            "request": (None, json.dumps(metadata), "application/json"),
            "fileContent": (file_path.name, handle, content_type),
        }
        response = requests.post(ASSETS_ENDPOINT, headers=headers, files=files, timeout=60)

    if not response.ok:
        raise RuntimeError(f"Upload failed ({response.status_code}): {response.text}")

    operation = response.json()
    op_path = operation.get("path", "")
    poll_url = build_operation_url(op_path)
    deadline = time.monotonic() + timeout_seconds

    while not operation.get("done", False):
        if time.monotonic() >= deadline:
            raise TimeoutError(f"Timed out waiting for Roblox asset operation: {op_path}")
        time.sleep(3)
        poll_resp = requests.get(poll_url, headers=headers, timeout=30)
        if not poll_resp.ok:
            raise RuntimeError(f"Operation poll failed ({poll_resp.status_code}): {poll_resp.text}")
        operation = poll_resp.json()

    if "error" in operation and operation["error"]:
        raise RuntimeError(f"Roblox asset processing error: {json.dumps(operation['error'])}")

    asset_id = operation.get("response", {}).get("assetId")
    if not asset_id:
        raise RuntimeError(f"Operation completed without assetId: {json.dumps(operation)}")

    return {
        "assetId": str(asset_id),
        "rbxassetid": f"rbxassetid://{asset_id}",
        "operationPath": op_path,
        "displayName": display_name[:50],
    }


def run_self_test() -> None:
    """Verify helper logic locally without making network requests."""
    with tempfile.TemporaryDirectory() as tmp:
        env_file = Path(tmp) / ".env"
        env_file.write_text(
            '# comment\nTEST_UPLOAD_KEY="secret_123"\nTEST_UPLOAD_TYPE=group\n',
            encoding="utf-8",
        )
        os.environ.pop("TEST_UPLOAD_KEY", None)
        os.environ.pop("TEST_UPLOAD_TYPE", None)
        load_dotenv(env_file)
        assert os.environ["TEST_UPLOAD_KEY"] == "secret_123"
        assert os.environ["TEST_UPLOAD_TYPE"] == "group"

    assert build_creator_context("user", "12345") == {"creator": {"userId": 12345}}
    assert build_creator_context("GROUP", "98765") == {"creator": {"groupId": 98765}}
    assert (
        build_operation_url("assets/v1/operations/op-1")
        == "https://apis.roblox.com/assets/v1/operations/op-1"
    )
    assert (
        build_operation_url("operations/op-2")
        == "https://apis.roblox.com/assets/v1/operations/op-2"
    )
    print("Self-test passed.")


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", nargs="?", type=Path, help="Path to exported .glb/.gltf/.fbx file")
    parser.add_argument("--name", help="Roblox asset display name (defaults to file stem)")
    parser.add_argument(
        "--description",
        default="Uploaded from Blender pipeline for Dead Air",
        help="Roblox asset description",
    )
    parser.add_argument("--creator-type", help="Override ROBLOX_CREATOR_TYPE ('user' or 'group')")
    parser.add_argument("--creator-id", help="Override ROBLOX_CREATOR_ID")
    parser.add_argument("--timeout", type=int, default=180, help="Operation poll timeout in seconds")
    parser.add_argument("--json", action="store_true", help="Print JSON payload instead of rbxassetid")
    parser.add_argument("--self-test", action="store_true", help="Run local unit checks and exit")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if args.self_test:
        run_self_test()
        return 0

    if args.file is None:
        print("Error: model file path is required (or pass --self-test).", file=sys.stderr)
        return 2

    load_dotenv()
    api_key = os.environ.get("ROBLOX_OPEN_CLOUD_API_KEY", "").strip()
    creator_type = (args.creator_type or os.environ.get("ROBLOX_CREATOR_TYPE", "user")).strip()
    creator_id = (args.creator_id or os.environ.get("ROBLOX_CREATOR_ID", "")).strip()

    if not api_key or api_key == "your_open_cloud_api_key_here":
        print(
            "Error: ROBLOX_OPEN_CLOUD_API_KEY is not set. Copy .env.example to .env and add your key.",
            file=sys.stderr,
        )
        return 2
    if not creator_id or not creator_id.isdigit():
        print(
            "Error: ROBLOX_CREATOR_ID must be a numeric User ID or Group ID in .env or --creator-id.",
            file=sys.stderr,
        )
        return 2

    display_name = args.name or args.file.stem
    try:
        result = upload_model(
            file_path=args.file,
            api_key=api_key,
            creator_type=creator_type,
            creator_id=creator_id,
            display_name=display_name,
            description=args.description,
            timeout_seconds=args.timeout,
        )
    except Exception as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    if args.json:
        print(json.dumps(result, indent=2))
    else:
        print(result["rbxassetid"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
