"""渦巻きの大陸の設計図 (world/whorl.gd) の const を読む。数はあちらにだけ書く"""
import json, re
from pathlib import Path
_text = re.sub(r"#[^\n]*", "", (Path(__file__).parent / "whorl.gd").read_text())
globals().update({k: json.loads(v) for k, v in re.findall(r"^const (\w+) := (.+?)\s*(?=^const|^static)", _text, re.S | re.M)})
