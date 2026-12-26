#!/usr/bin/env python3
"""Writes Resources/WhitePaper/paper.json from bitcoin.pdf beside it: the prose of each section, and where each
section starts on its page. Figures, sums and code are left to the pages. Needs Poppler (pdftotext)."""
import json, pathlib, re, subprocess

FOLDER = pathlib.Path(__file__).parent / "Resources" / "WhitePaper"
NAMES = ["Abstract", "Introduction", "Transactions", "Timestamp Server", "Proof-of-Work", "Network", "Incentive",
         "Reclaiming Disk Space", "Simplified Payment Verification", "Combining and Splitting Value", "Privacy",
         "Calculations", "Conclusion", "References"]


def read(mode):
    return subprocess.run(["pdftotext", mode, FOLDER / "bitcoin.pdf", "-"], check=True, capture_output=True, text=True).stdout


def places():
    """Where each page's text ends, and each section's page and top, in points from the top of the page."""
    ends, starts = [], [[0, 0]]
    for number, page in enumerate(read("-bbox").split("<page ")[1:]):
        words = [(float(x), float(top), float(bottom), text) for x, top, bottom, text in
                 re.findall(r'xMin="([\d.]+)" yMin="([\d.]+)" xMax="[\d.]+" yMax="([\d.]+)">(.*?)<', page)]
        # Below 700 points there is only the page number.
        ends.append(round(max(bottom for _, _, bottom, _ in words if bottom < 700), 1))
        for x, top, _, text in words:
            heading = re.fullmatch(r"(\d+)\.", text)
            if x < 112 and (heading and int(heading[1]) == len(starts) or text == "References"):
                starts.append([number, round(top, 1)])
    return ends, starts


def prose():
    sections, wide = [], False
    for line in read("-layout").replace("\f", "\n").split("\n"):
        text = line.strip()
        heading = re.match(r"(\d+)\.\s+(\S.*)$", line)
        if text.startswith("Abstract."):
            sections.append([text[10:]])
        elif heading and int(heading[1]) == len(sections):
            assert heading[2] == NAMES[len(sections)]
            sections.append([])
        elif text == "References":
            break
        elif sections and text:
            section, indent = sections[-1], len(line) - len(line.lstrip())
            if len(sections) == 1:
                section[0] += " " + text
            elif re.match(r"\d\)", text):
                section.append(re.sub(r"^(\d)\)\s+", r"\1. ", text))
            elif text.startswith("chain, using the hash"):
                section[-1] += " " + text
            elif indent <= 4 and not (indent and len(text) < 60) and "  " not in text:
                if indent == 0 and section and (wide or not section[-1].endswith((".", ":"))):
                    section[-1] += ("" if section[-1].endswith("-") else " ") + text
                else:
                    section.append(text)
                wide = len(text) > 78
    # The rest of Calculations is sums, code and tables.
    sums = sections[11]
    sections[11] = sums[:next(i for i, words in enumerate(sums) if "as follows [8]" in words) + 1]
    return sections


ends, starts = places()
words = prose()
assert len(starts) == len(NAMES) and len(words) == len(NAMES) - 1
sections = [{"name": name, "page": page, "top": top, "text": words[i] if i < len(words) else []}
            for i, (name, (page, top)) in enumerate(zip(NAMES, starts))]
(FOLDER / "paper.json").write_text(json.dumps({"ends": ends, "sections": sections}, indent=1, ensure_ascii=False) + "\n")
