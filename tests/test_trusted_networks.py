import importlib.util
import pathlib
import unittest

root = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("render", root / "airprint/render_cups_config.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
template = (root / "airprint/cupsd.conf").read_text()


class TrustedNetworkTests(unittest.TestCase):
    def test_default_unchanged(self):
        self.assertEqual(module.render(template, []), template)

    def test_vlan_and_admin_isolation(self):
        result = module.render(template, ["192.168.10.0/24", "192.168.10.0/24", "10.0.5.0/24"])
        self.assertEqual(result.count("Allow from 192.168.10.0/24"), 1)
        self.assertEqual(result.count("Allow from 10.0.5.0/24"), 1)
        self.assertEqual(result.split("<Location /admin>")[1], template.split("<Location /admin>")[1])
        self.assertIn("Allow @LOCAL\n  Allow from 192.168.10.0/24", result)

    def test_bad_values_fail_closed(self):
        for value in ("0.0.0.0/0", "ALL", "192.168.10.1/24", "192.168.10.0/24\nAllow all", "::/0", 5):
            with self.subTest(value=value), self.assertRaises(ValueError):
                module.render(template, [value])

    def test_single_host(self):
        self.assertIn("Allow from 192.168.10.5/32", module.render(template, ["192.168.10.5/32"]))


if __name__ == "__main__":
    unittest.main()
