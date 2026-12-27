-- Writes docs/HOW_TO_PLAY.md from the pages of the book in the game. Run from the repo root: lune run tools/guide
local fs = require("@lune/fs")
local guide = require("../src/shared/Scoring/Guide")
local out = { "# How to play Slipstream Streets", "", "The same pages are in the game under Play > How to play, where Teach me starts a driving lesson on the road.", "Written by `tools/guide.luau` from `src/shared/Scoring/Guide.luau`; change it there." }
for _, chapter in guide do
	table.insert(out, `\n## {chapter.name}\n`)
	local hasKeys = false
	for _, line in chapter.lines do hasKeys = hasKeys or line.key ~= nil end
	table.insert(out, if hasKeys then "| | Keyboard | Gamepad | Phone | |\n|---|---|---|---|---|" else "")
	for _, line in chapter.lines do
		table.insert(out, if hasKeys then `| **{line.name}** | {line.key or ""} | {line.pad or ""} | {line.touch or ""} | {line.text} |` else `- **{line.name}**{if line.name:find("[?%.]$") then "" else "."} {line.text}`)
	end
end
fs.writeFile("docs/HOW_TO_PLAY.md", table.concat(out, "\n") .. "\n")
