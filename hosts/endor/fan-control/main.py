#!/usr/bin/env python3
import gpiod
from gpiod.line import Value, Direction
import time
import subprocess

PIN = 14
T_ON = 50
T_OFF = 45
INTERVAL = 1


def get_temp() -> float:
    try:
        # vcgencmd is the physicalist standard for Pi SoC temp
        output = subprocess.check_output(["vcgencmd", "measure_temp"]).decode()
        return float(output.replace("temp=", "").replace("'C\n", ""))
    except Exception as e:
        print(f"Error reading temp: {e}")
        return 0.0


chip_path = "/dev/gpiochip0"

with gpiod.Chip(chip_path) as chip:
    with gpiod.request_lines(
        chip_path,
        consumer="fan-control",
        config={
            PIN: gpiod.LineSettings(
                direction=Direction.OUTPUT, output_value=Value.ACTIVE
            )
        },
    ) as request:
        fan_is_on = request.get_value(PIN)
        print(f"Service started. Monitoring Temp. ON: {T_ON}C, OFF: {T_OFF}C")

        while True:
            temp = get_temp()

            if not fan_is_on and temp >= T_ON:
                request.set_value(PIN, Value.ACTIVE)
                fan_is_on = True
                print(f"Temp: {temp}C - Fan turned ON")
            elif fan_is_on and temp <= T_OFF:
                request.set_value(PIN, Value.INACTIVE)
                fan_is_on = False
                print(f"Temp: {temp}C - Fan turned OFF")

            time.sleep(INTERVAL)
