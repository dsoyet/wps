# /// script
# dependencies = ["pymupdf", "python-docx", "python-pptx", "openpyxl"]
# ///
"""Validate collected outputs, using original rendered pages for comparisons."""
import hashlib
import json
import sys
from pathlib import Path

import pymupdf
from docx import Document
from openpyxl import load_workbook
from pptx import Presentation

run = Path(sys.argv[1])
control = Path("dist/control")
result = {}


def check(name, condition, evidence):
    result[name] = {"status": "PASS" if condition else "FAIL", "evidence": evidence}


doc = Document(run / "filled.docx")
original = (run / "form.docx").read_bytes()
text = "".join(p.text for p in doc.paragraphs)
check("W02", original == (control / "form.docx").read_bytes()
      and "验收 Sample 23196" in text and len(doc.inline_shapes) == 1
      and doc.tables[0].cell(1, 1).text == "17"
      and doc.sections[0].header.paragraphs[0].text == "Inventory 23196"
      and doc.sections[0].footer.paragraphs[0].text == "Local review",
      [text, hashlib.sha256(original).hexdigest()])

book = load_workbook(run / "items.xlsx")
sheet = book["Items"]
values = load_workbook(run / "items.xlsx", data_only=True)
check("E01", sheet["B3"].value == 5 and str(sheet.merged_cells) == "A1:C1"
      and sheet["A1"].fill.fgColor.rgb[-6:] == "77BBEE", sheet["A1"].fill.fgColor.rgb)
rule = sheet.data_validations.dataValidation[0]
check("E02", sheet.auto_filter.ref == "A2:C4" and str(rule.sqref) == "B3:B4"
      and rule.type == "whole" and rule.formula1 == "1" and rule.formula2 == "99"
      and sheet["C3"].value == "=B3*7" and book["Total"]["A2"].value == "复核"
      and values["Items"]["C3"].value == 35 and values["Total"]["A1"].value == 63,
      [sheet.auto_filter.ref, str(rule.sqref), values["Total"]["A1"].value])

slides = Presentation(run / "review.pptx").slides
check("P01-pptx", len(slides) == 2 and "测试 23196" in slides[0].shapes.title.text
      and all(any(s.shape_type == 13 for s in page.shapes) for page in slides),
      [page.shapes.title.text for page in slides])
legacy = (run / "legacy.log").read_text(encoding="utf-8-sig", errors="replace")
for case, app in {"W01": "KWPS", "W03": "KWPS", "E03": "KET", "P01": "KWPP"}.items():
    check(case, case + " reopened" in legacy and app + " success" in legacy
          and app + " failed" not in legacy, "legacy.log")

for file, markers in {"writer": ["蓝色", "验收"], "sheet": ["35"],
                      "slides": ["23196", "汇总"], "filled": ["蓝色", "验收"]}.items():
    with pymupdf.open(run / (file + ".pdf")) as pdf, pymupdf.open(control / (file + ".pdf")) as ref:
        ok = len(pdf) == len(markers)
        evidence = []
        for i, page in enumerate(pdf):
            raster = page.get_pixmap()
            raster.save(str(run / f"{file}-{i}.png"))
            digest = hashlib.sha256(raster.samples).hexdigest()
            content = page.get_text().strip()
            size = [round(page.rect.width), round(page.rect.height)]
            ok &= (i < len(markers) and markers[i] in content
                   and size == ([842, 595] if file == "slides" else [595, 842])
                   and raster.samples == ref[i].get_pixmap().samples)
            evidence.append([size, content, digest])
        check("R02" if file == "filled" else "R01-" + file, ok, evidence)
(run / "checks.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
failed = [name for name, row in result.items() if row["status"] != "PASS"]
print("Failed checks", failed)
sys.exit(bool(failed))
