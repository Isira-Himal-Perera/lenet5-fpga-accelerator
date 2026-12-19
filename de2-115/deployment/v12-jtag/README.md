LeNet-5 V12 JTAG | DE2-115 | Physical validation pending
Extract the whole archive. Keep sw and de2 together. Use the powered board in RUN mode.
Connect only the USB-Blaster data cable. Install Quartus Prime Lite 23.1 with Cyclone IV
support, USB-Blaster drivers, quartus_stp, Python 3, Tk and venv. Close other JTAG tools.
Ubuntu commands from this extracted folder (adjust the Quartus location as needed)

cd de2
export PATH="$HOME/intelFPGA_lite/23.1std/quartus/bin:$PATH"
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install -r requirements.txt
jtagconfig

Only for cable 1 with EP4CE115 at position 1, run
quartus_pgm -c 1 -m JTAG -o "p;output_files/board.sof@1"

Tap KEY0. Run python3 jtag_host.py and look for ten PASS lines.
Sample 0 should show 7 and 3441. Run python3 app.py and select FPGA JTAG.
Software testing runs on the CPU. If transfer stalls, reprogram, tap KEY0 and retry.
The 68.82 us core time excludes the JTAG link and Quartus startup.

SOF SHA256 1d7aeafea046d2ffe42488b86d3da26d6badecad15efcdd724334e9c6333fd8d
