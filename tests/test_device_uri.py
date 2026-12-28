import importlib.util
import pathlib
import unittest

root = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("device_uri", root / "airprint/device_uri.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
convert = module.cups_device_uri


class DeviceURI(unittest.TestCase):
    def test_brother_avahi_log(self):
        self.assertEqual(
            convert(r"dnssd://Brother\032HL-3040CN\032series._pdl-datastream._tcp.local/"),
            "dnssd://Brother%20HL-3040CN%20series._pdl-datastream._tcp.local/",
        )

    def test_already_encoded(self):
        uri = "dnssd://Brother%20HL-3040CN%20series._pdl-datastream._tcp.local/?uuid=123"
        self.assertEqual(convert(uri), uri)

    def test_utf8_escaped_bytes(self):
        self.assertEqual(
            convert(r"dnssd://B\195\188ro\032Printer._ipp._tcp.local/"),
            "dnssd://B%C3%BCro%20Printer._ipp._tcp.local/",
        )

    def test_literal_percent_and_slash_escaped(self):
        self.assertEqual(
            convert(r"dnssd://A\037B\047C._ipp._tcp.local/"),
            "dnssd://A%25B%2FC._ipp._tcp.local/",
        )

    def test_other_backend(self):
        for uri in ("socket://192.168.1.40:9100", "lpd://printer.local/BINARY_P1", "ipp://printer.local/ipp/print"):
            self.assertEqual(convert(uri), uri)


if __name__ == "__main__":
    unittest.main()
