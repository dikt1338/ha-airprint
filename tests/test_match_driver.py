import importlib.util
import pathlib
import unittest

path = pathlib.Path(__file__).resolve().parents[1] / "airprint" / "match_driver.py"
spec = importlib.util.spec_from_file_location("match_driver", path)
matcher = importlib.util.module_from_spec(spec)
spec.loader.exec_module(matcher)

BROTHER = "Brother/brother_hl3040cn_printer_en.ppd"
LISTING = f"""{BROTHER} Brother HL3040CN CUPS
lsb/usr/Brother/brother_hl3040cn_printer_en.ppd Brother HL3040CN CUPS
openprinting-ppds:Gestetner/GS3040m.ppd Gestetner GS3040m PDF
"""


class DriverMatching(unittest.TestCase):
    def test_brother_actual_log(self):
        for device_id in ("", "MFG:Brother;MDL:HL-3040CN series;", "MFG:Brother Industries, Ltd.;"):
            with self.subTest(device_id=device_id):
                self.assertEqual(matcher.choose_driver("HL-3040CN series", device_id, LISTING), BROTHER)

    def test_full_manufacturer_name(self):
        self.assertEqual(matcher.choose_driver("Brother HL-3040CN series", "", LISTING), BROTHER)

    def test_different_manufacturer(self):
        self.assertEqual(matcher.choose_driver("HL-3040CN series", "MFG:Canon;", LISTING), "")

    def test_nearby_model_not_matched(self):
        self.assertEqual(matcher.choose_driver("HL-3070CN series", "", LISTING), "")
        self.assertEqual(matcher.choose_driver("3040", "", LISTING), "")

    def test_ambiguous_brand(self):
        listing = LISTING + "other.ppd Other HL3040CN CUPS\n"
        self.assertEqual(matcher.choose_driver("HL-3040CN series", "", listing), "")
        self.assertEqual(matcher.choose_driver("HL-3040CN series", "MFG:Brother;", listing), BROTHER)

    def test_unrelated_lines(self):
        self.assertEqual(matcher.choose_driver("HL-3040CN series", "", "raw Raw Queue\nbad\n"), "")


if __name__ == "__main__":
    unittest.main()
