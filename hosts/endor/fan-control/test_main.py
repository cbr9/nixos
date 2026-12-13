import importlib.util
from pathlib import Path
import sys
import types
import unittest
from enum import Enum
from unittest.mock import MagicMock, mock_open, patch


class Value(Enum):
    INACTIVE = 0
    ACTIVE = 1


class StopLoop(Exception):
    pass


class FanControlTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Both enum members are truthy, just like gpiod.line.Value.
        cls.gpiod = types.ModuleType("gpiod")
        cls.gpiod.Chip = MagicMock(
            side_effect=AssertionError("GPIO accessed during import")
        )
        cls.gpiod.request_lines = MagicMock(
            side_effect=AssertionError("GPIO accessed during import")
        )
        cls.gpiod.LineSettings = MagicMock()
        line = types.ModuleType("gpiod.line")
        line.Value = Value
        line.Direction = types.SimpleNamespace(OUTPUT="output")
        spec = importlib.util.spec_from_file_location(
            "fan_control", Path(__file__).with_name("main.py")
        )
        cls.module = importlib.util.module_from_spec(spec)
        with patch.dict(sys.modules, {"gpiod": cls.gpiod, "gpiod.line": line}):
            spec.loader.exec_module(cls.module)

    def run_samples(self, samples, initial=Value.ACTIVE):
        request = MagicMock()
        request.get_value.return_value = initial
        with (
            patch.object(self.module, "get_temp", side_effect=samples),
            patch.object(
                self.module.time,
                "sleep",
                side_effect=[None] * (len(samples) - 1) + [StopLoop()],
            ),
            patch("builtins.print") as log,
        ):
            with self.assertRaises(StopLoop):
                self.module.run(request)
        return request, log

    def test_reads_kernel_temperature_in_millidegrees(self):
        with patch("builtins.open", mock_open(read_data="51234\n")) as opened:
            self.assertEqual(self.module.get_temp(), 51.234)
        self.assertEqual(
            opened.call_args.args[0], "/sys/class/thermal/thermal_zone0/temp"
        )

    def test_rejects_invalid_temperatures(self):
        for raw in ("-1", "nan", "inf", "125001", "", "not a temperature"):
            with self.subTest(raw=raw):
                with patch("builtins.open", mock_open(read_data=raw)):
                    with self.assertRaises(ValueError):
                        self.module.get_temp()

    def test_sensor_io_failure_is_not_reported_as_zero(self):
        with patch("builtins.open", side_effect=OSError("missing sensor")):
            with self.assertRaises(OSError):
                self.module.get_temp()

    def test_hysteresis_and_exact_thresholds(self):
        request, _ = self.run_samples(
            [54, 48, 49, 54, 55, 55, 55, 55, 55, 49, 48]
        )
        self.assertEqual(
            request.set_value.call_args_list,
            [
                unittest.mock.call(14, Value.INACTIVE),
                unittest.mock.call(14, Value.ACTIVE),
                unittest.mock.call(14, Value.INACTIVE),
            ],
        )

    def test_on_debounce_ignores_brief_spikes(self):
        # 4 hot samples, a drop below T_ON, then 4 more hot samples must not turn ON.
        request, _ = self.run_samples(
            [55, 56, 55, 57, 54.9, 55, 56, 55, 55], initial=Value.INACTIVE
        )
        request.set_value.assert_not_called()

    def test_inactive_enum_is_not_treated_as_on(self):
        request, _ = self.run_samples([55] * 5, initial=Value.INACTIVE)
        request.set_value.assert_called_once_with(14, Value.ACTIVE)

    def test_off_fan_stays_off_below_on_threshold(self):
        for temp in (47, 48, 51, 54.999):
            with self.subTest(temp=temp):
                request, _ = self.run_samples([temp] * 5, initial=Value.INACTIVE)
                request.set_value.assert_not_called()

    def test_off_fan_turns_on_above_on_threshold(self):
        request, _ = self.run_samples([56] * 5, initial=Value.INACTIVE)
        request.set_value.assert_called_once_with(14, Value.ACTIVE)

    def test_failure_turns_fan_on_immediately_and_logs_once_until_recovery(self):
        request, log = self.run_samples(
            [48, OSError("missing"), ValueError("invalid"), 50, OSError("again")]
        )
        self.assertEqual(
            request.set_value.call_args_list,
            [
                unittest.mock.call(14, Value.INACTIVE),
                unittest.mock.call(14, Value.ACTIVE),
            ],
        )
        errors = [c for c in log.call_args_list if "sensor failed" in c.args[0]]
        recoveries = [c for c in log.call_args_list if "recovered" in c.args[0]]
        self.assertEqual(len(errors), 2)
        self.assertEqual(len(recoveries), 1)
        self.assertTrue(all(c.kwargs.get("flush") for c in log.call_args_list))

    def test_gpio_errors_propagate(self):
        request = MagicMock()
        request.get_value.return_value = Value.INACTIVE
        request.set_value.side_effect = OSError("GPIO unavailable")
        with (
            patch.object(self.module, "get_temp", return_value=55),
            patch.object(self.module.time, "sleep"),
        ):
            with self.assertRaisesRegex(OSError, "GPIO unavailable"):
                self.module.run(request)

    def test_main_requests_active_high_and_sets_on_before_release(self):
        request = MagicMock()
        context = MagicMock()
        context.__enter__.return_value = request
        # Assert cleanup happens while the request is still held.
        context.__exit__.side_effect = lambda *args: (
            request.set_value.assert_called_once_with(14, Value.ACTIVE)
        )
        with (
            patch.object(self.gpiod, "request_lines", return_value=context) as acquire,
            patch.object(self.module, "start_metrics_server") as start_server,
            patch.object(self.module, "run", side_effect=KeyboardInterrupt),
            patch.object(self.module.signal, "signal"),
        ):
            with self.assertRaises(KeyboardInterrupt):
                self.module.main()
        start_server.assert_called_once()
        start_server.return_value.shutdown.assert_called_once()
        self.assertEqual(acquire.call_args.args[0], "/dev/gpiochip0")
        self.assertEqual(list(acquire.call_args.kwargs["config"]), [14])
        self.gpiod.LineSettings.assert_called_with(
            direction="output", output_value=Value.ACTIVE
        )
        request.set_value.assert_called_once_with(14, Value.ACTIVE)
        context.__exit__.assert_called_once()

    def test_sigterm_raises_system_exit_for_cleanup(self):
        with self.assertRaises(SystemExit):
            self.module.stop(None, None)

    def test_metrics_render_tracks_temp_fan_and_sensor_errors(self):
        metrics = self.module.MetricsState(fan_is_on=False)
        metrics.update(temp_celsius=47.25, fan_is_on=False, sensor_failed=False)
        rendered = metrics.render()
        self.assertIn("endor_fan_active 0\n", rendered)
        self.assertIn("endor_cpu_temperature_celsius 47.250\n", rendered)
        self.assertIn("endor_temp_sensor_error 0\n", rendered)

        metrics.update(temp_celsius=None, fan_is_on=True, sensor_failed=True)
        failed = metrics.render()
        self.assertIn("endor_fan_active 1\n", failed)
        self.assertIn("endor_temp_sensor_error 1\n", failed)
        self.assertNotIn("endor_cpu_temperature_celsius", failed)

    def test_metrics_http_endpoint_serves_prometheus_text(self):
        import urllib.request

        metrics = self.module.MetricsState(fan_is_on=True)
        metrics.update(temp_celsius=51.5, fan_is_on=True, sensor_failed=False)
        server = self.module.start_metrics_server(metrics, port=0)
        try:
            port = server.server_address[1]
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/metrics") as resp:
                self.assertEqual(resp.status, 200)
                body = resp.read().decode("utf-8")
            self.assertIn("endor_cpu_temperature_celsius 51.500\n", body)
            self.assertIn("endor_fan_active 1\n", body)
        finally:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    unittest.main()
