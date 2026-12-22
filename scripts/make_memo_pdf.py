"""Convert the rendered memo HTML to PDF with headless Chromium (Playwright).
Used because a LaTeX install is not required for the rest of the project. Optional; run_project.R calls it if available."""
import sys
from pathlib import Path
from playwright.sync_api import sync_playwright
root = Path(__file__).resolve().parent.parent
html = root / "reports" / "Hospital_Demand_Planning_Memo.html"
pdf = root / "reports" / "Hospital_Demand_Planning_Memo.pdf"
with sync_playwright() as p:
    b = p.chromium.launch(); pg = b.new_page()
    pg.goto(html.as_uri()); pg.wait_for_load_state("networkidle")
    pg.pdf(path=str(pdf), format="A4", print_background=True, margin={"top": "12mm", "bottom": "12mm", "left": "13mm", "right": "13mm"})
    b.close()
print("wrote", pdf)
