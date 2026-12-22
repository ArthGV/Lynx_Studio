"""Export Lynx's surface syntax for the app's editor: `python -m lynx_studio.language`.

Everything is read from Lynx itself, so the editor cannot drift from the language.
"""

import json
from pathlib import Path
from typing import Any

from lynx.core.formats.csv_io import GRAPH_SCHEMA
from lynx.core.grammar import BLOCK_COMMENT, COMMENT, KEYWORDS
from lynx.core.lexer import IDENTIFIER, NUMBER, ORDERED_SYMBOLS, TEXT

OUTPUT = Path(__file__).parents[2] / "app/Sources/LynxStudio/Syntax/language.json"


def language() -> dict[str, Any]:
    return {
        "comment": COMMENT,
        "blockComment": BLOCK_COMMENT,
        "keywords": sorted(KEYWORDS),
        "symbols": ORDERED_SYMBOLS,
        "patterns": {"text": TEXT.pattern, "number": NUMBER.pattern, "identifier": IDENTIFIER.pattern},
        "graphHeader": GRAPH_SCHEMA,
    }


def render() -> str:
    return json.dumps(language(), indent=2, ensure_ascii=False) + "\n"


if __name__ == "__main__":
    OUTPUT.write_text(render(), encoding="utf-8")
