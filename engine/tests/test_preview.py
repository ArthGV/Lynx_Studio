"""One script against one real file, through the same entry point the app uses."""

import json
import os
import subprocess
import sys
from pathlib import Path

import pytest
from lynx.main import run

from lynx_studio.preview import Request, preview

TABLE = "id,name\n1,Ida\n2,Noor\n3,Sam\n"


@pytest.fixture(autouse=True)
def project(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    Path("t.csv").write_text(TABLE)
    return tmp_path


def live(body="", file="t.csv", name="data"):
    return preview(Request(file=file, name=name, source=f"{name}: read '{file}'\n{body}"))


def test_opening_a_file_changes_nothing():
    reply = live()
    assert reply["changed"] is False
    assert reply["output"] == TABLE
    assert {row["change"] for row in reply["view"]["rows"]} == {"same"}


def test_a_filter_marks_removed_rows_and_returns_the_text_to_save():
    reply = live("data: where data 'id' > 1")
    assert [row["change"] for row in reply["view"]["rows"]] == ["removed", "same", "same"]
    assert reply["changed"] is True
    assert reply["output"] == "id,name\n2,Noor\n3,Sam\n"


def test_the_data_can_have_another_name():
    assert live("rows: where rows 'id' = 2", name="rows")["output"] == "id,name\n2,Noor\n"


def test_printing_is_captured():
    assert live(">> len data")["printed"] == "[ 3, 2 ]\n"


@pytest.mark.parametrize(
    ("body", "line", "message"),
    [
        ("data: where data 'id' >", 2, "unexpected NEWLINE"),
        ("\ndata: where dta 'id' > 1", 3, "'dta' is not defined"),
        ("write data, 'x.csv'", 2, "'write' is not available here, use Apply to save"),
        ("if false\n  write data, 't.csv'", 3, "'write' is not available here, use Apply to save"),
    ],
)
def test_script_errors_carry_their_line(body, line, message):
    reply = live(body)
    assert (reply["view"], reply["output"]) == (None, None)
    assert (reply["error"]["line"], reply["error"]["message"]) == (line, message)


def test_the_word_write_is_fine_in_text_and_comments():
    assert live("// write this down\n>> 'write'")["error"] is None


@pytest.mark.parametrize("body", ["data: where data 'id' > 99", "data: 5", "data: map"])
def test_a_result_that_cannot_be_saved_is_still_shown(body):
    reply = live(body)
    assert reply["view"] is not None
    assert reply["output"] is None
    assert reply["error"]["line"] is None


def test_deleting_the_data_is_an_error():
    assert live("del data")["error"]["message"] == "'data' is not defined"


def test_a_missing_file_is_a_lynx_error():
    assert "file not found" in live(file="nope.csv")["error"]["message"]


def test_a_file_name_with_a_quote():
    Path("it's.csv").write_text(TABLE)
    reply = preview(Request(file="it's.csv", name="data", source="data: read 'it\\'s.csv'"))
    assert reply["output"] == TABLE


def test_yaml_comments_alone_are_not_a_change():
    Path("m.yaml").write_text("# note\na: 1\n")
    assert live(file="m.yaml")["changed"] is False


def test_the_project_is_never_touched(project):
    def snapshot():
        return {path.name: path.read_bytes() for path in project.iterdir()}

    before = snapshot()
    for body in ("data: where data 'id' > 1", "write data, 't.csv'", "data: 5", "data: where"):
        live(body)
    assert snapshot() == before


def test_the_command_speaks_json():
    request = {"file": "t.csv", "name": "data", "source": "data: read 't.csv'\n>> 'é'"}
    done = subprocess.run(
        [sys.executable, "-m", "lynx_studio"],
        input=json.dumps(request).encode(),
        capture_output=True,
        check=True,
        env={**os.environ, "PYTHONUTF8": "1"},
    )
    assert json.loads(done.stdout)["printed"] == "é\n"


def test_a_live_script_is_a_plain_lynx_program():
    run("data: read 't.csv'\ndata: where data 'id' > 1")
