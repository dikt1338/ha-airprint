import tempfile
import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "airprint"))
from configured_driver import offline_driver, remember

DEVICE = r"dnssd://Brother\032HL-3040CN\032series._pdl-datastream._tcp.local/"
PPD = "Brother/brother_hl3040cn_printer_en.ppd"
LISTING = PPD + " Brother HL3040CN CUPS\nother.ppd Gestetner GS3040m PS\n"


class OfflineDriverTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.cache = Path(self.tmp.name) / "cache.json"

    def test_first_boot_while_offline(self):
        self.assertEqual(offline_driver(DEVICE, LISTING, self.cache), PPD)

    def test_remember_across_restarts(self):
        device = "socket://192.0.2.1:9100"
        remember(device, PPD, self.cache)
        self.assertEqual(offline_driver(device, LISTING, self.cache), PPD)

    def test_cached_driver_must_still_exist(self):
        device = "socket://192.0.2.1:9100"
        remember(device, PPD, self.cache)
        self.assertEqual(offline_driver(device, "other.ppd Other printer", self.cache), "")

    def test_canonical_uri(self):
        remember(DEVICE, PPD, self.cache)
        self.assertEqual(offline_driver("dnssd://Brother%20HL-3040CN%20series._pdl-datastream._tcp.local/", LISTING, self.cache), PPD)

    def test_no_guess_from_partial_model_or_alias(self):
        self.assertEqual(offline_driver("dnssd://Brother%20HL-3040._pdl-datastream._tcp.local/", LISTING, self.cache), "")
        self.assertEqual(offline_driver("socket://192.0.2.1", LISTING, self.cache), "")

    def test_corrupt_cache(self):
        self.cache.write_text("{bad")
        self.assertEqual(offline_driver(DEVICE, LISTING, self.cache), PPD)
