#!/usr/bin/env python3
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
import signal
import threading
import time

import gpiod
from gpiod.line import Direction, Value

PIN = 14
T_ON = 55
T_OFF = 48
INTERVAL = 1
ON_DEBOUNCE_SAMPLES = 5
DEFAULT_METRICS_PORT = 9105


class MetricsState:
    def __init__(self, fan_is_on: bool = True):
        self._lock = threading.Lock()
        self.temp_celsius: float | None = None
        self.fan_is_on: bool = fan_is_on
        self.sensor_failed: bool = False

    def update(self, *, temp_celsius: float | None, fan_is_on: bool, sensor_failed: bool) -> None:
        with self._lock:
            self.temp_celsius = temp_celsius
            self.fan_is_on = fan_is_on
            self.sensor_failed = sensor_failed

    def render(self) -> str:
        with self._lock:
            temp = self.temp_celsius
            fan_on = 1 if self.fan_is_on else 0
            sensor_err = 1 if self.sensor_failed else 0

        lines = [
            "# HELP endor_fan_active Whether the Raspberry Pi cooling fan is currently on (1) or off (0).",
            "# TYPE endor_fan_active gauge",
            f"endor_fan_active {fan_on}",
            "# HELP endor_fan_threshold_on_celsius Temperature threshold in Celsius at which the fan turns on.",
            "# TYPE endor_fan_threshold_on_celsius gauge",
            f"endor_fan_threshold_on_celsius {T_ON}",
            "# HELP endor_fan_threshold_off_celsius Temperature threshold in Celsius at which the fan turns off.",
            "# TYPE endor_fan_threshold_off_celsius gauge",
            f"endor_fan_threshold_off_celsius {T_OFF}",
            "# HELP endor_temp_sensor_error Whether the last SoC temperature read failed (1) or succeeded (0).",
            "# TYPE endor_temp_sensor_error gauge",
            f"endor_temp_sensor_error {sensor_err}",
        ]
        if temp is not None:
            lines.extend(
                [
                    "# HELP endor_cpu_temperature_celsius Raspberry Pi SoC CPU temperature in Celsius.",
                    "# TYPE endor_cpu_temperature_celsius gauge",
                    f"endor_cpu_temperature_celsius {temp:.3f}",
                ]
            )
        return "\n".join(lines) + "\n"


def start_metrics_server(state: MetricsState, host: str = "127.0.0.1", port: int = DEFAULT_METRICS_PORT) -> ThreadingHTTPServer:
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path != "/metrics":
                self.send_response(404)
                self.end_headers()
                return
            body = state.render().encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, format, *args):
            # Avoid filling the small USB journal with per-scrape HTTP logs.
            pass

    server = ThreadingHTTPServer((host, port), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server


def get_temp() -> float:
    # Endor's Pi SoC thermal zone reports millidegrees Celsius.
    with open("/sys/class/thermal/thermal_zone0/temp", encoding="ascii") as sensor:
        temp = float(sensor.read()) / 1000
    # The comparison also rejects NaN and infinities. Never interpret a bad
    # sensor reading as a cold CPU.
    if not 0 <= temp <= 125:
        raise ValueError(f"Invalid SoC temperature: {temp}")
    return temp


def run(request, metrics: MetricsState | None = None):
    fan_is_on = request.get_value(PIN) == Value.ACTIVE
    sensor_failed = False
    hot_samples = 0
    print(
        f"Service started. ON: {T_ON}C (for {ON_DEBOUNCE_SAMPLES * INTERVAL}s), OFF: {T_OFF}C",
        flush=True,
    )
    while True:
        try:
            temp = get_temp()
        except (OSError, ValueError) as error:
            if not sensor_failed:
                print(f"Temperature sensor failed; forcing fan ON: {error}", flush=True)
            sensor_failed = True
            hot_samples = 0
            should_run = True
            temp = None
        else:
            if sensor_failed:
                print(f"Temperature sensor recovered: {temp}C", flush=True)
            sensor_failed = False
            if fan_is_on:
                hot_samples = 0
                should_run = temp > T_OFF
            else:
                hot_samples = hot_samples + 1 if temp >= T_ON else 0
                should_run = hot_samples >= ON_DEBOUNCE_SAMPLES

        if should_run != fan_is_on:
            request.set_value(PIN, Value.ACTIVE if should_run else Value.INACTIVE)
            fan_is_on = should_run
            hot_samples = 0
            detail = f" at {temp:.1f}C" if temp is not None else " (sensor error)"
            print(f"Fan turned {'ON' if fan_is_on else 'OFF'}{detail}", flush=True)

        if metrics is not None:
            metrics.update(
                temp_celsius=temp,
                fan_is_on=fan_is_on,
                sensor_failed=sensor_failed,
            )

        time.sleep(INTERVAL)


def stop(signum, frame):
    raise SystemExit(0)


def main():
    signal.signal(signal.SIGTERM, stop)
    metrics_port = int(os.environ.get("FAN_CONTROL_METRICS_PORT", DEFAULT_METRICS_PORT))
    metrics = MetricsState(fan_is_on=True)
    server = start_metrics_server(metrics, port=metrics_port)
    with gpiod.request_lines(
        "/dev/gpiochip0",
        consumer="fan-control",
        config={
            PIN: gpiod.LineSettings(
                direction=Direction.OUTPUT, output_value=Value.ACTIVE
            )
        },
    ) as request:
        try:
            run(request, metrics=metrics)
        finally:
            server.shutdown()
            # Best effort while still holding the line. Releasing it below does
            # NOT guarantee a high output afterward; SIGKILL/power loss also
            # bypass this cleanup. Continuous fail-safe cooling needs hardware.
            request.set_value(PIN, Value.ACTIVE)


if __name__ == "__main__":
    main()
