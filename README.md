# SPI Slave Controller — Verilog RTL

This repository contains two FSM-based RTL implementations of a serial slave controller, with a directed simulation testbench for each version. The implementations are alternatives; they are not connected as a single top-level design.

## Repository structure

| File | Description |
|---|---|
| RTL_Codes/SPI_Slave.v | First implementation; module name: SPI_Slave |
| RTL_Codes/SPI_SLAVE2.v | Alternative implementation; module name: SPI_SLAVE2 |
| Testbench/SPI_Slave_tb.v | Directed testbench for SPI_Slave |
| Testbench/SPI_Slave_tb2.v | Directed testbench for SPI_SLAVE2 |
| RTL_Codes/run.do | Combined ModelSim/QuestaSim script; compiles and runs both SPI testbenches |

## Design overview

Both versions use an FSM with five transaction states:

| State | Purpose |
|---|---|
| IDLE | Wait for active-low slave selection |
| CHK_CMD | Decode the command bit |
| WRITE | Receive a write word |
| READ_ADD | Receive a read address |
| READ_DATA | Receive data and support serial transmission |

The command convention implemented in the RTL is:

- MOSI = 0 selects the write path.
- MOSI = 1 with no previously recorded read address selects the read-address path.
- MOSI = 1 after a read address has been recorded selects the read-data path.

The receive path shifts serial input into a 10-bit rx_data register. The rx_valid output indicates completion of a received word. In the read-data state, an 8-bit tx_data value can be transmitted through MISO when tx_valid is asserted.

## RTL implementations

### 1. SPI_Slave

Source: RTL_Codes/SPI_Slave.v

This version uses five parameterized state encodings and an active-low asynchronous reset. Its interface includes:

| Signal | Direction | Width | Description |
|---|---|---:|---|
| SS_n | Input | 1 | Active-low slave select |
| MOSI | Input | 1 | Serial input |
| rst_n | Input | 1 | Active-low asynchronous reset |
| clk | Input | 1 | Clock used by the sequential RTL |
| tx_valid | Input | 1 | Indicates that transmit data is available |
| tx_data | Input | 8 | Parallel transmit data |
| MISO | Output | 1 | Serial output |
| rx_valid | Output | 1 | Receive-word valid indication |
| rx_data | Output | 10 | Received parallel word |

The implementation uses a 10-bit receive shift register, a receive counter, an 8-bit transmit-bit selector, and a read-address flag named read_recieved in the source.

### 2. SPI_SLAVE2

Source: RTL_Codes/SPI_SLAVE2.v

This is an alternative implementation with lowercase interface names and its own FSM state encoding. It uses a 10-bit receive register, a wider counter, a read-address tracking flag named is_there_prev_addres, and a transmit register that shifts the 8-bit transmit value toward MISO.

The internal counter and transmit sequencing differ between the two versions. They should be compiled and simulated independently with their matching testbenches.

## Simulation

The repository includes two directed testbenches. Each generates a 10 ns clock period, applies reset, and supplies write, read-address, and read-data stimulus. The read-data scenario provides 8'h3C as the transmit value and supplies additional clock cycles for serial output.

Run the combined simulation script from QuestaSim or ModelSim. From the repository root, enter:

    do RTL_Codes/run.do

The script also resolves the repository root from its own location, so it can be launched using its full path while the simulator is open in another working directory.

### What run.do does

1. Creates and maps the `work` library if it does not already exist.
2. Compiles both RTL modules and both matching testbenches.
3. Runs `SPI_Slave_tb`.
4. Closes that simulation and runs `SPI_Slave_tb2`.
5. Closes the second simulation and prints a completion message.

The script uses `add wave -r /*` so the testbench and DUT signals are added recursively to the waveform window. It also sets `onbreak {resume}` so each testbench's intentional `$stop` breakpoint does not interrupt the combined run script. The testbenches provide directed stimulus but do not include automated expected-value checks or a self-checking pass/fail report.

### Run one testbench manually

To run only one implementation, compile its RTL and testbench separately:

**SPI_Slave**

    vlib work
    vlog RTL_Codes/SPI_Slave.v Testbench/SPI_Slave_tb.v
    vsim -voptargs=+acc work.SPI_Slave_tb
    add wave -r /*
    run -all

**SPI_SLAVE2**

    vlib work
    vlog RTL_Codes/SPI_SLAVE2.v Testbench/SPI_Slave_tb2.v
    vsim -voptargs=+acc work.SPI_Slave_tb2
    add wave -r /*
    run -all

## Continuous integration with GitHub Actions

The repository includes a GitHub Actions workflow at `.github/workflows/spi-simulation.yml`.

The workflow runs automatically when RTL or testbench files are pushed to `master` or `main`, and when pull requests targeting those branches change the same files. It can also be started manually from the **Actions** tab using **SPI RTL Simulation → Run workflow**.

On a GitHub-hosted Ubuntu runner, it installs Icarus Verilog, compiles each RTL implementation with its matching testbench, and runs both simulations. A compile error or non-zero simulator exit code causes the workflow to fail.

To view a run, open the repository's **Actions** tab and select **SPI RTL Simulation**.

**Verification scope:** the current testbenches are directed stimulus benches, not self-checking benches. A green workflow currently confirms that the RTL and testbenches compile and that the simulations complete; it does not independently prove that every received or transmitted value is correct. Automated assertions and pass/fail checks should be added for functional verification.

## Interface limitation and verification scope

Although this project is named an SPI slave controller, the current RTL interfaces expose MOSI, MISO, SS_n, and a local clk input; they do not expose a dedicated SPI serial-clock (SCLK) input. The RTL also has no CPOL or CPHA configuration. Consequently, these modules should be treated as FSM-based serial-controller implementations rather than verified drop-in slaves for every standard SPI master or SPI mode.

Before integrating the design into a larger system, verify the intended clocking relationship, bit timing, receive/transmit boundaries, and behavior when tx_valid changes during a transfer. The included testbenches do not establish full SPI protocol compliance.

## Concepts demonstrated

- Verilog RTL and sequential logic
- Finite-state-machine design
- Serial-to-parallel reception
- Parallel-to-serial transmission
- Shift registers and counters
- Active-low asynchronous reset
- Directed testbench stimulus
- Simulation with QuestaSim or ModelSim

## Author

**Abdelrahman Hamada**  
Electronics & Communication Engineering  
Cairo University

## Summary

This repository contains two FSM-based RTL versions of a 10-bit receive / 8-bit transmit serial controller, each with a corresponding directed testbench. The README distinguishes the two implementations and documents the current clock-interface, simulation-script, and verification limitations.