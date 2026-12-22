# SPDX-FileCopyrightText: 2026 Joao V. Waldrich
# SPDX-License-Identifier: GPL-3.0-or-later

import json
import os
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "package", "contents", "code"))
import usage_for_claude as cu

NOW = 1_800_000_000


class Base(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = tmp.name
        patch = mock.patch.object(cu, "HOME", self.home)
        patch.start()
        self.addCleanup(patch.stop)

    def config(self, folder):
        return self.home + ("/.claude.json" if folder == ".claude" else "/" + folder + "/.claude.json")

    def login(self, folder, uuid="u1", fetched=None, percent=7, plan="claude_pro"):
        os.makedirs(os.path.join(self.home, folder), exist_ok=True)
        data = {"oauthAccount": {"accountUuid": uuid, "organizationUuid": "o", "organizationType": plan,
                                 "displayName": "Ana", "organizationName": "Org", "emailAddress": "ana@x"}}
        if fetched:
            data["cachedUsageUtilization"] = {
                "fetchedAtMs": fetched * 1000, "accountUuid": uuid,
                "utilization": {"limits": [{"kind": "session", "percent": percent}]}}
        with open(self.config(folder), "w") as f:
            json.dump(data, f)


class Discover(Base):
    def test_same_account_in_cli_and_orca_is_one(self):
        self.login(".claude", plan="claude_team")
        self.login(".config/orca/claude-profiles/a/home", plan="claude_team")
        self.login(".config/orca/claude-profiles/b/home", uuid="u2")
        accounts = [cu.describe(a) for a in cu.discover()]
        self.assertEqual([a["id"] for a in accounts], ["u1:o", "u2:o"])
        self.assertEqual([(a["name"], a["plan"]) for a in accounts], [("Org", "Team"), ("Ana", "Pro")])
        self.assertEqual(accounts[0]["origins"], ["Claude Code", "Orca"])

    def test_no_accounts_and_broken_file(self):
        self.assertEqual(cu.discover(), [])
        with open(self.home + "/.claude.json", "w") as f:
            f.write("{")
        self.assertEqual(cu.discover(), [])

    def test_extra_dir_not_duplicated(self):
        self.login(".claude")
        self.login("outra", uuid="u3")
        self.assertEqual(len(cu.discover([self.home + "/outra", self.home + "/.claude"])), 2)

    def test_the_sign_in_file_is_never_opened(self):
        self.login(".claude", fetched=NOW)
        path = self.home + "/.claude/.credentials.json"
        with open(path, "w") as f:
            f.write("{}")
        opened, real = [], open
        with mock.patch("builtins.open", side_effect=lambda p, *a, **k: (opened.append(str(p)), real(p, *a, **k))[1]), \
                mock.patch.object(cu, "find_claude", return_value="claude"), \
                mock.patch.object(cu, "ask", return_value=True):
            cu.update(cu.discover()[0], None, NOW)
        self.assertTrue(opened)
        self.assertNotIn(path, opened)


class Ask(Base):
    def run_ask(self, folder, out):
        with mock.patch.object(cu.subprocess, "run", return_value=mock.Mock(stdout=out)) as run, \
                mock.patch.dict(os.environ, {"ANTHROPIC_API_KEY": "k", "CLAUDE_CONFIG_DIR": "/x"}):
            return cu.ask("claude", self.home + "/" + folder), run.call_args.kwargs["env"]

    def test_each_folder_runs_as_itself(self):
        signed_in, env = self.run_ask(".claude", b"Current session: 3% used")
        self.assertTrue(signed_in)
        self.assertNotIn("CLAUDE_CONFIG_DIR", env)
        self.assertNotIn("ANTHROPIC_API_KEY", env)
        signed_in, env = self.run_ask(".claude-x", b"Estimated cost: $0.0000")
        self.assertFalse(signed_in)
        self.assertEqual(env["CLAUDE_CONFIG_DIR"], self.home + "/.claude-x")


class Update(Base):
    OLD = {"checkedAt": 0, "limits": [{"key": "session", "percent": 5, "resetsAt": NOW - 1}],
           "updatedAt": NOW - 9000}

    def run_update(self, cached=None, ask=True, claude="claude", **kw):
        with mock.patch.object(cu, "find_claude", return_value=claude), \
                mock.patch.object(cu, "ask", side_effect=ask if callable(ask) else [ask] * 9) as asked:
            return cu.update(cu.discover()[0], cached, NOW, **kw), asked

    def test_reads_what_claude_code_just_saved(self):
        self.login(".claude")
        state, _ = self.run_update(ask=lambda *a: self.login(".claude", fetched=NOW, percent=42) or True)
        self.assertEqual((state["status"], state["limits"][0]["percent"], state["updatedAt"]), ("ok", 42, NOW))

    def test_recent_check_is_not_repeated(self):
        self.login(".claude")
        _, asked = self.run_update({"checkedAt": NOW - 20})
        asked.assert_not_called()

    def test_old_reading_is_not_shown_as_new(self):
        self.login(".claude", fetched=NOW - 4000, percent=30)
        state, _ = self.run_update(self.OLD)
        self.assertEqual((state["status"], state["problem"], state["updatedAt"]), ("error", "offline", NOW - 4000))
        self.assertEqual(state["limits"][0]["percent"], 30)

    def test_signed_out_keeps_last_numbers(self):
        self.login(".claude")
        state, _ = self.run_update(self.OLD, ask=False)
        self.assertEqual((state["status"], state["limits"]), ("expired", self.OLD["limits"]))

    def test_second_folder_is_tried_when_the_first_is_signed_out(self):
        self.login(".claude")
        self.login(".claude-x", fetched=NOW)
        state, asked = self.run_update(ask=lambda claude, path: path.endswith("-x"))
        self.assertEqual((state["status"], asked.call_count), ("ok", 2))

    def test_reading_of_another_account_is_ignored(self):
        self.login(".claude", fetched=NOW)
        with open(self.config(".claude")) as f:
            data = json.load(f)
        data["cachedUsageUtilization"]["accountUuid"] = "other"
        with open(self.config(".claude"), "w") as f:
            json.dump(data, f)
        self.assertEqual(self.run_update()[0]["status"], "error")

    def test_claude_not_installed(self):
        self.login(".claude")
        state, asked = self.run_update(claude=None)
        self.assertEqual((state["problem"], state["detail"]), ("failed", "claude not found"))
        asked.assert_not_called()

    def test_window_that_already_reset_has_no_percent(self):
        self.login(".claude")
        out = cu.public(cu.discover()[0], self.OLD, NOW)
        self.assertIsNone(out["limits"][0]["percent"])


class History(unittest.TestCase):
    LIMITS = [{"key": "session", "percent": 40}]

    def test_one_point_per_step_and_old_ones_dropped(self):
        old = {"session": [[NOW - cu.HISTORY_KEEP - 1, 9], [NOW - 700, 30]]}
        first = cu.record(old, self.LIMITS, NOW)
        self.assertEqual(first["session"], [[NOW - 700, 30], [NOW, 40]])
        self.assertEqual(cu.record(first, self.LIMITS, NOW + 60), first)

    def test_thinned_out_but_latest_kept(self):
        points = [[NOW - 600 * i, i % 100] for i in range(1000, -1, -1)]
        out = cu.recent(points, "weekly", NOW)
        self.assertLessEqual(len(out), cu.HISTORY_POINTS)
        self.assertEqual(out[-1], [NOW, 0])
        self.assertGreater(cu.recent(points, "session", NOW)[0][0], NOW - 86400)


class Limits(unittest.TestCase):
    def test_order_scope_and_fallback(self):
        data = {"limits": [
            {"kind": "weekly_scoped", "percent": 3, "scope": {"model": {"display_name": "Fable"}}},
            {"kind": "session", "percent": 95, "resets_at": "2026-12-21T22:30:00+00:00"}],
            "seven_day": {"utilization": 55.0, "resets_at": None}}
        out = cu.parse_limits(data)
        self.assertEqual([x["key"] for x in out], ["session", "weekly", "weekly_scoped:Fable"])
        self.assertEqual(out[0]["resetsAt"], 1797892200)

    def test_empty(self):
        self.assertEqual(cu.parse_limits({"limits": None, "five_hour": None}), [])


if __name__ == "__main__":
    unittest.main()
