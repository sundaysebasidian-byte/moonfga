#!/usr/bin/env python3
"""Exercise CLI arguments and tuple loading through the actual command."""
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent.parent
MODEL = ROOT / "examples/basic/model.fga"
EXECUTABLE = ROOT / "_build/native/debug/build/cmd/main/main.exe"
CHECK = (
    "check", f"--model={MODEL}", "--object=document:budget",
    "--relation=viewer", "--user=user:alice", "--json",
)


def run(*args, cwd=ROOT, code=0, message=None):
    result = subprocess.run(
        [str(EXECUTABLE), *map(str, args)],
        cwd=cwd, text=True, capture_output=True,
    )
    assert result.returncode == code, (args, result.returncode, result.stdout, result.stderr)
    if message is not None:
        assert message in result.stdout, (args, result.stdout, result.stderr)
    return result.stdout


def main():
    subprocess.run(["moon", "build", "--target", "native", "--debug", "cmd/main"],
                   cwd=ROOT, check=True)
    run("validate", "--jsno", code=2, message="unknown option --jsno")
    run("validate", "--json=no", code=2, message="--json does not take a value")
    run("check", "--model", "--json", code=2, message="--model requires a value")
    run(*CHECK, "--model", "elsewhere", code=2, message="--model cannot be repeated")
    assert "Usage:" in run("validate", "-h")
    with tempfile.TemporaryDirectory(prefix="moonfga-cli-") as directory:
        path = Path(directory)
        readme_policy = path / "--policy"
        readme_policy.write_bytes(MODEL.read_bytes())
        # '--' and flag-looking basename pass through arguments as ordinary path text.
        assert run("validate", "--", "--policy", cwd=path).strip() == "model is valid"
        converted = json.loads(run("transform", MODEL, "--to=json"))
        assert converted["schema_version"] == "1.1"

        context = path / "ctx.json"
        context.write_text("[]", encoding="utf-8")
        run(*CHECK, "--context={}", f"--context-file={context}", code=2,
            message="use only one of --context and --context-file")
        run(*CHECK, f"--context-file={context}", code=2,
            message=f"--context-file {context} must contain a JSON object")

        tuple_text = path / "tuples.txt"
        tuple_text.write_text("# comment\n\nwrong\n", encoding="utf-8")
        run(*CHECK, f"--store={tuple_text}", code=1, message="E2000 at 3:1:")
        tuple_json = path / "tuples.json"
        record = {"object": "document:budget", "relation": "viewer", "user": "user:alice"}
        tuple_json.write_text(json.dumps([record, None]), encoding="utf-8")
        run(*CHECK, f"--store={tuple_json}", code=1, message="tuple #2:")
        conditional = {**record, "condition": {"name": ""}}
        tuple_json.write_text(json.dumps([conditional]), encoding="utf-8")
        run(*CHECK, f"--store={tuple_json}", code=1, message="condition name cannot be empty")

        model_json = path / "model.json"
        model_json.write_text(json.dumps(converted), encoding="utf-8-sig")
        assert run("validate", model_json).strip() == "model is valid"
        tuple_json.write_text(json.dumps([record]), encoding="utf-8-sig")
        assert json.loads(run(*CHECK, f"--store={tuple_json}")) == {"allowed": True}

        tuple_yaml = path / "tuples.yml"
        tuple_yaml.write_text("tuples: []\n---\ntuples: []\n", encoding="utf-8")
        run(*CHECK, f"--store={tuple_yaml}", code=2, message="expected one YAML tuple document")
    print("CLI argument, diagnostic and import regressions passed")


if __name__ == "__main__":
    main()
