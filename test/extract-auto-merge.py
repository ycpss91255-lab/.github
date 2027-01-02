from pathlib import Path

import yaml

path = Path(__file__).resolve().parents[1] / ".github/workflows/auto-merge.yml"
workflow = yaml.safe_load(path.read_text())
job = workflow["jobs"]["merge"]
script, = [step["run"] for step in job["steps"]]
assert "${{" not in script
print(script)
