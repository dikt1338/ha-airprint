import os
import pathlib
import signal
import subprocess
import unittest

root = pathlib.Path(__file__).resolve().parents[1]
run_script = (root / "airprint/run.sh").read_text()
setup = run_script.split("# Do not install legacy packages", 1)[0]


class ShutdownTests(unittest.TestCase):
    def test_sigterm_stops_child_and_exits_successfully(self):
        script = setup + """
sleep 300 &
CHILDREN+=("$!")
echo "$!"
wait "$!"
"""
        process = subprocess.Popen(
            ["bash", "-c", script], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True
        )
        try:
            child = int(process.stdout.readline().strip())
            process.send_signal(signal.SIGTERM)
            stdout, stderr = process.communicate(timeout=5)
            self.assertEqual(process.returncode, 0, stderr)
            self.assertIn("stopping services", stdout)
            with self.assertRaises(ProcessLookupError):
                os.kill(child, 0)
        finally:
            if process.poll() is None:
                process.kill()
                process.communicate(timeout=5)


if __name__ == "__main__":
    unittest.main()
