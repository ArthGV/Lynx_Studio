from lynx_studio.language import OUTPUT, render


def test_the_editor_syntax_is_up_to_date():
    assert OUTPUT.read_text(encoding="utf-8") == render(), "run `make language`"
