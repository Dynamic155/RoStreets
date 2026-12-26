"""Lets one vehicle's script use pieces of another's without running all of it.

take(namespace, "soft", "dial") copies functions out of car_model.py; stretch(namespace, "# From", "# To") runs the
lines between two comments. Both work in the namespace of whoever asks."""
import ast
import os

SOURCE = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "car_model.py")).read()
FUNCTIONS = {node.name: ast.get_source_segment(SOURCE, node) for node in ast.parse(SOURCE).body if isinstance(node, ast.FunctionDef)}
for block in ast.parse(SOURCE).body:  # some are made inside "with option(...)"
    if isinstance(block, ast.With):
        for node in block.body:
            if isinstance(node, ast.FunctionDef):
                FUNCTIONS.setdefault(node.name, None)


def take(space, *names):
    for name in names:
        exec(FUNCTIONS[name], space)


def stretch(space, start, end):
    a = SOURCE.index(start)
    exec(SOURCE[a:SOURCE.index(end, a)], space)
