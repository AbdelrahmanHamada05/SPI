# QuestaSim / ModelSim script for both SPI module interfaces.
# Run from any directory with:
#   do /path/to/SPI/RTL_Codes/run.do
# Or, from the repository root:
#   do RTL_Codes/run.do

# The testbenches call $stop at the end. Resume the DO script automatically
# when that intentional simulation breakpoint is reached.
onbreak {resume}

# Resolve the repository root from this script's location.
set script_dir [file dirname [file normalize [info script]]]
set repo_root [file normalize [file join $script_dir ..]]
cd $repo_root

puts "SPI project root: $repo_root"

# Create and map the work library if it does not already exist.
set work_lib [file join $repo_root work]
if {![file exists $work_lib]} {
    vlib work
}
vmap work $work_lib

# Compile both RTL versions and their matching testbenches.
vlog -work work \
    RTL_Codes/SPI_Slave.v \
    RTL_Codes/SPI_SLAVE2.v \
    Testbench/SPI_Slave_tb.v \
    Testbench/SPI_Slave_tb2.v

# Run each testbench independently so the waveforms are easy to inspect.
foreach testbench {SPI_Slave_tb SPI_Slave_tb2} {
    puts ""
    puts "=============================================="
    puts "Running $testbench"
    puts "=============================================="

    vsim -voptargs=+acc work.$testbench
    add wave -r /*
    run -all
    quit -sim
}

puts ""
puts "Both SPI testbench simulations have completed."
