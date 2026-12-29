# /// script
# dependencies = ["python-docx", "openpyxl", "python-pptx", "pillow"]
# ///
from pathlib import Path

from docx import Document
from docx.shared import Cm
from openpyxl import Workbook
from openpyxl.styles import PatternFill
from openpyxl.worksheet.datavalidation import DataValidation
from PIL import Image, ImageDraw
from pptx import Presentation
from pptx.util import Inches

out = Path(__file__).resolve().parents[1] / "dist" / "fixtures"
out.mkdir(parents=True, exist_ok=True)
mark = out / "mark.png"
image = Image.new("RGB", (120, 60), "#114477")
ImageDraw.Draw(image).ellipse((40, 10, 80, 50), fill="#f6ce55")
image.save(mark)

doc = Document()
section = doc.sections[0]
section.page_width, section.page_height = Cm(21), Cm(29.7)
section.header.paragraphs[0].text = "Inventory 23196"
section.footer.paragraphs[0].text = "Local review"
doc.add_heading("入库单 Item list", 0)
table = doc.add_table(rows=2, cols=2)
table.style = "Table Grid"
table.cell(0, 0).text = "Name"
table.cell(0, 1).text = "Count"
table.cell(1, 0).text = "蓝色"
table.cell(1, 1).text = "17"
doc.add_picture(str(mark), width=Cm(3))
doc.add_page_break()
doc.add_heading("第二页 Approval", 1)
doc.add_paragraph("Signed by: ")
doc.save(out / "form.docx")

book = Workbook()
sheet = book.active
sheet.title = "Items"
sheet.merge_cells("A1:C1")
sheet["A1"] = "库存 Stock"
sheet["A1"].fill = PatternFill("solid", fgColor="FF77BBEE")
sheet.append(["Item", "Count", "Cost"])
sheet.append(["Blue", 3, "=B3*7"])
sheet.append(["Red", 4, "=B4*7"])
sheet.auto_filter.ref = "A2:C4"
rule = DataValidation(type="whole", operator="between", formula1=1, formula2=99)
rule.showErrorMessage = True
sheet.add_data_validation(rule)
rule.add("B3:B4")
book.create_sheet("Total")["A1"] = "=SUM(Items!C3:C4)"
book.save(out / "items.xlsx")

deck = Presentation()
for title in ["Local review", "汇总 Total"]:
    slide = deck.slides.add_slide(deck.slide_layouts[5])
    slide.shapes.title.text = title
    slide.shapes.add_picture(str(mark), Inches(3), Inches(2), width=Inches(4))
deck.save(out / "review.pptx")

