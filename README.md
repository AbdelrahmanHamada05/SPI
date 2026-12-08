# SPI Slave Controller — Verilog RTL

This repository contains a Verilog SPI slave controller for a fixed 10-bit command protocol. The primary implementation is SPI_Slave; SPI_SLAVE2 is a lowercase-port compatibility wrapper around the same core.

The design implements **SPI Mode 0 (CPOL=0, CPHA=0)**:
- SCLK idles low.
- MOSI is sampled on rising SCLK edges.
- MISO changes on falling SCLK edges.
- SS_n is active low.
- MISO is high-impedance while the slave is deselected.

## Repository structure

| File | Purpose |
|---|---|
| RTL_Codes/SPI_Slave.v | Main SPI Mode 0 slave implementation |
| RTL_Codes/SPI_SLAVE2.v | Compatibility wrapper with lowercase port names |
| Testbench/SPI_Slave_tb.v | Self-checking testbench for SPI_Slave |
| Testbench/SPI_Slave_tb2.v | Self-checking testbench for SPI_SLAVE2 |
| RTL_Codes/run.do | QuestaSim / ModelSim script for both testbenches |
| .github/workflows/spi-simulation.yml | Icarus Verilog simulation workflow |

## Interface

| Signal | Direction | Width | Description |
|---|---|---:|---|
| SS_n / ss_n | Input | 1 | Active-low slave select |
| SCLK / sclk | Input | 1 | SPI serial clock |
| MOSI / mosi | Input | 1 | Master-to-slave serial data |
| rst_n | Input | 1 | Active-low asynchronous reset |
| tx_valid | Input | 1 | Marks transmit data as available |
| tx_data | Input | 8 | Byte returned during a read-data frame |
| MISO / miso | Output | 1 | Slave-to-master serial data; high-impedance when deselected |
| rx_valid | Output | 1 | One-SCLK-cycle indication that a 10-bit frame completed |
| rx_data | Output | 10 | Most recently received 10-bit frame |

The primary module uses uppercase SPI signal names. SPI_SLAVE2 preserves the original lowercase naming convention and instantiates the same core; it is not a second independent implementation.

## Frame protocol

Every frame contains exactly 10 bits, transmitted MSB first. The first MOSI bit selects the operation:

| First MOSI bit | Context | Operation |
|---|---|---|
| 0 | Any | Write frame |
| 1 | No read address pending | Read-address frame |
| 1 | Read address pending | Read-data frame |

rx_data captures all 10 bits, including the command bit.

### Write frame

The master sends a 0 command bit followed by nine payload bits. The completed frame appears on rx_data, and rx_valid is asserted on the final rising SCLK edge. A write command clears any pending read-address context.

### Read-address frame

The master sends a 1 command bit followed by nine address bits. The full frame is returned on rx_data. Once the frame is complete, the controller records that a read address is pending. This state is retained when SS_n returns high, so the next frame beginning with 1 is interpreted as the read-data phase.

The controller exposes the received frame; it does not contain a RAM, address decoder, or memory interface. External logic is responsible for interpreting the address in rx_data and preparing tx_data.

### Read-data frame

The master starts another frame with MOSI=1. When a read address is pending, this selects the read-data operation.

tx_valid is sampled on the first rising SCLK edge of this frame. When it is high, tx_data is latched and transmitted MSB first. The eight data bits are sampled by the master on the next eight rising SCLK edges. The tenth frame bit is an additional MOSI dummy bit; the corresponding MISO output is zero.

After a complete read-data frame, the pending read-address state is cleared.

**Timing requirement:** tx_valid and tx_data must be valid at the first rising SCLK edge of the read-data frame. This interface does not provide a separate transmit-ready handshake.

## Reset and data-valid behavior

- rst_n is active low and asynchronously resets the controller.
- Raising SS_n terminates/reset the current partial frame and releases MISO.
- A completed read address is retained across SS_n deassertion.
- rx_data holds the last completed frame.
- rx_valid goes high when the tenth MOSI bit is sampled and clears on the next rising SCLK edge.
- rx_valid and rx_data are in the SCLK clock domain. External logic using a different clock must use an appropriate clock-domain crossing mechanism.

## Simulation

### QuestaSim / ModelSim

From the repository root:

    do RTL_Codes/run.do

The script compiles both modules and their matching testbenches, then runs each testbench independently. The testbenches use $fatal for failed checks and print a PASS message when their directed scenarios complete. Their final $stop is handled by the script so the second simulation can run.

To run one implementation manually:

**Main implementation**

    vlib work
    vlog -work work RTL_Codes/SPI_Slave.v Testbench/SPI_Slave_tb.v
    vsim -voptargs=+acc work.SPI_Slave_tb
    add wave -r /*
    run -all

**Compatibility wrapper**

    vlib work
    vlog -work work RTL_Codes/SPI_Slave.v RTL_Codes/SPI_SLAVE2.v Testbench/SPI_Slave_tb2.v
    vsim -voptargs=+acc work.SPI_Slave_tb2
    add wave -r /*
    run -all

### Icarus Verilog

Compile and run the testbenches independently:

    mkdir -p build
    iverilog -g2012 -Wall -s SPI_Slave_tb -o build/spi_slave.vvp RTL_Codes/SPI_Slave.v Testbench/SPI_Slave_tb.v
    vvp -n build/spi_slave.vvp

    iverilog -g2012 -Wall -s SPI_Slave_tb2 -o build/spi_slave2.vvp RTL_Codes/SPI_Slave.v RTL_Codes/SPI_SLAVE2.v Testbench/SPI_Slave_tb2.v
    vvp -n build/spi_slave2.vvp

The testbenches check write reception, read-address reception, 8-bit read-data transmission, read-address consumption, write-command clearing, and MISO high-impedance behavior while deselected.

## Continuous integration

The workflow at .github/workflows/spi-simulation.yml uses Icarus Verilog to compile and run both self-checking testbenches. It is configured for pull requests and manual dispatch. The automatic push trigger is disabled, so updates pushed directly to the default branch do not start a simulation run.

No simulator run is implied by the presence of the workflow or testbench files; run the commands above to perform verification.

## Scope and limitations

This is a small, fixed-protocol SPI Mode 0 slave, not a configurable SPI IP core:
- Only CPOL=0 and CPHA=0 are supported.
- The frame length and command interpretation are fixed at 10 bits.
- The controller does not include memory, address decoding, FIFOs, interrupts, or a system-clock register interface.
- tx_valid is sampled only at the start of a read-data frame.
- rx_valid is synchronous to SCLK; clock-domain crossing is the responsibility of external logic.
- MISO uses a high-impedance output when SS_n is high. FPGA designs must ensure this is implemented at a supported top-level I/O boundary.

Before hardware integration, verify timing against the intended SPI master, especially SCLK frequency, SS_n setup/hold, and the external logic's tx_valid response time.

## Concepts demonstrated

- SPI Mode 0 timing
- Finite-state protocol control
- Serial-to-parallel reception
- Parallel-to-serial transmission
- Shift registers and bit counters
- Active-low asynchronous reset
- Tri-state MISO behavior
- Self-checking Verilog testbenches
- QuestaSim / ModelSim and Icarus Verilog simulation

## Author

**Abdelrahman Hamada**  
Electronics & Communication Engineering  
Cairo University