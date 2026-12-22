"""What is marked as changed, type by type. Values come from real Lynx source."""

import pytest
from lynx.main import run
from lynx.runtime.environment import Environment

from lynx_studio import describe as module
from lynx_studio.describe import describe


def values(before, after):
    env = Environment()
    run(f"a: {before}\nb: {after}", env)
    return env.get("a"), env.get("b")


def view(before, after):
    return describe(*values(before, after))


def rows(result):
    return [(row["change"], *(cell["text"] for cell in row["cells"])) for row in result["rows"]]


T = "[ 'id': 1, 2, 3; 'n': 'x', 'y', 'z' ]"


def test_table_edited_in_place_keeps_the_old_text():
    result = view(T, "[ 'id': 1, 2, 3; 'n': 'x', 'Q', 'z' ]")
    assert [row["change"] for row in result["rows"]] == ["same", "changed", "same"]
    assert result["rows"][1]["cells"][1] == {"type": "Text", "text": "Q", "old": "y"}


def test_table_rows_added_and_removed_stay_in_place():
    result = view(T, "[ 'id': 1, 3, 4, 5; 'n': 'x', 'z', 'w', 'v' ]")
    assert rows(result) == [
        ("same", "1", "x"), ("removed", "2", "y"), ("same", "3", "z"), ("added", "4", "w"), ("added", "5", "v"),
    ]  # fmt: skip


def test_table_reordered_shows_the_new_order_unmarked():
    result = view(T, "[ 'id': 3, 1, 2; 'n': 'z', 'x', 'y' ]")
    assert rows(result) == [("same", "3", "z"), ("same", "1", "x"), ("same", "2", "y")]


def test_table_with_duplicate_rows_removes_the_right_number():
    result = view("[ 'id': 1, 1, 1 ]", "[ 'id': 1, 1 ]")
    assert [row["change"] for row in result["rows"]] == ["same", "same", "removed"]


def test_table_columns_added_and_removed_do_not_mark_rows():
    result = view(T, "[ 'id': 1, 2, 3; 'new': 7, 8, 9 ]")
    assert [(c["name"], c["change"]) for c in result["columns"]] == [("id", "same"), ("new", "added"), ("n", "removed")]
    assert {row["change"] for row in result["rows"]} == {"same"}


def test_number_and_text_that_look_alike_differ():
    assert view("[ 'id': 1, 7 ]", "[ 'id': 1, '7' ]")["rows"][1]["change"] == "changed"


def test_long_tables_are_cut_but_counted(monkeypatch):
    monkeypatch.setattr(module, "ROW_LIMIT", 2)
    result = view(T, T)
    assert (len(result["rows"]), result["total"], result["hidden"]) == (2, 3, 1)


def test_array():
    result = view("1, 2, 3", "1, 3")
    assert [(i["change"], i["cells"][0]["text"]) for i in result["items"]] == [
        ("same", "1"), ("removed", "2"), ("same", "3"),
    ]  # fmt: skip


def test_graph():
    result = view("a('x') -> b: 'l'", "a('X') -> b: 'm'; b -> c")
    assert {n["id"]: (n["change"], n["old"]) for n in result["nodes"]} == {
        "a": ("changed", "x"), "b": ("same", None), "c": ("added", None),
    }  # fmt: skip
    assert [(e["from"], e["to"], e["change"], e["old"]) for e in result["edges"]] == [
        ("a", "b", "changed", "l"), ("b", "c", "added", None),
    ]  # fmt: skip


def flat(entries, path=""):
    for entry in entries:
        yield path + entry["key"], entry["change"]
        yield from flat(entry["entries"] or [], f"{path}{entry['key']}.")


def test_map_marks_only_what_changed_inside_a_branch():
    result = view("{ 'a': 1; 'm': { 'x': 1; 'y': 2 }; 'z': 0 }", "{ 'a': 1; 'm': { 'x': 5; 'y': 2 }; 'k': 3 }")
    assert dict(flat(result["entries"])) == {
        "a": "same", "m": "same", "m.x": "changed", "m.y": "same", "k": "added", "z": "removed",
    }  # fmt: skip


@pytest.mark.parametrize(("before", "after"), [("{ 'm': 1 }", "{ 'm': { 'x': 1 } }"), ("{}", "{ 'm': { 'x': 1 } }")])
def test_a_new_branch_marks_its_entries_added(before, after):
    assert dict(flat(view(before, after)["entries"]))["m.x"] == "added"


def test_a_removed_branch_is_removed_all_the_way():
    assert dict(flat(view("{ 'm': { 'x': 1 } }", "{}")["entries"]))["m"] == "removed"


def test_another_type_is_shown_unmarked():
    assert view(T, "5") == {"type": "Number", "value": {"type": "Number", "text": "5"}}
