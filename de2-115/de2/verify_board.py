"""Check physical board scores and intermediate maps through the same GUI protocol."""

import argparse
import ast
import serial
from link import classify, read_maps
from model import EXPORT, infer, sample


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("port", help="e.g. /dev/ttyUSB0")
    parser.add_argument("--visual", action="store_true", help="Pause for a manual HEX7–4 and HEX0 check per image")
    args = parser.parse_args()
    with serial.Serial(args.port, 115200, timeout=3, write_timeout=3) as port:
        port.reset_input_buffer()
        for i, line in enumerate((EXPORT / "samples.txt").read_text().splitlines()):
            pixels = sample(i)
            digit, cycles, scores, elapsed = classify(port, pixels.tobytes())
            expected = ast.literal_eval(line.split("logits=")[1])
            if digit != max(range(10), key=expected.__getitem__):
                raise SystemExit(f"Image {i} returned incorrect digit {digit}")
            if cycles != 3966:
                raise SystemExit(f"Expected V11 UART count 3966, got {cycles}. Check the SOF version.")
            if scores != expected:
                raise SystemExit(f"image {i} score mismatch")
            maps, transfer = read_maps(port)
            trace, _ = infer(pixels)
            if maps != trace[1].tobytes() + trace[3].tobytes():
                raise SystemExit(f"image {i} map mismatch")
            if args.visual:
                shown = input(f"Image {i}. Enter HEX7-4 then HEX0 separated by a space > ").split()
                if shown != [str(cycles-1), str(digit)]:
                    raise SystemExit(f"Expected {cycles-1} and {digit} on image {i}")
            print(
                f"PASS {i}: digit {digit}, {cycles} cycles, RTT {elapsed*1000:.2f} ms, maps {transfer*1000:.2f} ms"
            )


if __name__ == "__main__":
    main()
