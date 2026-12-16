"""Check physical board scores and intermediate maps through the same GUI protocol."""

import argparse
import ast
import serial
from link import classify, read_maps
from model import EXPORT, infer, sample


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("port", help="e.g. /dev/ttyUSB0")
    parser.add_argument("--visual", action="store_true", help="Pause for a manual HEX0 check per image")
    args = parser.parse_args()
    with serial.Serial(args.port, 115200, timeout=3, write_timeout=3) as port:
        port.reset_input_buffer()
        for i, line in enumerate((EXPORT / "samples.txt").read_text().splitlines()):
            pixels = sample(i)
            digit, cycles, scores, elapsed = classify(port, pixels.tobytes())
            expected = ast.literal_eval(line.split("logits=")[1])
            if digit != max(range(10), key=expected.__getitem__):
                raise SystemExit(f"Image {i} returned incorrect digit {digit}")
            assert scores == expected, f"image {i} score mismatch"
            maps, transfer = read_maps(port)
            trace, _ = infer(pixels)
            assert (
                maps == trace[1].tobytes() + trace[3].tobytes()
            ), f"image {i} map mismatch"
            if args.visual and input(f"Image {i}. Enter the digit visible on HEX0 after map readback > ").strip() != str(digit):
                raise SystemExit(f"HEX0 mismatch on image {i}, UART returned {digit}")
            print(
                f"PASS {i}: digit {digit}, {cycles} cycles, RTT {elapsed*1000:.2f} ms, maps {transfer*1000:.2f} ms"
            )


if __name__ == "__main__":
    main()
