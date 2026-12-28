"""Collects what fleet.py measured on each car into src/shared/Garage/Fleet.luau.
Run from the repo root, after fleet.py has been run for every car:  python3 tools/fleet_facts.py"""
import json


def lua(value, inner=False):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return f"{round(value, 3):g}"
    if isinstance(value, dict):
        return "{ " + ", ".join((f'["{k}"]' if not k.isidentifier() else k) + f" = {lua(v)}" for k, v in value.items()) + " }"
    if len(value) == 3 and all(isinstance(v, (int, float)) for v in value):
        return f"v({', '.join(lua(v) for v in value)})"
    return "{ " + ", ".join(lua(v) for v in value) + " }"


with open("src/shared/Garage/Fleet.luau", "w") as f:
    f.write("--!strict\n-- Written by tools/fleet_facts.py: where everything is on the cars that tools/fleet.py models. In metres.\n-- low, high, pipes, tubes and everything called ...At, eye, bonnet and smoke have z backwards; the rest has z ahead.\nlocal v = vector.create\nlocal Fleet: { [string]: any } = {}\n")
    for name in ("hatch", "muscle", "super", "offroad", "van", "lorry", "cruiser", "neon", "kei", "wagon", "rally", "sedan", "roadster", "taxi"):
        data = json.load(open(f"tools/.fleet/{name}.json"))
        data.pop("views", None)
        f.write(f"Fleet.{name} = {{\n" + "".join(f"\t{k} = {lua(x)},\n" for k, x in data.items()) + "}\n")
    f.write("return Fleet\n")
