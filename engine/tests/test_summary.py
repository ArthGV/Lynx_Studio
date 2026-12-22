from lynx.types import Number, Text, Void

from lynx_studio.summary import column_type, summarise


def facts(values):
    return {fact["label"]: fact["value"] for fact in summarise(values)["facts"]}


def test_numbers():
    values = [Number(10), Number(20), Number(60), Void()]
    assert facts(values) == {
        "Rows": "4", "Distinct": "3", "Empty": "1", "Lowest": "10", "Highest": "60", "Average": "30",
    }  # fmt: skip
    assert sum(bar["count"] for bar in summarise(values)["bars"]) == 3


def test_repeated_values_get_bars_and_unique_ones_do_not():
    assert summarise([Text("a"), Text("a"), Text("b")])["bars"][0] == {"label": "a", "count": 2}
    assert summarise([Text("a"), Text("b")])["bars"] == []


def test_nothing_to_measure():
    assert summarise([Number(5), Number(5)])["bars"] == []
    assert facts([])["Rows"] == "0"


def test_column_type():
    assert column_type([Number(1), Void()]) == "Number"
    assert column_type([Number(1), Text("a")]) == "Mixed"
    assert column_type([Void()]) == "Void"
