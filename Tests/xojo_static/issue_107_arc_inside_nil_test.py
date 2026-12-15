"""Static regression test for issue #107 (Arc.Inside NilObjectException).

Crash chain (log 2026-12-08, Construction on Arc n30):
Intersec.computeinter -> Arc.Inside(bptinters(i,j)) -> Arc.computeangle
-> nBpoint.computeangle -> Globals.Getangle -> NilObjectException.

Root cause: commit 64cdf60 made tangency (line/circle k=1) store a single
point: bptinters(i,0)=b, bptinters(i,1)=nil. But init() sets val()=true and
computeinterlines_circle case 1 never clears val(i,1). The arc filter in
computeinter then calls arc(sh2).inside(nil) -> Getangle(tab(0), nil)
-> q-p on nil -> NilObjectException. Xojo `And` does not short-circuit,
so val cannot protect the call.
"""

from pathlib import Path

BASE = Path(__file__).resolve().parent.parent.parent
INTERSEC = BASE / "Listes/Intersec Classes/Intersec.xojo_code"
ARC = BASE / "Shape Classes/Circle/Arc.xojo_code"
NBPOINT = BASE / "Calculation classes/nBpoint.xojo_code"
GLOBALS = BASE / "Resources/Globals.xojo_code"


def extract_method(text: str, marker: str, end_marker: str = "#tag EndMethod") -> str:
    low = text.lower()
    start = low.find(marker.lower())
    if start == -1:
        raise AssertionError(f"method marker not found: {marker!r}")
    end = low.find(end_marker.lower(), start)
    if end == -1:
        raise AssertionError(f"end marker not found after method: {marker!r}")
    return text[start:end]


def _body(path: Path, marker: str) -> str:
    assert path.is_file(), f"missing source file: {path}"
    return extract_method(path.read_text(encoding="utf-8"), marker).lower()


def test_tangency_case1_invalidates_empty_slot():
    body = _body(INTERSEC, "Sub computeinterlines_circle()")
    case1 = extract_method(body, "case 1", end_marker="case 2")
    assert "bptinters(i,1) = nil" in case1
    assert "val(i,1) = false" in case1, (
        "tangency slot 1 holds no point; val(i,1) must be false so "
        "computeinter / somevalidpoint / locatepoint never treat it as usable"
    )
    # slot 0 (real tangency point) must stay valid
    assert "val(i,0) = false" not in case1


def test_arc_filter_guards_nil_before_inside():
    body = _body(INTERSEC, "Sub computeinter()")
    assert "bptinters(i,j) = nil" in body or "bptinters(i,j) <> nil" in body, (
        "arc filter loop must nil-check bptinters(i,j) before calling Inside"
    )
    assert "inside(bptinters(i,j)" in body
    # nil check must precede the Inside call inside the loop
    loop_start = body.find("if sh2 isa arc then")
    assert loop_start != -1
    guard = body.find("bptinters(i,j)", loop_start)
    inside = body.find("inside(bptinters(i,j)", loop_start)
    assert guard != -1 and inside != -1 and guard < inside


def test_arc_inside_guards_nil_point():
    body = _body(ARC, "Function Inside(p as BasicPoint)")
    assert "if p = nil then" in body
    assert "return false" in body
    assert body.find("if p = nil then") < body.find("computeangle(p)")


def test_nbpoint_computeangle_guards_nil():
    body = _body(NBPOINT, "Function computeangle(p as basicpoint, orien as integer)")
    assert "if p = nil then" in body or "if tab(0) = nil then" in body
    assert "return 0" in body


def test_getangle_guards_nil():
    body = _body(GLOBALS, "Function Getangle(p as BasicPoint, q as BasicPoint)")
    assert "if p = nil then" in body or "if q = nil then" in body
    assert "return 0" in body


if __name__ == "__main__":
    test_tangency_case1_invalidates_empty_slot()
    test_arc_filter_guards_nil_before_inside()
    test_arc_inside_guards_nil_point()
    test_nbpoint_computeangle_guards_nil()
    test_getangle_guards_nil()
    print("OK")
