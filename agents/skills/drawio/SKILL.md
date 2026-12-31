---
name: drawio
description: >-
  Create or edit plain draw.io technical diagrams (system architecture, ERDs,
  flowcharts, sequence, class, state, network) and export to .drawio, PNG, SVG
  or PDF. Use for draw.io/.drawio and technical diagrams that show concepts
  clearly. Not for posters, infographics, UI mockups or styled graphics.
---

# drawio

Produce a native `.drawio`, then export or open it. Labels follow the `write`
skill. `<skill>` is this skill's directory.

| Author as | For | Desktop needed |
|---|---|---|
| Mermaid | flowchart, sequence, class, state, ER, gantt, mindmap, timeline, C4 | yes, to convert |
| XML | system architecture, network and custom technical layouts | no |

## Style

The diagram carries the meaning. Text only labels it. Plain technical diagrams
only, never styled UI mockups, posters or infographics (those use Open Artifacts
with the `ui` skill).

- Boxes and arrows first. A step, component or entity is a box with a short
  noun label. A relation, flow or call is an arrow, labelled with a verb only
  when the meaning is not obvious.
- No sentences inside shapes. A note that must exist sits beside the diagram,
  one line.
- Black strokes and text on white, no fill or light grey fill to group. One
  accent colour only where it marks the main path or a critical element.
  No gradients, shadows, glass, rounded-corner variety or decorative icons.
- One font, at most two sizes. Straight or orthogonal edges, no crossings
  where avoidable, consistent spacing on a grid.
- Mermaid gets `%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffffff','primaryBorderColor':'#000000','lineColor':'#000000','primaryTextColor':'#000000'}}}%%`.
  XML cells get `fillColor=#ffffff;strokeColor=#000000;fontColor=#000000;`.

## Pipeline

1. Author.
   - Mermaid: `drawio -x -f xml -o d.drawio d.mmd`, then delete `.mmd`. Never
     export Mermaid straight to PNG, it crashes.
   - XML: write `d.drawio` or use `scripts/diagram.py`
     (`Diagram(...).box/text/image/line/arrow`, then `.save`). Then run
     `python3 <skill>/scripts/repair_drawio.py d.drawio`.
   - Check with `python3 <skill>/scripts/lint_drawio.py d.drawio [MIN_FONT]`.
2. Deliver.
   - Default keeps `.drawio` and opens it.
   - Export: `drawio -x -f pdf|png|svg -e -b 10 -o d.drawio.pdf d.drawio`, then
     delete the source unless asked to keep it. `-s 2` scales, `--disable-gpu`
     for VMs.
   - For a markdown doc: `drawio -x -f svg -e -b 10 -o name.drawio.svg d.drawio`
     next to the doc, delete `d.drawio` (the SVG stays editable), embed with
     `![name](name.drawio.svg)`.
   - URL: `python3 <skill>/scripts/drawio_url.py d.drawio`. Huge diagrams may
     exceed URL limits.
3. Open with `xdg-open` or `open`, else print the path.

Names are lowercase-hyphenated (`login-flow`). Exports are
`name.drawio.png|svg|pdf`.

## CLI

`command -v drawio`, else on macOS `/Applications/draw.io.app/Contents/MacOS/drawio`
or under `~/Applications`. If absent, author XML, deliver `.drawio` or a URL,
and tell the user Desktop enables Mermaid, layouts and exports.

Auto-layout XML with `drawio -x -f xml --layout verticalFlow -o d.drawio d.drawio`.
Presets are `verticalFlow`, `horizontalFlow`, `verticalTree`,
`horizontalTree`, `radialTree`, `organic`, `libavoid` (edges only) or an ELK
JSON array. Not for Mermaid.

## XML

```xml
<mxGraphModel page="1" pageWidth="1600" pageHeight="900" background="#ffffff">
  <root><mxCell id="0"/><mxCell id="1" parent="0"/></root>
</mxGraphModel>
```

- No XML comments. Escape `&amp; &lt; &gt; &quot;`. Unique ids.
- Every edge needs `<mxGeometry relative="1" as="geometry" />`.
- Children of a container use `parent="<id>"` and relative coordinates.
- Shapes: never guess `mxgraph.*`. `python3 <skill>/scripts/find_shapes.py
  "aws4 lambda"` prints `title wxh style` (needs network).
- Complex XML: `https://raw.githubusercontent.com/jgraph/drawio-mcp/main/shared/xml-essentials.md`.

## Troubleshooting

| Symptom | Fix |
|---|---|
| CLI absent | XML plus `.drawio` or URL |
| Blank diagram | root ids `0` and `1`, run repair |
| Layout no-op | check preset or JSON array, update Desktop |
| GPU error | `--disable-gpu` |
