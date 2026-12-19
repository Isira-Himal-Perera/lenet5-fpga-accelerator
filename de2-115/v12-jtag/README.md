# LeNet-5 V12 JTAG prototype for DE2-115

Use this folder for the USB-Blaster build. The DE2-115 needs its power supply.
Keep de2, rtl and sw together. The V11 UART programming file cannot handle this protocol.

## Ubuntu build without the board

Use Quartus Prime Lite 23.1 with Cyclone IV E support, Python 3 with Tk, Verilator 5, make and g++.
Run these commands from this de2 folder with your Python environment active.

    export PATH="$HOME/intelFPGA_lite/23.1std/quartus/bin:$PATH"
    python3 -m pip install -r requirements.txt
    bash verify_v12.sh

Review ~/Downloads/lenet5_V12_JTAG_reports.zip for warnings, timing and fit.
Confirm the 50 MHz clock meets timing and inspect any JTAG timing exceptions.
The script retains the earlier V12 project target of at most 505 multiplier elements.
The source ZIP contains no precompiled bitstream. Send the extracted project including
de2/output_files/board.sof to the tester after a successful build.

## On the board laptop

Use the same PATH, Python dependencies and working folder. Install Quartus including
quartus_stp and USB-Blaster support. Use the board's USB-Blaster port in RUN mode.
Close competing JTAG tools and connect one board. Run jtagconfig first.
Only use the following command if cable 1 has the EP4CE115 at chain position 1.

    quartus_pgm -c 1 -m JTAG -o "p;output_files/board.sof@1"

Tap KEY0 after programming. Run python3 jtag_host.py to compare ten samples
against Python. The first sample should show 7 and 3441 on HEX0 and HEX7..HEX4.
Run python3 app.py, choose FPGA JTAG, load a sample and run inference.
Software testing uses the CPU. Use one client at a time.
If a transaction is interrupted, reprogram and tap KEY0 before retrying.

## Design and limits

The GUI calls jtag_host.py, which invokes quartus_stp with transfer.tcl once per image.
In-System Sources and Probes instance LN12 exchanges 256-bit words over JTAG.
A sequence byte and control byte leave 30 payload bytes. The host waits for
matching acknowledgements and two identical reads. Each raw IM frame uses 35 writes.
The 47-byte reply takes two reads. Optional F requests fetch 1,576 bytes in 53 chunks.
The bridge accepts one image at a time. This build replaces UART and uses raw pixels.
The sequence handshake checks order but provides no payload checksum.

Verilator replaces the vendor IP with test signals. It checks the mailbox and CNN,
not the actual JTAG hardware. The simulated core takes 3,441 clocks, or 68.82 us
at 50 MHz. The bridge reports one extra clock. GUI elapsed time includes STP startup.
No measured cable speed or Quartus fit is claimed. For a demo keep V11 and RS232 available.
