# SPDX-FileCopyrightText: 2026 Joao V. Waldrich
# SPDX-License-Identifier: GPL-3.0-or-later

import json
import os
import re
import unittest

UI = os.path.join(os.path.dirname(__file__), "..", "package", "contents", "ui")


def read(name):
    with open(os.path.join(UI, name), encoding="utf-8") as f:
        return f.read()


class Translations(unittest.TestCase):
    def setUp(self):
        self.langs = json.loads(re.search(r"LANGUAGES = (\{.*\});", read("Translations.js"), re.S)[1])

    def test_every_language_has_every_text_and_placeholder(self):
        base = self.langs["en-US"]
        for code, texts in self.langs.items():
            self.assertEqual(set(texts), set(base), code)
            for key, text in texts.items():
                self.assertTrue(text.strip(), (code, key))
                self.assertEqual(sorted(re.findall(r"%\d", text)), sorted(re.findall(r"%\d", base[key])), (code, key))

    def test_eu_languages_are_covered(self):
        eu = "bg hr cs da nl en-US et fi fr de el hu ga it lv lt mt pl pt-PT ro sk sl es sv".split()
        self.assertEqual(set(eu) - set(self.langs), set())

    def test_every_key_used_in_the_ui_exists(self):
        for name in os.listdir(UI):
            for key in re.findall(r'(?:I18n\.tr\([\w.]+, |page\.t\()"(\w+)"', read(name)):
                self.assertIn(key, self.langs["en-US"], name)


if __name__ == "__main__":
    unittest.main()
