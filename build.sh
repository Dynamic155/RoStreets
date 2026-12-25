#!/bin/sh
# Builds RoStreets.rbxlx. Rojo does not know Workspace.UseFixedSimulation yet, so it is added here.
set -e
rojo build -o RoStreets.rbxlx
sed -i.bak 's|<float name="Gravity">|<token name="UseFixedSimulation">2</token>\n      <float name="Gravity">|' RoStreets.rbxlx
rm RoStreets.rbxlx.bak
