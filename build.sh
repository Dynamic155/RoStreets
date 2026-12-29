#!/bin/sh
# Builds SlipstreamStreets.rbxlx. Rojo does not know these newer settings yet, so they are added here:
#   Workspace.UseFixedSimulation = Enabled
#   Lighting.Technology = Future (left out, Studio takes it for a place from years ago and offers to convert it),
#   Lighting.LightingStyle = Realistic, PrioritizeLightingQuality = true, ExtendLightRangeTo120 = Enabled
set -e
rojo build -o SlipstreamStreets.rbxlx
sed -i.bak \
	-e 's|<float name="Gravity">|<token name="UseFixedSimulation">2</token>\n      <float name="Gravity">|' \
	-e 's|<float name="GeographicLatitude">|<token name="Technology">4</token>\n      <token name="LightingStyle">0</token>\n      <bool name="PrioritizeLightingQuality">true</bool>\n      <token name="ExtendLightRangeTo120">2</token>\n      <float name="GeographicLatitude">|' \
	SlipstreamStreets.rbxlx
rm SlipstreamStreets.rbxlx.bak
