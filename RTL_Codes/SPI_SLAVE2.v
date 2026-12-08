// Lowercase-port wrapper around the shared SPI Mode 0 slave engine.
// The legacy module name is retained for source-level compatibility;
// this wrapper avoids maintaining two divergent implementations.

module SPI_SLAVE2 (
    input  wire       mosi,
    input  wire       ss_n,
    input  wire       sclk,
    input  wire       rst_n,
    input  wire [7:0] tx_data,
    input  wire       tx_valid,

    output wire       miso,
    output wire [9:0] rx_data,
    output wire       rx_valid
);

    SPI_Slave spi_slave_core (
        .SS_n(ss_n),
        .SCLK(sclk),
        .MOSI(mosi),
        .rst_n(rst_n),
        .tx_valid(tx_valid),
        .tx_data(tx_data),
        .MISO(miso),
        .rx_valid(rx_valid),
        .rx_data(rx_data)
    );

endmodule