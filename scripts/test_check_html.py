"""Tests for scripts/check_html.py (ticket 82): cd scripts && python3 -m unittest test_check_html"""
import pathlib
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_html as ch  # noqa: E402

PAGE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>t</title>
<style>div > p {{ color: red; }}</style>
<script type="application/ld+json">{{"@type": ["Dataset"]}}</script>
</head>
<body>
<div id="a"><p>one<p>two<br><img src="x.png"></div>
<ul><li>a<li>b</ul>
{body}
<script src="js/app.js"></script>
</body>
</html>
"""


class Html(unittest.TestCase):
    def setUp(self):
        self.root = pathlib.Path(tempfile.mkdtemp())

    def check(self, body, node=True):
        f = self.root / "page.html"
        f.write_text(PAGE.format(body=body))
        if node:
            return list(ch.problems([f]))
        with mock.patch.object(ch, "node_available", return_value=False):
            return list(ch.problems([f]))

    def test_valid_page_ok(self):
        self.assertEqual(self.check(""), [])

    def test_unclosed_div(self):
        p = self.check('<div class="x"><span>a</span>')
        self.assertEqual(len(p), 1)
        self.assertIn("<div> opened at line 12 is never closed", p[0])

    def test_mismatched_close(self):
        p = self.check("<section><div></section></div>")
        self.assertTrue(any("</section> at line 12 closes <div>" in x for x in p), p)

    def test_stray_close(self):
        p = self.check("</div>")
        self.assertEqual(len(p), 1)
        self.assertTrue(p[0].endswith("page.html:12: stray </div>"), p)

    @unittest.skipUnless(ch.node_available(), "node not installed")
    def test_unclosed_script_swallows_markup_until_next_close(self):
        # the parser reads up to the next </script>, so node sees the swallowed markup
        p = self.check("<script>var a = 1;")
        self.assertTrue(any(":12: inline script fails node --check" in x for x in p), p)

    def test_unclosed_script_at_end(self):
        f = self.root / "end.html"
        f.write_text("<div>x</div>\n<script>var a = 1;\n")
        p = list(ch.problems([f]))
        self.assertEqual(len(p), 1)
        self.assertIn(":2: <script> opened at line 2 is never closed", p[0])

    def test_unclosed_style(self):
        p = self.check("<style>p { color: blue; }")
        self.assertTrue(any("<style>" in x for x in p), p)

    def test_bad_json_ld(self):
        p = self.check('<script type="application/ld+json">{"a": </script>')
        self.assertEqual(len(p), 1)
        self.assertIn(":12: inline JSON-LD does not parse", p[0])

    @unittest.skipUnless(ch.node_available(), "node not installed")
    def test_broken_inline_script(self):
        p = self.check("<script>function f( {</script>")
        self.assertEqual(len(p), 1)
        self.assertIn(":12: inline script fails node --check", p[0])

    @unittest.skipUnless(ch.node_available(), "node not installed")
    def test_valid_inline_script_and_module(self):
        body = ('<script>var a = [1, 2].map(x => x * 2);</script>\n'
                '<script type="module">export const b = 1;</script>')
        self.assertEqual(self.check(body), [])

    def test_no_node_skips_with_note(self):
        with mock.patch("sys.stderr") as err:
            p = self.check("<script>function f( {</script>", node=False)
        self.assertEqual(p, [])
        self.assertTrue(any("node not found" in str(c) for c in err.write.call_args_list))

    def test_self_closing_div_not_pushed(self):
        self.assertEqual(self.check("<div/>"), [])

    def test_case_insensitive_tags(self):
        self.assertEqual(self.check("<DIV>x</Div>"), [])

    def test_main_exit_code(self):
        good = self.root / "good.html"
        good.write_text(PAGE.format(body=""))
        bad = self.root / "bad.html"
        bad.write_text(PAGE.format(body="<div>"))
        self.assertEqual(ch.main([str(good)]), 0)
        self.assertEqual(ch.main([str(good), str(bad)]), 1)


if __name__ == "__main__":
    unittest.main()
