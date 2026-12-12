#!/usr/bin/env python3
import gpiod
from gpiod.line import Value, Direction
import signal
import time

PIN = 14
T_ON = 50
T_OFF = 45
INTERVAL = 1


def get_temp() -> float:
    # Endor's Pi SoC thermal zone reports millidegrees Celsius.
    with open("/sys/class/thermal/thermal_zone0/temp", encoding="ascii") as sensor:
        temp = float(sensor.read()) / 1000
    # The comparison also rejects NaN and infinities. Never interpret a bad
    # sensor reading as a cold CPU.
    if not 0 <= temp <= 125:
        raise ValueError(f"Invalid SoC temperature: {temp}")
    return temp


def run(request):
    fan_is_on = request.get_value(PIN) == Value.ACTIVE
    sensor_failed = False
    print(f"Service started. ON: {T_ON}C, OFF: {T_OFF}C", flush=True)
    while True:
        try:
            temp = get_temp()
        except (OSError, ValueError) as error:
            if not sensor_failed:
                print(f"Temperature sensor failed; forcing fan ON: {error}", flush=True)
            sensor_failed = True
            should_run = True
        else:
            if sensor_failed:
                print(f"Temperature sensor recovered: {temp}C", flush=True)
            sensor_failed = False
            should_run = temp > T_OFF if fan_is_on else temp >= T_ON

        if should_run != fan_is_on:
            request.set_value(PIN, Value.ACTIVE if should_run else Value.INACTIVE)
            fan_is_on = should_run
            print(f"Fan turned {'ON' if fan_is_on else 'OFF'}", flush=True)
        time.sleep(INTERVAL)


def stop(signum, frame):
    raise SystemExit(0)


def main():
    signal.signal(signal.SIGTERM, stop)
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
            run(request)
        finally:
            # Best effort while still holding the line. Releasing it below does
            # NOT guarantee a high output afterward; SIGKILL/power loss also
            # bypass this cleanup. Continuous fail-safe cooling needs hardware.
            request.set_value(PIN, Value.ACTIVE)


if __name__ == "__main__":
    main()
