import re
import subprocess
import os

md_path = r"c:\Users\saira\OneDrive\Desktop\Tally Shop\tally_shop\docs\COMPLETE_SYSTEM_DOCUMENTATION.md"
html_path = r"c:\Users\saira\OneDrive\Desktop\Tally Shop\tally_shop\docs\COMPLETE_SYSTEM_DOCUMENTATION.html"
pdf_path = r"c:\Users\saira\OneDrive\Desktop\Tally Shop\tally_shop\docs\COMPLETE_SYSTEM_DOCUMENTATION.pdf"
root_pdf_path = r"c:\Users\saira\OneDrive\Desktop\Tally Shop\tally_shop\COMPLETE_SYSTEM_DOCUMENTATION.pdf"
chrome_path = r"C:\Program Files\Google\Chrome\Application\chrome.exe"

with open(md_path, "r", encoding="utf-8") as f:
    lines = f.readlines()

html_body = []
in_code = False
in_table = False
table_header_done = False

for line in lines:
    raw = line.rstrip("\r\n")
    
    # Code block toggle
    if raw.startswith("```"):
        if in_code:
            html_body.append("</code></pre>")
            in_code = False
        else:
            lang = raw[3:].strip()
            html_body.append(f"<pre><code class='language-{lang}'>")
            in_code = True
        continue
    
    if in_code:
        escaped = raw.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        html_body.append(escaped)
        continue

    # Tables
    if raw.startswith("|") and raw.endswith("|"):
        cells = [c.strip() for c in raw[1:-1].split("|")]
        # Check if delimiter row
        if all(re.match(r"^:?-+:?$", c) for c in cells):
            continue
        if not in_table:
            html_body.append("<div class='table-container'><table>")
            in_table = True
            table_header_done = False
        
        if not table_header_done:
            html_body.append("<thead><tr>")
            for c in cells:
                # inline format
                c_fmt = re.sub(r"\*\*(.*?)\*\*", r"<strong>\1</strong>", c)
                c_fmt = re.sub(r"`(.*?)`", r"<code>\1</code>", c_fmt)
                html_body.append(f"<th>{c_fmt}</th>")
            html_body.append("</tr></thead><tbody>")
            table_header_done = True
        else:
            html_body.append("<tr>")
            for c in cells:
                c_fmt = re.sub(r"\*\*(.*?)\*\*", r"<strong>\1</strong>", c)
                c_fmt = re.sub(r"`(.*?)`", r"<code>\1</code>", c_fmt)
                c_fmt = c_fmt.replace("<br>", "<br/>")
                html_body.append(f"<td>{c_fmt}</td>")
            html_body.append("</tr>")
        continue
    else:
        if in_table:
            html_body.append("</tbody></table></div>")
            in_table = False
            table_header_done = False

    # Empty line
    if not raw.strip():
        html_body.append("<p class='spacer'></p>")
        continue

    # Headings
    if raw.startswith("# "):
        html_body.append(f"<h1 class='doc-title'>{raw[2:].strip()}</h1>")
        continue
    elif raw.startswith("## "):
        html_body.append(f"<h2 class='section-title'>{raw[3:].strip()}</h2>")
        continue
    elif raw.startswith("### "):
        html_body.append(f"<h3 class='sub-title'>{raw[4:].strip()}</h3>")
        continue
    elif raw.startswith("#### "):
        html_body.append(f"<h4>{raw[5:].strip()}</h4>")
        continue
    elif raw.startswith("---"):
        html_body.append("<hr class='divider'/>")
        continue

    # Bullet lists
    if raw.strip().startswith("- ") or raw.strip().startswith("* "):
        item_text = raw.strip()[2:]
        item_text = re.sub(r"\*\*(.*?)\*\*", r"<strong>\1</strong>", item_text)
        item_text = re.sub(r"`(.*?)`", r"<code>\1</code>", item_text)
        html_body.append(f"<li class='bullet-item'>{item_text}</li>")
        continue

    # Numbered lists
    m_num = re.match(r"^(\d+)\.\s+(.*)$", raw.strip())
    if m_num:
        num = m_num.group(1)
        item_text = m_num.group(2)
        item_text = re.sub(r"\*\*(.*?)\*\*", r"<strong>\1</strong>", item_text)
        item_text = re.sub(r"`(.*?)`", r"<code>\1</code>", item_text)
        html_body.append(f"<div class='num-item'><strong>{num}.</strong> {item_text}</div>")
        continue

    # Normal paragraph
    p_text = raw
    p_text = re.sub(r"\*\*(.*?)\*\*", r"<strong>\1</strong>", p_text)
    p_text = re.sub(r"`(.*?)`", r"<code>\1</code>", p_text)
    html_body.append(f"<p>{p_text}</p>")

if in_table:
    html_body.append("</tbody></table></div>")

full_html = f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<title>Tally Shop — Complete System Documentation</title>
<style>
    @page {{
        size: A4;
        margin: 18mm 16mm 18mm 16mm;
        @bottom-center {{
            content: counter(page);
        }}
    }}
    body {{
        font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
        color: #1e293b;
        line-height: 1.6;
        font-size: 13px;
        background: #ffffff;
        margin: 0;
        padding: 0;
    }}
    .doc-title {{
        font-size: 26px;
        color: #0f172a;
        border-bottom: 3px solid #3b82f6;
        padding-bottom: 8px;
        margin-top: 0;
        margin-bottom: 8px;
        text-transform: uppercase;
        letter-spacing: 0.5px;
    }}
    .section-title {{
        font-size: 18px;
        color: #1e3a8a;
        border-bottom: 1.5px solid #cbd5e1;
        padding-bottom: 4px;
        margin-top: 28px;
        margin-bottom: 12px;
        page-break-after: avoid;
    }}
    .sub-title {{
        font-size: 15px;
        color: #0369a1;
        margin-top: 18px;
        margin-bottom: 6px;
        page-break-after: avoid;
    }}
    p {{
        margin: 6px 0;
        text-align: justify;
    }}
    .spacer {{
        height: 4px;
        margin: 0;
    }}
    .divider {{
        border: 0;
        border-top: 1px solid #e2e8f0;
        margin: 16px 0;
    }}
    .table-container {{
        width: 100%;
        margin: 12px 0;
        page-break-inside: avoid;
    }}
    table {{
        width: 100%;
        border-collapse: collapse;
        font-size: 11.5px;
    }}
    th, td {{
        border: 1px solid #cbd5e1;
        padding: 6px 10px;
        text-align: left;
        vertical-align: top;
    }}
    th {{
        background-color: #f1f5f9;
        color: #0f172a;
        font-weight: 600;
    }}
    tr:nth-child(even) {{
        background-color: #f8fafc;
    }}
    pre {{
        background-color: #0f172a;
        color: #e2e8f0;
        padding: 12px;
        border-radius: 4px;
        font-family: "Cascadia Code", "Consolas", "Courier New", monospace;
        font-size: 11px;
        overflow-x: auto;
        white-space: pre-wrap;
        word-wrap: break-word;
        margin: 10px 0;
        page-break-inside: avoid;
    }}
    code {{
        font-family: "Cascadia Code", "Consolas", monospace;
        background-color: #f1f5f9;
        color: #be185d;
        padding: 1px 4px;
        border-radius: 3px;
        font-size: 11.5px;
    }}
    pre code {{
        background: transparent;
        color: inherit;
        padding: 0;
    }}
    .bullet-item {{
        margin-left: 18px;
        margin-bottom: 4px;
    }}
    .num-item {{
        margin-left: 8px;
        margin-bottom: 6px;
    }}
    .badge {{
        display: inline-block;
        padding: 2px 6px;
        border-radius: 3px;
        font-size: 10px;
        font-weight: bold;
    }}
</style>
</head>
<body>
{"".join(html_body)}
</body>
</html>
"""

with open(html_path, "w", encoding="utf-8") as f:
    f.write(full_html)

print("HTML generated at", html_path)

# Execute Chrome to render PDF
cmd = [
    chrome_path,
    "--headless",
    "--disable-gpu",
    f"--print-to-pdf={pdf_path}",
    "--no-pdf-header-footer",
    html_path
]

res = subprocess.run(cmd, capture_output=True, text=True)
print("Chrome PDF output:", res.returncode)

if os.path.exists(pdf_path):
    print("PDF successfully created at", pdf_path)
    import shutil
    shutil.copyfile(pdf_path, root_pdf_path)
    print("PDF copied to root at", root_pdf_path)
else:
    print("PDF creation failed:", res.stderr)
