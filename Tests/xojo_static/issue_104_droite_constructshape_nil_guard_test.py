"""Static nil-guard test for Droite.ConstructShape / Fixecoord (issue #104)."""

from pathlib import Path

BASE = Path(__file__).resolve().parent.parent.parent
DROITE = BASE / "Shape Classes/Bipoint/Droite.xojo_code"

def extract_method(text, marker, end_marker="#tag EndMethod"):
    start = text.index(marker)
    end = text.index(end_marker, start)
    return text[start:end]

def test_droite_constructshape_guards_nil_constructedby():
    text = DROITE.read_text(encoding="utf-8")
    body = extract_method(text, "Sub ConstructShape()").lower()
    assert "if constructedby = nil then" in body
    assert "if constructedby.data = nil then" in body
    assert "if s = nil then" in body
    assert "if coord = nil then" in body
    assert "if points(1) = nil then" in body

def test_droite_fixecoord_guards_nil():
    text = DROITE.read_text(encoding="utf-8")
    body = extract_method(text, "Sub Fixecoord(p as Basicpoint, n as integer)").lower()
    assert "if points(i) = nil then" in body
    assert "continue" in body
    assert "if constructedby = nil then" in body
    assert "if nsk = nil then" in body

if __name__ == "__main__":
    test_droite_constructshape_guards_nil_constructedby()
    test_droite_fixecoord_guards_nil()
    print("OK")
