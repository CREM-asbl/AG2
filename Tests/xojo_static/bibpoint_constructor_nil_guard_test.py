"""Static guard test for issue #99 (BiBPoint.Constructor NilObjectException).

Crash chain: Shape.Constructor(ol, EL) -> XMLReadPoints ->
XMLReadPoint (nil when GetShape non-nil non-point) -> Points.append nil ->
updatecoord (points(i).bpt deref) -> createcoord -> BiBPoint.Constructor(s)
appends nil bpt -> First.Distance(Second) crashes.
"""

from pathlib import Path

BASE = Path(__file__).resolve().parent.parent.parent
BIBPOINT = BASE / "Calculation classes/BiBPoint.xojo_code"
NBPOINT = BASE / "Calculation classes/nBpoint.xojo_code"
SHAPE = BASE / "Shape Classes/Shapes/Shape.xojo_code"
BASICPOINT = BASE / "Calculation classes/BasicPoint.xojo_code"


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


def assert_guard_before_deref(body: str, guard: str, derefs: list, method: str) -> None:
    g = body.find(guard)
    assert g != -1, f"{method}: missing guard {guard!r}"
    hits = [p for d in derefs for p in [body.find(d)] if p != -1]
    assert hits, f"{method}: no deref marker found"
    assert g < min(hits), f"{method}: guard {guard!r} must precede first deref"


def test_xmlreadpoint_guards_nil_el_and_s():
    body = _body(SHAPE, "Function XMLReadPoint(EL as XMLElement)")
    assert "if el = nil then" in body
    assert "if s = nil then" in body
    assert_guard_before_deref(body, "if s = nil then", ["s.std"], "XMLReadPoint")


def test_xmlreadpoints_skips_nil():
    body = _body(SHAPE, "Sub XMLReadPoints(Temp as XMLElement)")
    assert "if temp = nil then" in body
    assert "childcount" in body
    assert "if s = nil then" in body
    assert "continue" in body or "return" in body


def test_updatecoord_guards_bounds_and_nil():
    body = _body(SHAPE, "Sub updatecoord()")
    assert "if coord = nil then" in body
    assert "points(i) = nil" in body or "points(i) <> nil" in body
    assert ".bpt = nil" in body or ".bpt <> nil" in body
    assert "ubound" in body


def test_bibpoint_shape_ctor_guards_nil_shape():
    body = _body(BIBPOINT, "Sub Constructor(s as shape)")
    assert "if s = nil then" in body
    assert_guard_before_deref(body, "if s = nil then", ["s.npts", "s.points("], "BiBPoint.Ctor")


def test_bibpoint_shape_ctor_validates_points():
    body = _body(BIBPOINT, "Sub Constructor(s as shape)")
    assert "ubound(s.points)" in body
    assert "s.points(i) = nil" in body or "s.points(i) <> nil" in body
    assert ".bpt = nil" in body or ".bpt <> nil" in body


def test_nbpoint_shape_ctor_guards_nil():
    body = _body(NBPOINT, "Sub Constructor(s as shape)")
    assert "if s = nil then" in body
    assert "s.points(i) = nil" in body or "s.points(i) <> nil" in body


def test_first_second_bounds_guard():
    for fn in ("Function First() As basicPoint", "Function Second() As BasicPoint"):
        body = _body(BIBPOINT, fn)
        assert "ubound(tab)" in body or "taille" in body
        assert "return nil" in body


def test_setlongueur_guards_nil():
    body = _body(BIBPOINT, "Sub Setlongueur()")
    assert "first = nil" in body or "first <> nil" in body
    assert "second = nil" in body or "second <> nil" in body
    assert "distance" in body


def test_basicpoint_distance_guards_nil_operand():
    body = _body(BASICPOINT, "Function Distance(a as BasicPoint)")
    assert "if a = nil then" in body


if __name__ == "__main__":
    test_xmlreadpoint_guards_nil_el_and_s()
    test_xmlreadpoints_skips_nil()
    test_updatecoord_guards_bounds_and_nil()
    test_bibpoint_shape_ctor_guards_nil_shape()
    test_bibpoint_shape_ctor_validates_points()
    test_nbpoint_shape_ctor_guards_nil()
    test_first_second_bounds_guard()
    test_setlongueur_guards_nil()
    test_basicpoint_distance_guards_nil_operand()
    print("OK")
