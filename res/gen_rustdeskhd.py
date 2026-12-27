# /// script
# dependencies = ["resvg-py==0.6.0"]
# ///
"""Run uv run res/gen_rustdeskhd.py to render only RustDeskHD launcher layers."""
from pathlib import Path
from xml.etree import ElementTree as ET

from resvg_py import svg_to_bytes

flutter = Path(__file__).resolve().parents[1] / "flutter"
out = flutter / "android/app/src/main/res/drawable-xxxhdpi"
out.mkdir(exist_ok=True)
ET.register_namespace("", "http://www.w3.org/2000/svg")
svg = ET.parse(flutter / "assets/rustdeskhd.svg").getroot()


def render(name, size):
    png = svg_to_bytes(svg_string=ET.tostring(svg, encoding="unicode"), width=size, height=size)
    (out / f"rustdeskhd_{name}.png").write_bytes(png)


render("legacy", 192)
background = svg.find("./*[@id='background']")
background.set("rx", "292")
mark = svg.find("./*[@id='mark']")
mark.set("transform", "translate(58.4 58.4) scale(.8)")
render("round", 192)
del mark.attrib["transform"]
svg.remove(background)
# Keep the entire mark within the central 66 dp circle of the 108 dp layer.
svg.set("viewBox", "-259 -259 1102 1102")
render("mark", 432)
