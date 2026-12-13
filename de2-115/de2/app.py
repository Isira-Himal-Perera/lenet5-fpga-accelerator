import tkinter as tk
from tkinter import ttk, filedialog, messagebox
from pathlib import Path
import time, threading
from link import classify, read_maps
from PIL import Image, ImageTk, ImageOps, ImageDraw

import numpy as np
from model import infer as software_infer

ROOT = Path(__file__).resolve().parents[1]


class App:
    def __init__(self, root):
        self.root = root
        root.title("LeNet-5 | DE2-115 inference console")
        root.geometry("1020x790")
        self.img = Image.new("L", (280, 280))
        self.last = None
        self.sample = None
        self.photo = None
        self.mode = tk.StringVar(value="Software testing")
        self.port = tk.StringVar(value="/dev/ttyUSB0")
        self.export = tk.StringVar(value=str(ROOT / "sw/export"))
        self.status = tk.StringVar(value="Draw a digit or load a sample.")
        self.result = tk.StringVar(value="—")
        self.metrics = tk.StringVar(value="No measured hardware data")
        self.invert = tk.BooleanVar(value=False)
        outer = ttk.Frame(root, padding=18)
        outer.pack(fill="both", expand=True)
        ttk.Label(
            outer, text="LeNet-5  /  FPGA inference console", font=("Sans", 21, "bold")
        ).pack(anchor="w")
        cfg = ttk.Frame(outer)
        cfg.pack(fill="x", pady=10)
        ttk.Combobox(
            cfg,
            textvariable=self.mode,
            values=["Software testing", "FPGA UART"],
            state="readonly",
            width=18,
        ).pack(side="left")
        ttk.Label(cfg, text="  Port ").pack(side="left")
        ttk.Entry(cfg, textvariable=self.port, width=18).pack(side="left")
        paths = ttk.Frame(outer)
        paths.pack(fill="x")
        ttk.Label(paths, text="Export folder").pack(side="left")
        ttk.Entry(paths, textvariable=self.export).pack(
            side="left", fill="x", expand=True, padx=8
        )
        ttk.Button(paths, text="Browse", command=self.folder).pack(side="left")
        body = ttk.Frame(outer)
        body.pack(fill="both", expand=True, pady=12)
        left = ttk.Frame(body)
        left.pack(side="left", fill="y")
        right = ttk.Frame(body, padding=(20, 0))
        right.pack(side="left", fill="both", expand=True)
        ttk.Label(left, text="INPUT / DRAW").pack(anchor="w")
        self.canvas = tk.Canvas(
            left, width=280, height=280, bg="black", highlightthickness=0
        )
        self.canvas.pack()
        self.canvas.bind("<Button-1>", self.draw)
        self.canvas.bind("<B1-Motion>", self.draw)
        self.canvas.bind("<ButtonRelease-1>", lambda e: setattr(self, "last", None))
        buttons = ttk.Frame(left)
        buttons.pack(pady=6)
        ttk.Button(buttons, text="Clear", command=self.clear).pack(side="left")
        ttk.Button(buttons, text="Upload", command=self.upload).pack(side="left")
        ttk.Button(buttons, text="Load HEX", command=self.hexfile).pack(side="left")
        ttk.Checkbutton(left, text="Invert uploaded image", variable=self.invert).pack(
            anchor="w"
        )
        sample = ttk.Frame(left)
        sample.pack(fill="x")
        self.idx = tk.StringVar(value="0")
        ttk.Combobox(
            sample,
            textvariable=self.idx,
            values=list(map(str, range(10))),
            state="readonly",
            width=5,
        ).pack(side="left")
        ttk.Button(sample, text="Load MNIST sample", command=self.load_sample).pack(
            side="left"
        )
        ttk.Label(right, text="FPGA INPUT / 32 × 32").pack(anchor="w")
        self.preview = ttk.Label(right)
        self.preview.pack(anchor="w")
        ttk.Label(right, text="PREDICTED DIGIT").pack(anchor="w")
        ttk.Label(right, textvariable=self.result, font=("Sans", 36, "bold")).pack(
            anchor="w"
        )
        self.chart = tk.Canvas(right, height=230, bg="#f4f5f7", highlightthickness=0)
        self.chart.pack(fill="x")
        ttk.Label(right, textvariable=self.metrics, wraplength=500).pack(anchor="w")
        self.want_maps = tk.BooleanVar(value=True)
        ttk.Checkbutton(
            right, text="Retrieve pooled feature maps", variable=self.want_maps
        ).pack(anchor="w")
        self.maplabel = ttk.Label(right)
        self.maplabel.pack(anchor="w")
        self.run = ttk.Button(outer, text="Run inference", command=self.infer)
        self.run.pack(anchor="w")
        ttk.Label(outer, textvariable=self.status, wraplength=890).pack(anchor="w")
        self.refresh()

    def folder(self):
        p = filedialog.askdirectory()
        if p:
            self.export.set(p)

    def refresh(self):
        self.photo = ImageTk.PhotoImage(self.img.resize((280, 280)))
        self.canvas.delete("all")
        self.canvas.create_image(0, 0, anchor="nw", image=self.photo)
        self.small = ImageTk.PhotoImage(
            self.pixels().resize((96, 96), Image.Resampling.NEAREST)
        )
        self.preview.configure(image=self.small)

    def pixels(self):
        if self.sample is not None:
            return self.sample[0]
        bbox = self.img.getbbox()
        out = Image.new("L", (32, 32))
        if bbox:
            crop = self.img.crop(bbox)
            crop.thumbnail((20, 20), Image.Resampling.LANCZOS)
            out.paste(crop, ((32 - crop.width) // 2, (32 - crop.height) // 2))
        return out

    def draw(self, e):
        self.sample = None
        d = ImageDraw.Draw(self.img)
        p = (e.x, e.y)
        d.line([self.last or p, p], fill=255, width=20)
        d.ellipse((e.x - 10, e.y - 10, e.x + 10, e.y + 10), fill=255)
        self.last = p
        self.refresh()

    def clear(self):
        self.img = Image.new("L", (280, 280))
        self.sample = None
        self.refresh()

    def upload(self):
        p = filedialog.askopenfilename(
            filetypes=[
                ("Images", "*.png *.jpg *.jpeg *.bmp *.webp"),
                ("All files", "*"),
            ]
        )
        if not p:
            return
        try:
            im = Image.open(p).convert("L")
            im = ImageOps.invert(im) if self.invert.get() else im
            im.thumbnail((280, 280))
            self.img = Image.new("L", (280, 280))
            self.img.paste(im, ((280 - im.width) // 2, (280 - im.height) // 2))
            self.sample = None
            self.refresh()
        except Exception as e:
            messagebox.showerror("Image error", str(e))

    def set_hex(self, p, index=None):
        data = bytes(int(x, 16) for x in Path(p).read_text().split())
        if len(data) != 1024:
            raise ValueError("Expected exactly 1024 bytes")
        im = Image.frombytes("L", (32, 32), data)
        self.sample = (im, index)
        self.img = im.resize((280, 280), Image.Resampling.NEAREST)
        self.refresh()

    def hexfile(self):
        p = filedialog.askopenfilename()
        if p:
            try:
                self.set_hex(p)
            except Exception as e:
                messagebox.showerror("HEX error", str(e))

    def load_sample(self):
        try:
            i = int(self.idx.get())
            self.set_hex(Path(self.export.get()) / f"input_img_{i}.hex", i)
        except Exception as e:
            messagebox.showerror("Sample error", str(e))

    def infer(self):
        data = self.pixels().tobytes()
        mode = self.mode.get()
        port = self.port.get()
        maps_requested = self.want_maps.get()
        self.run.configure(state="disabled")
        self.status.set("Running " + mode)
        self.result.set("—")
        self.metrics.set("")
        self.maplabel.configure(image="", text="")
        self.chart.delete("all")

        def worker():
            try:
                maps = None
                if mode == "Software testing":
                    t = time.perf_counter()
                    trace, values = software_infer(
                        np.frombuffer(data, np.uint8).reshape(32, 32)
                    )
                    elapsed = time.perf_counter() - t
                    logits = values.tolist()
                    digit = int(values.argmax())
                    if maps_requested:
                        maps = trace[1].tobytes() + trace[3].tobytes()
                    metrics = f"Software testing • CPU inference {elapsed*1000:.2f} ms • FPGA counters unavailable"
                else:
                    import serial

                    with serial.Serial(
                        port, 115200, timeout=3, write_timeout=3
                    ) as serial_port:
                        serial_port.reset_input_buffer()
                        digit, cycles, logits, elapsed = classify(serial_port, data)
                        core_seconds = cycles / 50_000_000
                        metrics = (
                            f"{cycles:,} cycles • core {1e6*core_seconds:.2f} µs • core rate {1/core_seconds:.1f} images/s"
                            f"\nRound trip {elapsed*1000:.2f} ms • host + link overhead {(elapsed-core_seconds)*1000:.2f} ms"
                            f" • transaction rate {1/elapsed:.2f} images/s"
                        )
                        if maps_requested:
                            maps, transfer = read_maps(serial_port)
                            metrics += f"\nFeature-map transfer {transfer*1000:.2f} ms"
                self.root.after(
                    0, lambda: self.show(digit, logits, metrics, maps, mode)
                )
            except Exception as exc:
                self.root.after(0, lambda e=str(exc): self.fail(e))

        threading.Thread(target=worker, daemon=True).start()

    def fail(self, e):
        self.status.set(e)
        self.run.configure(state="normal")

    def show(self, digit, logits, metrics, maps, mode):
        if maps is not None:
            # Fixed 0..255 scale. Each horizontal strip is in channel order.
            sheet = Image.new("L", (16 * 26, 82))
            for offset, count, width, y in ((0, 6, 14, 0), (1176, 16, 5, 49)):
                side = 42 if width == 14 else 24
                for ch in range(count):
                    begin = offset + ch * width * width
                    tile = Image.frombytes(
                        "L", (width, width), maps[begin : begin + width * width]
                    )
                    sheet.paste(
                        tile.resize((side, side), Image.Resampling.NEAREST),
                        (ch * (side + 2), y),
                    )
            self.map_photo = ImageTk.PhotoImage(sheet)
            self.maplabel.configure(
                image=self.map_photo,
                text="Pool 1 (6 channels) and Pool 2 (16 channels)",
                compound="bottom",
            )

        self.result.set(str(digit))
        self.metrics.set(metrics)
        self.status.set(mode + " complete")
        self.run.configure(state="normal")
        c = self.chart
        c.delete("all")
        w = max(c.winfo_width(), 350)
        lo = min(0, min(logits))
        hi = max(0, max(logits))
        span = max(1, hi - lo)
        x = lambda v: 35 + (w - 110) * (v - lo) / span
        c.create_line(x(0), 0, x(0), 225, fill="#777")
        for i, v in enumerate(logits):
            y = 5 + i * 22
            c.create_text(12, y + 8, text=str(i))
            c.create_rectangle(
                min(x(0), x(v)),
                y,
                max(x(0), x(v)),
                y + 15,
                fill="#16805c" if i == digit else "#7188a4",
                outline="",
            )
            c.create_text(w - 4, y + 8, text=str(v), anchor="e")


if __name__ == "__main__":
    root = tk.Tk()
    App(root)
    root.mainloop()
